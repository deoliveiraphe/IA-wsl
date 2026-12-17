#!/usr/bin/env bash
# Status line do Claude Code: grava o snapshot de rate_limits e imprime uma linha curta.
# Entrada (stdin): JSON da status line (rate_limits.five_hour / seven_day:
# used_percentage 0-100, resets_at epoch em segundos). Saida: ~/.cache/ia-wsl/usage/claude.json
set -u
# Uso:  statusline.sh                -> grava snapshot e imprime linha curta
#       statusline.sh --snapshot-only -> so grava (para encadear num statusline.sh existente:
#         input=$(cat); printf %s "$input" | ~/.local/bin/ia-wsl-usage-statusline --snapshot-only)
export SNAPSHOT_ONLY=0; [ "${1:-}" = "--snapshot-only" ] && SNAPSHOT_ONLY=1
DIR="${IA_WSL_USAGE_DIR:-$HOME/.cache/ia-wsl/usage}"
mkdir -p "$DIR" && chmod 700 "$DIR"
DIR="$DIR" exec python3 -c '
import json, os, sys, tempfile, time
d = os.environ["DIR"]
try:
    data = json.load(sys.stdin)
except Exception:
    print("claude"); sys.exit(0)
rl = data.get("rate_limits") if isinstance(data, dict) else None
f = (rl or {}).get("five_hour") or {}
w = (rl or {}).get("seven_day") or {}
if isinstance(rl, dict) and (f or w):  # so sobrescreve quando ha dado (aparece apos a 1a resposta da API)
    snap = {"captured_at": int(time.time()), "rate_limits": {"five_hour": f, "seven_day": w}}
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".claude.", suffix=".tmp")
    with os.fdopen(fd, "w") as fh:
        json.dump(snap, fh)
    os.replace(tmp, os.path.join(d, "claude.json"))  # atomico
if os.environ.get("SNAPSHOT_ONLY") == "1": sys.exit(0)
def pct(x):
    v = x.get("used_percentage")
    return "-" if v is None else "%d%%" % round(v)
model = ((data.get("model") or {}).get("display_name")) or "claude"
print("%s | 5h %s | 7d %s" % (model, pct(f), pct(w)))
'
