ARG BUILD_FROM=ghcr.io/home-assistant/base:3.24
# Official multi-arch Node 24 runtime (musl, matching the HA base image).
# DSH requires Node ^24.22.3 || >=26.13.1, so keep the 24 line patched;
# pin an exact tag or digest if you need strict reproducibility.
ARG NODE_FROM=node:24-alpine
# Tracks the app version in config.yaml.
ARG DSH_VERSION=0.3.0-rc.4

# Prebuilt multi-arch Node runtime; nothing is compiled on the device.
FROM ${NODE_FROM} AS node

FROM ${BUILD_FROM}

# Node.js from the official image: binaries, libraries, and npm.
COPY --from=node /usr/local /usr/local
# libstdc++ is what the musl Node build links against; bubblewrap backs the
# Linux command sandbox (with a Landlock fallback); git and ripgrep serve the
# agent's workspace and search tooling.
RUN apk add --no-cache libstdc++ bubblewrap git ripgrep

# The published CLI package carries the built web UI, so this step only
# downloads packages. On a Pi this is the slow part of the first install.
RUN npm install -g @deepseek-ai/dsh@${DSH_VERSION}

COPY run.sh /run.sh
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
