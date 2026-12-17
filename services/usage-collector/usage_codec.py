"""Parsers das fontes de uso e codec compacto do snapshot (ia-wsl, aba "Uso").

Formato do codec (cabe em 100 caracteres, limite do nome de projeto do Omnigent):

    uso1 C<bloco> X<bloco> G<bloco>

Bloco = 5 chars de timestamp (minutos desde a epoch, base36) seguido de 4 janelas
na ordem [5h, semanal] x [grupo 1, grupo 2]; para C e X so as 2 primeiras sao usadas
mas o tamanho e fixo (4 janelas). Janela = 2 chars de % (base36, 0..100) +
3 chars de reset (minutos APOS o timestamp do bloco, base36). "zz000" = ausente.
Fonte ausente = letra + "-".
"""
from __future__ import annotations

import json
import time
from pathlib import Path

PREFIX = "uso1"
ABSENT = "zz000"
B36 = "0123456789abcdefghijklmnopqrstuvwxyz"


def b36(n: int, width: int) -> str:
    n = max(0, int(n))
    out = ""
    while n:
        n, r = divmod(n, 36)
        out = B36[r] + out
    out = out.rjust(width, "0")
    if len(out) > width:
        raise ValueError("valor grande demais para o campo")
    return out


def from_b36(s: str) -> int:
    return int(s, 36)


# Uma janela = (percentual_usado 0..100, reset_epoch_segundos) ou None.
Window = tuple[float, int] | None


def _window(pct, resets_at, now: float) -> Window:
    if not isinstance(pct, (int, float)) or isinstance(pct, bool):
        return None
    if not isinstance(resets_at, (int, float)) or isinstance(resets_at, bool):
        return None
    if resets_at <= now:  # janela ja renovou: o dado deixou de valer
        return None
    return (max(0.0, min(100.0, float(pct))), int(resets_at))


def parse_claude(data: dict, now: float | None = None) -> dict | None:
    """Snapshot gravado por statusline.sh -> {'ts', 'w': [5h, 7d, None, None]}."""
    now = time.time() if now is None else now
    if not isinstance(data, dict):
        return None
    rl = data.get("rate_limits")
    ts = data.get("captured_at")
    if not isinstance(rl, dict) or not isinstance(ts, (int, float)):
        return None
    five = rl.get("five_hour") or {}
    week = rl.get("seven_day") or {}
    w = [
        _window(five.get("used_percentage"), five.get("resets_at"), now),
        _window(week.get("used_percentage"), week.get("resets_at"), now),
        None,
        None,
    ]
    return {"ts": int(ts), "w": w}


def parse_codex_event(obj: dict, now: float | None = None) -> dict | None:
    """Linha de rollout: event_msg/token_count com rate_limits.{primary,secondary}."""
    now = time.time() if now is None else now
    payload = obj.get("payload") if isinstance(obj, dict) else None
    if not isinstance(payload, dict) or payload.get("type") != "token_count":
        return None
    rl = payload.get("rate_limits")
    if not isinstance(rl, dict):
        return None
    ts = obj.get("timestamp")
    if isinstance(ts, str):
        from datetime import datetime

        try:
            ts = datetime.fromisoformat(ts.replace("Z", "+00:00")).timestamp()
        except ValueError:
            return None
    if not isinstance(ts, (int, float)):
        return None
    five = week = None
    for key in ("primary", "secondary"):
        win = rl.get(key)
        if not isinstance(win, dict):
            continue
        wm = win.get("window_minutes")
        parsed = _window(win.get("used_percent"), win.get("resets_at"), now)
        if parsed is None or not isinstance(wm, (int, float)):
            continue
        if wm <= 360:
            five = parsed
        else:
            week = parsed
    if five is None and week is None:
        return None
    return {"ts": int(ts), "w": [five, week, None, None]}


def parse_agy(data: dict, now: float | None = None) -> dict | None:
    """Saida de `agy usage --json`: grupos -> buckets {window, remaining_fraction, reset_time}."""
    now = time.time() if now is None else now
    from datetime import datetime

    try:
        groups = data["command"]["data"]["groups"]
    except (KeyError, TypeError):
        return None
    w: list[Window] = [None, None, None, None]
    for gi, group in enumerate(groups[:2]):
        for b in group.get("buckets", []):
            rem, reset = b.get("remaining_fraction"), b.get("reset_time")
            if not isinstance(rem, (int, float)) or not isinstance(reset, str):
                continue  # sem reset_time = grupo ainda sem uso medido
            try:
                r = datetime.fromisoformat(reset.replace("Z", "+00:00")).timestamp()
            except ValueError:
                continue
            idx = {"5h": 0, "weekly": 1}.get(b.get("window"))
            if idx is not None:
                w[gi * 2 + idx] = _window((1 - rem) * 100, r, now)
    if all(x is None for x in w):
        return None
    return {"ts": int(now), "w": w}


def encode_block(letter: str, block: dict | None) -> str:
    if not block:
        return letter + "-"
    ts_min = block["ts"] // 60
    out = letter + b36(ts_min, 5)
    for win in block["w"]:
        if win is None:
            out += ABSENT
        else:
            pct, reset = win
            out += b36(round(pct), 2) + b36(max(0, (reset - ts_min * 60) // 60), 3)
    return out


def encode(claude: dict | None, codex: dict | None, agy: dict | None) -> str:
    name = " ".join([PREFIX, encode_block("C", claude), encode_block("X", codex), encode_block("G", agy)])
    assert len(name) <= 100
    return name


def _decode_block(tok: str) -> dict | None:
    if tok[1:] == "-" or len(tok) != 26:
        return None
    ts_min = from_b36(tok[1:6])
    wins = []
    for i in range(4):
        chunk = tok[6 + i * 5 : 11 + i * 5]
        if chunk == ABSENT:
            wins.append(None)
        else:
            wins.append({"pct": from_b36(chunk[:2]), "reset": ts_min * 60 + from_b36(chunk[2:]) * 60})
    return {"ts": ts_min * 60, "w": wins}


def decode(name: str) -> dict | None:
    parts = name.split(" ")
    if len(parts) != 4 or parts[0] != PREFIX:
        return None
    return {k: _decode_block(t) for k, t in zip(("claude", "codex", "agy"), parts[1:])}


def newest_codex_snapshot(sessions_dir: Path, now: float | None = None, max_files: int = 6) -> dict | None:
    """Varre os rollouts mais recentes e devolve o token_count com rate_limits mais novo."""
    if not sessions_dir.is_dir():
        return None
    files = sorted(sessions_dir.rglob("rollout-*.jsonl"), key=lambda p: p.stat().st_mtime, reverse=True)
    best = None
    for f in files[:max_files]:
        try:
            with f.open("rb") as fh:
                fh.seek(0, 2)
                size = fh.tell()
                fh.seek(max(0, size - 262144))
                tail = fh.read().decode("utf-8", "replace").splitlines()
        except OSError:
            continue
        for line in reversed(tail):
            if "rate_limits" not in line:
                continue
            try:
                snap = parse_codex_event(json.loads(line), now)
            except json.JSONDecodeError:
                continue
            if snap:
                if best is None or snap["ts"] > best["ts"]:
                    best = snap
                break
    return best
