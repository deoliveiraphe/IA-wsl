# Versoes da v1.0.2 (fonte: `bootstrap/versions.env`)

| Ferramenta | Versao | Como e fixada | Autoupdate |
|---|---|---|---|
| Omnigent | 0.26.0 | `uv tool install "omnigent[databricks]==0.26.0"` (Python 3.12) | n/a |
| Claude Code | 2.1.351 | instalador nativo `bash -s 2.1.351` | desligado (`DISABLE_AUTOUPDATER=1` em `~/.claude/settings.json` e no bash) |
| Codex CLI | 0.178.0 | `npm i -g @openai/codex@0.178.0` | npm nao atualiza; aviso de update desligado em `~/.codex/config.toml` |
| Databricks CLI | 1.32.0 | instalador da tag `setup-cli` v1.32.0 | n/a |
| Node | 26.15.0 (LTS) | `fnm install 26.15.0` | n/a |
| pnpm | 12.29.0 | `npm i -g pnpm@12.29.0` | n/a |
| uv | 0.13.17 | `astral.sh/uv/0.13.17/install.sh` | n/a |
| fnm | v1.39.0 | `--release v1.39.0` | n/a |
| agy (Antigravity CLI) | 1.5.32 (testada) | **nao fixavel**: o instalador oficial so entrega a ultima | **se atualiza sozinho em segundo plano; sem opcao conhecida para desligar** |
| Docker CE, containerd, plugins, Chrome, gh, glab | do apt na instalacao | `apt-mark hold` | so seguranca (unattended-upgrades padrao), pacotes em hold ficam fora |
