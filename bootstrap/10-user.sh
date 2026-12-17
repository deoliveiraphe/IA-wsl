#!/usr/bin/env bash
# Roda como usuario comum. Idempotente. Sem logins, sem configs pessoais.
set -euo pipefail

FNM_NODE_VERSION="${FNM_NODE_VERSION:---lts}"   # "--lts" = LTS atual; ou ex.: 24
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"

echo "== fnm + node + pnpm"
if ! command -v fnm >/dev/null; then
  curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell
fi
eval "$(fnm env --shell bash)"
if [ "$FNM_NODE_VERSION" = "--lts" ]; then fnm install --lts; fnm default lts-latest
else fnm install "$FNM_NODE_VERSION"; fnm default "$FNM_NODE_VERSION"; fi
eval "$(fnm env --shell bash --use-on-cd)"
corepack enable --install-directory "$HOME/.local/bin" pnpm 2>/dev/null || npm i -g pnpm
corepack prepare pnpm@latest --activate >/dev/null 2>&1 || true

echo "== ~/.bashrc.d"
mkdir -p "$HOME/.bashrc.d"
cat > "$HOME/.bashrc.d/00-path.sh" <<'RC'
export PATH="$HOME/.local/bin:$PATH"
FNM_PATH="$HOME/.local/share/fnm"
[ -d "$FNM_PATH" ] && export PATH="$FNM_PATH:$PATH" && eval "$(fnm env --shell bash --use-on-cd)"
RC
grep -q 'bashrc.d' "$HOME/.bashrc" 2>/dev/null || cat >> "$HOME/.bashrc" <<'RC'

# wsl-padrao
for f in "$HOME"/.bashrc.d/*.sh; do [ -r "$f" ] && . "$f"; done
RC

echo "== uv + pipx"
command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
pipx ensurepath >/dev/null 2>&1 || true

echo "== Claude Code (nativo)"
command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash

echo "== Codex CLI"
command -v codex >/dev/null || npm i -g @openai/codex

echo "== Antigravity CLI (agy) - instalador oficial antigravity.google"
command -v agy >/dev/null || curl -fsSL https://antigravity.google/cli/install.sh | bash

echo "== Omnigent (extra databricks, python 3.12)"
uv tool list 2>/dev/null | grep -q '^omnigent ' || uv tool install --python 3.12 "omnigent[databricks]"
echo "== Omnigent como servico systemd de usuario (sobe com a distro)"
UD="$HOME/.config/systemd/user"; mkdir -p "$UD/default.target.wants"
cat > "$UD/omnigent.service" <<'UNIT'
[Unit]
Description=Omnigent server
After=network-online.target

[Service]
ExecStart=%h/.local/bin/omnigent server
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
UNIT
ln -sf "$UD/omnigent.service" "$UD/default.target.wants/omnigent.service"
echo "10-user OK"
