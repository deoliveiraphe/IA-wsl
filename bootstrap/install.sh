#!/usr/bin/env bash
# Orquestrador. Uso: sudo bash install.sh [usuario]   (padrao: SUDO_USER)
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG=/var/log/wsl-padrao.log

if [ "$(id -u)" -ne 0 ]; then exec sudo -E bash "$0" "$@"; fi
TARGET_USER="${1:-${SUDO_USER:-}}"
[ -n "$TARGET_USER" ] && [ "$TARGET_USER" != root ] || { echo "Informe um usuario nao-root: install.sh <usuario>" >&2; exit 1; }
id "$TARGET_USER" >/dev/null || { echo "usuario $TARGET_USER nao existe" >&2; exit 1; }
export TARGET_USER

exec > >(tee -a "$LOG") 2>&1
echo "##### wsl-padrao $(date -Is) usuario=$TARGET_USER"
bash "$DIR/00-system.sh"
sudo -u "$TARGET_USER" -H bash "$DIR/10-user.sh"
# copia de referencia somente leitura (permite reaplicar o patch depois)
case "$DIR" in /opt/ia-wsl/*) chmod -R a-w,a+rX /opt/ia-wsl ;; esac
echo "== versoes instaladas"
sudo -u "$TARGET_USER" -H bash -lc "bash '$DIR/verify.sh'" || true
cat <<MSG

Instalacao concluida. Reinicie a distro para aplicar systemd e grupo docker:
  wsl.exe --terminate ${WSL_DISTRO_NAME:-<distro>}
Logins (por sua conta): claude | codex login | agy | gh auth login | glab auth login
  databricks auth login --host <url-do-workspace>
MSG
