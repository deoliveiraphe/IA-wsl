<#
 Cria uma distro WSL Ubuntu 26.04 nova e roda o bootstrap.
 Uso: powershell -ExecutionPolicy Bypass -File .\windows\new-distro.ps1 [-Name wsl-padrao] [-User dev] [-FullName "Nome Sobrenome"]
        [-InstallDir C:\caminho] [-KeepAlive] [-OnlyKeepAlive] [-RemoveKeepAlive] [-Update]
 -KeepAlive        apos instalar, registra tarefa agendada que mantem a distro viva (sem janela, sem admin)
 -OnlyKeepAlive    registra a tarefa para uma distro ja existente, sem instalar nada
 -RemoveKeepAlive  remove a tarefa agendada e sai
 -Update           atualiza uma distro ja existente (-Name): recopia este repo para /opt/ia-wsl e roda o install.sh de novo
#>
param(
  [string]$Name = "wsl-padrao",
  [string]$User = "",
  [string]$FullName = "",     # nome de exibicao (GECOS); padrao: nome completo da conta Windows
  [string]$InstallDir = "",
  [string]$RootfsPath = "",   # opcional: rootfs .wsl/.tar local (pula o download)
  [switch]$KeepAlive,
  [switch]$OnlyKeepAlive,
  [switch]$RemoveKeepAlive,
  [switch]$Update
)
$ErrorActionPreference = "Stop"
$env:WSL_UTF8 = "1"
$ProgressPreference = "SilentlyContinue"  # barra de progresso torna o Invoke-WebRequest muito lento no PS 5.1
$repo = Split-Path -Parent $PSScriptRoot
$taskName = "wsl-keepalive-$Name"

function Invoke-Wsl {
  # ErrorActionPreference nao captura exit code de programa nativo: checar sempre.
  & wsl.exe @args
  if ($LASTEXITCODE -ne 0) { throw "wsl.exe $($args -join ' ') falhou (exit $LASTEXITCODE)" }
}

function Register-KeepAlive {
  $conhost = Join-Path $env:SystemRoot "System32\conhost.exe"
  # conhost --headless executa o wsl.exe sem criar janela.
  $a = New-ScheduledTaskAction -Execute $conhost -Argument "--headless wsl.exe -d $Name --exec sleep infinity"
  $t = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
  $s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -DontStopOnIdleEnd `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
    -StartWhenAvailable -MultipleInstances IgnoreNew
  $p = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $taskName -Action $a -Trigger $t -Settings $s -Principal $p -Force | Out-Null
  Write-Host "Tarefa agendada $taskName criada (inicia no logon, sem janela)."
  Write-Host "Requer tambem em %USERPROFILE%\.wslconfig: [wsl2] vmIdleTimeout=-1 e [general] instanceIdleTimeout=-1"
}

function Copy-RepoToDistro($distro) {
  $wslRepo = ((& wsl.exe -d $distro -u root -- wslpath -a ($repo -replace '\\','/')) | Out-String).Trim()
  if ($LASTEXITCODE -ne 0 -or -not $wslRepo) { throw "wslpath falhou para $repo" }
  Invoke-Wsl -d $distro -u root -- bash -c "chmod -R u+w /opt/ia-wsl 2>/dev/null; rm -rf /opt/ia-wsl && cp -r '$wslRepo' /opt/ia-wsl"
  # Defesa contra clone com CRLF (core.autocrlf no Windows): normaliza para LF antes de rodar.
  Invoke-Wsl -d $distro -u root -- bash -c "find /opt/ia-wsl -type f ! -name '*.ps1' ! -name '*.png' ! -name '*.ico' -exec sed -i 's/\r`$//' {} +"
}

if ($RemoveKeepAlive) {
  if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "Tarefa $taskName removida."
  } else { Write-Host "Tarefa $taskName nao existe." }
  return
}
if ($OnlyKeepAlive) { Register-KeepAlive; return }

