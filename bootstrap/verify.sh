#!/usr/bin/env bash
# Imprime versao de cada item e OK/FALHA. Sai !=0 se algo faltar.
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"
command -v fnm >/dev/null && eval "$(fnm env --shell bash)" 2>/dev/null
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
VDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$VDIR/versions.env"
fail=0
chk() { # nome comando...
  local n="$1"; shift
  local out rc
  out="$("$@" 2>&1)"; rc=$?
  out="$(printf '%s' "$out" | head -1)"
  if [ $rc -eq 0 ] && [ -n "$out" ]; then printf 'OK     %-12s %s\n' "$n" "$out"
  else printf 'FALHA  %-12s %s\n' "$n" "$out"; fail=1; fi
}
exact() { # nome esperado comando...  (a versao esperada deve aparecer como palavra inteira)
  local n="$1" want="$2"; shift 2
  local out; out="$("$@" 2>&1 | head -1)"
  if printf '%s' "$out" | grep -Eq "(^|[^0-9.])v?${want//./\\.}([^0-9.]|$)"; then printf 'OK     %-12s %s (esperado %s)\n' "$n" "$out" "$want"
  else printf 'FALHA  %-12s %s (esperado %s)\n' "$n" "$out" "$want"; fail=1; fi
}
# Logo apos a 1a instalacao o systemd ainda nao subiu (so depois de reiniciar a distro):
# checagens de servico ficam PENDENTE em vez de FALHA.
SYSD=0; [ "$(ps -p1 -o comm=)" = systemd ] && SYSD=1
svc() { if [ $SYSD -eq 1 ]; then chk "$@"; else printf 'PEND.  %-12s reinicie a distro (wsl --terminate) e rode o verify de novo\n' "$1"; pend=1; fi; }
pend=0
svc systemd   bash -c 'echo systemd PID1'
chk git git --version;       chk gh gh --version;     chk glab glab --version
chk jq jq --version;         chk curl curl --version; chk wget wget --version
chk zip zip -v;              chk unzip unzip -v;      chk gcc gcc --version
exact node "$NODE_VERSION" node -v; chk fnm fnm --version; exact pnpm "$PNPM_VERSION" pnpm -v
chk python3 python3 --version; exact uv "$UV_VERSION" uv --version;   chk pipx pipx --version
chk docker docker --version; chk compose docker compose version; chk buildx docker buildx version
chk docker-run bash -c 'docker info --format "server {{.ServerVersion}}" 2>/dev/null || sudo -n docker info --format "server {{.ServerVersion}}"'
chk docker-grp bash -c 'id -nG "$(id -un)" | tr " " "\n" | grep -x docker'
chk chrome google-chrome-stable --version; chk mesa bash -c 'dpkg -s libgl1-mesa-dri libegl-mesa0 >/dev/null && echo mesa-dri'; chk xvfb bash -c 'command -v Xvfb'
chk xdg-open bash -c 'command -v xdg-open'
chk fonts bash -c 'fc-list | grep -ci "noto color emoji\|liberation" | grep -v "^0$"'
exact claude "$CLAUDE_VERSION" claude --version; exact codex "$CODEX_VERSION" codex --version; chk agy agy --version
exact omnigent "$OMNIGENT_VERSION" bash -c 'uv tool list | grep "^omnigent "'
svc omni-svc bash -c 'systemctl --user is-active omnigent.service'
svc host-svc  bash -c 'systemctl --user is-active omnigent-host.service'
svc host-path bash -c 'systemctl --user is-active omnigent-host-reload.path'
svc host-conn bash -c 'P="$(ia-wsl-omni-port)" || exit 1; for _ in $(seq 1 30); do curl -fsS -m5 "http://127.0.0.1:$P/v1/hosts" 2>/dev/null | grep -q "\"status\":\"online\"" && { echo "host online (porta $P)"; exit 0; }; sleep 3; done; omnigent host status 2>&1 | head -5; exit 1'
chk login-helper bash -c 'test -x "$HOME/.local/bin/ia-wsl-login" && timeout 60 ia-wsl-login --status </dev/null >/dev/null && echo ok'
svc uso-svc bash -c 'systemctl --user is-active ia-wsl-usage-collector.service'
chk uso-ext bash -c '"$(uv tool dir)/omnigent/bin/python" -c "import importlib.metadata as m; print(m.version(\"ia-wsl-omnigent-uso\"))"'
chk statusline bash -c 'jq -e ".statusLine.command" "$HOME/.claude/settings.json" && jq -e ".env.DISABLE_AUTOUPDATER == \"1\"" "$HOME/.claude/settings.json"'
chk patch-ui bash -c 'grep -rl "Nova sess" "$(uv tool dir)"/omnigent/lib/python3.12/site-packages/omnigent/server/static/web-ui/assets | head -1 | grep .'
chk apt-hold bash -c 'apt-mark showhold | grep -c . | grep -v "^0$"'
svc linger bash -c 'loginctl show-user "$(id -un)" -p Linger | grep -x Linger=yes'
exact databricks "$DATABRICKS_VERSION" databricks --version
[ ! -e "$HOME/.databrickscfg" ] && echo "OK     databrickscfg ausente (login pendente)" || echo "INFO   ~/.databrickscfg existe"
if [ $fail -ne 0 ]; then echo "RESULTADO: HA FALHAS"
elif [ $pend -ne 0 ]; then echo "RESULTADO: OK ATE AQUI (servicos pendentes: reinicie a distro e rode de novo)"
else echo "RESULTADO: TUDO OK"; fi
exit $fail
