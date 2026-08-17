# Agent Note: Ship systemd deployment units

Status: implemented

English | [中文](2026-08-17-systemd-deployment-units.zh.md)

## Problem

The repo had no operator path to run `dsh` as a long-lived service. A deployer had to assemble, from scattered sources, the launch command (`dsh web`, loopback-only `http://127.0.0.1:3080`), the environment contract (`DEEPSEEK_API_KEY`, `DSH_HOME`, telemetry opt-out, and the `.env` bootstrap-name restrictions), the host/port override lever, and the shutdown signals.

## Decision

`deploy/systemd/` ships example artifacts that install the Web UI as a systemd service. `dsh-web.service.in` is a unit template with `@PLACEHOLDER@` tokens; `User`/`Group` are not hardcoded. `install.sh` detects the deploying user and group with `id -un`/`id -gn`, resolves the `dsh` binary and node install dir with `command -v dsh`/`command -v node` (setting `Environment=PATH=` so the `#!/usr/bin/env node` shebang resolves under systemd's minimal PATH), substitutes the tokens, installs `dsh-web.env` and `dsh-web.patch.yml` under `$DSH_HOME`, and calls `sudo` only for the privileged writes and `systemctl` commands. The unit applies the patch with `dsh web --patch`, so the `webserver` `host`/`port` config is the override lever for port and listen address.

`.env.example` is a systemd `EnvironmentFile` template rather than a discovered `$DSH_HOME/.env`, because the discovered layer rejects `DSH_*` names and `DEEPSEEK_BASE_URL`/`DEEPSEEK_SEARCH_BASE_URL` at boot ([configuration-source-ownership](../architecture/2026-08-04-configuration-source-ownership.md)). The `--host 0.0.0.0` flag is rejected on purpose; config `host: 0.0.0.0` is the network-bind lever ([web-bind-address](../feature/2026-07-22-web-bind-address.md)).

## Alternatives considered

**Hardcode a service account (`User=dsh`).** The deployer's user and group vary per host; a generator keeps the unit correct across machines without a shared account.

**Use environment variables for host and port.** There is no `PORT`/`HOST` env var; the webserver reads only config, and the `--host` flag rejects `0.0.0.0`. A patch layer is the only lever for a network bind.

**Set every value in `$DSH_HOME/.env`.** The discovered `.env` layer rejects `DSH_*` and the DeepSeek endpoint names at boot, so `EnvironmentFile=` (the process environment layer) is the correct home for them.

## Consequences

Operators get one install command (`./install.sh` or `./install.sh --user`) instead of reconstructing a runbook. `deploy/` is a new top-level directory, documented in the root `AGENTS.md` repository layout and in the bilingual `deploy/systemd/README.md`. The unit is generated rather than committed verbatim, so `systemd-analyze verify` runs against the generated file, not the template.
