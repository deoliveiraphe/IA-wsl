# IA-wsl

Distro WSL padrao: Ubuntu 26.04 + systemd, bash limpo, Node (fnm+pnpm), Python (uv, pipx), Docker CE,
Chrome headless + fontes, gh/glab/jq, CLIs de IA (Claude Code, Codex, Antigravity `agy`, Omnigent) e Databricks CLI.
Sem agentes, skills, credenciais ou configs pessoais.

## Instalar (Windows, PowerShell)
```powershell
git clone https://github.com/deoliveiraphe/IA-wsl.git; cd IA-wsl
powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name wsl-padrao -User seuusuario
wsl -d wsl-padrao
```
`-User` e opcional (padrao: seu login do Windows em minusculas, sem caracteres invalidos). `-InstallDir` define onde fica o disco da distro.
Se `wsl --install` falhar (ex.: 403 em rede corporativa), o script baixa o rootfs oficial do Ubuntu 26.04 e usa `wsl --import`.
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
- Para iniciar a distro no logon do Windows: `-KeepAlive` na instalacao, ou `-Name <nome> -OnlyKeepAlive` numa distro existente (tarefa `wsl-keepalive-<nome>`, sem janela, sem limite de tempo, sem admin).
- Remover a tarefa: `powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name <nome> -RemoveKeepAlive`.

## Testar numa maquina que ja tem outra distro WSL
- Use outro nome (`-Name ia-wsl-teste`); o script aborta se o nome ja existir. Nao use `-KeepAlive` em teste.
- As distros WSL2 compartilham a rede da VM: se a 6767 estiver ocupada pela outra distro, o Omnigent sobe em outra porta. Veja com `omnigent server status`.
- O usuario criado usa UID 4000 para nao colidir com o UID 1000 da outra distro (systemd compartilha o cgroup).
- Remover o teste: `wsl --unregister ia-wsl-teste`.
