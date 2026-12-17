# IA-wsl

Distro WSL padrão: Ubuntu 26.04 + systemd, bash limpo, Node (fnm+pnpm), Python (uv, pipx), Docker CE,
Chrome headless + fontes, gh/glab/jq, CLIs de IA (Claude Code, Codex, Antigravity `agy`, Omnigent) e Databricks CLI.
Sem agentes, skills, credenciais ou configs pessoais.

## Instalação rápida (copiar e colar no PowerShell)

Faz tudo em ordem: clona, instala, define a senha, torna padrão, mantém ligada (se você confirmar) apaga a distro antiga e abre o menu de logins. Ajuste as 3 variáveis da primeira linha. O bloco inteiro roda dentro de `& { }`, então ele para no primeiro erro.

```powershell
& {
$Nome = "ia-wsl"; $Antiga = "Ubuntu"; $Usuario = "Seu Nome"
Set-Location $env:USERPROFILE

# ===========================================================================
# 1. Clonar
if (Test-Path .\IA-wsl) { Write-Host "A pasta IA-wsl já existe: apague-a ou use-a" -ForegroundColor Red; return }
git clone --branch v1.0.5 --depth 1 https://github.com/deoliveiraphe/IA-wsl.git
if ($LASTEXITCODE -ne 0) { Write-Host "Falha no clone" -ForegroundColor Red; return }
Set-Location .\IA-wsl

# ===========================================================================
# 2. Instalar
powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name $Nome -FullName $Usuario
if ($LASTEXITCODE -ne 0) { Write-Host "Instalação falhou" -ForegroundColor Red; return }

# ===========================================================================
# 3. Definir a senha do seu usuário Linux (é a senha do sudo)
$Login = (wsl -d $Nome -- whoami | Out-String).Trim()
Write-Host "Defina a senha do usuário '$Login':" -ForegroundColor Cyan
wsl -d $Nome -u root -- passwd $Login
$pede = Read-Host "O sudo deve pedir essa senha? (s/N)"
if ($pede -eq "s") { wsl -d $Nome -u root -- rm -f /etc/sudoers.d/$Login; Write-Host "sudo agora pede senha." -ForegroundColor Green }

# ===========================================================================
# 4. Tornar padrão e manter sempre ligada
wsl --set-default $Nome
powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name $Nome -OnlyKeepAlive

# ===========================================================================
# 5. Apagar a antiga (só digitando APAGAR; não tem volta e não faz backup)
$ok = Read-Host "Digite APAGAR para remover a distro '$Antiga' (Enter para manter)"
if ($ok -ceq "APAGAR") { wsl --unregister $Antiga; Write-Host "'$Antiga' removida." -ForegroundColor Green }
else { Write-Host "'$Antiga' mantida." -ForegroundColor Yellow }

# ===========================================================================
# 6. Reiniciar o WSL e subir a nova (o host do Omnigent sobe sozinho)
wsl --shutdown
Start-Sleep 5
wsl -d $Nome -- bash -lc "sleep 20; omnigent server status"
wsl -l -v

# ===========================================================================
# 7. Logins (Claude, Codex, agy, GitHub, GitLab, Databricks, Git)
$log = Read-Host "Fazer os logins agora? (S/n)"
if ($log -ne "n") { wsl -d $Nome -- bash -lc "ia-wsl-login" }
}
```

Esqueceu a senha? `wsl -d ia-wsl -u root` e depois `passwd <seu-usuario>`. Passo a passo detalhado abaixo.

## Tutorial de instalação (Windows)

Para quem nunca usou WSL. Siga na ordem. Os comandos são no **PowerShell** do Windows, exceto quando estiver marcado como "dentro da distro" (aí é o bash do Ubuntu).

### 0. Pré-requisitos
- Windows 10/11 com WSL 2. Atualize com `wsl --update` (recomendado: versão 2.4.4 ou superior, confira com `wsl --version`).
- git instalado (`git --version`) e ~15 GB livres em disco.
- Em rede corporativa, o download do Ubuntu pode levar ~15 min.

```powershell
wsl --update
git --version
```

