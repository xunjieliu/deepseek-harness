# Deploy `dsh` with systemd

English | [中文](README.zh.md)

Example units and templates to run the DeepSeek Harness Web UI as a systemd service.
The Web UI is the `dsh web` profile, served at `http://127.0.0.1:3080` by default.

## Prerequisites

- Linux with systemd.
- Node.js `^22.19 || >=24` and the `dsh` CLI on `PATH` (`npm install -g @deepseek-ai/dsh`).

## Install

`./install.sh` installs a system service — it runs unprivileged and calls `sudo` only for
the steps that write to `/etc/systemd/system` and talk to systemd, so your environment
stays intact. `./install.sh --user` installs a user service that needs no sudo and is
managed with `systemctl --user`.

```sh
./install.sh
./install.sh --user
```

The script detects the current user and group (`id -un` / `id -gn`), resolves the `dsh`
binary (`command -v dsh`), and writes a generated unit from `dsh-web.service.in`. It
installs two files under `$DSH_HOME` (default `~/.dsh`):

- `dsh-web.env` — the `EnvironmentFile`, copied from `.env.example` with mode `600`.
- `dsh-web.patch.yml` — the host/port override, copied from `dsh-web.patch.yml`.

## Configure

Set your API key in `$DSH_HOME/dsh-web.env`:

```sh
DEEPSEEK_API_KEY=...
```

Without a key the Web UI boots but has no model backend.

## Override host and port

The webserver config accepts `host: 127.0.0.1 | 0.0.0.0` and a numeric `port`. Edit
`$DSH_HOME/dsh-web.patch.yml`:

```yaml
- id: webserver
  config:
    host: 127.0.0.1   # or 0.0.0.0 to serve on all interfaces
    port: 3080
```

The `--host` CLI flag rejects `0.0.0.0` on purpose; config is the lever for a network
bind. Restart the service after editing (`systemctl restart dsh-web`).

## Operate

```sh
systemctl status dsh-web
journalctl -u dsh-web -f
```

For the user service, prefix the commands with `systemctl --user`. The service binds
loopback only by default; put a reverse proxy (nginx, caddy) in front to serve it
remotely — the CLI never accepts `--host 0.0.0.0`.

## Signals

`systemctl stop` sends `SIGTERM`, which drains the plugin tree (up to five seconds) and
exits 0.
