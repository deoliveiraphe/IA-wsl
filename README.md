# IA-wsl

Distro WSL padrao: Ubuntu 26.04 + systemd, bash limpo, Node (fnm+pnpm), Python (uv, pipx), Docker CE,
Chrome headless + fontes, gh/glab/jq, CLIs de IA (Claude Code, Codex, Antigravity `agy`, Omnigent) e Databricks CLI.
Sem agentes, skills, credenciais ou configs pessoais.

## Instalar (Windows, PowerShell)
```powershell
git clone --branch v1.0.0 --depth 1 https://github.com/deoliveiraphe/IA-wsl.git; cd IA-wsl
powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name wsl-padrao -User seuusuario -FullName "Seu Nome"
wsl -d wsl-padrao
```
`-FullName` e o nome de exibicao (padrao: nome completo da conta Windows; vira o nome do usuario no Omnigent). `-User` e opcional (padrao: seu login do Windows em minusculas, sem caracteres invalidos). `-InstallDir` define onde fica o disco da distro.
Se `wsl --install` falhar (ex.: 403 em rede corporativa), o script baixa o rootfs oficial do Ubuntu 26.04 e usa `wsl --import`.
Ou em uma distro Ubuntu 26.04 existente: `sudo bash bootstrap/install.sh <usuario>` e depois `wsl.exe --terminate <distro>`.
O repo fica copiado, somente leitura, em `/opt/ia-wsl`. Idempotente; log em `/var/log/wsl-padrao.log`. Conferir: `bash bootstrap/verify.sh`.

## Logins pos-instalacao
`claude` · `codex login` · `agy` · `gh auth login` · `glab auth login` · `databricks auth login --host <url>`

## Versoes (v1.0 congelada)
Tudo fica fixo em `bootstrap/versions.env` (tabela em [VERSIONS.md](VERSIONS.md)); `verify.sh` confere as versoes exatas.
Autoupdate desligado onde possivel (Claude: `DISABLE_AUTOUPDATER=1`; Codex: aviso desligado); `agy` se atualiza sozinho (sem opcao). Pacotes apt de terceiros (docker, chrome, gh, glab) ficam em `apt-mark hold`; `unattended-upgrades` segue so com seguranca.
Para atualizar uma ferramenta, altere `versions.env` e rode `sudo bash /opt/ia-wsl/bootstrap/install.sh <usuario>` com o repo novo.

## Aba Uso do Omnigent
Menu lateral "Uso": limites de 5 h e semanal do Claude Code, Codex e agy (como o `/usage`), atualizados a cada 30 s por `ia-wsl-usage-collector.service`. O Claude so informa durante sessoes interativas; aparece um projeto "uso1 ..." na lista (veja `extensions/omnigent-uso/README.md`). A status line do Claude e configurada so se voce ainda nao tiver uma.

## Traducao pt-BR da UI
O instalador aplica `patches/omnigent-pt-br` (travado no Omnigent 0.26.0) e o seu nome de exibicao. Se falhar, o Omnigent fica em ingles e o resto segue.
Trocar o nome depois: `sudo chfn -f "Novo Nome" $USER && ia-wsl-patch-ui` (depois Ctrl+Shift+R no navegador).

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

## Seguranca (leia antes de usar)
- O usuario criado tem `sudo` sem senha e esta no grupo `docker` (equivale a root dentro da distro). Para exigir senha: `sudo passwd $USER` e remova `/etc/sudoers.d/$USER`.
- A API local do Omnigent nao tem autenticacao e escuta so em 127.0.0.1; nao exponha a porta.
- Instaladores (Claude Code, agy, Databricks, fnm, uv) vem dos sites oficiais por HTTPS, ainda sem verificacao de checksum (previsto para a v1.1). O agy nao permite fixar versao e se atualiza sozinho.
- Nenhuma credencial vai para o repositorio nem para a aba Uso (so percentuais e horarios de renovacao).

## Testar numa maquina que ja tem outra distro WSL
- Use outro nome (`-Name ia-wsl-teste`); o script aborta se o nome ja existir. Nao use `-KeepAlive` em teste.
- As distros WSL2 compartilham a rede da VM: se a 6767 estiver ocupada pela outra distro, o Omnigent sobe em outra porta. Veja com `omnigent server status`.
- O usuario criado usa UID 4000 para nao colidir com o UID 1000 da outra distro (systemd compartilha o cgroup).
- Remover o teste: `wsl --unregister ia-wsl-teste`.
