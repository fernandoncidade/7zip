cmake_minimum_required(VERSION 3.21)

# Refatoracao de .vscode/7zip-installer-task.ps1 para CMake script.
# Uso:
#   cmake -DACTION=build -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=build -DCLEAN_AFTER_BUILD=ON -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=run -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=build-run -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=build-run -DCLEAN_AFTER_BUILD=OFF -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=sync-lang -P cmake/7zip-installer-task.cmake
#   cmake -DACTION=sync-version -P cmake/7zip-installer-task.cmake
#
# -DCLEAN_AFTER_BUILD=ON|OFF: padrao ON para build-run e OFF para build.
# IMPORTANTE: passe sempre -DACTION=... e -DCLEAN_AFTER_BUILD=... ANTES de -P.

if(NOT DEFINED ACTION OR ACTION STREQUAL "")
  set(ACTION "build-run")
endif()

if(NOT ACTION MATCHES "^(build|run|build-run|sync-lang|sync-version)$")
  message(FATAL_ERROR "Acao invalida: '${ACTION}'. Valores permitidos: build, run, build-run, sync-lang, sync-version.")
endif()

if(NOT DEFINED REPO_ROOT OR REPO_ROOT STREQUAL "")
  get_filename_component(REPO_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
else()
  get_filename_component(REPO_ROOT "${REPO_ROOT}" ABSOLUTE)
endif()

if(NOT DEFINED VCVARS64 OR VCVARS64 STREQUAL "")
  set(VCVARS64 "C:/Program Files/Microsoft Visual Studio/18/Community/VC/Auxiliary/Build/vcvars64.bat")
endif()

if(NOT DEFINED VCVARS_AMD64_X86 OR VCVARS_AMD64_X86 STREQUAL "")
  set(VCVARS_AMD64_X86 "C:/Program Files/Microsoft Visual Studio/18/Community/VC/Auxiliary/Build/vcvarsamd64_x86.bat")
endif()

if(NOT DEFINED FORK_VERSION_FILE OR FORK_VERSION_FILE STREQUAL "")
  set(FORK_VERSION_FILE "${CMAKE_CURRENT_LIST_DIR}/fork-version.cmake")
endif()

if(NOT DEFINED CLEAN_SCRIPT OR CLEAN_SCRIPT STREQUAL "")
  set(CLEAN_SCRIPT "${CMAKE_CURRENT_LIST_DIR}/limpar_arquivos_regenerados.cmake")
else()
  get_filename_component(CLEAN_SCRIPT "${CLEAN_SCRIPT}" ABSOLUTE)
endif()

if(NOT DEFINED CLEAN_AFTER_BUILD OR CLEAN_AFTER_BUILD STREQUAL "")
  if(ACTION STREQUAL "build-run")
    set(CLEAN_AFTER_BUILD ON)
  else()
    set(CLEAN_AFTER_BUILD OFF)
  endif()
endif()

if(NOT EXISTS "${FORK_VERSION_FILE}")
  file(TO_NATIVE_PATH "${FORK_VERSION_FILE}" _native_ver_file)
  message(FATAL_ERROR "Arquivo de versao do fork nao encontrado: ${_native_ver_file}")
endif()

include("${FORK_VERSION_FILE}")

if(NOT DEFINED FORK_DATE OR FORK_DATE STREQUAL "")
  message(FATAL_ERROR "FORK_DATE nao definido em ${FORK_VERSION_FILE}")
endif()
if(NOT DEFINED FORK_AUTHOR OR FORK_AUTHOR STREQUAL "")
  message(FATAL_ERROR "FORK_AUTHOR nao definido em ${FORK_VERSION_FILE}")
endif()
if(NOT DEFINED FORK_COPYRIGHT OR FORK_COPYRIGHT STREQUAL "")
  message(FATAL_ERROR "FORK_COPYRIGHT nao definido em ${FORK_VERSION_FILE}")
endif()

function(parse_fork_version raw_ver)
  string(STRIP "${raw_ver}" _clean)
  string(REGEX REPLACE "^[vV]" "" _numbers "${_clean}")

  if(NOT _numbers MATCHES "^([0-9]+)\\.([0-9]+)\\.([0-9]+)(\\.([0-9]+))?$")
    message(FATAL_ERROR "Versao do fork invalida: '${raw_ver}'. Use o formato vAAAA.M.D.R ou AAAA.M.D.R.")
  endif()

  set(_major "${CMAKE_MATCH_1}")
  set(_minor "${CMAKE_MATCH_2}")
  set(_build "${CMAKE_MATCH_3}")
  set(_rev "${CMAKE_MATCH_5}")
  if(_rev STREQUAL "")
    set(_rev "0")
    set(_numbers "${_major}.${_minor}.${_build}.0")
  endif()

  foreach(_part_name IN ITEMS "major" "minor" "build" "rev")
    set(_part_val "${_${_part_name}}")
    if(_part_val GREATER 65535)
      message(FATAL_ERROR "Componente '${_part_name}' (${_part_val}) da versao '${raw_ver}' excede o limite de 16 bits (65535) do rc.exe.")
    endif()
  endforeach()

  set(FORK_VER_MAJOR "${_major}" PARENT_SCOPE)
  set(FORK_VER_MINOR "${_minor}" PARENT_SCOPE)
  set(FORK_VER_BUILD "${_build}" PARENT_SCOPE)
  set(FORK_VER_REV "${_rev}" PARENT_SCOPE)
  set(FORK_VERSION_NUMBERS "${_numbers}" PARENT_SCOPE)
  set(FORK_VERSION_TAG "v${_numbers}" PARENT_SCOPE)
endfunction()

if(DEFINED RELEASE_BUILD AND NOT RELEASE_BUILD STREQUAL "")
  set(_raw_fork_version "${RELEASE_BUILD}")
else()
  if(NOT DEFINED FORK_VERSION OR FORK_VERSION STREQUAL "")
    message(FATAL_ERROR "FORK_VERSION nao definido em ${FORK_VERSION_FILE}")
  endif()
  set(_raw_fork_version "${FORK_VERSION}")
endif()

parse_fork_version("${_raw_fork_version}")
set(RELEASE_BUILD "${FORK_VERSION_NUMBERS}")
set(FORK_VERSION_HEADER "${REPO_ROOT}/C/ForkVersion.h")

if(NOT DEFINED DIST_ROOT OR DIST_ROOT STREQUAL "")
  set(DIST_ROOT "D:/MISCELANEAS/VSCode/7zip/dist")
endif()

set(WORK_ROOT "${DIST_ROOT}/installer-full")
set(STAGE_DIR "${WORK_ROOT}/stage")
set(INSTALLER_ASSETS_DIR "${REPO_ROOT}/InstallerAssets")
set(REPO_DOCS_DIR "${REPO_ROOT}/DOC")
set(REPO_LANG_DIR "${REPO_ROOT}/Lang")
set(PAYLOAD_ARCHIVE "${WORK_ROOT}/payload.7z")
set(OUT_DIR "${DIST_ROOT}")
set(OUTPUT_INSTALLER "${OUT_DIR}/7z${RELEASE_BUILD}-x64.exe")

set(BUILT_ARTIFACT_NAMES
  "7z.exe"
  "7zG.exe"
  "7zFM.exe"
  "7z.dll"
  "7z.sfx"
  "7zCon.sfx"
  "7-zip.dll"
  "7-zip32.dll"
  "Uninstall.exe"
)

set(BUILT_ARTIFACT_SOURCES
  "${REPO_ROOT}/CPP/7zip/UI/Console/x64/7z.exe"
  "${REPO_ROOT}/CPP/7zip/UI/GUI/x64/7zG.exe"
  "${REPO_ROOT}/CPP/7zip/UI/FileManager/x64/7zFM.exe"
  "${REPO_ROOT}/CPP/7zip/Bundles/Format7zF/x64/7z.dll"
  "${REPO_ROOT}/CPP/7zip/Bundles/SFXWin/x64/7z.sfx"
  "${REPO_ROOT}/CPP/7zip/Bundles/SFXCon/x64/7zCon.sfx"
  "${REPO_ROOT}/CPP/7zip/UI/Explorer/x64/7-zip.dll"
  "${REPO_ROOT}/CPP/7zip/UI/Explorer/x86/7-zip.dll"
  "${REPO_ROOT}/C/Util/7zipUninstall/x64/7zipUninstall.exe"
)

set(STATIC_ARTIFACT_NAMES
  "7-zip.chm"
  "History.txt"
  "descript.ion"
  "License.txt"
  "readme.txt"
)

set(STATIC_ARTIFACT_SOURCES
  "${INSTALLER_ASSETS_DIR}/7-zip.chm"
  "${INSTALLER_ASSETS_DIR}/History.txt"
  "${INSTALLER_ASSETS_DIR}/descript.ion"
  "${REPO_DOCS_DIR}/License.txt"
  "${REPO_DOCS_DIR}/readme.txt"
)

set(INSTALLER_STUB_PATH "${REPO_ROOT}/C/Util/7zipInstall/x64/7zipInstall.exe")

string(ASCII 13 _Z7_CR)

function(assert_path_exists target_path label)
  if(NOT EXISTS "${target_path}")
    file(TO_NATIVE_PATH "${target_path}" _native)
    message(FATAL_ERROR "${label} nao encontrado: ${_native}")
  endif()
endfunction()

function(invoke_nmake_build label working_dir vcvars_path nmake_args)
  assert_path_exists("${working_dir}" "${label}")
  assert_path_exists("${vcvars_path}" "vcvars")

  message(STATUS "[7zip Installer] Compilando ${label}...")

  file(MAKE_DIRECTORY "${WORK_ROOT}")
  file(TO_NATIVE_PATH "${working_dir}" _native_dir)
  file(TO_NATIVE_PATH "${vcvars_path}" _native_vcvars)

  set(_temp_bat "${WORK_ROOT}/_nmake_step.cmd")
  file(TO_NATIVE_PATH "${_temp_bat}" _native_bat)

  file(WRITE "${_temp_bat}"
    "@echo off\n"
    "cd /d \"${_native_dir}\"\n"
    "if errorlevel 1 exit /b %errorlevel%\n"
    "call \"${_native_vcvars}\" >nul\n"
    "if errorlevel 1 exit /b %errorlevel%\n"
    "${nmake_args}\n"
  )

  execute_process(
    COMMAND cmd.exe /d /c "${_native_bat}"
    RESULT_VARIABLE _rc
  )

  file(REMOVE "${_temp_bat}")

  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao compilar ${label} (exit code ${_rc}).")
  endif()
endfunction()

function(resolve_seven_zip_path out_var)
  set(_candidates "")
  if(DEFINED ENV{ProgramFiles} AND NOT "$ENV{ProgramFiles}" STREQUAL "")
    list(APPEND _candidates "$ENV{ProgramFiles}/7-Zip/7z.exe")
  endif()
  if(DEFINED ENV{ProgramFiles\(x86\)} AND NOT "$ENV{ProgramFiles\(x86\)}" STREQUAL "")
    list(APPEND _candidates "$ENV{ProgramFiles\(x86\)}/7-Zip/7z.exe")
  endif()

  foreach(_candidate IN LISTS _candidates)
    if(EXISTS "${_candidate}")
      file(TO_NATIVE_PATH "${_candidate}" _native_cand)
      message(STATUS "[7zip Installer] Usando 7-Zip do sistema: ${_native_cand}")
      set(${out_var} "${_candidate}" PARENT_SCOPE)
      return()
    endif()
  endforeach()

  set(_built_exe "${REPO_ROOT}/CPP/7zip/UI/Console/x64/7z.exe")
  set(_built_dll "${REPO_ROOT}/CPP/7zip/UI/Console/x64/7z.dll")
  set(_format_dll "${REPO_ROOT}/CPP/7zip/Bundles/Format7zF/x64/7z.dll")

  assert_path_exists("${_built_exe}" "7z.exe")
  assert_path_exists("${_format_dll}" "7z.dll (Format7zF)")

  if(NOT EXISTS "${_built_dll}")
    message(STATUS "[7zip Installer] Copiando 7z.dll para acompanhar o 7z.exe compilado...")
    file(COPY_FILE "${_format_dll}" "${_built_dll}")
  endif()

  set(${out_var} "${_built_exe}" PARENT_SCOPE)
endfunction()

function(build_installer_artifacts)
  invoke_nmake_build("Console x64" "${REPO_ROOT}/CPP/7zip/UI/Console" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("GUI x64" "${REPO_ROOT}/CPP/7zip/UI/GUI" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("File Manager x64" "${REPO_ROOT}/CPP/7zip/Bundles/Fm" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("Format7zF x64" "${REPO_ROOT}/CPP/7zip/Bundles/Format7zF" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("SFXWin x64" "${REPO_ROOT}/CPP/7zip/Bundles/SFXWin" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("SFXCon x64" "${REPO_ROOT}/CPP/7zip/Bundles/SFXCon" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("Explorer x64" "${REPO_ROOT}/CPP/7zip/UI/Explorer" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("Explorer x86" "${REPO_ROOT}/CPP/7zip/UI/Explorer" "${VCVARS_AMD64_X86}" "nmake /nologo")
  invoke_nmake_build("Uninstall x64" "${REPO_ROOT}/C/Util/7zipUninstall" "${VCVARS64}" "nmake /nologo")
  invoke_nmake_build("Installer Stub x64" "${REPO_ROOT}/C/Util/7zipInstall" "${VCVARS64}" "nmake /nologo Z7_64BIT_INSTALLER=1")

  list(LENGTH BUILT_ARTIFACT_NAMES _count)
  math(EXPR _last "${_count} - 1")
  foreach(_i RANGE 0 ${_last})
    list(GET BUILT_ARTIFACT_NAMES ${_i} _name)
    list(GET BUILT_ARTIFACT_SOURCES ${_i} _src)
    assert_path_exists("${_src}" "${_name}")
  endforeach()

  assert_path_exists("${INSTALLER_STUB_PATH}" "7zipInstall.exe")
endfunction()

function(copy_dir_clean src dst)
  if(EXISTS "${dst}")
    file(REMOVE_RECURSE "${dst}")
  endif()
  file(MAKE_DIRECTORY "${dst}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E copy_directory "${src}" "${dst}"
    RESULT_VARIABLE _rc
  )
  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao copiar diretorio de '${src}' para '${dst}' (exit code ${_rc}).")
  endif()
endfunction()

function(prepare_stage_directory)
  assert_path_exists("${INSTALLER_ASSETS_DIR}" "Assets do instalador")
  assert_path_exists("${REPO_LANG_DIR}/en.ttt" "Lang\\en.ttt")

  if(EXISTS "${STAGE_DIR}")
    file(REMOVE_RECURSE "${STAGE_DIR}")
  endif()
  file(MAKE_DIRECTORY "${STAGE_DIR}")

  list(LENGTH STATIC_ARTIFACT_NAMES _count)
  math(EXPR _last "${_count} - 1")
  foreach(_i RANGE 0 ${_last})
    list(GET STATIC_ARTIFACT_NAMES ${_i} _name)
    list(GET STATIC_ARTIFACT_SOURCES ${_i} _src)
    assert_path_exists("${_src}" "${_name}")
    file(COPY_FILE "${_src}" "${STAGE_DIR}/${_name}")
  endforeach()

  copy_dir_clean("${REPO_LANG_DIR}" "${STAGE_DIR}/Lang")
endfunction()

function(sync_staged_lang_from_repo)
  assert_path_exists("${REPO_LANG_DIR}/en.ttt" "Lang\\en.ttt")
  copy_dir_clean("${REPO_LANG_DIR}" "${STAGE_DIR}/Lang")
endfunction()

function(sync_local_file_manager_lang_from_repo)
  assert_path_exists("${REPO_LANG_DIR}/en.ttt" "Lang\\en.ttt")
  set(_lang_targets
    "${REPO_ROOT}/CPP/7zip/Bundles/Fm/x64/Lang"
    "${REPO_ROOT}/CPP/7zip/UI/FileManager/x64/Lang"
  )
  foreach(_target IN LISTS _lang_targets)
    copy_dir_clean("${REPO_LANG_DIR}" "${_target}")
  endforeach()
endfunction()

# ---- Manipulacao segura de arquivos Lang/ (preserva UTF-8 sem BOM, CRLF, ';', '\' e linhas vazias) ----

function(encode_lang_text input out_var)
  set(_tmp "${input}")
  string(REPLACE "\\" "__Z7_BSLASH__" _tmp "${_tmp}")
  string(REPLACE ";" "__Z7_SEMI__" _tmp "${_tmp}")
  set(${out_var} "${_tmp}" PARENT_SCOPE)
endfunction()

function(decode_lang_text input out_var)
  set(_tmp "${input}")
  string(REPLACE "__Z7_SEMI__" ";" _tmp "${_tmp}")
  string(REPLACE "__Z7_BSLASH__" "\\" _tmp "${_tmp}")
  set(${out_var} "${_tmp}" PARENT_SCOPE)
endfunction()

function(read_lang_lines lang_file out_lines out_raw)
  file(READ "${lang_file}" _raw)
  set(${out_raw} "${_raw}" PARENT_SCOPE)

  string(REPLACE "${_Z7_CR}\n" "\n" _norm "${_raw}")
  string(LENGTH "${_norm}" _norm_len)
  if(_norm_len GREATER 0)
    math(EXPR _last_pos "${_norm_len} - 1")
    string(SUBSTRING "${_norm}" ${_last_pos} 1 _last_ch)
    if(_last_ch STREQUAL "\n")
      string(SUBSTRING "${_norm}" 0 ${_last_pos} _norm)
    endif()
  endif()

  encode_lang_text("${_norm}" _encoded)
  string(REPLACE "\n" "\nL:" _prefixed "L:${_encoded}")
  string(REPLACE "\n" ";" _lines "${_prefixed}")
  set(${out_lines} "${_lines}" PARENT_SCOPE)
endfunction()

function(write_lang_lines lang_file lines orig_raw)
  # No Windows, file(READ) normaliza CRLF->LF e file(WRITE) grava LF->CRLF sem BOM.
  list(JOIN lines "\n" _out)
  set(_out "${_out}\n")
  string(REGEX REPLACE "(^|\n)L:" "\\1" _out "${_out}")
  decode_lang_text("${_out}" _out)

  if(NOT _out STREQUAL "${orig_raw}")
    file(WRITE "${lang_file}" "${_out}")
  endif()
endfunction()

function(strip_line_prefix line out_var)
  string(LENGTH "${line}" _len)
  if(_len LESS 2)
    set(${out_var} "" PARENT_SCOPE)
    return()
  endif()
  string(SUBSTRING "${line}" 2 -1 _val)
  set(${out_var} "${_val}" PARENT_SCOPE)
endfunction()

function(is_uint32 text out_bool)
  string(STRIP "${text}" _s)
  if(_s MATCHES "^[0-9]+$")
    string(LENGTH "${_s}" _len)
    if(_len LESS 10)
      set(${out_bool} TRUE PARENT_SCOPE)
      return()
    elseif(_len EQUAL 10)
      if(NOT _s STRGREATER "4294967295")
        set(${out_bool} TRUE PARENT_SCOPE)
        return()
      endif()
    endif()
  endif()
  set(${out_bool} FALSE PARENT_SCOPE)
endfunction()

function(ensure_lang_entry lang_file id value insert_before_id)
  if(NOT EXISTS "${lang_file}")
    return()
  endif()

  read_lang_lines("${lang_file}" _lines _orig_raw)
  encode_lang_text("${value}" _enc_value)

  # Remove ocorrencia existente do ID e a linha de valor seguinte
  list(LENGTH _lines _count)
  set(_i 0)
  while(_i LESS _count)
    list(GET _lines ${_i} _entry)
    strip_line_prefix("${_entry}" _raw_line)
    string(STRIP "${_raw_line}" _trimmed)
    if(_trimmed STREQUAL "${id}")
      list(REMOVE_AT _lines ${_i})
      list(LENGTH _lines _count)
      if(_i LESS _count)
        list(REMOVE_AT _lines ${_i})
      endif()
      break()
    endif()
    math(EXPR _i "${_i} + 1")
  endwhile()

  set(_insert_index -1)
  list(LENGTH _lines _count)

  if(NOT insert_before_id STREQUAL "")
    set(_i 0)
    while(_i LESS _count)
      list(GET _lines ${_i} _entry)
      strip_line_prefix("${_entry}" _raw_line)
      string(STRIP "${_raw_line}" _trimmed)
      if(_trimmed STREQUAL "${insert_before_id}")
        set(_insert_index ${_i})
        break()
      endif()
      math(EXPR _i "${_i} + 1")
    endwhile()
  endif()

  if(_insert_index LESS 0)
    is_uint32("${id}" _id_is_uint)
    if(_id_is_uint)
      set(_i 0)
      while(_i LESS _count)
        list(GET _lines ${_i} _entry)
        strip_line_prefix("${_entry}" _raw_line)
        string(STRIP "${_raw_line}" _trimmed)
        is_uint32("${_trimmed}" _cur_is_uint)
        if(_cur_is_uint)
          if(_trimmed GREATER "${id}")
            set(_insert_index ${_i})
            break()
          endif()
        endif()
        math(EXPR _i "${_i} + 1")
      endwhile()
    endif()
  endif()

  if(_insert_index LESS 0)
    list(APPEND _lines "L:${id}" "L:${_enc_value}")
  else()
    list(INSERT _lines ${_insert_index} "L:${id}" "L:${_enc_value}")
  endif()

  write_lang_lines("${lang_file}" "${_lines}" "${_orig_raw}")
endfunction()

function(normalize_about_lang_entries)
  assert_path_exists("${REPO_LANG_DIR}" "Diretorio de idiomas")

  set(_default_note "This version refers to a fork, customized to meet the needs of the developer below.")
  set(_default_repo "Repository: https://github.com/fernandoncidade/7zip/tree/simultaneous_multiple_packaging?tab=readme-ov-file")
  encode_lang_text("${_default_note}" _enc_default_note)
  encode_lang_text("${_default_repo}" _enc_default_repo)

  file(GLOB _lang_files LIST_DIRECTORIES false "${REPO_LANG_DIR}/*")
  list(SORT _lang_files)

  foreach(_lang_file IN LISTS _lang_files)
    read_lang_lines("${_lang_file}" _lines _orig_raw)
    list(LENGTH _lines _count)

    list(FIND _lines "L:2900" _about_index)
    math(EXPR _min_needed "${_about_index} + 2")
    if(_about_index LESS 0 OR NOT _min_needed LESS _count)
      continue()
    endif()

    math(EXPR _title_idx "${_about_index} + 1")
    math(EXPR _free_idx "${_about_index} + 2")
    list(GET _lines ${_title_idx} _title)
    list(GET _lines ${_free_idx} _free)
    set(_note "")
    set(_repo "")
    set(_has_note FALSE)
    set(_has_repo FALSE)

    list(FIND _lines "L:2902" _exp_note_idx)
    if(NOT _exp_note_idx LESS 0)
      math(EXPR _exp_note_val_idx "${_exp_note_idx} + 1")
      if(_exp_note_val_idx LESS _count)
        list(GET _lines ${_exp_note_val_idx} _note)
        set(_has_note TRUE)
      endif()
    endif()

    list(FIND _lines "L:2903" _exp_repo_idx)
    if(NOT _exp_repo_idx LESS 0)
      math(EXPR _exp_repo_val_idx "${_exp_repo_idx} + 1")
      if(_exp_repo_val_idx LESS _count)
        list(GET _lines ${_exp_repo_val_idx} _repo)
        set(_has_repo TRUE)
      endif()
    endif()

    strip_line_prefix("${_note}" _note_raw)
    string(STRIP "${_note_raw}" _note_trim)
    if(_note_trim STREQUAL "")
      set(_has_note FALSE)
      math(EXPR _cand_idx "${_about_index} + 3")
      if(_cand_idx LESS _count)
        list(GET _lines ${_cand_idx} _cand)
        strip_line_prefix("${_cand}" _cand_raw)
        is_uint32("${_cand_raw}" _cand_is_uint)
        if(NOT _cand_is_uint)
          set(_note "${_cand}")
          string(STRIP "${_cand_raw}" _note_trim)
          if(NOT _note_trim STREQUAL "")
            set(_has_note TRUE)
          endif()
        endif()
      endif()
    endif()

    strip_line_prefix("${_repo}" _repo_raw)
    string(STRIP "${_repo_raw}" _repo_trim)
    if(_repo_trim STREQUAL "")
      set(_has_repo FALSE)
      math(EXPR _cand_idx "${_about_index} + 4")
      if(_cand_idx LESS _count)
        list(GET _lines ${_cand_idx} _cand)
        strip_line_prefix("${_cand}" _cand_raw)
        is_uint32("${_cand_raw}" _cand_is_uint)
        if(NOT _cand_is_uint)
          set(_repo "${_cand}")
          string(STRIP "${_cand_raw}" _repo_trim)
          if(NOT _repo_trim STREQUAL "")
            set(_has_repo TRUE)
          endif()
        endif()
      endif()
    endif()

    if(NOT _has_note)
      set(_note "L:${_enc_default_note}")
    endif()

    if(NOT _has_repo)
      set(_repo "L:${_enc_default_repo}")
    endif()

    foreach(_rm_id IN ITEMS "2903" "2902")
      while(TRUE)
        list(FIND _lines "L:${_rm_id}" _idx)
        if(_idx LESS 0)
          break()
        endif()
        list(REMOVE_AT _lines ${_idx})
        list(LENGTH _lines _count)
        if(_idx LESS _count)
          list(REMOVE_AT _lines ${_idx})
        endif()
      endwhile()
    endforeach()

    list(FIND _lines "L:2900" _about_index)
    if(_about_index LESS 0)
      continue()
    endif()

    list(LENGTH _lines _count)
    set(_next_id_index ${_count})
    math(EXPR _i "${_about_index} + 1")
    while(_i LESS _count)
      list(GET _lines ${_i} _entry)
      strip_line_prefix("${_entry}" _raw_line)
      is_uint32("${_raw_line}" _is_uint)
      if(_is_uint)
        set(_next_id_index ${_i})
        break()
      endif()
      math(EXPR _i "${_i} + 1")
    endwhile()

    math(EXPR _rm_start "${_about_index} + 1")
    math(EXPR _rm_end "${_next_id_index} - 1")
    if(NOT _rm_end LESS _rm_start)
      foreach(_j RANGE ${_rm_end} ${_rm_start} -1)
        list(REMOVE_AT _lines ${_j})
      endforeach()
    endif()

    list(INSERT _lines ${_rm_start} "${_title}" "${_free}" "${_note}" "${_repo}")

    write_lang_lines("${_lang_file}" "${_lines}" "${_orig_raw}")
  endforeach()
endfunction()

function(sync_custom_lang_entries)
  assert_path_exists("${REPO_LANG_DIR}" "Diretorio de idiomas")
  assert_path_exists("${REPO_LANG_DIR}/en.ttt" "Lang\\en.ttt")

  # ID 4021: "&Count:" / "&Quantidade:" (93 idiomas)
  ensure_lang_entry("${REPO_LANG_DIR}/af.txt" "4021" "&Aantal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/an.txt" "4021" "&Cantidat:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ar.txt" "4021" "&العدد:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ast.txt" "4021" "&Cantidá:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/az.txt" "4021" "&Say:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ba.txt" "4021" "&Һаны:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/be.txt" "4021" "&Колькасць:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/bg.txt" "4021" "&Брой:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/bn.txt" "4021" "&সংখ্যা:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/br.txt" "4021" "&Niver:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ca.txt" "4021" "&Quantitat:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/co.txt" "4021" "&Quantità:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/cs.txt" "4021" "&Počet:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/cy.txt" "4021" "&Nifer:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/da.txt" "4021" "&Antal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/de.txt" "4021" "&Anzahl:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/el.txt" "4021" "&Πλήθος:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/en.ttt" "4021" "&Count:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/eo.txt" "4021" "&Nombro:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/es.txt" "4021" "&Cantidad:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/et.txt" "4021" "&Arv:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/eu.txt" "4021" "&Kopurua:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ext.txt" "4021" "&Cantidá:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fa.txt" "4021" "&تعداد:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fi.txt" "4021" "&Määrä:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fr.txt" "4021" "&Nombre:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fur.txt" "4021" "&Numar:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fy.txt" "4021" "&Tal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ga.txt" "4021" "&Líon:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/gl.txt" "4021" "&Cantidade:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/gu.txt" "4021" "&ગણતરી:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/he.txt" "4021" "&כמות:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/hi.txt" "4021" "&संख्या:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/hr.txt" "4021" "&Broj:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/hu.txt" "4021" "&Darab:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/hy.txt" "4021" "&Քանակ:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/id.txt" "4021" "&Jumlah:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/io.txt" "4021" "&Nombro:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/is.txt" "4021" "&Fjöldi:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/it.txt" "4021" "&Conteggio:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ja.txt" "4021" "&数:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ka.txt" "4021" "&რაოდენობა:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/kaa.txt" "4021" "&Sani:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/kab.txt" "4021" "&Amḍan:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/kk.txt" "4021" "&Саны:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ko.txt" "4021" "&개수:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ku-ckb.txt" "4021" "&ژمارە:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ku.txt" "4021" "&Hejmar:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ky.txt" "4021" "&Саны:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/lij.txt" "4021" "&Nùmero:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/lt.txt" "4021" "&Kiekis:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/lv.txt" "4021" "&Skaits:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/mk.txt" "4021" "&Број:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/mn.txt" "4021" "&Тоо:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/mng.txt" "4021" "&Тоо:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/mng2.txt" "4021" "&Тоо:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/mr.txt" "4021" "&संख्या:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ms.txt" "4021" "&Jumlah:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/nb.txt" "4021" "&Antall:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ne.txt" "4021" "&संख्या:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/nl.txt" "4021" "&Aantal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/nn.txt" "4021" "&Tal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pa-in.txt" "4021" "&ਗਿਣਤੀ:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pl.txt" "4021" "&Liczba:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ps.txt" "4021" "&شمېر:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pt-br.txt" "4021" "&Quantidade:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pt.txt" "4021" "&Quantidade:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ro.txt" "4021" "&Număr:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ru.txt" "4021" "&Количество:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sa.txt" "4021" "&संख्या:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/si.txt" "4021" "&ගණන:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sk.txt" "4021" "&Počet:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sl.txt" "4021" "&Število:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sq.txt" "4021" "&Numër:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sr-spc.txt" "4021" "&Број:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sr-spl.txt" "4021" "&Broj:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sv.txt" "4021" "&Antal:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/sw.txt" "4021" "&Idadi:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ta.txt" "4021" "&எண்ணிக்கை:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/tg.txt" "4021" "&Шумора:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/th.txt" "4021" "&จำนวน:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/tk.txt" "4021" "&Sany:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/tr.txt" "4021" "&Sayı:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/tt.txt" "4021" "&Саны:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ug.txt" "4021" "&سانى:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/uk.txt" "4021" "&Кількість:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/uz-cyrl.txt" "4021" "&Сони:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/uz.txt" "4021" "&Soni:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/va.txt" "4021" "&Quantitat:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/vi.txt" "4021" "&Số lượng:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/yo.txt" "4021" "&Iye:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/zh-cn.txt" "4021" "&数量:" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/zh-tw.txt" "4021" "&數量:" "4040")

  # ID 4022: "Separate archive per item" (12 idiomas)
  ensure_lang_entry("${REPO_LANG_DIR}/en.ttt" "4022" "Separate archive per item" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pt-br.txt" "4022" "Arquivo separado por item" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/pt.txt" "4022" "Arquivo separado por item" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/es.txt" "4022" "Archivo separado por elemento" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/fr.txt" "4022" "Archive séparée par élément" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/de.txt" "4022" "Separates Archiv pro Element" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/it.txt" "4022" "Archivio separato per elemento" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ja.txt" "4022" "項目ごとに別書庫を作成" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ko.txt" "4022" "항목별로 별도 압축 파일 생성" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/ru.txt" "4022" "Отдельный архив для каждого элемента" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/zh-cn.txt" "4022" "每个项目单独压缩" "4040")
  ensure_lang_entry("${REPO_LANG_DIR}/zh-tw.txt" "4022" "每個項目單獨壓縮" "4040")
endfunction()

function(update_staged_artifacts)
  list(LENGTH BUILT_ARTIFACT_NAMES _count)
  math(EXPR _last "${_count} - 1")
  foreach(_i RANGE 0 ${_last})
    list(GET BUILT_ARTIFACT_NAMES ${_i} _name)
    list(GET BUILT_ARTIFACT_SOURCES ${_i} _src)
    message(STATUS "[7zip Installer] Substituindo ${_name}...")
    file(COPY_FILE "${_src}" "${STAGE_DIR}/${_name}")
  endforeach()
endfunction()

function(new_payload_archive seven_zip_path)
  if(EXISTS "${PAYLOAD_ARCHIVE}")
    file(REMOVE "${PAYLOAD_ARCHIVE}")
  endif()

  file(GLOB _stage_items RELATIVE "${STAGE_DIR}" "${STAGE_DIR}/*")
  list(LENGTH _stage_items _item_count)
  if(_item_count EQUAL 0)
    file(TO_NATIVE_PATH "${STAGE_DIR}" _native_stage)
    message(FATAL_ERROR "Diretorio de stage vazio: ${_native_stage}")
  endif()

  message(STATUS "[7zip Installer] Reempacotando payload...")
  file(TO_NATIVE_PATH "${PAYLOAD_ARCHIVE}" _native_payload)
  execute_process(
    COMMAND "${seven_zip_path}" a "-t7z" "-mx=9" "-m0=LZMA" "-ms=on" "-y" "${_native_payload}" ${_stage_items}
    WORKING_DIRECTORY "${STAGE_DIR}"
    RESULT_VARIABLE _rc
  )
  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao gerar payload.7z (exit code ${_rc}).")
  endif()

  assert_path_exists("${PAYLOAD_ARCHIVE}" "payload.7z")
endfunction()

function(new_installer_binary)
  assert_path_exists("${INSTALLER_STUB_PATH}" "7zipInstall.exe")
  assert_path_exists("${PAYLOAD_ARCHIVE}" "payload.7z")

  file(MAKE_DIRECTORY "${OUT_DIR}")
  if(EXISTS "${OUTPUT_INSTALLER}")
    file(REMOVE "${OUTPUT_INSTALLER}")
  endif()

  message(STATUS "[7zip Installer] Gerando instalador final...")
  file(MAKE_DIRECTORY "${WORK_ROOT}")
  file(TO_NATIVE_PATH "${INSTALLER_STUB_PATH}" _native_stub)
  file(TO_NATIVE_PATH "${PAYLOAD_ARCHIVE}" _native_payload)
  file(TO_NATIVE_PATH "${OUTPUT_INSTALLER}" _native_output)

  set(_temp_bat "${WORK_ROOT}/_concat_installer.cmd")
  file(TO_NATIVE_PATH "${_temp_bat}" _native_bat)

  file(WRITE "${_temp_bat}"
    "@echo off\n"
    "copy /b \"${_native_stub}\" + \"${_native_payload}\" \"${_native_output}\" >nul\n"
  )

  execute_process(
    COMMAND cmd.exe /d /c "${_native_bat}"
    RESULT_VARIABLE _rc
  )

  file(REMOVE "${_temp_bat}")

  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao gerar instalador final (exit code ${_rc}).")
  endif()

  assert_path_exists("${OUTPUT_INSTALLER}" "Instalador final")
endfunction()

function(validate_installer_binary seven_zip_path)
  assert_path_exists("${OUTPUT_INSTALLER}" "Instalador final")

  message(STATUS "[7zip Installer] Validando instalador...")
  file(TO_NATIVE_PATH "${OUTPUT_INSTALLER}" _native_output)
  execute_process(
    COMMAND "${seven_zip_path}" l "${_native_output}"
    RESULT_VARIABLE _rc
  )
  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao validar instalador (exit code ${_rc}).")
  endif()

  file(SIZE "${OUTPUT_INSTALLER}" _size)
  message(STATUS "[7zip Installer] Binario gerado: ${_native_output}")
  message(STATUS "[7zip Installer] Tamanho: ${_size} bytes")
endfunction()

function(sync_fork_version_header)
  set(_content
    "/* ForkVersion.h - Generated from cmake/fork-version.cmake */\n"
    "#ifndef ZIP7_INC_FORK_VERSION_H\n"
    "#define ZIP7_INC_FORK_VERSION_H\n"
    "\n"
    "#define MY_FORK_VER_MAJOR ${FORK_VER_MAJOR}\n"
    "#define MY_FORK_VER_MINOR ${FORK_VER_MINOR}\n"
    "#define MY_FORK_VER_BUILD ${FORK_VER_BUILD}\n"
    "#define MY_FORK_VER_REV ${FORK_VER_REV}\n"
    "#define MY_FORK_VERSION \"${FORK_VERSION_NUMBERS}\"\n"
    "#define MY_FORK_VERSION_TAG \"${FORK_VERSION_TAG}\"\n"
    "#define MY_FORK_DATE \"${FORK_DATE}\"\n"
    "#define MY_FORK_AUTHOR \"${FORK_AUTHOR}\"\n"
    "#define MY_FORK_COPYRIGHT \"${FORK_COPYRIGHT}\"\n"
    "\n"
    "#endif\n"
  )
  string(CONCAT _new_text ${_content})

  set(_needs_update TRUE)
  if(EXISTS "${FORK_VERSION_HEADER}")
    file(READ "${FORK_VERSION_HEADER}" _old_text)
    if(_old_text STREQUAL "${_new_text}")
      set(_needs_update FALSE)
    endif()
  endif()

  if(_needs_update)
    file(WRITE "${FORK_VERSION_HEADER}" "${_new_text}")
    message(STATUS "[7zip Installer] C/ForkVersion.h atualizado para ${FORK_VERSION_TAG} (${FORK_DATE}).")

    set(_stale_targets
      "${REPO_ROOT}/CPP/7zip/UI/Console/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/UI/GUI/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/Bundles/Fm/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/Bundles/Fm/x64/AboutDialog.obj"
      "${REPO_ROOT}/CPP/7zip/Bundles/Format7zF/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/Bundles/SFXWin/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/Bundles/SFXCon/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/UI/Explorer/x64/resource.res"
      "${REPO_ROOT}/CPP/7zip/UI/Explorer/x86/resource.res"
      "${REPO_ROOT}/C/Util/7zipUninstall/x64/resource.res"
      "${REPO_ROOT}/C/Util/7zipUninstall/x64/7zipUninstall.obj"
      "${REPO_ROOT}/C/Util/7zipInstall/x64/resource.res"
      "${REPO_ROOT}/C/Util/7zipInstall/x64/7zipInstall.obj"
    )
    foreach(_stale IN LISTS _stale_targets)
      if(EXISTS "${_stale}")
        file(REMOVE "${_stale}")
      endif()
    endforeach()
  else()
    message(STATUS "[7zip Installer] C/ForkVersion.h ja esta sincronizado: ${FORK_VERSION_TAG} (${FORK_DATE}).")
  endif()
endfunction()

function(build_installer)
  sync_fork_version_header()
  build_installer_artifacts()

  resolve_seven_zip_path(_seven_zip_path)
  assert_path_exists("${_seven_zip_path}" "7z.exe")

  sync_custom_lang_entries()
  normalize_about_lang_entries()
  sync_local_file_manager_lang_from_repo()
  prepare_stage_directory()
  update_staged_artifacts()
  new_payload_archive("${_seven_zip_path}")
  new_installer_binary()
  validate_installer_binary("${_seven_zip_path}")
endfunction()

function(run_installer)
  assert_path_exists("${OUTPUT_INSTALLER}" "Instalador final")

  file(MAKE_DIRECTORY "${WORK_ROOT}")
  file(TO_NATIVE_PATH "${OUT_DIR}" _native_out_dir)
  file(TO_NATIVE_PATH "${OUTPUT_INSTALLER}" _native_installer)

  set(_temp_bat "${WORK_ROOT}/_run_installer.cmd")
  file(TO_NATIVE_PATH "${_temp_bat}" _native_bat)

  file(WRITE "${_temp_bat}"
    "@echo off\n"
    "start \"\" /D \"${_native_out_dir}\" \"${_native_installer}\"\n"
  )

  execute_process(
    COMMAND cmd.exe /d /c "${_native_bat}"
    RESULT_VARIABLE _rc
  )

  file(REMOVE "${_temp_bat}")

  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao executar instalador (exit code ${_rc}).")
  endif()

  message(STATUS "[7zip Installer] Executando: ${_native_installer}")
endfunction()

function(clean_build_artifacts)
  assert_path_exists("${CLEAN_SCRIPT}" "Script de limpeza")
  message(STATUS "[7zip Installer] Limpando arquivos produzidos durante a compilacao...")

  execute_process(
    COMMAND "${CMAKE_COMMAND}" "-DREPO_ROOT=${REPO_ROOT}" -P "${CLEAN_SCRIPT}"
    RESULT_VARIABLE _rc
  )

  if(NOT _rc EQUAL 0)
    message(FATAL_ERROR "[7zip Installer] Falha ao limpar arquivos produzidos durante a compilacao (exit code ${_rc}).")
  endif()
endfunction()

if(ACTION STREQUAL "build")
  build_installer()
  if(CLEAN_AFTER_BUILD)
    clean_build_artifacts()
  endif()
elseif(ACTION STREQUAL "run")
  run_installer()
elseif(ACTION STREQUAL "sync-version")
  sync_fork_version_header()
elseif(ACTION STREQUAL "sync-lang")
  sync_custom_lang_entries()
  normalize_about_lang_entries()
  sync_local_file_manager_lang_from_repo()
  if(EXISTS "${STAGE_DIR}")
    sync_staged_lang_from_repo()
  endif()
elseif(ACTION STREQUAL "build-run")
  build_installer()
  run_installer()
  if(CLEAN_AFTER_BUILD)
    clean_build_artifacts()
  endif()
endif()
