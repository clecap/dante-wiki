# ---------------------------------------------------------------------------
# Stage 1: build the gateway binary.
# The full Go toolchain image is used only here; it is discarded afterwards
# and does not end up in the runtime image.
# ---------------------------------------------------------------------------
FROM golang:1.26 AS build
WORKDIR /src
# Only go.mod and main.go are needed: there are no third-party modules
# (hence no go.sum) and the tests are not part of the image.
COPY go.mod main.go ./
# CGO_ENABLED=0 produces a statically linked binary that does not depend on
# the libc of the runtime image. -trimpath strips local build paths.
RUN CGO_ENABLED=0 go build -trimpath -o /gateway .

# ---------------------------------------------------------------------------
# Stage 2: runtime image = small Debian + the wrapped tool + the gateway.
# ---------------------------------------------------------------------------
FROM debian:trixie-slim
# Space-separated list of Debian packages providing the tool to be wrapped.
# Empty by default (the sed demo needs nothing extra); compose.tex.yaml sets it
# to texlive-latex-base. Passed in via build.args in the compose file.
ARG TOOL_PACKAGES=""
# Install the tool packages only if any were requested, without recommended
# extras, and delete the apt cache to keep the image small.
# Then create an unprivileged user "worker" with fixed UID/GID 10001 that will
# run the gateway (and therefore also the wrapped tool).
RUN if [ -n "$TOOL_PACKAGES" ]; then \
      apt-get update && apt-get install -y --no-install-recommends $TOOL_PACKAGES \
      && rm -rf /var/lib/apt/lists/*; \
    fi \
    && useradd --uid 10001 --user-group --create-home worker
# Copy only the compiled binary from the build stage.
COPY --from=build /gateway /usr/local/bin/gateway
# Drop root: everything from here on, including the container process, runs
# as UID/GID 10001. Numeric IDs let e.g. Kubernetes (runAsNonRoot) verify
# that the container does not run as root.
USER 10001:10001
# Documentation only: the gateway listens on 8000 (hard-coded in main.go).
# This does NOT publish the port to the host.
EXPOSE 8000
# The gateway is the container's main process. Its behaviour (which command
# to run, file names, limits) is configured entirely via environment
# variables set in the compose file.
ENTRYPOINT ["/usr/local/bin/gateway"]
