# Home Assistant's Debian base image: the same s6 overlay, bashio, and /init
# as the Alpine base, but glibc. glibc is the point: dsh's koffi FFI
# dependency (3.1.1) ships prebuilt arm64 binaries for glibc but not for
# musl, so on Alpine its install script falls back to a CMake source build on
# the device. Trixie is the current Debian release, matching NODE_FROM below.
ARG BUILD_FROM=ghcr.io/home-assistant/base-debian:trixie
# Official multi-arch glibc Node runtime from the same Debian release; the 24
# line satisfies dsh's engines range (^24.22.3 || >=26.13.1).
ARG NODE_FROM=node:24-trixie-slim
# Tracks the app version in config.yaml.
ARG DSH_VERSION=0.3.0-rc.4

# Prebuilt multi-arch Node runtime; nothing is compiled on the device.
FROM ${NODE_FROM} AS node

FROM ${BUILD_FROM}

# Node.js from the official image: binaries, libraries, and npm.
COPY --from=node /usr/local /usr/local
# bubblewrap backs the Linux command sandbox (with a Landlock fallback); git
# and ripgrep serve the agent's workspace and search tooling.
RUN apt-get update \
    && apt-get install -y --no-install-recommends bubblewrap git ripgrep \
    && rm -rf /var/lib/apt/lists/*

# The published CLI package carries the built web UI and prebuilt native
# binaries, so this step only downloads packages. pnpm backs `dsh plugin` and
# the Plugins page's install/remove commands; without it those fail with
# "spawn pnpm ENOENT". Installed plugins live under the app config folder and
# survive app updates.
RUN npm install -g @deepseek-ai/dsh@${DSH_VERSION} pnpm@10

COPY run.sh /run.sh
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
