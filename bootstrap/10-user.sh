#!/usr/bin/env bash
# Roda como usuario comum. Idempotente. Sem logins, sem configs pessoais.
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HOME"   # uv procura uv.toml no cwd e pais (o cwd herdado pode ser /root)
REPO="$(cd "$SELF_DIR/.." && pwd)"
. "$SELF_DIR/versions.env"   # versoes congeladas (unico lugar)
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"
export DISABLE_AUTOUPDATER=1
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

echo "== fnm $FNM_VERSION + node $NODE_VERSION + pnpm $PNPM_VERSION"
if ! command -v fnm >/dev/null; then
  curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell --release "$FNM_VERSION"
fi
eval "$(fnm env --shell bash)"
fnm install "$NODE_VERSION"; fnm default "$NODE_VERSION"; fnm use "$NODE_VERSION" >/dev/null
eval "$(fnm env --shell bash --use-on-cd)"
[ "$(pnpm -v 2>/dev/null)" = "$PNPM_VERSION" ] || npm i -g "pnpm@$PNPM_VERSION"

echo "== ~/.bashrc.d"
mkdir -p "$HOME/.bashrc.d"
cat > "$HOME/.bashrc.d/00-path.sh" <<'RC'
export PATH="$HOME/.local/bin:$PATH"
export DISABLE_AUTOUPDATER=1
FNM_PATH="$HOME/.local/share/fnm"
[ -d "$FNM_PATH" ] && export PATH="$FNM_PATH:$PATH" && eval "$(fnm env --shell bash --use-on-cd)"
RC
grep -q 'bashrc.d' "$HOME/.bashrc" 2>/dev/null || cat >> "$HOME/.bashrc" <<'RC'

