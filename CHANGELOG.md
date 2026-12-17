# Changelog

## v1.0.2
- Host do Omnigent como servico systemd (`omnigent-host.service`), conectado ao servidor da propria distro; sem comando manual.
- Recarga automatica do host quando as credenciais de claude, codex ou agy mudam.
- `ia-wsl-login` (menu de logins, `--status`, `--all`) e `ia-wsl-omni-restart`.
- `new-distro.ps1 -Name <distro> -Update` atualiza uma distro existente.

## v1.0.1
- Correcao de CRLF em clones feitos no Windows (normaliza para LF antes do bootstrap).

## v1.0.0
- Versao inicial: distro Ubuntu 26.04 com Omnigent, Claude Code, Codex, agy, Databricks CLI, Docker, Node, tradução pt-BR e aba Uso.
