# 用 systemd 部署 `dsh`

[English](README.md) | 中文

将 DeepSeek Harness Web UI 作为 systemd 服务运行的示例单元与模板。Web UI 即 `dsh web` profile，默认在 `http://127.0.0.1:3080` 提供服务。

## 前置条件

- 装有 systemd 的 Linux。
- Node.js `^22.19 || >=24`，且 `dsh` CLI 已安装到 `PATH`（`npm install -g @deepseek-ai/dsh`）。

## 安装

`./install.sh` 安装系统服务——它自身以非特权运行，仅在写入 `/etc/systemd/system` 和与 systemd 交互的步骤调用 `sudo`，从而保持你的环境不变。`./install.sh --user` 安装无需 sudo 的用户服务，用 `systemctl --user` 管理。

```sh
./install.sh
./install.sh --user
```

脚本会探测当前用户与用户组（`id -un` / `id -gn`）、解析 `dsh` 可执行文件（`command -v dsh`），并根据 `dsh-web.service.in` 生成单元。它会在 `$DSH_HOME`（默认 `~/.dsh`）下安装两个文件：

- `dsh-web.env` —— `EnvironmentFile`，由 `.env.example` 复制而来，权限 `600`。
- `dsh-web.patch.yml` —— 主机/端口覆盖，由 `dsh-web.patch.yml` 复制而来。

## 配置

在 `$DSH_HOME/dsh-web.env` 中设置 API key：

```sh
DEEPSEEK_API_KEY=...
```

没有 key 时 Web UI 可以启动，但没有模型后端。

## 覆盖主机与端口

webserver 配置接受 `host: 127.0.0.1 | 0.0.0.0` 以及数字 `port`。编辑 `$DSH_HOME/dsh-web.patch.yml`：

```yaml
- id: webserver
  config:
    host: 127.0.0.1   # or 0.0.0.0 to serve on all interfaces
    port: 3080
```

`--host` 命令行参数有意拒绝 `0.0.0.0`；配置才是网络绑定的入口。修改后重启服务（`systemctl restart dsh-web`）。

## 运维

```sh
systemctl status dsh-web
journalctl -u dsh-web -f
```

用户服务需在命令前加 `systemctl --user`。服务默认只绑定回环地址；要远程访问，请在前面加反向代理（nginx、caddy）——命令行永远不会接受 `--host 0.0.0.0`。

## 信号

`systemctl stop` 发送 `SIGTERM`，会排空插件树（最多五秒）并以 0 退出。
