#!/usr/bin/env python3
"""Aplica a traducao pt-BR na interface web compilada do Omnigent 0.26.0.

Uso:  python3 -I apply.py <site-packages/omnigent> [--display-name "Nome"] [--revert] [--dry-run] [--no-check]

Somente literais de string JS (aspas "..." '...' e `...`) com texto exato, em
contexto de texto de interface (propriedade de rotulo/descricao ou frase
com espaco), sao substituidos. Cada string tem contagem esperada de
ocorrencias por arquivo (strings.pt-BR.json); se divergir, e pulada.
Licenca do Omnigent (Apache-2.0) e arquivos LICENSE/NOTICE nao sao tocados.
"""
import json, os, re, shutil, subprocess, sys, tempfile

TARGET_VERSION = "0.26.0"
HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS_REL = os.path.join("server", "static", "web-ui", "assets")

KEYS = ("children|title|label|placeholder|description|text|message|aria-label|alt|tooltip|"
        "heading|subtitle|hint|emptyText|helperText|summary|body|detail|note|errorPrefix|"
        "confirmLabel|cancelLabel|actionLabel|emptyMessage|content|header|name|question|reason|"
        "why|status_note|retryUnknownMessage|recoveredMessage|bindingChangedMessage|workerIntro|"
        "toast|success|error|loading|help|caption|legend|prompt|subtext|cta|buttonLabel|submitLabel")
KEYS_RE = re.compile(KEYS)
KEYCTX = re.compile(r'(?:^|[^\w$.-])([A-Za-z_$][\w$-]*|"[\w-]+"):$')
SKIP = re.compile(r"[^'\"`/{}\s]+")
REGEX_PREV = set("(,=:[!&|?{};+-*%<>~^")
REGEX_KW = {"return", "typeof", "case", "in", "of", "delete", "void", "throw", "new", "else", "do"}


def scan_strings(src):
    """Tokenizador JS minimo: devolve (inicio, fim) de cada literal de string/template,
    tratando comentarios, regex e templates aninhados (${...})."""
    n, i = len(src), 0
    stack = []          # frames de template em modo expressao: [inicio_template, profundidade_chaves]
    prev = ""           # ultimo caractere significativo
    word = ""
    out = []

    def template(j, start):
        while j < n:
            c = src[j]
            if c == "\\":
                j += 2
            elif c == "`":
                out.append((start, j + 1))
                return j + 1, False
            elif c == "$" and src.startswith("{", j + 1):
                stack.append([start, 0])
                return j + 2, True
            else:
                j += 1
        return n, False

    while i < n:
        c = src[i]
        if c in " \t\r\n":
            i += 1
            continue
        if c == "/":
            nx = src[i + 1:i + 2]
            if nx == "/":
                j = src.find("\n", i)
                i = n if j < 0 else j
                continue
            if nx == "*":
                j = src.find("*/", i + 2)
                i = n if j < 0 else j + 2
                continue
            if prev == "" or prev in REGEX_PREV or word in REGEX_KW:
                j, incls = i + 1, False
                while j < n:
                    d = src[j]
                    if d == "\\":
                        j += 2
                        continue
                    if d == "[":
                        incls = True
                    elif d == "]":
                        incls = False
                    elif d == "/" and not incls:
                        break
                    elif d == "\n":
                        break
                    j += 1
                i = j + 1
                prev, word = ")", ""
                continue
            i += 1
            prev, word = "/", ""
            continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append((i, j + 1))
            i, prev, word = j + 1, '"', ""
            continue
        if c == "`":
            i, _ = template(i + 1, i)
            prev, word = '"', ""
            continue
        if c == "{":
            if stack:
                stack[-1][1] += 1
            i, prev, word = i + 1, "{", ""
            continue
        if c == "}":
            if stack and stack[-1][1] == 0:
                start = stack.pop()[0]
                i, _ = template(i + 1, start)
                prev, word = '"', ""
                continue
            if stack:
                stack[-1][1] -= 1
            i, prev, word = i + 1, "}", ""
            continue
        m = SKIP.match(src, i)
        run = m.group(0)
        mw = re.search(r"[A-Za-z_$][\w$]*$", run)
        word = mw.group(0) if mw else ""
        prev = run[-1]
        i = m.end()
    return out


