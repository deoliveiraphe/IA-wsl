# IA-wsl

Distro WSL padrao: Ubuntu 26.04 + systemd, bash limpo, Node (fnm+pnpm), Python (uv, pipx), Docker CE,
Chrome headless + fontes, gh/glab/jq, CLIs de IA (Claude Code, Codex, Antigravity `agy`, Omnigent) e Databricks CLI.
Sem agentes, skills, credenciais ou configs pessoais.

## Instalar (Windows, PowerShell)
```powershell
git clone https://github.com/deoliveiraphe/IA-wsl.git; cd IA-wsl
.\windows\new-distro.ps1 -Name wsl-padrao -User seuusuario
wsl -d wsl-padrao
```
Ou em uma distro Ubuntu 26.04 existente: `sudo bash bootstrap/install.sh <usuario>` e depois `wsl.exe --terminate <distro>`.
Idempotente; log em `/var/log/wsl-padrao.log`. Conferir: `bash bootstrap/verify.sh`.

## Logins pos-instalacao
`claude` · `codex login` · `agy` · `gh auth login` · `glab auth login` · `databricks auth login --host <url>`

Versoes: Node via `FNM_NODE_VERSION` (padrao LTS atual); demais ficam em "latest" e aparecem no verify.

## Primeiros passos com o Claude
Dentro da distro, rode `claude`, faca login e peca, por exemplo:
- "Configure o Databricks CLI para o meu workspace (vou te passar a URL) com `databricks auth login` e teste com `databricks current-user me`."
- "Configure meu git (nome e e-mail) e faca `gh auth login`."

URLs de workspace, tokens e e-mails ficam so na sua maquina (`~/.databrickscfg`, `~/.databricks/`); nunca coloque no repositorio.

## Manter a distro e o Omnigent sempre ativos
- O Omnigent sobe como servico systemd de usuario (`omnigent.service`, linger ativo) assim que a distro inicia; UI em http://localhost:6767.
- Para o Windows nao encerrar a VM por ociosidade, em `%USERPROFILE%\.wslconfig`:
  `[wsl2] vmIdleTimeout=-1` e `[general] instanceIdleTimeout=-1`.
- Para iniciar a distro no logon do Windows: `.\windows\new-distro.ps1 -Name <nome> -KeepAlive` (tarefa agendada `wsl.exe -d <nome> --exec sleep infinity`).