# wsl-padrao
for f in "$HOME"/.bashrc.d/*.sh; do [ -r "$f" ] && . "$f"; done
RC

echo "== uv $UV_VERSION + pipx"
[ "$(uv --version 2>/dev/null | awk '{print $2}')" = "$UV_VERSION" ] || curl -LsSf "https://astral.sh/uv/$UV_VERSION/install.sh" | sh
pipx ensurepath >/dev/null 2>&1 || true

echo "== Claude Code $CLAUDE_VERSION (nativo, sem autoupdate)"
case "$(claude --version 2>/dev/null)" in "$CLAUDE_VERSION "*) ;; *) curl -fsSL https://claude.ai/install.sh | bash -s "$CLAUDE_VERSION" ;; esac
mkdir -p "$HOME/.claude"
S="$HOME/.claude/settings.json"; [ -s "$S" ] || echo '{}' > "$S"
jq '.env = ((.env // {}) + {DISABLE_AUTOUPDATER: "1"})' "$S" > "$S.tmp" && mv "$S.tmp" "$S"

echo "== Codex CLI $CODEX_VERSION"
[ "$(codex --version 2>/dev/null | awk '{print $NF}')" = "$CODEX_VERSION" ] || npm i -g "@openai/codex@$CODEX_VERSION"
# aviso de atualizacao do Codex desligado (so cria se nao existir config)
[ -e "$HOME/.codex/config.toml" ] || { mkdir -p "$HOME/.codex"; printf 'check_for_update_on_startup = false\n' > "$HOME/.codex/config.toml"; }

echo "== Antigravity CLI (agy) - instalador oficial; versao nao fixavel, se atualiza sozinho"
command -v agy >/dev/null || curl -fsSL https://antigravity.google/cli/install.sh | bash

echo "== Omnigent $OMNIGENT_VERSION (extra databricks, python 3.12)"
uv tool list 2>/dev/null | grep -q "^omnigent v$OMNIGENT_VERSION" || uv tool install --force --python 3.12 "omnigent[databricks]==$OMNIGENT_VERSION"
OMNI_ENV="$(uv tool dir)/omnigent"
OMNI_PKG="$(ls -d "$OMNI_ENV"/lib/python3.12/site-packages/omnigent)"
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

echo "== Host do Omnigent (servico) + recarga automatica ao fazer login nas CLIs"
install -d "$HOME/.local/bin" "$HOME/.claude" "$HOME/.codex" "$HOME/.gemini"   # PathChanged exige o diretorio
for f in ia-wsl-omni-port ia-wsl-host-run ia-wsl-omni-restart ia-wsl-login; do install -m755 "$SELF_DIR/$f" "$HOME/.local/bin/$f"; done
cat > "$UD/omnigent-host.service" <<'UNIT'
[Unit]
Description=Omnigent host daemon (conecta ao servidor desta distro)
After=omnigent.service
Requires=omnigent.service

[Service]
ExecStart=%h/.local/bin/ia-wsl-host-run
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
UNIT
cat > "$UD/omnigent-host-reload.service" <<'UNIT'
[Unit]
Description=Reinicia o host do Omnigent apos mudanca de credenciais

[Service]
Type=oneshot
ExecStart=/bin/sleep 3
ExecStartPost=/usr/bin/systemctl --user restart omnigent-host.service
UNIT
cat > "$UD/omnigent-host-reload.path" <<'UNIT'
[Unit]
Description=Observa credenciais das CLIs (claude, codex, agy)

[Path]
PathChanged=%h/.claude/.credentials.json
PathChanged=%h/.codex/auth.json
PathChanged=%h/.gemini/oauth_creds.json
PathChanged=%h/.gemini/antigravity/oauth_creds.json
Unit=omnigent-host-reload.service

[Install]
WantedBy=default.target
UNIT
ln -sf "$UD/omnigent-host.service" "$UD/default.target.wants/omnigent-host.service"
ln -sf "$UD/omnigent-host-reload.path" "$UD/default.target.wants/omnigent-host-reload.path"

echo "== Traducao pt-BR da UI do Omnigent"
DISPLAY_NAME="$(getent passwd "$(id -un)" | cut -d: -f5 | cut -d, -f1)"
if ! python3 -I "$REPO/patches/omnigent-pt-br/apply.py" "$OMNI_PKG" ${DISPLAY_NAME:+--display-name "$DISPLAY_NAME"}; then
  echo "AVISO: patch pt-BR falhou; o Omnigent segue em ingles." >&2
fi
install -d "$HOME/.local/bin"
cat > "$HOME/.local/bin/ia-wsl-patch-ui" <<'PATCH'
#!/usr/bin/env bash
# Reaplica a traducao pt-BR e o nome de exibicao (le o nome do chfn). Reinicia o Omnigent.
set -e
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"; eval "$(fnm env --shell bash 2>/dev/null)" || true
PKG="$(ls -d "$(uv tool dir)"/omnigent/lib/python3.12/site-packages/omnigent)"
NAME="$(getent passwd "$(id -un)" | cut -d: -f5 | cut -d, -f1)"
python3 -I /opt/ia-wsl/patches/omnigent-pt-br/apply.py "$PKG" ${NAME:+--display-name "$NAME"}
systemctl --user restart omnigent.service
echo "Pronto. Atualize o navegador com Ctrl+Shift+R."
PATCH
chmod +x "$HOME/.local/bin/ia-wsl-patch-ui"

echo "== Extensao Uso + coletor + status line"
EXT_TMP="$(mktemp -d)"; cp -r "$REPO/extensions/omnigent-uso" "$EXT_TMP/"   # o repo e somente leitura; o build escreve egg-info
uv pip install --python "$OMNI_ENV/bin/python" --reinstall-package ia-wsl-omnigent-uso "$EXT_TMP/omnigent-uso"
rm -rf "$EXT_TMP"
CD="$HOME/.local/share/ia-wsl/usage-collector"; install -d "$CD"
install -m644 "$REPO/services/usage-collector/collector.py" "$REPO/services/usage-collector/usage_codec.py" "$CD/"
install -m755 "$REPO/services/usage-collector/statusline.sh" "$HOME/.local/bin/ia-wsl-usage-statusline"
install -m755 "$SELF_DIR/ia-wsl-collector-run" "$HOME/.local/bin/ia-wsl-collector-run"
S="$HOME/.claude/settings.json"
jq --arg c "$HOME/.local/bin/ia-wsl-usage-statusline" \
  'if has("statusLine") then . else . + {statusLine: {type: "command", command: $c}} end' "$S" > "$S.tmp" && mv "$S.tmp" "$S"
cp "$REPO/services/usage-collector/ia-wsl-usage-collector.service" "$UD/"
sed -i -e 's#^ExecStart=.*#ExecStart=%h/.local/bin/ia-wsl-collector-run#' -e '/^PrivateTmp=/d' "$UD/ia-wsl-usage-collector.service"   # PrivateTmp impede 'ss -p' no wrapper
ln -sf "$UD/ia-wsl-usage-collector.service" "$UD/default.target.wants/ia-wsl-usage-collector.service"
if systemctl --user daemon-reload 2>/dev/null; then
  systemctl --user enable ia-wsl-usage-collector.service >/dev/null 2>&1 || true
  systemctl --user enable omnigent-host.service omnigent-host-reload.path >/dev/null 2>&1 || true
  systemctl --user restart omnigent.service omnigent-host.service ia-wsl-usage-collector.service || true
  systemctl --user restart omnigent-host-reload.path || true
else
  echo "(systemd de usuario indisponivel agora; os servicos sobem apos reiniciar a distro)"
fi
echo "10-user OK"
