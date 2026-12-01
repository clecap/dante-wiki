eneric Go process gateway

A Linux HTTP service that runs a fixed, administrator-configured executable once per request. No third-party Go modules. Docker Compose YAML is the deployment and gateway configuration; environment variables carry its values to Go. One service instance corresponds to one configured tool.

## Run on macOS with Docker Desktop

From this directory:

```sh
docker compose up --build -d
docker compose exec -T application curl -fsS http://compute:8000/healthz
printf 'Hello World\n' | docker compose exec -T application curl -fsS --data-binary @- http://compute:8000/v1/compute
```

Expected output: `HELLO WORLD`. The application container is only a demonstration client. Replace its image with your application, retaining the backend network. No host port is published. If the application needs Internet access, attach it to a second non-internal network. To stop: `docker compose down`.

## Configure another tool

Install the executable in the runtime image (using the Dockerfile build argument for Debian packages, or adding installation/COPY steps for other tools). Set the command's absolute path and fixed arguments in the Compose environment. For a Lean installation, for instance, configure the path to a real installed Lean executable and set INPUT_FILE to `main.lean`, OUTPUT_FILE to an empty string, and OUTPUT_TYPE to `text/plain; charset=utf-8`. Lean project imports, toolchains and package paths must be configured independently; the gateway executes in a temporary working directory, not in a Lake project.

| Variable | Meaning |
|---|---|
| COMMAND | JSON array of executable and arguments, never supplied by the client |
| INPUT_FILE | Simple filename for request body |
| OUTPUT_FILE | Simple filename for response, empty means stdout |
| OUTPUT_TYPE | Response MIME type |
| TIMEOUT_SECONDS | Maximum subprocess runtime |
| MAX_INPUT_BYTES | Maximum request body |
| MAX_OUTPUT_BYTES | Maximum successful response |
| MAX_PARALLEL | Maximum simultaneous admitted requests per instance; excess requests get 503 |

Use relative filenames in the command arguments to address files in the per-request working directory. The command inherits the container environment. No shell is invoked implicitly. The gateway does not support multipart input, stdin-based protocols, multiple output files, or arbitrary client-selected commands. Adapt the tool with an administrator-controlled script if necessary. Do not put secrets in the compute container.

## HTTP contract

`POST /v1/compute`: raw input bytes; the request MIME type is not enforced. Success: 200 and raw configured output (stdout or file). Errors are JSON with `error`, optional `exit_code`, and bounded `stdout`/`stderr` diagnostics on nonzero exits. 400 invalid body, 413 input too large, 422 subprocess failure or unusable output, 500 infrastructure error, 503 capacity exhausted, 504 subprocess timeout. `GET /healthz` is a liveness endpoint, not a tool readiness check. The HTTP server has read/write timeouts independent of the subprocess timeout. Client disconnect triggers cancellation when detected by net/http.

## Security and limitations

Temporary directories avoid filename collisions; they do not isolate hostile jobs from one another. The Compose example runs as a non-root user with read-only root, bounded tmpfs, resource limits, dropped capabilities, init, and internal networking. The temporary filesystem is shared by jobs and can fill. Output is buffered with a size cap; subprocess diagnostic capture is capped, but excess output is drained rather than immediately killing the process. A timeout kills the Linux process group; descendants that change groups/sessions can escape, and commands that exit while leaving background processes are not supported. Do not use this service as a sandbox for hostile Lean/TeX/program code. For untrusted workloads, use a separate constrained sandbox/container per job with appropriate network, filesystem and resource isolation. No authentication is provided; use a trusted internal network and add authorization if needed. The base image tags are not digest-pinned.

## Tests and verification

Run `go test -v ./...` and `go vet ./...` on Linux or inside a Go Linux container. The gateway uses Linux-specific process and file flags. On macOS, Docker Desktop runs it in Linux. The Go code was built and tested with Go 1.23.2 on Linux. Docker was not available in the development environment: the image builds, Compose orchestration and actual TeX compilation have not been tested here. The Dockerfile selects Go 1.26; the code uses Go 1.23-compatible APIs.

References: https://pkg.go.dev/os/exec , https://pkg.go.dev/net/http , https://docs.docker.com/compose/how-tos/networking/ , https://docs.docker.com/reference/compose-file/services/

# Process gateway

