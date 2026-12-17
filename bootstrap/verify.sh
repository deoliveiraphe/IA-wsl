#!/usr/bin/env bash
# Imprime versao de cada item e OK/FALHA. Sai !=0 se algo faltar.
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"
command -v fnm >/dev/null && eval "$(fnm env --shell bash)" 2>/dev/null
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
fail=0
chk() { # nome comando...
  local n="$1"; shift
  local out rc
  out="$("$@" 2>&1)"; rc=$?
  out="$(printf '%s' "$out" | head -1)"
  if [ $rc -eq 0 ] && [ -n "$out" ]; then printf 'OK     %-12s %s\n' "$n" "$out"
  else printf 'FALHA  %-12s %s\n' "$n" "$out"; fail=1; fi
}
chk systemd   bash -c '[ "$(ps -p1 -o comm=)" = systemd ] && echo systemd PID1'
chk git git --version;       chk gh gh --version;     chk glab glab --version
chk jq jq --version;         chk curl curl --version; chk wget wget --version
chk zip zip -v;              chk unzip unzip -v;      chk gcc gcc --version
chk node node -v;            chk fnm fnm --version;   chk pnpm pnpm -v
chk python3 python3 --version; chk uv uv --version;   chk pipx pipx --version
chk docker docker --version; chk compose docker compose version; chk buildx docker buildx version
chk docker-run bash -c 'docker info --format "server {{.ServerVersion}}" 2>/dev/null || sudo -n docker info --format "server {{.ServerVersion}}"'
chk docker-grp bash -c 'id -nG "$(id -un)" | tr " " "\n" | grep -x docker'
chk chrome google-chrome-stable --version; chk xvfb bash -c 'command -v Xvfb'
chk xdg-open bash -c 'command -v xdg-open'
chk fonts bash -c 'fc-list | grep -ci "noto color emoji\|liberation" | grep -v "^0$"'
chk claude claude --version; chk codex codex --version; chk agy agy --version
chk omnigent bash -c 'uv tool list | grep "^omnigent "'
chk omni-svc bash -c 'systemctl --user is-active omnigent.service'
chk linger bash -c 'loginctl show-user "$(id -un)" -p Linger | grep -x Linger=yes'
chk databricks databricks --version
[ ! -e "$HOME/.databrickscfg" ] && echo "OK     databrickscfg ausente (login pendente)" || echo "INFO   ~/.databrickscfg existe"
[ $fail -eq 0 ] && echo "RESULTADO: TUDO OK" || echo "RESULTADO: HA FALHAS"
exit $fail
