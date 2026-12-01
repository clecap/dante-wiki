package main

import (
  "bytes"
  "context"
  "encoding/json"
  "errors"
  "fmt"
  "io"
  "log"
  "mime"
  "net/http"
  "os"
  "os/exec"
  "path/filepath"
  "strconv"
  "syscall"
  "time"
)

type config struct {
  Command                    []string
  Input, Output, ContentType string
  Timeout                    time.Duration
  MaxInput, MaxOutput        int64
  Parallel                   int
}

func env(key, fallback string) string {
  if v, ok := os.LookupEnv(key); ok {
    return v
  }
  return fallback
}

func positive(key, fallback string) int64 {
  n, err := strconv.ParseInt(env(key, fallback), 10, 32)
  if err != nil || n <= 0 {
    log.Fatalf("invalid %s", key)
  }
  return n
}

func load() config {
  c := config{
    Input:       env("INPUT_FILE", "input.txt"),
    Output:      env("OUTPUT_FILE", ""),
    ContentType: env("OUTPUT_TYPE", "text/plain; charset=utf-8"),
    Timeout:     time.Duration(positive("TIMEOUT_SECONDS", "60")) * time.Second,
    MaxInput:    positive("MAX_INPUT_BYTES", "1048576"),
    MaxOutput:   positive("MAX_OUTPUT_BYTES", "16777216"),
    Parallel:    int(positive("MAX_PARALLEL", "2")),
  }
  if err := json.Unmarshal([]byte(env("COMMAND", `["/bin/cat","input.txt"]`)), &c.Command); err != nil || len(c.Command) == 0 || !filepath.IsAbs(c.Command[0]) {
    log.Fatal("COMMAND must be a JSON array starting with an absolute executable path")
  }
  for _, name := range []string{c.Input, c.Output} {
    if name != "" && (filepath.Base(name) != name || name == "." || name == ".." || name == "/") {
      log.Fatal("input/output must be simple filenames")
    }
  }
  if c.Input == "" || c.Input == c.Output {
    log.Fatal("invalid input/output filenames")
  }
  if _, _, err := mime.ParseMediaType(c.ContentType); err != nil {
    log.Fatal("invalid OUTPUT_TYPE")
  }
  return c
}

// A bounded writer keeps draining the pipe even after the retained limit.
type capped struct {
  buf      bytes.Buffer
  limit    int64
  overflow bool
}

func (b *capped) Write(p []byte) (int, error) {
  n := len(p)
  remaining := b.limit - int64(b.buf.Len())
  if int64(n) > remaining {
    b.overflow = true
    p = p[:int(remaining)]
  }
  _, _ = b.buf.Write(p)
  return n, nil
}

func fail(w http.ResponseWriter, code int, message string, exit *int, stdout, stderr string) {
  w.Header().Set("Content-Type", "application/json")
  w.WriteHeader(code)
  _ = json.NewEncoder(w).Encode(struct {
    Error  string `json:"error"`
    Exit   *int   `json:"exit_code,omitempty"`
    Stdout string `json:"stdout,omitempty"`
    Stderr string `json:"stderr,omitempty"`
  }{message, exit, stdout, stderr})
}

func handler(c config) http.Handler {
  mux := http.NewServeMux()
  slots := make(chan struct{}, c.Parallel)
  mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(200); _, _ = w.Write([]byte("ok\n")) })
  mux.HandleFunc("POST /v1/compute", func(w http.ResponseWriter, r *http.Request) {
    select {
    case slots <- struct{}{}:
      defer func() { <-slots }()
    default:
      w.Header().Set("Retry-After", "1")
      fail(w, 503, "capacity exhausted", nil, "", "")
      return
    }
    r.Body = http.MaxBytesReader(w, r.Body, c.MaxInput)
    input, err := io.ReadAll(r.Body)
    if err != nil {
      var tooLarge *http.MaxBytesError
      if errors.As(err, &tooLarge) {
        fail(w, 413, "input too large", nil, "", "")
      } else {
        fail(w, 400, "cannot read input", nil, "", "")
      }
      return
    }
    dir, err := os.MkdirTemp("", "job-")
    if err != nil {
      fail(w, 500, "cannot create job directory", nil, "", "")
      return
    }
    defer os.RemoveAll(dir)
    if err = os.WriteFile(filepath.Join(dir, c.Input), input, 0600); err != nil {
      fail(w, 500, "cannot write input", nil, "", "")
      return
    }
    ctx, cancel := context.WithTimeout(r.Context(), c.Timeout)
    defer cancel()
    cmd := exec.CommandContext(ctx, c.Command[0], c.Command[1:]...)
    cmd.Dir = dir
    // Dedicated Linux process group, so cancellation also targets descendants
    // that have not escaped the group.
    cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
    cmd.Cancel = func() error {
      err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
      if errors.Is(err, syscall.ESRCH) {
        return os.ErrProcessDone
      }
      return err
    }
    cmd.WaitDelay = 2 * time.Second
    out := &capped{limit: c.MaxOutput}
    diag := &capped{limit: 65536}
    if c.Output != "" {
      out.limit = 65536
    }
    cmd.Stdout = out
    cmd.Stderr = diag
    err = cmd.Run()
    if ctx.Err() != nil {
      fail(w, 504, "computation cancelled or timed out", nil, "", "")
      return
    }
    if err != nil {
      var exit *exec.ExitError
      if errors.As(err, &exit) {
        code := exit.ExitCode()
        fail(w, 422, "computation failed", &code, string(out.buf.Bytes()[:min(out.buf.Len(), 65536)]), diag.buf.String())
      } else {
        log.Printf("process error: %v", err)
        fail(w, 500, "process execution failed", nil, "", "")
      }
      return
    }
    result := out.buf.Bytes()
    if c.Output == "" && out.overflow {
      fail(w, 422, "output exceeds limit", nil, "", "")
      return
    }
    if c.Output != "" {
      // Linux O_NOFOLLOW prevents opening a symlink; O_NONBLOCK avoids
      // blocking on a FIFO. Accept only regular output files.
      f, e := os.OpenFile(filepath.Join(dir, c.Output), os.O_RDONLY|syscall.O_NOFOLLOW|syscall.O_NONBLOCK, 0)
      if e != nil {
        fail(w, 422, "output file unavailable", nil, "", "")
        return
      }
      defer f.Close()
      info, e := f.Stat()
      if e != nil || !info.Mode().IsRegular() {
        fail(w, 422, "invalid output file", nil, "", "")
        return
      }
      result, e = io.ReadAll(io.LimitReader(f, c.MaxOutput+1))
      if e != nil || int64(len(result)) > c.MaxOutput {
        fail(w, 422, "output unreadable or exceeds limit", nil, "", "")
        return
      }
    }
    w.Header().Set("Content-Type", c.ContentType)
    w.Header().Set("X-Content-Type-Options", "nosniff")
    w.Header().Set("Content-Length", strconv.Itoa(len(result)))
    _, _ = w.Write(result)
  })
  return mux
}

func main() {
  c := load()
  s := &http.Server{Addr: ":8000", Handler: handler(c), ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 30 * time.Second, WriteTimeout: c.Timeout + 40*time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 16384}
  log.Printf("listening on %s; executable %s", s.Addr, c.Command[0])
  if err := s.ListenAndServe(); err != nil {
    log.Fatal(fmt.Errorf("server: %w", err))
  }
}
