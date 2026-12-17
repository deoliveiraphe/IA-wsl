# omnigent-uso: aba "Uso" do Omnigent 0.26.0

Mostra, numa aba do menu lateral, os limites de uso do plano (como o `/usage`):
Claude Code (5 h e semana), Codex (primario 5 h e secundario/semana) e Antigravity `agy`
(Gemini e Claude/GPT, 5 h e semana). Barras de %, reset em hora local pt-BR,
"atualizado ha X min", aviso se o dado tiver mais de 15 min ou faltar. Polling de 30 s.
Travado em `omnigent==0.26.0` (API de extensoes v1).

## Fontes (todas locais/documentadas, sem ler credenciais)
| Fonte | Campo | Observacao |
|---|---|---|
| Claude Code 2.1.351 | stdin da status line: `rate_limits.five_hour` / `seven_day` com `used_percentage` (0-100) e `resets_at` (epoch s) | Confirmado na doc oficial e em teste real. Presente so em Pro/Max, apos a 1a resposta da API; cada janela pode faltar. **`claude -p` NAO aciona a status line**; so sessoes interativas. |
| Codex | `~/.codex/sessions/**/rollout-*.jsonl`, evento `event_msg` / `token_count`, `payload.rate_limits.{primary,secondary}`: `used_percent`, `window_minutes`, `resets_at` | Nomes confirmados nas strings do binario 0.178.0 (`RateLimitSnapshot`/`RateLimitWindow`); janela <=360 min = 5 h, senao semanal. Testado por fixture (sem login aqui). |
| agy 1.5.32 | `agy usage --json` -> `command.data.groups[].buckets[]` (`window` 5h/weekly, `remaining_fraction`, `reset_time`) | Confirmado na pratica; usado% = (1 - restante) x 100. Grupo sem `reset_time` = sem uso medido (mostra "Janela sem dado"). |

Status line sob o Omnigent: **roda**. O harness claude instala um shim em `--settings` que
repassa o stdin ao `statusLine` do `~/.claude/settings.json` (confirmado no processo em
execucao e em `harnesses/claude_native/status.py`). Basta o `statusline.sh` do usuario chamar
`statusline.sh --snapshot-only` (ver abaixo).

## Caminho de dados (e por que)
A pagina roda num iframe `sandbox="allow-scripts"` com CSP `connect-src 'none'`: ela **nao
consegue** buscar `127.0.0.1:6787` (opcao HTTP/CORS inviavel) e a API v1 so expoe metodos do host
(navigation, theme, storage.user, sessions.*, projects.*). Entao o coletor
(`services/usage-collector/collector.py`, servico systemd de usuario) publica o snapshot
compacto (<=100 chars) no **nome de um projeto** `uso1 ...` via REST do Omnigent em 127.0.0.1,
e a pagina o le com `projects.list` (permissao `projects.read`).
Consequencia: aparece um projeto "📊 uso1 ..." na lista de Projetos (nao e possivel ocultar).

## Instalacao (o que o bootstrap deve rodar)
```bash
# 1) extensao no mesmo ambiente do Omnigent 0.26.0
uv pip install --python ~/.local/share/uv/tools/omnigent/bin/python /caminho/extensions/omnigent-uso
#   (ou: uv tool install "omnigent[databricks]==0.26.0" --with /caminho/extensions/omnigent-uso)
# 2) coletor + status line
install -d ~/.local/share/ia-wsl/usage-collector ~/.local/bin ~/.config/systemd/user
cp services/usage-collector/{collector.py,usage_codec.py} ~/.local/share/ia-wsl/usage-collector/
install -m755 services/usage-collector/statusline.sh ~/.local/bin/ia-wsl-usage-statusline
cp services/usage-collector/ia-wsl-usage-collector.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now ia-wsl-usage-collector
# 3) reiniciar o servidor Omnigent (extensoes sao descobertas na subida)
```
Status line: se `~/.claude/settings.json` nao tem `statusLine`, aponte-o para
`~/.local/bin/ia-wsl-usage-statusline`. Se ja tem (ex.: `~/.claude/statusline.sh`), **nao
substitua**: adicione no inicio do script existente
`input=$(cat); printf '%s' "$input" | ~/.local/bin/ia-wsl-usage-statusline --snapshot-only`
e use `$input` no restante. Snapshot em `~/.cache/ia-wsl/usage/claude.json` (escrita atomica, dir 0700).

## Testes
```bash
python3 -m unittest discover -s services/usage-collector/tests
node extensions/omnigent-uso/tests/decode.test.mjs   # decoder JS == codec Python
```
`check_extension_package` passa (ver pyproject/`__init__.py`).

## Limitacoes
- Claude so atualiza enquanto houver sessao interativa gerando respostas (dado "velho" avisa).
- Codex so reflete a ultima chamada registrada em `~/.codex/sessions`.
- Projeto "uso1 ..." visivel na sidebar; o nome muda quando os valores mudam.
- Console do navegador mostra `Unrecognized Content-Security-Policy directive 'webrtc'`: erro do
  proprio host Omnigent 0.26 (srcdoc do iframe), nao da extensao.
