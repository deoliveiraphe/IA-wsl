#!/usr/bin/env python3
"""Regenera strings.pt-BR.json a partir de pt-BR.src.txt (linhas 'en => pt').

Uso: python3 -I build_strings.py <site-packages/omnigent> [saida.json]
Conta, por arquivo de asset, quantas ocorrencias elegiveis de cada texto em ingles existem.
"""
import importlib.util, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("apply_mod", os.path.join(HERE, "apply.py"))
ap = importlib.util.module_from_spec(spec); spec.loader.exec_module(ap)

root = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "strings.pt-BR.json")
tr = {}
for line in open(os.path.join(HERE, "pt-BR.src.txt"), encoding="utf8"):
    line = line.rstrip("\n")
    if " => " not in line or line.startswith("#"):
        continue
    en, pt = line.split(" => ", 1)
    tr[en.strip()] = pt.strip()
assets = os.path.join(root, ap.ASSETS_REL)
files, used = {}, set()
for f in sorted(os.listdir(assets)):
    if not f.endswith(".js"):
        continue
    fp = os.path.join(assets, f)
    src = open(fp + ".orig" if os.path.exists(fp + ".orig") else fp, encoding="utf8").read()
    cnt = {}
    for s, e, q, t in ap.literals(src):
        if t.strip() in tr:
            cnt[t.strip()] = cnt.get(t.strip(), 0) + 1
    if cnt:
        files[f] = [{"en": k, "pt": tr[k], "n": n} for k, n in cnt.items()]
        used.update(cnt)
json.dump({"version": ap.TARGET_VERSION, "files": files}, open(out, "w", encoding="utf8"),
          ensure_ascii=False, indent=1)
print(f"{sum(len(v) for v in files.values())} entradas em {len(files)} arquivos; "
      f"{len(set(tr) - used)} traducoes sem ocorrencia")