def literals(src):
    """Gera (inicio, fim, quote, conteudo) dos literais elegiveis como texto de UI."""
    for s, e in scan_strings(src):
        q, t = src[s], src[s + 1:e - 1]
        km = KEYCTX.search(src[max(0, s - 60):s])
        k = km.group(1) if km else None
        pc = src[s - 1] if s else ""
        ok = bool((k and KEYS_RE.fullmatch(k.strip('"')))
                  or (" " in t.strip() and pc in "[,(?:"))
        if not ok and not k and src.startswith("),", s - 2) and src[e:e + 1] in ",])" \
                and re.match(r"[A-Z][a-z]", t):
            ok = True  # texto JSX solto apos um elemento: jsx(...),`Texto`,
        if k and k.startswith('"data-'):
            ok = False
        if ok:
            yield s, e, q, t


# Patches estruturais (nao-texto): ocultar da UI os projetos tecnicos do coletor de uso
# ("uso1 ..."). Cada ponto exige anchor exato com contagem esperada; se divergir, e pulado.
# O filtro e feito via `select` do react-query: o cache ["projects"] continua completo,
# entao a ponte da extensao (projects.list -> getQueryData) ainda enxerga o projeto.
HIDE_PREFIX = "uso1 "
HIDE_FN = ("e=>Array.isArray(e)?e.filter(p=>!(typeof p?.name==`string`&&p.name.startsWith(`"
           + HIDE_PREFIX + "`))):e")
CODE_PATCHES = {
    "useConversations-l1Tsra2r.js": [
        {"id": "hide-uso-projects/useProjects",
         "old": "return await t.json()},staleTime:3e4,refetchInterval:Ze,enabled:e,subscribed:t})",
         "new": "return await t.json()},select:" + HIDE_FN + ",staleTime:3e4,refetchInterval:Ze,enabled:e,subscribed:t})",
         "n": 1},
    ],
}


def default_display_name():
    """Nome completo (GECOS) do usuario atual; se vazio, o login."""
    try:
        import pwd
        pw = pwd.getpwuid(os.getuid())
        return (pw.pw_gecos or "").split(",")[0].strip() or pw.pw_name
    except Exception:
        return os.environ.get("USER", "") or "User"


def sanitize_name(name):
    """Remove controles (e separadores U+2028/2029), colapsa espacos, limita a 64 chars."""
    name = "".join(c for c in name if c.isprintable() or c == " ")
    name = re.sub(r"\s+", " ", name).strip()[:64].strip()
    return name or "User"


def name_patch(name):
    """Troca o literal `Local user` (rotulo/iniciais do rodape da sidebar) pelo nome.
    json.dumps gera string JS de aspas duplas: `${...}` e crase ficam inertes."""
    return {"id": "display-name/sidebar-user",
            "old": "E=r===`local`?`Local user`:r??`User`",
            "new": "E=r===`local`?" + json.dumps(sanitize_name(name), ensure_ascii=False) + ":r??`User`",
            "n": 1}


def apply_code_patches(fname, src):
    for cp in CODE_PATCHES.get(fname, []) + ([NAME_PATCH] if fname == NAME_FILE else []):
        c = src.count(cp["old"])
        if c != cp["n"]:
            print(f"aviso: {fname}: patch {cp['id']} esperado {cp['n']}, achado {c}; pulado")
            continue
        src = src.replace(cp["old"], cp["new"])
        print(f"patch estrutural aplicado: {cp['id']}")
    return src


NAME_FILE = "index-B49m9PLB.js"
NAME_PATCH = None  # definido em main()
CODE_PATCHES[NAME_FILE] = []


def escape(pt, quote):
    return pt.replace(quote, "\\" + quote) if quote != "`" else pt.replace("`", "\\`")


def wrap(en_raw, pt):
    """Preserva espacos das pontas do literal original."""
    lead = en_raw[: len(en_raw) - len(en_raw.lstrip())]
    trail = en_raw[len(en_raw.rstrip()):]
    return lead + pt + trail


