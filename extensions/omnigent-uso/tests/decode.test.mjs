// Garante que o decoder JS le exatamente o que o codec Python escreve.
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import assert from "node:assert/strict";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const svc = path.join(here, "../../../services/usage-collector");
const py = `
import sys, json; sys.path.insert(0, ${JSON.stringify(svc)})
import usage_codec as uc
now=1797500000
c=uc.parse_claude(json.load(open(${JSON.stringify(svc + "/tests/fixtures/claude.json")})), now)
x=uc.newest_codex_snapshot(__import__('pathlib').Path(${JSON.stringify(svc + "/tests/fixtures/codex/sessions")}), now)
print(uc.encode(c, x, None))`;
const name = execFileSync("python3", ["-c", py]).toString().trim();
const require = createRequire(import.meta.url);
const { decode, findSnapshot } = require("../src/ia_wsl_omnigent_uso/dist/extension.js");
const d = decode(name);
assert.equal(d.claude.w[0].pct, 24);
assert.ok(Math.abs(d.claude.w[0].reset - (1797500000 + 12000)) <= 60);
assert.equal(d.codex.w[1].pct, 28);
assert.equal(d.agy, null);
assert.equal(decode("outro nome"), null);
assert.equal(findSnapshot([{ name: "meu projeto" }, { name }]).found, true);
assert.equal(findSnapshot([]).found, false);
console.log("ok: decoder JS == codec Python");
