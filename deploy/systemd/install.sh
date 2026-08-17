#!/usr/bin/env bash
# Generate and install dsh-web.service for the current user.
# Runs unprivileged and calls `sudo` only for the steps that write to
# /etc/systemd/system and talk to systemd, so the caller's environment
# (PATH, nvm, env vars) stays intact. Run as `./install.sh` — not `sudo ./install.sh`.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "${1:-}" in
  ""|system) MODE="system" ;;
  user|--user) MODE="user" ;;
  *) echo "error: unknown argument: $1 (use --user for a per-user service)" >&2; exit 2 ;;
esac

# --- Resolve the deploying user/group in the caller's environment ---------
DSH_USER="$(id -un)"
DSH_GROUP="$(id -gn)"
DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
WORKDIR="${WORKDIR:-$HOME}"
DSH_BIN="$(command -v dsh || true)"
NODE_BIN="$(command -v node || true)"
NODE_DIR="$(dirname "${NODE_BIN:-$DSH_BIN}")"

[[ -n "$DSH_BIN" ]] || { echo "error: 'dsh' not found on PATH (npm install -g @deepseek-ai/dsh)" >&2; exit 1; }

ENV_FILE="$DSH_HOME/dsh-web.env"
PATCH_FILE="$DSH_HOME/dsh-web.patch.yml"

# --- Install the env/patch files under $DSH_HOME (unprivileged) -----------
mkdir -p "$DSH_HOME"
[[ -f "$ENV_FILE"   ]] || { cp "$SCRIPT_DIR/.env.example" "$ENV_FILE"; chmod 600 "$ENV_FILE"; }
[[ -f "$PATCH_FILE" ]] || cp "$SCRIPT_DIR/dsh-web.patch.yml" "$PATCH_FILE"

# --- Generate the unit (unprivileged) -------------------------------------
UNIT="$(mktemp)"
trap 'rm -f "$UNIT"' EXIT
sed -e "s|@DSH_USER@|$DSH_USER|g" \
    -e "s|@DSH_GROUP@|$DSH_GROUP|g" \
    -e "s|@DSH_HOME@|$DSH_HOME|g" \
    -e "s|@WORKDIR@|$WORKDIR|g" \
    -e "s|@DSH_BIN@|$DSH_BIN|g" \
    -e "s|@NODE_DIR@|$NODE_DIR|g" \
    -e "s|@ENV_FILE@|$ENV_FILE|g" \
    -e "s|@PATCH_FILE@|$PATCH_FILE|g" \
    "$SCRIPT_DIR/dsh-web.service.in" > "$UNIT"

if [[ "$MODE" == "user" ]]; then
  # Per-user service: no sudo anywhere.
  sed -i -e '/^User=/d' -e '/^Group=/d' -e 's|^WantedBy=multi-user.target$|WantedBy=default.target|' "$UNIT"
  UNIT_DIR="$HOME/.config/systemd/user"
  mkdir -p "$UNIT_DIR"
  install -m 644 "$UNIT" "$UNIT_DIR/dsh-web.service"
  systemctl --user daemon-reload
  systemctl --user enable --now dsh-web.service
  echo "Installed user service dsh-web.service."
  echo "Set DEEPSEEK_API_KEY in $ENV_FILE, then: systemctl --user restart dsh-web.service"
else
  # System service: sudo only for the privileged write + systemctl commands.
  sudo install -m 644 "$UNIT" /etc/systemd/system/dsh-web.service
  sudo systemctl daemon-reload
  sudo systemctl enable --now dsh-web.service
  echo "Installed system service dsh-web.service."
  echo "Set DEEPSEEK_API_KEY in $ENV_FILE, then: sudo systemctl restart dsh-web.service"
fi
