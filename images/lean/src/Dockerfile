FROM debian:bookworm-slim

# 1. Install dependencies required by elan and lake
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

# 2. Install elan and the default stable Lean toolchain non-interactively
#    https://lean-lang.org is only the homepage (HTML); the installer script elan-init.sh lives in the elan repository
RUN curl -sSf https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh | sh -s -- -y

# 3. Add elan, lean, and lake to PATH for all subsequent layers
ENV PATH="/root/.elan/bin:${PATH}"

# Verify installation
RUN lean --version && lake --version

WORKDIR /app

# 4. Scaffold a Mathlib project matching Mathlib's current Lean toolchain
RUN lake +leanprover-community/mathlib4:lean-toolchain new workspace math

WORKDIR /app/workspace

# 5. Download precompiled Mathlib binaries and build the empty project
RUN lake exe cache get && lake build

# 6. Keep the container running after start, so that we can work in it with:  docker exec -it <container> bash
#    sleep runs as PID 1 and ignores SIGTERM; start with  docker run --init  (or init: true in compose)
#    so that docker stop ends the container at once instead of killing it after the 10 seconds timeout
CMD ["sleep", "infinity"]

