# Changelog

## v1.0.5
- Chrome com janela no WSLg: instala os drivers graficos Mesa (`libgl1-mesa-dri`, `libegl-mesa0`, `libglx-mesa0`, `mesa-vulkan-drivers`, `mesa-utils`...) e `wl-clipboard`. Sem eles o Chrome abria sem mostrar a janela.
- `verify.sh` confere os drivers Mesa.

## v1.0.4
- `ia-wsl-login --status` e o `verify.sh` nao travam mais: checagens de login rodam sem terminal (sem prompt interativo) e com limite de tempo.

## v1.0.3
- `verify.sh`: checa o host pela API (`/v1/hosts`); `server status` so enxerga host em modo local.
- `verify.sh`: antes do primeiro reinicio (systemd ainda nao subiu) os servicos aparecem como PENDENTE, nao FALHA.
- `verify.sh`: corrige a checagem do `ia-wsl-login`.
- Recarga do host observa a credencial real do agy (`~/.gemini/antigravity-cli/antigravity-oauth-token`).

## v1.0.2
- Host do Omnigent como servico systemd (`omnigent-host.service`), conectado ao servidor da propria distro; sem comando manual.
- Recarga automatica do host quando as credenciais de claude, codex ou agy mudam.
- `ia-wsl-login` (menu de logins, `--status`, `--all`) e `ia-wsl-omni-restart`.
- `new-distro.ps1 -Name <distro> -Update` atualiza uma distro existente.

## v1.0.1
- Correcao de CRLF em clones feitos no Windows (normaliza para LF antes do bootstrap).

## v1.0.0
- Versao inicial: distro Ubuntu 26.04 com Omnigent, Claude Code, Codex, agy, Databricks CLI, Docker, Node, tradução pt-BR e aba Uso.
