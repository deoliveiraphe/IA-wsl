#!/usr/bin/env bash
# Roda como root. Idempotente. Configura wsl.conf, apt, repositorios oficiais e Databricks CLI.
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SELF_DIR/versions.env"   # versoes congeladas
TARGET_USER="${TARGET_USER:?defina TARGET_USER}"
export DEBIAN_FRONTEND=noninteractive
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"
ARCH="$(dpkg --print-architecture)"
KEYS=/etc/apt/keyrings
install -d -m 0755 "$KEYS"

echo "== wsl.conf"
if ! grep -qs '^systemd *= *true' /etc/wsl.conf 2>/dev/null; then
  if grep -qs '^\[boot\]' /etc/wsl.conf 2>/dev/null; then
    sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf
  else
    printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf
  fi
fi

echo "== apt base (https: redes corporativas corrompem http)"
for f in /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list; do
  [ -f "$f" ] && sed -i 's#http://\(archive\|security\|[a-z][a-z]\.archive\)\.ubuntu\.com#https://\1.ubuntu.com#g' "$f"
done
apt_update() {
  for i in 1 2 3; do apt-get update -qq && return 0; echo "apt update falhou (tentativa $i/3)"; sleep 5; done
  echo "ERRO: apt update falhou 3 vezes; abortando para nao instalar pela metade." >&2
  exit 1
}
apt_update
apt-get install -y -qq ca-certificates curl wget gnupg git jq zip unzip build-essential \
  python3 python3-venv python3-pip pipx xdg-utils xvfb

add_key() { # url destino
  [ -s "$2" ] || curl -fsSL "$1" | gpg --dearmor -o "$2"
  chmod 0644 "$2"
}

echo "== repositorios (docker, chrome, gh)"
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o "$KEYS/docker.asc"; chmod 0644 "$KEYS/docker.asc"
echo "deb [arch=$ARCH signed-by=$KEYS/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
  > /etc/apt/sources.list.d/docker.list

add_key https://dl.google.com/linux/linux_signing_key.pub "$KEYS/google-chrome.gpg"
echo "deb [arch=amd64 signed-by=$KEYS/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
  > /etc/apt/sources.list.d/google-chrome.list

curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o "$KEYS/githubcli.gpg"; chmod 0644 "$KEYS/githubcli.gpg"
echo "deb [arch=$ARCH signed-by=$KEYS/githubcli.gpg] https://cli.github.com/packages stable main" \
  > /etc/apt/sources.list.d/github-cli.list

apt_update
# Docker CE oficial; glab vem do Ubuntu (universe)
apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin gh glab

echo "== Chrome + fontes + libs"
apt-get install -y -qq google-chrome-stable \
  fonts-liberation fonts-noto-color-emoji fonts-unifont fonts-wqy-zenhei fonts-ipafont-gothic \
  fonts-freefont-ttf xfonts-scalable \
  libnss3 libatk-bridge2.0-0t64 libgtk-3-0t64 libgbm1 libxss1 libasound2t64 libxshmfence1 libdrm2 libxkbcommon0 \
  libgl1 libegl1 libgl1-mesa-dri libglx-mesa0 libegl-mesa0 libvulkan1 mesa-vulkan-drivers mesa-utils wl-clipboard libnss3-tools
# Sem os drivers Mesa (libgl1-mesa-dri etc.) o Chrome abre no WSLg mas a janela nao aparece.

echo "== docker: grupo e servico"
getent group docker >/dev/null || groupadd docker
usermod -aG docker "$TARGET_USER"
systemctl enable docker containerd >/dev/null 2>&1 || true

echo "== linger (servicos do usuario sobem com a distro, sem login)"
loginctl enable-linger "$TARGET_USER" 2>/dev/null || mkdir -p /var/lib/systemd/linger && touch "/var/lib/systemd/linger/$TARGET_USER"

echo "== apt-mark hold (sem upgrade acidental dos pacotes de terceiros)"
HOLD=""
for p in $(dpkg-query -W -f='${Package}\n' 'docker-ce*' containerd.io 'docker-*-plugin' google-chrome-stable gh glab 2>/dev/null); do HOLD="$HOLD $p"; done
[ -n "$HOLD" ] && apt-mark hold $HOLD >/dev/null && echo "hold:$HOLD"
# unattended-upgrades fica no padrao do Ubuntu (somente seguranca); os pacotes acima ficam fora por causa do hold.

echo "== Databricks CLI $DATABRICKS_VERSION (instalador da tag)"
if [ "$(databricks --version 2>/dev/null | awk '{print $NF}' | tr -d v)" != "$DATABRICKS_VERSION" ]; then
  curl -fsSL "https://raw.githubusercontent.com/databricks/setup-cli/v${DATABRICKS_VERSION}/install.sh" | sh
fi
echo "00-system OK"
