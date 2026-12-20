# DeepSeek Harness for Home Assistant

A Home Assistant app (formerly called an add-on) repository that runs
[DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) (`dsh`),
the DeepSeek coding agent. The app hosts the **web profile**: the browser GUI
with persistent sessions, workspace file access, and command execution inside
the app container.

The main target is a Raspberry Pi 4B running Home Assistant OS, but any
64-bit Home Assistant OS or Supervised install works.

> This is a community packaging of DeepSeek Harness. It is not affiliated
> with or endorsed by DeepSeek.

## Apps in this repository

| App | Description |
| --- | --- |
| [DeepSeek Harness](dsh) | DSH agent web UI and persistent sessions on port 3080 |

## Requirements

- Home Assistant OS or Supervised on **aarch64** (64-bit ARM, such as a
  Raspberry Pi 4 or 5) or **amd64**. The 32-bit ARM image of Home Assistant OS
  is not supported, because the Node.js runtime has no 32-bit ARM build.
- Port 3080 free on the host, or another host port chosen in the app's
  Network settings.
- A DeepSeek API key (or another configured provider, entered later in the
  web UI under Settings → Models).

## Installation

1. In Home Assistant, go to **Settings → Apps → Install app**.
2. Open the **⋮** menu (top right), choose **Repositories**, and add:
   ```
   https://github.com/T-Jin/ha-app-deepseek-harness
   ```
3. Find **DeepSeek Harness** in the store and click **Install**. The first
   install builds the image on your device; the Node.js package download is
   the slow part on a Pi, but nothing is compiled.
4. Set the options below (especially `trusted_host`), then click **Start**.
5. Open `LOGIN_URL.txt` in the app's config folder (File editor or Samba,
   folder ending in `_deepseek_harness`) — or the printed `dsh web:` line in
   the app's **Log** tab. Either carries the login token: paste it into the
   sign-in page, or open the URL directly. Click **Open Web UI** only reaches
   the sign-in page without the token.

## Configuration

| Option | Default | Description |
| --- | --- | --- |
| `deepseek_api_key` | *(unset)* | Sets `DEEPSEEK_API_KEY` for the app. Alternatively add keys in the web UI under Settings → Models; they persist in the app's config folder. |
| `trusted_host` | *(unset)* | The hostname or IP browsers use to reach Home Assistant, e.g. `homeassistant.local`. Separate multiple addresses with commas (e.g. `homeassistant.local,192.168.1.10`). The web UI rejects API calls from any other address unless it is named here. |
| `public_url` | *(unset)* | The browser-facing root, e.g. `http://homeassistant.local:3080/`. When set, the printed startup URL, `LOGIN_URL.txt`, and `DSH_WEB_URL` advertise it instead of the container's internal address. The authority must also be named in `trusted_host`. |

Changes to options take effect after restarting the app.

### Data and backups

DSH keeps its harness home — profiles, session history, settings, and any API
key entered in the UI — in the app's own config folder (`/config` inside the
container). That folder is included in Home Assistant backups, and you can
open it with the File editor or Samba apps (look for a folder ending in
`_deepseek_harness`).

### Recommended workspace

Select `/config/workspace` as the agent's workspace (the app creates it at
start; in the web UI use **Choose workspace**). It persists across restarts
and app upgrades and is included in Home Assistant backups. Plugins installed
with `dsh plugin --profile web` land under the same folder tree and survive
upgrades too — though a newer DSH release may require updating a plugin
before it loads, since profile plugins are checked against the running
version.

If you would rather keep agent files out of the app's config folder (and out
of its backups), add a `share` entry to `map` in [dsh/config.yaml](dsh/config.yaml)
and use `/share/dsh` as the workspace instead.

### Reaching the UI from other devices on the LAN

Set `trusted_host` to the exact address the other devices use — the Pi's LAN
IP is the most reliable choice (give it a DHCP reservation); `homeassistant.local`
also works where all client devices resolve mDNS. Any other authority gets
403s on API calls. By default the startup URL names the container's internal
address, which other devices cannot reach; set `public_url` to the
browser-facing root (e.g. `http://homeassistant.local:3080/`) so the printed
URL, `LOGIN_URL.txt`, and the agent's `DSH_WEB_URL` carry the address devices
actually dial. Access is plain HTTP and the startup URL carries the login
token; keep port 3080 on the LAN only.

### Security notes