if ($Update) {
  $existing = (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
  if ($existing -notcontains $Name) { throw "A distro '$Name' nao existe; use sem -Update para criar." }
  $u = if ($User) { $User } else { ((& wsl.exe -d $Name -- whoami) | Out-String).Trim() }
  if (-not $u -or $u -eq "root") { throw "Nao consegui descobrir o usuario da distro; passe -User." }
  Copy-RepoToDistro $Name
  Invoke-Wsl -d $Name -u root -- bash /opt/ia-wsl/bootstrap/install.sh $u
  Write-Host "Distro '$Name' atualizada. Reinicie para garantir o systemd limpo: wsl --terminate $Name"
  return
}

# Usuario padrao: login do Windows em minusculas, caracteres invalidos viram '-'.
if (-not $User) {
  $User = ($env:USERNAME.ToLower() -replace '[^a-z0-9_-]', '-')
  if ($User -match '^[0-9-]') { $User = "u$User" }
}
# Nome de exibicao: nome completo do Windows (AD/Microsoft), com fallback para o login.
if (-not $FullName) {
  try { $FullName = ([adsi]"WinNT://$env:USERDOMAIN/$env:USERNAME,user").FullName.ToString() } catch { }
  if (-not $FullName) {
    try { $FullName = (Get-CimInstance Win32_UserAccount -Filter "Name='$env:USERNAME' AND Domain='$env:USERDOMAIN'").FullName } catch { }
  }
  if (-not $FullName) { $FullName = $env:USERNAME }
}
# GECOS nao aceita ',' ':' nem quebras de linha/controle.
$FullName = (($FullName -replace '[,:\x00-\x1f]', ' ') -replace '\s+', ' ').Trim()
if (-not $FullName) { $FullName = $User }
if ($User -notmatch '^[a-z_][a-z0-9_-]*$') { throw "Usuario invalido '$User' (use ^[a-z_][a-z0-9_-]*`$). Passe -User." }

# Abortar cedo se a distro ja existe.
$existing = (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
if ($existing -contains $Name) { throw "A distro '$Name' ja existe. Escolha outro -Name ou remova com: wsl --unregister $Name" }

$sw = [Diagnostics.Stopwatch]::StartNew()
Write-Host "Criando distro '$Name' (usuario '$User', nome '$FullName')..."

# 1) wsl --install; 2) fallback: baixar o rootfs oficial e importar (redes corporativas bloqueiam o --install com 403).
& wsl.exe --install Ubuntu-26.04 --name $Name --no-launch
$installed = ($LASTEXITCODE -eq 0)
if (-not $installed) {
  Write-Host "wsl --install falhou (exit $LASTEXITCODE); usando rootfs oficial via import."
  $base = "https://releases.ubuntu.com/26.04/"
  $file = "ubuntu-26.04.1-wsl-amd64.wsl"
  try {
    $html = (Invoke-WebRequest -UseBasicParsing -Uri $base).Content
    $found = [regex]::Matches($html, 'ubuntu-26\.04[0-9.]*-wsl-amd64\.wsl') | ForEach-Object { $_.Value } | Sort-Object -Unique -Property @{Expression={[version](($_ -replace '^ubuntu-','' -replace '-wsl-amd64\.wsl$','') )}} | Select-Object -Last 1
    if ($found) { $file = $found }
  } catch { Write-Host "Nao consegui listar $base; usando $file." }
  $tmp = if ($RootfsPath) { $RootfsPath } else { Join-Path $env:TEMP $file }
  try {
    if (-not $RootfsPath) {
      Write-Host "Baixando $base$file ..."
      Invoke-WebRequest -UseBasicParsing -Uri "$base$file" -OutFile $tmp
    }
    if (-not $InstallDir) { $InstallDir = Join-Path $env:LOCALAPPDATA "wsl\$Name" }
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    Invoke-Wsl --import $Name $InstallDir $tmp
  } finally { if (-not $RootfsPath) { Remove-Item -Force -ErrorAction SilentlyContinue $tmp } }
}

# UID 4000 (nao 1000): distros WSL compartilham o cgroup da VM; dois systemd com o mesmo UID colidem (user@UID.service falha).
# O nome vai em base64 (UTF-8) e e decodificado no Linux: nada interpolado em shell.
$fnB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($FullName))
$mkUser = 'U="$1"; FN="$(printf %s "$2" | base64 -d)"; id "$U" >/dev/null 2>&1 || { useradd -m -u 4000 -s /bin/bash -G sudo -c "$FN" "$U" && echo "$U ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$U" && chmod 440 "/etc/sudoers.d/$U"; }'
$mkB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($mkUser))  # sem aspas no argv (PS 5.1 as perde)
Invoke-Wsl -d $Name -u root -- bash -c "echo $mkB64 | base64 -d | bash -s -- $User $fnB64"
Invoke-Wsl -d $Name -u root -- bash -c "printf '[user]\ndefault=$User\n' >> /etc/wsl.conf"

Copy-RepoToDistro $Name
Invoke-Wsl -d $Name -u root -- bash /opt/ia-wsl/bootstrap/install.sh $User
Invoke-Wsl --terminate $Name

if ($KeepAlive) { Register-KeepAlive }
Write-Host ("Pronto em {0:mm\:ss}. Entre com: wsl -d {1}" -f $sw.Elapsed, $Name)
Write-Host "Logins: claude | codex login | agy | gh auth login | databricks auth login --host <url>"