### 1. Abrir o PowerShell e ir para a pasta do usuário
Abra o **PowerShell normal** (sem "Executar como administrador") e vá para a sua pasta de usuário.

```powershell
Set-Location $env:USERPROFILE
```

### 2. Clonar a versão
Baixa a versão `v1.0.5` do repositório e entra na pasta.

```powershell
git clone --branch v1.0.5 --depth 1 https://github.com/deoliveiraphe/IA-wsl.git
Set-Location .\IA-wsl
```

Se a pasta `IA-wsl` já existir, apague antes, a partir de `$env:USERPROFILE`: `Remove-Item -Recurse -Force $env:USERPROFILE\IA-wsl`.

### 3. Instalar
Cria a distro `ia-wsl` e roda o bootstrap. Leva ~13 min de download e ~5 min de instalação.

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 -Name ia-wsl -FullName "Seu Nome"
```

- `-FullName`: nome de exibição no Omnigent. Padrão: nome completo da conta Windows.
- `-User` (opcional): usuário Linux. Padrão: seu login do Windows em minúsculas, com ponto virando hífen (ex.: `pedro.oliveira` vira `pedro-oliveira`).
- `-InstallDir` (opcional): pasta onde fica o disco da distro. Padrão: `%LOCALAPPDATA%\wsl\ia-wsl`.
- Se `wsl --install` falhar (ex.: 403 em rede corporativa), o script baixa o Ubuntu 26.04 oficial sozinho e usa `wsl --import`.

**Atenção:** rode o comando **de dentro da pasta IA-wsl** (passo 2). Se aparecer `O argumento '.\windows\new-distro.ps1' ... não existe` seguido de `Windows PowerShell Copyright`, você estava na pasta errada e abriu um PowerShell dentro de outro. Digite `exit` e use o caminho completo:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\IA-wsl\windows\new-distro.ps1" -Name ia-wsl -FullName "Seu Nome"
```

### 4. Conferir
Roda a verificação dentro da distro.

```powershell
wsl -d ia-wsl -- bash /opt/ia-wsl/bootstrap/verify.sh
```

Deve terminar com `RESULTADO: TUDO OK`. O repo fica copiado, somente leitura, em `/opt/ia-wsl`, e o log da instalação fica em `/var/log/wsl-padrao.log`.

Já tem uma distro Ubuntu 26.04 e não quer criar outra? Dentro dela, rode `sudo bash bootstrap/install.sh <usuario>` e depois `wsl.exe --terminate <distro>`.

### 5. Tornar padrão
Faz com que `wsl` abra a `ia-wsl` por padrão.

```powershell
wsl --set-default ia-wsl
wsl -l -v
```

A `ia-wsl` aparece com `*` na lista. Para outros programas:
- Windows Terminal: Configurações → Inicialização → Perfil padrão.
- VS Code: comando "WSL: Connect to WSL using Distro…".

### 6. Manter sempre ligada (opcional)
Registra uma tarefa que inicia a distro no logon do Windows (sem janela, sem admin).

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\IA-wsl\windows\new-distro.ps1" -Name ia-wsl -OnlyKeepAlive
```

Recomendamos criar (ou editar) `%USERPROFILE%\.wslconfig` para o Windows não encerrar a VM por ociosidade. Se a TI gerencia esse arquivo, combine com ela:

```ini
[wsl2]
vmIdleTimeout=-1

