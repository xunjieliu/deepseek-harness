# Agent Note: 提供 systemd 部署单元

Status: implemented

[English](2026-08-17-systemd-deployment-units.md) | 中文

## Problem

仓库此前没有把 `dsh` 作为长期运行服务的运维路径。部署者必须从零散来源拼出启动命令（`dsh web`，仅回环的 `http://127.0.0.1:3080`）、环境契约（`DEEPSEEK_API_KEY`、`DSH_HOME`、遥测退出开关，以及 `.env` 的 bootstrap 名称限制）、主机/端口覆盖方式，以及关停信号。

## Decision

`deploy/systemd/` 提供把 Web UI 安装为 systemd 服务的示例产物。`dsh-web.service.in` 是带 `@PLACEHOLDER@` 占位符的单元模板；`User`/`Group` 不写死。`install.sh` 用 `id -un`/`id -gn` 探测部署用户与用户组、用 `command -v dsh`/`command -v node` 解析 `dsh` 可执行文件与 node 安装目录（设置 `Environment=PATH=`，使 `#!/usr/bin/env node` shebang 在 systemd 最小 PATH 下仍能解析）、替换占位符，把 `dsh-web.env`、`dsh-web.patch.yml` 安装到 `$DSH_HOME` 下，并仅在特权写入与 `systemctl` 命令上调用 `sudo`。单元用 `dsh web --patch` 应用补丁，因此 `webserver` 的 `host`/`port` 配置就是端口与监听地址的覆盖入口。

`.env.example` 是 systemd `EnvironmentFile` 模板而非被发现的 `$DSH_HOME/.env`，因为被发现的层级会在启动时拒绝 `DSH_*` 名称以及 `DEEPSEEK_BASE_URL`/`DEEPSEEK_SEARCH_BASE_URL`（[configuration-source-ownership](../architecture/2026-08-04-configuration-source-ownership.md)）。`--host 0.0.0.0` 参数被有意拒绝；配置里的 `host: 0.0.0.0` 才是网络绑定的入口（[web-bind-address](../feature/2026-07-22-web-bind-address.md)）。

## Alternatives considered

**写死服务账号（`User=dsh`）。** 部署者的用户与用户组因主机而异；生成器能在各机器上保持单元正确，而无需共享账号。

**用环境变量覆盖主机与端口。** 不存在 `PORT`/`HOST` 环境变量；webserver 只读取配置，且 `--host` 参数拒绝 `0.0.0.0`。补丁层是网络绑定的唯一入口。

**把所有值放进 `$DSH_HOME/.env`。** 被发现的 `.env` 层级会在启动时拒绝 `DSH_*` 与 DeepSeek 端点名称，因此 `EnvironmentFile=`（进程环境层）才是它们正确的归属。

## Consequences

运维者只需一条安装命令（`./install.sh` 或 `./install.sh --user`），无需重新拼凑 runbook。`deploy/` 是新的顶层目录，已在根 `AGENTS.md` 的仓库布局和双语的 `deploy/systemd/README.md` 中说明。单元是生成而非原样提交的，因此 `systemd-analyze verify` 针对的是生成后的文件，而非模板。
