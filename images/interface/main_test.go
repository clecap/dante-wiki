package main

import (
  "bytes"
  "io"
  "net/http/httptest"
  "testing"
  "time"
)

func TestGateway(t *testing.T) {
  for _, tc := range []struct {
    name     string
    command  []string
    output   string
    input    []byte
    limit    int64
    timeout  time.Duration
    status   int
    expected []byte
  }{
    {"binary stdout", []string{"/bin/cat", "input.txt"}, "", []byte{0, 255, 10}, 100, time.Second, 200, []byte{0, 255, 10}},
    {"binary file", []string{"/bin/cp", "input.txt", "result.bin"}, "result.bin", []byte{0, 255, 10}, 100, time.Second, 200, []byte{0, 255, 10}},
    {"failure", []string{"/bin/sh", "-c", "echo failure >&2; exit 7"}, "", nil, 100, time.Second, 422, nil},
    {"timeout", []string{"/bin/sh", "-c", "sleep 20 & wait"}, "", nil, 100, 50 * time.Millisecond, 504, nil},
    {"input limit", []string{"/bin/cat", "input.txt"}, "", []byte("12345678901"), 100, time.Second, 413, nil},
    {"output limit", []string{"/bin/cat", "input.txt"}, "", []byte("12345"), 4, time.Second, 422, nil},
    {"missing file", []string{"/bin/true"}, "result.bin", nil, 100, time.Second, 422, nil},
    {"symlink", []string{"/bin/ln", "-s", "/etc/passwd", "result.bin"}, "result.bin", nil, 100, time.Second, 422, nil},
    {"uppercase example", []string{"/usr/bin/sed", `s/.*/\U&/`, "input.txt"}, "", []byte("Hello World\n"), 100, time.Second, 200, []byte("HELLO WORLD\n")},
  } {
    t.Run(tc.name, func(t *testing.T) {
      c := config{Command: tc.command, Input: "input.txt", Output: tc.output, ContentType: "application/octet-stream", Timeout: tc.timeout, MaxInput: 10, MaxOutput: tc.limit, Parallel: 1}
      if tc.name == "uppercase example" {
        c.MaxInput = 100
      }
      r := httptest.NewRequest("POST", "/v1/compute", bytes.NewReader(tc.input))
      w := httptest.NewRecorder()
      start := time.Now()
      handler(c).ServeHTTP(w, r)
      if w.Code != tc.status {
        t.Fatalf("status %d: %s", w.Code, w.Body.String())
      }
      if tc.expected != nil && !bytes.Equal(w.Body.Bytes(), tc.expected) {
        t.Fatalf("body %q", w.Body.Bytes())
      }
      if tc.name == "timeout" && time.Since(start) > 2*time.Second {
        t.Fatal("timeout too slow")
      }
    })
  }
}

func TestCapacity(t *testing.T) {
  c := config{Command: []string{"/bin/sleep", "0.3"}, Input: "input.txt", ContentType: "text/plain", Timeout: time.Second, MaxInput: 100, MaxOutput: 100, Parallel: 1}
  h := handler(c)
  started := make(chan struct{})
  done := make(chan struct{})
  r := httptest.NewRequest("POST", "/v1/compute", nil)
  r.Body = &signalReader{started: started}
  go func() { h.ServeHTTP(httptest.NewRecorder(), r); close(done) }()
  <-started
  w := httptest.NewRecorder()
  h.ServeHTTP(w, httptest.NewRequest("POST", "/v1/compute", nil))
  if w.Code != 503 {
    t.Errorf("expected 503, got %d", w.Code)
  }
  <-done
}

type signalReader struct {
  started  chan struct{}
  signaled bool
}

func (s *signalReader) Read(p []byte) (int, error) {
  if !s.signaled {
    close(s.started)
    s.signaled = true
  }
  return 0, io.EOF
}
func (s *signalReader) Close() error { return nil }
