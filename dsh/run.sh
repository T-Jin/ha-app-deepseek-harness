#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -e

# /config is this app's config folder (mapped via `app_config` in config.yaml).
# The harness home (profiles, sessions, settings) lives there, so it is
# backed up with Home Assistant and visible via the File editor/Samba apps.
export DSH_HOME=/config

# Recommended agent workspace: a subfolder of the app config folder, so files
# the agent creates persist across container recreation and ride HA backups.
# Select it as the workspace in the web UI (Choose workspace -> /config/workspace).
mkdir -p "${DSH_HOME}/workspace"

# DSH refuses wildcard bind addresses, so listen on this container's own
# address and let the Supervisor's port mapping publish it on host port 3080.
# Ask the network stack directly (Node is part of this image): matching the
# kernel hostname against /etc/hosts fails on HA containers, whose hostname
# and /etc/hosts entry need not agree. Prefer eth0, then any other
# non-internal IPv4 address.
CONTAINER_IP="$(node -e 'const ni=require("os").networkInterfaces();const pick=(i)=>i&&i.family==="IPv4"&&!i.internal;const e=(ni.eth0||[]).find(pick)||Object.values(ni).flat().find(pick);if(e)console.log(e.address);')"
if [ -z "${CONTAINER_IP}" ]; then
    bashio::log.error "Could not determine this container's IP address"
    exit 1
fi

if bashio::config.has_value 'deepseek_api_key'; then
    export DEEPSEEK_API_KEY="$(bashio::config 'deepseek_api_key')"
fi

DSH_ARGS=(--profile web --no-open --host "${CONTAINER_IP}" --port 3080)

# The Host/Origin fence answers any browser authority not named by
# --trusted-host with 403s on API calls. The flag takes one bare authority
# per value and may be repeated, so split the comma-separated option into
# separate arguments; entries are trimmed of surrounding whitespace and
# empty ones (stray commas) are skipped.
TRUSTED_HOST="$(bashio::config 'trusted_host')"
if [ -n "${TRUSTED_HOST}" ]; then
    _IFS_BACKUP="${IFS}"
    IFS=',' read -ra _TH_ARR <<< "${TRUSTED_HOST}"
    IFS="${_IFS_BACKUP}"
    for _th in "${_TH_ARR[@]}"; do
        _th="${_th#"${_th%%[![:space:]]*}"}"   # trim leading whitespace
        _th="${_th%"${_th##*[![:space:]]}"}"   # trim trailing whitespace
        if [ -n "${_th}" ]; then
            DSH_ARGS+=(--trusted-host "${_th}")
        fi
    done
    bashio::log.info "Starting DeepSeek Harness web (trusted host: ${TRUSTED_HOST})"
else
    bashio::log.info "Starting DeepSeek Harness web (harness home: ${DSH_HOME})"
fi

# Advertise the browser-facing root so the printed URL, LOGIN_URL.txt, and
# DSH_WEB_URL name the address devices actually dial instead of the
# container's internal address. The listener and the fence are unaffected.
if bashio::config.has_value 'public_url'; then
    DSH_ARGS+=(--public-url "$(bashio::config 'public_url')")
    bashio::log.info "Advertising public URL: $(bashio::config 'public_url')"
fi

# --- Login URL capture ---------------------------------------------------
# DSH prints the tokenized web URL once, at startup. Mirror all of dsh's
# output to the container log and save the first line containing a URL to a
# file in the app config folder, so the login link is one click away in the
# File editor/Samba apps instead of digging through the Log tab. The file
# holds a live credential: it is created mode 600 and refreshed on every
# start. The FIFO lets dsh stay a direct child process with clean signals.
URL_FILE="${DSH_HOME}/LOGIN_URL.txt"
FIFO="/tmp/dsh-web-stdout.fifo"
rm -f "${FIFO}"
( umask 077; : > "${URL_FILE}" )
mkfifo "${FIFO}"

# The filter runs in the background: dsh's merged output flows through the
# FIFO, tee mirrors it to stderr (the app's Log tab), grep keeps the first
# URL line, and cat drains whatever follows so grep never dies on a closed
# pipe while dsh is still writing.
tee /dev/stderr < "${FIFO}" \
    | grep --line-buffered -E 'https?://' \
    | { head -n 1 > "${URL_FILE}"; cat > /dev/null; } &
FILTER_PID=$!

dsh "${DSH_ARGS[@]}" > "${FIFO}" 2>&1 &
DSH_PID=$!

# Forward shutdown signals from the Supervisor to dsh, then exit with dsh's
# own status once it has stopped.
trap 'kill -TERM "${DSH_PID}" 2>/dev/null || true' TERM INT
STATUS=0
wait "${DSH_PID}" || STATUS=$?

rm -f "${FIFO}"
# Let the filter drain and exit before the container stops.
wait "${FILTER_PID}" 2>/dev/null || true
exit "${STATUS}"