A small HTTP service that makes **one command-line tool** (e.g. `sed`, `pdflatex`, `lean`) callable over HTTP.
A client sends input bytes; the gateway writes them to a file, runs the configured command on it, and
returns the result.

```
 ┌──────────────────┐   POST /v1/compute     ┌───────────────────────────────────────┐
 │ application      │  ── input bytes ───▶   │ compute  (gateway, port 8000)         │
 │ (any container   │                        │  1. write body to  /tmp/job-XXX/input │
 │  on "backend")   │  ◀── output bytes ──   │  2. run COMMAND in /tmp/job-XXX       │
 └──────────────────┘     or JSON error      │  3. return stdout or OUTPUT_FILE      │
                                             │  4. delete /tmp/job-XXX               │
                                             └───────────────────────────────────────┘
                  network "backend" (internal: no Internet, no host ports)
```

- The command is fixed by the administrator in the Compose file. Clients can never choose the command or its arguments.
- One gateway container serves one tool. For several tools, run several gateway services.
- Written in Go using only the standard library.

## Files

| File | Purpose |
|---|---|
| `main.go` | The gateway: reads configuration from environment variables, serves HTTP on port 8000 |
| `main_test.go` | Unit tests for the HTTP handler |
| `go.mod` | Go module definition (no dependencies) |
| `Dockerfile` | Two-stage build: compiles the gateway, then puts it on `debian:trixie-slim` together with the tool |
| `compose.yaml` | Demo deployment: gateway wrapping `sed` (upper-cases text) plus a demo client container |

## Quick start

From this directory (works on macOS with Docker Desktop and on Linux):

```sh
docker compose up --build -d          # starts two containers: compute and application
docker compose exec -T application curl -fsS http://compute:8000/healthz
printf 'Hello World\n' | docker compose exec -T application \
  curl -fsS --data-binary @- http://compute:8000/v1/compute
docker compose down                   # stop and remove
```

Expected output: `ok`, then `HELLO WORLD`.

**Why two containers?** `compute` is deliberately unreachable from the host: it publishes no port and sits on an
internal network. `application` is a plain curl container on the same network that acts as a client, so you can
test the gateway with `docker compose exec application curl ...`. In a real deployment, replace it with your own
application (e.g. the wiki) and keep it attached to `backend`.

## HTTP interface

Plain HTTP (no TLS, no authentication) on port 8000. Reachable only from containers on the same network,
under the service name, e.g. `http://compute:8000`.

### `GET /healthz`

Returns `200` with body `ok\n` whenever the gateway process runs. It does **not** check that the tool works.

### `POST /v1/compute`

**Request**

- Body: raw input bytes, any content (text or binary). Stored unchanged as `INPUT_FILE` in a fresh temporary directory.
- `Content-Type`, other headers and query parameters are ignored.
- Maximum size: `MAX_INPUT_BYTES`.
- Not supported: multipart uploads, several input files, client-supplied arguments.

**Success: `200`**

- Body: the command's stdout (if `OUTPUT_FILE` is empty) or the contents of `OUTPUT_FILE`.
- Headers: `Content-Type: <OUTPUT_TYPE>`, `Content-Length`, `X-Content-Type-Options: nosniff`.

**Errors**: JSON body with `Content-Type: application/json`:

```json
{"error": "computation failed", "exit_code": 1, "stdout": "...", "stderr": "..."}
```

`exit_code`, `stdout` and `stderr` are present only when the command exited with a nonzero code
(each output capped at 64 KiB). Useful for showing tool error messages, e.g. compiler errors, to the user.

| Status | Cause |
|---|---|
| 400 | Request body could not be read |
| 404 / 405 | Unknown path / wrong HTTP method |
| 413 | Body larger than `MAX_INPUT_BYTES` |
| 422 | Command exited nonzero; or output larger than `MAX_OUTPUT_BYTES`; or `OUTPUT_FILE` missing or not a regular file |
| 500 | Internal error (temp directory/file creation, command could not be started) |
| 503 | All `MAX_PARALLEL` slots busy; header `Retry-After: 1` — retry later |
| 504 | Command exceeded `TIMEOUT_SECONDS`, or the client disconnected |

**Timing**

- Requests are synchronous: the connection stays open until the command finishes. There are no job IDs and no polling.
- The complete request (headers and body) must arrive within 30 s; headers within 5 s.
- The response must be written within `TIMEOUT_SECONDS` + 40 s.

**Example client call**

