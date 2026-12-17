<#
 Cria uma distro WSL Ubuntu 26.04 nova e roda o bootstrap.
 Uso: .\new-distro.ps1 [-Name wsl-padrao] [-User dev]
#>
param([string]$Name = "wsl-padrao", [string]$User = $env:USERNAME.ToLower(), [switch]$KeepAlive)
$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot

wsl.exe --install Ubuntu-26.04 --name $Name --no-launch
# UID 4000 (nao 1000): distros WSL compartilham o cgroup da VM; dois systemd com o mesmo UID colidem (user@UID.service falha).
wsl.exe -d $Name -u root -- bash -c "id $User >/dev/null 2>&1 || (useradd -m -u 4000 -s /bin/bash -G sudo $User && echo '$User ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/$User && chmod 440 /etc/sudoers.d/$User)"
wsl.exe -d $Name -u root -- bash -c "printf '[user]\ndefault=$User\n' >> /etc/wsl.conf"

$wslRepo = (wsl.exe -d $Name -u root -- wslpath -a $repo).Trim()
wsl.exe -d $Name -u root -- bash -c "rm -rf /opt/wsl-padrao && cp -r '$wslRepo' /opt/wsl-padrao"
wsl.exe -d $Name -u root -- bash /opt/wsl-padrao/bootstrap/install.sh $User
wsl.exe --terminate $Name
Write-Host "Pronto. Entre com: wsl -d $Name"
Write-Host "Logins: claude | codex login | agy | gh auth login | databricks auth login --host <url>"

# --- Opcional: manter a distro viva em segundo plano (-KeepAlive) ---
# Requer tambem em %USERPROFILE%\.wslconfig:  [wsl2] vmIdleTimeout=-1   e   [general] instanceIdleTimeout=-1
if ($KeepAlive) {
  $a = New-ScheduledTaskAction -Execute "wsl.exe" -Argument "-d $Name --exec sleep infinity"
  $t = New-ScheduledTaskTrigger -AtLogOn
  Register-ScheduledTask -TaskName "wsl-keepalive-$Name" -Action $a -Trigger $t -Force | Out-Null
  Write-Host "Tarefa agendada wsl-keepalive-$Name criada (inicia no logon)."
}
