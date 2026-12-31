# =============================================================================
# Configuracao manual da versao do fork 7-Zip
# =============================================================================
# Edite apenas os campos abaixo antes de executar as tarefas do VS Code
# (.vscode/tasks.json) ou:
#   cmake -DACTION=build -P cmake/7zip-installer-task.cmake
#
# FORK_VERSION aceita "v2026.12.31.0" ou "2026.12.31.0" (o prefixo "v" e
# normalizado automaticamente para nome do instalador, dialogos, Painel de
# Controle e recursos PE VERSIONINFO de todos os binarios compilados).
# =============================================================================

set(FORK_VERSION "v2026.12.31.0")
set(FORK_DATE "31/12/2026")
set(FORK_AUTHOR "Fernando Nillsson Cidade")
set(FORK_COPYRIGHT "Copyright (c) 2026 Fernando Nillsson Cidade")