[general]
instanceIdleTimeout=-1
```

Para aplicar, reinicie o WSL:

```powershell
wsl --shutdown
```

### 7. Senha do sudo
Entre na distro com `wsl -d ia-wsl` (ou só `wsl`, se ela já for a padrão).

O usuário é criado **sem senha** e com `sudo` sem senha. Para definir a senha, dentro da distro:

```bash
sudo passwd $USER
```

Só depois de definir a senha, faça o `sudo` passar a pedir senha:

```bash
sudo rm /etc/sudoers.d/$USER
```

Se perder o acesso, abra o PowerShell e entre como root:

```powershell
wsl -d ia-wsl -u root
```

Dentro dessa sessão, defina a senha do usuário com `passwd <usuario>`.

### 8. Logins
Dentro da distro, faça login nas ferramentas que for usar. Tudo de uma vez pelo menu: `ia-wsl-login` (sem argumento abre o menu; `ia-wsl-login --status` mostra o que falta; `ia-wsl-login --all` percorre todos; `ia-wsl-login <ferramenta>` faz só uma). Ou, individualmente:

| Ferramenta | Comando |
|---|---|
| Claude Code | `claude` |
| Codex | `codex login` |
| Antigravity (agy) | `agy` |
| GitHub | `gh auth login` |
| GitLab | `glab auth login` |
| Databricks | `databricks auth login --host <url-do-seu-workspace>` |
| Git (nome e e-mail) | `git config --global user.name "Seu Nome"` e `git config --global user.email "voce@exemplo.com"` |

O host do Omnigent sobe sozinho e recarrega automaticamente quando as credenciais do Claude, Codex ou agy mudam; não há comando manual de `omnigent host`. Para o Databricks, você pode pedir ao Claude (veja [Primeiros passos](#primeiros-passos-com-o-claude)). Nunca commite a URL do workspace.

### 9. Abrir o Omnigent
Abra http://localhost:6767 no navegador. Se outra distro já usa a porta 6767, veja a porta certa dentro da `ia-wsl`:

```bash
omnigent server status
```

Na primeira vez, pode ser preciso Ctrl+Shift+R para carregar a tradução.

### 10. Trocar o nome exibido no Omnigent
Dentro da distro, troque o nome e reaplique a tradução e o nome de exibição:

```bash
sudo chfn -f "Novo Nome" $USER && ia-wsl-patch-ui
```

Depois, Ctrl+Shift+R no navegador.

## Logins pós-instalação
Tabela de comandos e o atalho `ia-wsl-login` (menu, `--status`, `--all`) estão no [passo 8 do tutorial](#8-logins).

## Atualizar uma instalação existente
Atualiza a distro já criada para uma versão nova do repositório, sem recriá-la (dados e logins ficam). Funciona também em clone feito com `--depth 1`. No PowerShell:

```powershell
git -C "$env:USERPROFILE\IA-wsl" fetch --tags
git -C "$env:USERPROFILE\IA-wsl" checkout v1.0.5
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\IA-wsl\windows\new-distro.ps1" -Name ia-wsl -Update
wsl --terminate ia-wsl
```

## Problemas comuns
- Host do Omnigent offline (projetos sem máquina disponível): dentro da distro, `ia-wsl-omni-restart`.
- Omnigent não abre em http://localhost:6767: outra distro pode estar usando a porta; rode `omnigent server status` dentro da `ia-wsl` e use a porta mostrada.
- Depois de um login novo, o host recarrega sozinho em alguns segundos; se não, `ia-wsl-omni-restart`.
- **Chrome "abre" mas a janela não aparece:** faltam os drivers gráficos (corrigido na v1.0.5). Em instalações antigas: `sudo apt-get install -y libgl1 libegl1 libgl1-mesa-dri libglx-mesa0 libegl-mesa0 libvulkan1 mesa-vulkan-drivers mesa-utils` e abra de novo com `google-chrome`.

## Versões (v1.0 congelada)
Tudo fica fixo em `bootstrap/versions.env` (tabela em [VERSIONS.md](VERSIONS.md)); `verify.sh` confere as versões exatas.
Autoupdate desligado onde possível (Claude: `DISABLE_AUTOUPDATER=1`; Codex: aviso desligado); `agy` se atualiza sozinho (sem opção). Pacotes apt de terceiros (docker, chrome, gh, glab) ficam em `apt-mark hold`; `unattended-upgrades` segue só com segurança.
Para atualizar uma ferramenta, altere `versions.env` e rode `sudo bash /opt/ia-wsl/bootstrap/install.sh <usuario>` com o repo novo.

## Aba Uso do Omnigent
Menu lateral "Uso": limites de 5 h e semanal do Claude Code, Codex e agy (como o `/usage`), atualizados a cada 30 s por `ia-wsl-usage-collector.service`. O Claude só informa durante sessões interativas; aparece um projeto "uso1 ..." na lista (veja `extensions/omnigent-uso/README.md`). A status line do Claude é configurada só se você ainda não tiver uma.

## Tradução pt-BR da UI
O instalador aplica `patches/omnigent-pt-br` (travado no Omnigent 0.26.0) e o seu nome de exibição. Se falhar, o Omnigent fica em inglês e o resto segue.
Para trocar o nome depois, veja o [passo 10 do tutorial](#10-trocar-o-nome-exibido-no-omnigent).

## Primeiros passos com o Claude
Dentro da distro, rode `claude`, faça login e peça, por exemplo:
- "Configure o Databricks CLI para o meu workspace (vou te passar a URL) com `databricks auth login` e teste com `databricks current-user me`."
- "Configure meu git (nome e e-mail) e faça `gh auth login`."

URLs de workspace, tokens e e-mails ficam só na sua máquina (`~/.databrickscfg`, `~/.databricks/`); nunca coloque no repositório.

## Manter a distro e o Omnigent sempre ativos
- O Omnigent sobe como serviço systemd de usuário (`omnigent.service`, linger ativo) assim que a distro inicia; UI em http://localhost:6767.
- Para iniciar a distro no logon do Windows e evitar que a VM seja encerrada por ociosidade, veja o [passo 6 do tutorial](#6-manter-sempre-ligada-opcional).
- Para remover a tarefa, veja [Desinstalar / começar de novo](#desinstalar--começar-de-novo).

## Segurança (leia antes de usar)
- O usuário criado tem `sudo` sem senha e está no grupo `docker` (equivale a root dentro da distro). Para exigir senha, veja o [passo 7 do tutorial](#7-senha-do-sudo).
- A API local do Omnigent não tem autenticação e escuta só em 127.0.0.1; não exponha a porta.
- Instaladores (Claude Code, agy, Databricks, fnm, uv) vêm dos sites oficiais por HTTPS, ainda sem verificação de checksum (previsto para a v1.1). O agy não permite fixar versão e se atualiza sozinho.
- Nenhuma credencial vai para o repositório nem para a aba Uso (só percentuais e horários de renovação).

## Testar numa máquina que já tem outra distro WSL
- Use outro nome (`-Name ia-wsl-teste`); o script aborta se o nome já existir. Não use `-KeepAlive` em teste.
- As distros WSL2 compartilham a rede da VM: se a 6767 estiver ocupada pela outra distro, o Omnigent sobe em outra porta. Veja com `omnigent server status`.
- O usuário criado usa UID 4000 para não colidir com o UID 1000 da outra distro (systemd compartilha o cgroup).
- Remover o teste: `wsl --unregister ia-wsl-teste`.

## Desinstalar / começar de novo
Antes, faça backup do que importa. O comando abaixo grava a distro inteira em um `.tar` na sua pasta de usuário:

```powershell
wsl --export ia-wsl "$env:USERPROFILE\ia-wsl-backup.tar"
```

Depois, apague tudo. O bloco abaixo **apaga tudo que estiver dentro da distro, sem volta**:

```powershell
# 1. Remover a tarefa que mantém a distro ligada (se criou no passo 6)
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\IA-wsl\windows\new-distro.ps1" -Name ia-wsl -RemoveKeepAlive
# 2. Desligar e apagar a distro (APAGA TUDO que estiver dentro dela, sem volta)
wsl --terminate ia-wsl
wsl --unregister ia-wsl
# 3. Apagar a pasta do disco e o clone
Remove-Item -Recurse -Force "$env:LOCALAPPDATA\wsl\ia-wsl" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force "$env:USERPROFILE\IA-wsl" -ErrorAction SilentlyContinue
# 4. (Se ela era a padrão) escolher outra distro padrão
wsl -l -v
wsl --set-default <outra-distro>
```

Se você usou `-InstallDir` no passo 3, ajuste o caminho do passo 3 para a pasta escolhida.

Para reinstalar, volte ao [passo 1](#1-abrir-o-powershell-e-ir-para-a-pasta-do-usuário).
