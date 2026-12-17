#!/usr/bin/env python3
"""Coletor de uso (Claude / Codex / agy) -> projeto "uso1 ..." do Omnigent.

Le somente fontes locais documentadas e publica o snapshot compacto no NOME de um
projeto via API REST do Omnigent (127.0.0.1). E o unico canal que o sandbox de
extensoes 0.26 permite (connect-src 'none'; so metodos do host, ex. projects.list).
Nao le credenciais. Stdlib apenas.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import usage_codec as uc  # noqa: E402

CACHE = Path(os.environ.get("IA_WSL_USAGE_DIR", Path.home() / ".cache/ia-wsl/usage"))
CODEX_SESSIONS = Path(os.environ.get("CODEX_HOME", Path.home() / ".codex")) / "sessions"
AGY_BIN = os.environ.get("IA_WSL_AGY", "agy")
AGY_EVERY_S = 300


def read_claude() -> dict | None:
    try:
        return uc.parse_claude(json.loads((CACHE / "claude.json").read_text()))
    except (OSError, json.JSONDecodeError):
        return None


_agy_cache: tuple[float, dict | None] = (0.0, None)


def read_agy() -> dict | None:
    global _agy_cache
    if time.time() - _agy_cache[0] < AGY_EVERY_S:
        return _agy_cache[1]
    snap = None
    try:
        out = subprocess.run([AGY_BIN, "usage", "--json"], capture_output=True, text=True, timeout=25)
        snap = uc.parse_agy(json.loads(out.stdout))
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        pass
    _agy_cache = (time.time(), snap)
    return snap


def api(base: str, method: str, path: str, body: dict | None = None):
    req = urllib.request.Request(
        base + path,
        method=method,
        data=None if body is None else json.dumps(body).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read() or b"null")


def publish(base: str, name: str) -> None:
    listing = api(base, "GET", "/v1/projects")
    items = listing.get("data", []) if isinstance(listing, dict) else listing
    mine = [p for p in items if str(p.get("name", "")).startswith(uc.PREFIX + " ")]
    if mine:
        if mine[0]["name"] != name:
            api(base, "PATCH", f"/v1/projects/{mine[0]['id']}", {"name": name})
    else:
        api(base, "POST", "/v1/projects", {"name": name, "config": {"icon": "\U0001F4CA"}})


def collect() -> str:
    return uc.encode(read_claude(), uc.newest_codex_snapshot(CODEX_SESSIONS), read_agy())


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default=os.environ.get("OMNIGENT_URL", "http://127.0.0.1:6767"))
    ap.add_argument("--interval", type=int, default=30)
    ap.add_argument("--once", action="store_true")
    a = ap.parse_args()
    if not a.url.startswith("http://127.0.0.1:") and not a.url.startswith("http://localhost:"):
        print("recusado: o coletor so fala com localhost", file=sys.stderr)
        return 2
    while True:
        name = collect()
        try:
            publish(a.url.rstrip("/"), name)
            print(time.strftime("%H:%M:%S"), name, flush=True)
        except (urllib.error.URLError, OSError, ValueError, KeyError) as exc:
            print("falha ao publicar:", exc, file=sys.stderr, flush=True)
        if a.once:
            return 0
        time.sleep(a.interval)


if __name__ == "__main__":
    sys.exit(main())
