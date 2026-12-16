; Windows installer: per user, no administrator rights.
; Copies the extension, enables it and, if no shortcuts were customised yet, assigns F3.
; Build with ./build.sh (needs NSIS 3).
Unicode true
!include MUI2.nsh
!include LogicLib.nsh

!define NAME "Violin Fingerboard for MuseScore"
!define URI "musescore://extensions/violin-fingerboard"
!define ENTRY '{"uri":"${URI}","actions":[{"code":"main","exec_point":"manually"}]}'
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ViolinFingerboardMuseScore"
!ifndef VERSION
  !define VERSION "0.0.0"
!endif

Name "${NAME}"
OutFile "..\ViolinFingerboard-Windows-Setup.exe"
RequestExecutionLevel user
SetCompressor /SOLID lzma
InstallDir "$LOCALAPPDATA\MuseScore\MuseScore4\extensions\violin-fingerboard"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "FileDescription" "${NAME} setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "MIT License"

!define MUI_FINISHPAGE_TITLE "$(DONE)"
!define MUI_FINISHPAGE_TEXT "$(HOWTO)"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "PortugueseBR"

LangString DONE ${LANG_ENGLISH} "Violin Fingerboard is installed"
LangString DONE ${LANG_PORTUGUESEBR} "Violin Fingerboard instalado"
LangString HOWTO ${LANG_ENGLISH} "Open a score in MuseScore Studio 4.7 and press F3, or choose Plugins > Violin Fingerboard.$\r$\n$\r$\nDo the same again to close the panel."
LangString HOWTO ${LANG_PORTUGUESEBR} "Abra uma partitura no MuseScore Studio 4.7 e aperte F3, ou escolha Plugins > Violin Fingerboard.$\r$\n$\r$\nFaça o mesmo de novo para fechar o painel."
LangString RUNNING ${LANG_ENGLISH} "MuseScore Studio is open. Save your work, close it, and click Retry."
LangString RUNNING ${LANG_PORTUGUESEBR} "O MuseScore Studio está aberto. Salve seu trabalho, feche-o e clique em Repetir."

!macro WaitClosed
  ${Do}
    nsExec::ExecToStack '"$SYSDIR\tasklist.exe" /NH /FI "IMAGENAME eq MuseScore4.exe"'
    Pop $0
    Pop $1
    StrCpy $2 $1 14 0
    ${If} $2 == "MuseScore4.exe"
      StrCpy $3 1
    ${Else}
      StrCpy $2 $1 14 2      ; the output starts with a line break
      ${If} $2 == "MuseScore4.exe"
        StrCpy $3 1
      ${Else}
        StrCpy $3 0
      ${EndIf}
    ${EndIf}
    ${If} $3 == 1
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION|MB_TOPMOST|MB_SETFOREGROUND "$(RUNNING)" /SD IDCANCEL IDRETRY +2
      Abort
    ${EndIf}
  ${LoopUntil} $3 == 0
!macroend

Function .onInit
  !insertmacro WaitClosed
FunctionEnd
Function un.onInit
  !insertmacro WaitClosed
FunctionEnd

; config.json is a JSON list. Put our entry first and leave the rest of the file byte for byte as it was.
Function EnableExtension
  StrCpy $0 "$LOCALAPPDATA\MuseScore\MuseScore4\extensions\config.json"
  ${IfNot} ${FileExists} "$0"
    FileOpen $1 "$0" w
    FileWrite $1 '[${ENTRY}]'
    FileClose $1
    Return
  ${EndIf}

  ; already listed? compare a sliding window with the name
  StrLen $5 "violin-fingerboard"
  StrCpy $4 ""
  FileOpen $1 "$0" r
  ${Do}
    ClearErrors
    FileReadByte $1 $2
    ${If} ${Errors}
      ${ExitDo}
    ${EndIf}
    IntFmt $3 "%c" $2
    StrCpy $4 "$4$3"
    StrLen $6 $4
    ${If} $6 > $5
      StrCpy $4 $4 "" 1
    ${EndIf}
    ${If} $4 == "violin-fingerboard"
      FileClose $1
      Return
    ${EndIf}
  ${Loop}
  FileClose $1

  FileOpen $1 "$0" r
  FileOpen $7 "$0.new" w
  StrCpy $8 0                ; 0: looking for "[", 1: next visible character, 2: copying
  ${Do}
    ClearErrors
    FileReadByte $1 $2
    ${If} ${Errors}
      ${ExitDo}
    ${EndIf}
    ${If} $8 == 1
    ${AndIf} $2 > 32
      ${If} $2 != 93         ; "]": the list was empty
        FileWrite $7 ","
      ${EndIf}
      StrCpy $8 2
    ${EndIf}
    FileWriteByte $7 $2
    ${If} $8 == 0
    ${AndIf} $2 == 91        ; "["
      FileWrite $7 '${ENTRY}'
      StrCpy $8 1
    ${EndIf}
  ${Loop}
  FileClose $1
  FileClose $7
  ${If} $8 == 2
    CopyFiles /SILENT "$0" "$0.bak"
    Delete "$0"
    Rename "$0.new" "$0"
  ${Else}
    Delete "$0.new"          ; not what we expected: leave it alone, enable by hand
  ${EndIf}
FunctionEnd

Section
  SetShellVarContext current
  ; copies installed by dragging the .mext file would clash with this one
  FindFirst $0 $1 "$LOCALAPPDATA\MuseScore\MuseScore4\extensions\ViolinFingerboard_*"
  ${DoWhile} $1 != ""
    RMDir /r "$LOCALAPPDATA\MuseScore\MuseScore4\extensions\$1"
    FindNext $0 $1
  ${Loop}
  FindClose $0

  RMDir /r "$INSTDIR"
  SetOutPath "$INSTDIR"
  File /r "..\extension\*.*"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  Call EnableExtension

  StrCpy $0 "$LOCALAPPDATA\MuseScore\MuseScore4\shortcuts.xml"
  ${IfNot} ${FileExists} "$0"
    FileOpen $1 "$0" w
    FileWrite $1 '<?xml version="1.0" encoding="UTF-8"?>$\r$\n<Shortcuts>$\r$\n  <SC>$\r$\n    <key>action://extensions/violin-fingerboard?action=main</key>$\r$\n    <seq>F3</seq>$\r$\n  </SC>$\r$\n</Shortcuts>$\r$\n'
    FileClose $1
  ${EndIf}

  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "rodrigobr0012"
  WriteRegStr HKCU "${UNKEY}" "URLInfoAbout" "https://github.com/rodrigobr0012/musescore-violin-fingerboard"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  RMDir /r "$LOCALAPPDATA\MuseScore\MuseScore4\extensions\violin-fingerboard"
  DeleteRegKey HKCU "${UNKEY}"
SectionEnd