- The app writes `LOGIN_URL.txt` into its config folder on every start. It
  contains the current login token — a live credential — so anyone who can
  read your HA config folder (or restore a backup) can sign in to DSH. The
  file is created mode 600; delete it or restrict config-folder access if
  that tradeoff is unacceptable, and fall back to the Log tab.
- The web UI listens on plain HTTP and its startup log line carries a process
  credential; share that URL only with intended users. Do not expose port
  3080 to the internet. For remote access, put DSH behind a reverse proxy with
  TLS and follow the upstream
  [public-deployments guide](https://github.com/deepseek-ai/deepseek-harness)
  (`--public-url`, `--trusted-host`).
- The agent runs shell commands inside the app container only. On Linux the
  command sandbox prefers `bubblewrap` and falls back to Landlock; if neither
  is usable, tool commands fail closed with `SANDBOX_UNAVAILABLE` (check the
  app log).
- **On Home Assistant OS the local sandbox is unusable, by design of the
  platform.** HAOS runs apps under Docker's restricted default profile, which
  denies the unprivileged user namespaces `bubblewrap` needs (the probe fails
  with `Creating new namespace failed: Operation not permitted`), and the
  Raspberry Pi kernel used by HAOS has no Landlock. The only confinement
  available is the container itself. For a trusted home LAN this app is
  therefore meant to run with the **danger-full-access** permission preset
  (the Web UI's permission selector near the composer): the agent's blast
  radius is then the container filesystem and its own `/config` data, and a
  worst case is a rebuildable container. Granting `SYS_ADMIN` to the container
  could re-enable `bubblewrap`, but it weakens the container boundary and
  lowers HA's security rating for the app, so it is not shipped by default.
  If you do not accept unconfined execution, do not use this app as packaged.

## Updating to a new DSH release

Change the version in two places, keeping them in step, then push:

- `version` in [dsh/config.yaml](dsh/config.yaml), e.g. `"0.3.1"`
- `DSH_VERSION` in [dsh/Dockerfile](dsh/Dockerfile), e.g. `0.3.1`

Home Assistant then offers the update on the app's page.

### Faster installs: prebuilt image

The Supervisor builds apps on the device unless `config.yaml` sets `image:`
to a prebuilt multi-arch image (tag = `version`). Once the packaging is
stable, build `linux/arm64` + `linux/amd64` images in GitHub Actions, push
them to `ghcr.io`, and add e.g. `image: ghcr.io/t-jin/dsh-app` to
`config.yaml`; then installing on the Pi is just a pull.

## How the app is built

Nothing is compiled on your device. The [Dockerfile](dsh/Dockerfile) copies a
prebuilt Node.js 24 runtime from the official multi-arch `node:24-trixie-slim`
image onto Home Assistant's Debian base image
(`ghcr.io/home-assistant/base-debian:trixie`, which ships the same s6 overlay
and bashio as the Alpine base) and installs the published `@deepseek-ai/dsh`
package (which carries the built web UI). The base is Debian/glibc rather than
Alpine/musl because dsh's koffi FFI dependency (3.1.1) ships prebuilt arm64
binaries for glibc but not for musl; on Alpine its install script would fall
back to a CMake source build on your Pi. The [run.sh](dsh/run.sh) start script
resolves the container's IP, reads the app options with bashio, and launches
`dsh --profile web`. DSH refuses wildcard bind addresses, so it listens on the
container's own address and the Supervisor publishes it on host port 3080.
The image also bundles pnpm, which backs the Plugins page and `dsh plugin`
installs; installed plugins live under the app's config folder and survive
app updates.

```
repository.yaml       Repository metadata read by the Supervisor
LICENSE               License for this repository's packaging
dsh/
  config.yaml         App definition: version, ports, options, folder mapping
  Dockerfile          Image build
  run.sh              Start script
  icon.png            App store icon
```

## License

The packaging in this repository (app definition, Dockerfile, start script) is
licensed under the Apache License 2.0. DeepSeek Harness itself, which the app
packages, is MIT licensed and developed by DeepSeek.

## Credits

[DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) is
developed by DeepSeek.

The app icon (`dsh/icon.png`) is the official icon from the DeepSeek Harness
desktop application, used here only to identify the software this app
packages. DeepSeek and its logo are trademarks of DeepSeek; this repository
is not affiliated with or endorsed by DeepSeek.