def installed_version(root):
    site = os.path.dirname(os.path.abspath(root))
    for d in os.listdir(site):
        if re.fullmatch(r"omnigent-[\d.]+[\w.+-]*\.dist-info", d):
            for line in open(os.path.join(site, d, "METADATA"), encoding="utf8"):
                if line.startswith("Version:"):
                    return line.split(":", 1)[1].strip()
    return None


def node_check(code):
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "x.mjs")
        open(p, "w", encoding="utf8").write(code)
        r = subprocess.run(["node", "--check", p], capture_output=True, text=True)
        return r.returncode == 0, r.stderr.strip().splitlines()[:3]


def main(argv):
    global NAME_PATCH
    argv = list(argv)
    display = None
    for i, a in enumerate(argv):
        if a == "--display-name" and i + 1 < len(argv):
            display = argv[i + 1]
            del argv[i:i + 2]
            break
        if a.startswith("--display-name="):
            display = a.split("=", 1)[1]
            del argv[i]
            break
    args = [a for a in argv if not a.startswith("--")]
    flags = {a for a in argv if a.startswith("--")}
    NAME_PATCH = name_patch(display or default_display_name())
    if len(args) != 1:
        print(__doc__)
        return 2
    root = args[0]
    assets = os.path.join(root, ASSETS_REL)
    if not os.path.isdir(assets):
        print("erro: diretorio de assets nao encontrado:", assets)
        return 2

    if "--revert" in flags:
        n = 0
        for f in sorted(os.listdir(assets)):
            if f.endswith(".js.orig"):
                shutil.move(os.path.join(assets, f), os.path.join(assets, f[:-5]))
                n += 1
        print(f"{n} arquivos restaurados")
        return 0

    ver = installed_version(root)
    if ver != TARGET_VERSION:
        print(f"abortado: versao instalada {ver!r} != {TARGET_VERSION!r}; nada foi alterado")
        return 1
    check = "--no-check" not in flags
    if check and not shutil.which("node"):
        print("abortado: 'node' nao encontrado (necessario para validar a sintaxe; use --no-check para ignorar)")
        return 1

    data = json.load(open(os.path.join(HERE, "strings.pt-BR.json"), encoding="utf8"))
    applied = skipped = 0
    for fname, entries in sorted({**{f: [] for f in CODE_PATCHES}, **data["files"]}.items()):
        path = os.path.join(assets, fname)
        if not os.path.isfile(path):
            print(f"aviso: {fname} ausente; {len(entries)} strings puladas")
            skipped += len(entries)
            continue
        # Sempre parte do original (.orig, se existir): reexecutar e idempotente.
        src = open(path + ".orig" if os.path.exists(path + ".orig") else path, encoding="utf8").read()
        base = src
        src = apply_code_patches(fname, src)
        lits = list(literals(src))
        by_en = {}
        for s, e, q, t in lits:
            by_en.setdefault(t.strip(), []).append((s, e, q, t))
        repl, file_applied = [], 0
        for ent in entries:
            en, pt, cnt = ent["en"], ent["pt"], ent["n"]
            hits = by_en.get(en, [])
            if len(hits) == cnt:
                for s, e, q, t in hits:
                    repl.append((s, e, q + wrap(t, escape(pt, q)) + q))
                file_applied += 1
            else:
                print(f"aviso: {fname}: {en[:50]!r} esperado {cnt}, achado {len(hits)}; pulada")
                skipped += 1
        if not repl and src == base:
            continue
        repl.sort()
        out, pos = [], 0
        for s, e, new in repl:
            out.append(src[pos:s]); out.append(new); pos = e
        out.append(src[pos:])
        code = "".join(out)
        if check:
            ok, err = node_check(code)
            if not ok:
                print(f"erro de sintaxe em {fname}; arquivo mantido original: {err}")
                skipped += file_applied
                continue
        if "--dry-run" in flags:
            applied += file_applied
            continue
        if not os.path.exists(path + ".orig"):
            shutil.copy2(path, path + ".orig")
        open(path, "w", encoding="utf8").write(code)
        applied += file_applied
    print(f"{applied} strings aplicadas, {skipped} puladas")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
