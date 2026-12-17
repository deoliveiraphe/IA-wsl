import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import usage_codec as uc  # noqa: E402

FX = HERE / "fixtures"
NOW = 1797500000  # 2026-12-17T08:53:20Z; resets das fixtures sao posteriores


class Parsers(unittest.TestCase):
    def test_claude(self):
        s = uc.parse_claude(json.loads((FX / "claude.json").read_text()), NOW)
        self.assertEqual(s["w"][0], (23.5, NOW + 12000))
        self.assertEqual(s["w"][1][0], 41.2)

    def test_claude_janela_expirada_e_ausente(self):
        d = {"captured_at": NOW, "rate_limits": {"five_hour": {"used_percentage": 9, "resets_at": NOW - 5}}}
        self.assertIsNone(uc.parse_claude(d, NOW)["w"][0])
        self.assertIsNone(uc.parse_claude({"captured_at": NOW}, NOW))
        self.assertIsNone(uc.parse_claude("lixo", NOW))

    def test_codex_rollout(self):
        s = uc.newest_codex_snapshot(FX / "codex" / "sessions", NOW)
        self.assertEqual(s["w"][0], (12.0, NOW + 10800))
        self.assertEqual(s["w"][1], (28.0, NOW + 345600))

    def test_codex_ignora_linhas_sem_rate_limits(self):
        self.assertIsNone(uc.parse_codex_event({"payload": {"type": "token_count", "rate_limits": None}}, NOW))
        self.assertIsNone(uc.parse_codex_event({"payload": {"type": "agent_message"}}, NOW))

    def test_agy(self):
        s = uc.parse_agy(json.loads((FX / "agy.json").read_text()), NOW)
        self.assertAlmostEqual(s["w"][0][0], 50.0)  # 5h: 1 - 0.5
        self.assertIsNone(s["w"][2])  # grupo sem reset_time
        self.assertIsNone(uc.parse_agy({}, NOW))


class Codec(unittest.TestCase):
    def test_roundtrip_e_tamanho(self):
        c = uc.parse_claude(json.loads((FX / "claude.json").read_text()), NOW)
        x = uc.newest_codex_snapshot(FX / "codex" / "sessions", NOW)
        g = uc.parse_agy(json.loads((FX / "agy.json").read_text()), NOW)
        name = uc.encode(c, x, g)
        self.assertLessEqual(len(name), 100)
        d = uc.decode(name)
        self.assertEqual(d["claude"]["w"][0]["pct"], 24)
        self.assertAlmostEqual(d["claude"]["w"][0]["reset"], NOW + 12000, delta=60)
        self.assertEqual(d["codex"]["w"][1]["pct"], 28)
        self.assertEqual(d["agy"]["w"][0]["pct"], 50)
        self.assertIsNone(d["agy"]["w"][2])

    def test_fonte_ausente(self):
        d = uc.decode(uc.encode(None, None, None))
        self.assertEqual(d, {"claude": None, "codex": None, "agy": None})

    def test_nome_invalido(self):
        self.assertIsNone(uc.decode("qualquer coisa"))


if __name__ == "__main__":
    unittest.main()
