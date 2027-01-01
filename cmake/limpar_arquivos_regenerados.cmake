cmake_minimum_required(VERSION 3.21)

# Refatoracao de .vscode/limpar_arquivos_regenerados.ps1 para CMake script.
# Uso:
#   cmake -P cmake/limpar_arquivos_regenerados.cmake
#   cmake -DWHATIF=ON -P cmake/limpar_arquivos_regenerados.cmake
#   cmake -DREPO_ROOT="C:/caminho/para/7zip" -P cmake/limpar_arquivos_regenerados.cmake

if(NOT DEFINED REPO_ROOT OR REPO_ROOT STREQUAL "")
  get_filename_component(REPO_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
else()
  get_filename_component(REPO_ROOT "${REPO_ROOT}" ABSOLUTE)
endif()

if(NOT DEFINED WHATIF)
  set(WHATIF OFF)
endif()

set(TARGETS
  "C/Util/7zipInstall/x64"
  "C/Util/7zipUninstall/x64"
  "CPP/7zip/Bundles/Alone/x64"
  "CPP/7zip/Bundles/Alone2/x64"
  "CPP/7zip/Bundles/Alone7z/x64"
  "CPP/7zip/Bundles/Fm/x64"
  "CPP/7zip/Bundles/Fm/_tmp"
  "CPP/7zip/Bundles/Format7z/x64"
  "CPP/7zip/Bundles/Format7zExtract/x64"
  "CPP/7zip/Bundles/Format7zExtractR/x64"
  "CPP/7zip/Bundles/Format7zF/x64"
  "CPP/7zip/Bundles/Format7zR/x64"
  "CPP/7zip/Bundles/LzmaCon/x64"
  "CPP/7zip/Bundles/SFXCon/x64"
  "CPP/7zip/Bundles/SFXSetup/x64"
  "CPP/7zip/Bundles/SFXWin/x64"
  "CPP/7zip/UI/Client7z/x64"
  "CPP/7zip/UI/Console/x64"
  "CPP/7zip/UI/Console/_o"
  "CPP/7zip/UI/Explorer/x86"
  "CPP/7zip/UI/Explorer/x64"
  "CPP/7zip/UI/Far/x64"
  "CPP/7zip/UI/FileManager/x64"
  "CPP/7zip/UI/GUI/x64"
  "CPP/7zip/UI/GUI/_tmp"
)

set(removed 0)
set(missing 0)

foreach(target IN LISTS TARGETS)
  cmake_path(IS_ABSOLUTE target _is_abs)
  if(_is_abs)
    set(full_path "${target}")
  else()
    set(full_path "${REPO_ROOT}/${target}")
  endif()

  file(TO_NATIVE_PATH "${full_path}" native_path)

  if(EXISTS "${full_path}")
    if(WHATIF)
      message(STATUS "[WhatIf] Removeria: ${native_path}")
    else()
      set(_attempt 1)
      set(_max_attempts 5)
      while(EXISTS "${full_path}" AND NOT _attempt GREATER _max_attempts)
        file(REMOVE_RECURSE "${full_path}")
        if(EXISTS "${full_path}" AND _attempt LESS _max_attempts)
          execute_process(COMMAND "${CMAKE_COMMAND}" -E sleep 1)
        endif()
        math(EXPR _attempt "${_attempt} + 1")
      endwhile()
      if(EXISTS "${full_path}")
        message(FATAL_ERROR "Falha ao remover: ${native_path}")
      endif()
      message(STATUS "Removido: ${native_path}")
      math(EXPR removed "${removed} + 1")
    endif()
  else()
    message(STATUS "Nao encontrado: ${native_path}")
    math(EXPR missing "${missing} + 1")
  endif()
endforeach()

message(STATUS "")
message(STATUS "Concluido. Removidos: ${removed}. Nao encontrados: ${missing}.")