```sh
curl -fsS --data-binary @input.txt http://compute:8000/v1/compute > result
```

Use `-f` (or check the status code in your client): otherwise a JSON error body ends up in `result` as if it were output.

## Configuration

All settings are environment variables, set in the `environment:` section of the Compose service and read once
at startup. Invalid values make the gateway exit immediately with a log message.

| Variable | Default | Meaning |
|---|---|---|
| `COMMAND` | `["/bin/cat","input.txt"]` | JSON array: absolute path of the executable, then fixed arguments. No shell is involved. |
| `INPUT_FILE` | `input.txt` | File name under which the request body is stored. Plain file name, no directories. |
| `OUTPUT_FILE` | *(empty)* | File returned as response body. Empty: return stdout instead. Plain file name. |
| `OUTPUT_TYPE` | `text/plain; charset=utf-8` | `Content-Type` of successful responses |
| `TIMEOUT_SECONDS` | `60` | Maximum run time of the command; then the process group is killed |
| `MAX_INPUT_BYTES` | `1048576` (1 MiB) | Maximum request body |
| `MAX_OUTPUT_BYTES` | `16777216` (16 MiB) | Maximum response body |
| `MAX_PARALLEL` | `2` | Maximum concurrent requests per container; more get 503 |

The command runs with the temporary job directory as working directory, so relative file names in `COMMAND`
refer to the input and output files. It inherits the container's environment variables. If a tool needs a
different calling convention (several files, stdin, extra steps), wrap it in a small script installed in the image
and point `COMMAND` at the script.

## Wrapping a different tool

1. **Install the tool in the image.** For Debian packages, set the build argument `TOOL_PACKAGES`:
   ```yaml
   compute:
     build:
       context: .
       args:
         TOOL_PACKAGES: texlive-latex-base
   ```
   For other tools, add installation or `COPY` steps to the Dockerfile.
2. **Configure the call** in `environment:`. Example for pdfLaTeX:
   ```yaml
   COMMAND: '["/usr/bin/pdflatex", "-no-shell-escape", "-interaction=nonstopmode", "-halt-on-error", "input.tex"]'
   INPUT_FILE: input.tex
   OUTPUT_FILE: input.pdf
   OUTPUT_TYPE: application/pdf
   HOME: /tmp          # tools that need a writable home directory
   ```
3. **Lean**: set `COMMAND` to the installed Lean executable, `INPUT_FILE: main.lean`, `OUTPUT_FILE: ""`.
   Note that each job runs in an empty temporary directory, not in a Lake project; imports, toolchains and
   package paths must be made available separately.

## Container hardening (compose.yaml)

| Setting | Effect |
|---|---|
| `USER 10001` (Dockerfile) | Gateway and tool run as an unprivileged user |
| `read_only: true` + `tmpfs: /tmp` (128 MB) | Only `/tmp` is writable; job directories live there, in memory |
| `cap_drop: [ALL]`, `no-new-privileges` | No Linux capabilities, no privilege gain via setuid |
| `pids_limit`, `mem_limit`, `cpus` | Limits for the whole container, shared by all jobs |
| `init: true` | Reaps zombie processes, forwards signals |
| network `backend`, `internal: true`, no `ports:` | No Internet access, not reachable from the host |

## Limitations and security

- **Not a sandbox.** Jobs run in the same container, as the same user, sharing `/tmp`, CPU and memory. Separate
  directories only avoid name collisions. Do not run untrusted (hostile) code through it; that needs one
  isolated container per job.
- **No authentication.** Anyone on the network can call it. Keep it on an internal network.
- **No secrets** in the compute container: the command can read its environment.
- `/tmp` is shared and can fill up, causing failures for all jobs.
- On timeout, the whole process group is killed; processes that create their own session or group can survive.
  Commands that leave background processes running are not supported.
- Output is held in memory up to the size limit; excess stdout/stderr is read and discarded rather than stopping the command.
- Base images are referenced by tag, not by digest.

## Tests

```sh
go test -v ./... && go vet ./...
```

The code uses Linux-specific system calls, so run the tests on Linux or in a container, e.g.:

```sh
docker run --rm -v "$PWD":/src -w /src golang:1.26 sh -c 'go test -v ./... && go vet ./...'
```

Status: the Go tests passed with Go 1.23.2 on Linux. Image builds and the Compose setup were not tested
by the original author.
