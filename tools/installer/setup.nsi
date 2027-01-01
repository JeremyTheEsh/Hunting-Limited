; The installer for new players. Made by:  python tools/hl.py installer
; which passes in VER (the version), OUT (where to put it), and the full address of each file that isn't in this folder:
; PROGRAM, BASE, UPDATE and CREDITS. (Full addresses because the Windows NSIS can't find a file if / and \ are mixed)
Unicode true
!include MUI2.nsh
!include x64.nsh
!include WinVer.nsh
!include LogicLib.nsh
!define APP "Hunting Limited"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\HuntingLimited"
!define SEASON "$APPDATA\Godot\app_userdata\Whitetail - Evening Sit"
Name "${APP}"
OutFile "${OUT}"
; the updater swaps a file beside the game, so it has to live in the person's own folder, where no administrator is needed
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\Hunting Limited"
InstallDirRegKey HKCU "${KEY}" "InstallLocation"
SetCompressor /SOLID lzma
; 64 packs a touch smaller, but the Windows NSIS runs out of memory with it
SetCompressorDictSize 32
ManifestDPIAware true
BrandingText "Hunting Limited ${VER}"
; Windows wants four numbers here, and a version may have two or three
!searchparse /noerrors "${VER}.0.0" "" V1 "." V2 "." V3 "." V4
VIProductVersion "${V1}.${V2}.${V3}.0"
VIAddVersionKey ProductName "${APP}"
VIAddVersionKey FileDescription "${APP} Setup"
VIAddVersionKey FileVersion "${VER}"
VIAddVersionKey ProductVersion "${VER}"
VIAddVersionKey LegalCopyright "See CREDITS.txt"
!define MUI_ICON "game.ico"
!define MUI_UNICON "game.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "side.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "head.bmp"
!define MUI_HEADERIMAGE_RIGHT
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Hunting Limited"
!define MUI_WELCOMEPAGE_TEXT "A quiet, slow whitetail bowhunting game.$\r$\n$\r$\nIt needs Windows 10 or 11 and a fairly good graphics card. Headphones make a big difference: you'll hear most deer before you see them.$\r$\n$\r$\nIt installs just for you, so it won't ask for an administrator password. If you've played before, your season is kept."
!define MUI_FINISHPAGE_TITLE "Ready to hunt"
!define MUI_FINISHPAGE_TEXT "The game is in your Start menu. When a new version is out, its start screen will offer the update."
!define MUI_FINISHPAGE_RUN "$INSTDIR\Hunting Limited.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Play Hunting Limited"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\READ ME.txt"
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Show the controls"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; a running game holds its own .exe open, so opening it for writing fails
!macro CLOSED un
Function ${un}WaitClosed
  again:
  ${If} ${FileExists} "$INSTDIR\Hunting Limited.exe"
    ClearErrors
    FileOpen $0 "$INSTDIR\Hunting Limited.exe" a
    ${If} ${Errors}
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "Hunting Limited is still running. Close it, then click Retry." /SD IDCANCEL IDRETRY again
      SetErrorLevel 2
      Abort "Hunting Limited is still running."
    ${EndIf}
    FileClose $0
  ${EndIf}
FunctionEnd
!macroend
!insertmacro CLOSED ""
!insertmacro CLOSED "un."

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_OK|MB_ICONSTOP "Hunting Limited needs 64-bit Windows 10 or 11." /SD IDOK
    SetErrorLevel 3
    Abort
  ${EndIf}
FunctionEnd

Section "The game" S1
  SectionIn RO
  Call WaitClosed
  ; the updater needs to be able to write here
  CreateDirectory "$INSTDIR"
  ClearErrors
  FileOpen $0 "$INSTDIR\write-test.tmp" w
  ${If} ${Errors}
    MessageBox MB_OK|MB_ICONSTOP "The game can't save files in that folder, so it couldn't update itself. Run Setup again and keep the folder it suggests." /SD IDOK
    SetErrorLevel 2
    Abort "Can't write to that folder."
  ${EndIf}
  FileClose $0
  Delete "$INSTDIR\write-test.tmp"
  SetOverwrite on
  SetOutPath "$INSTDIR"
  Delete "$INSTDIR\update.new"
  Delete "$INSTDIR\Previous update\update.pck"
  Delete "$INSTDIR\Previous update\version.txt"
  RMDir "$INSTDIR\Previous update"
  File "/oname=Hunting Limited.exe" "${PROGRAM}"
  File "/oname=Hunting Limited.pck" "${BASE}"
  File "/oname=update.pck" "${UPDATE}"
  File "READ ME.txt"
  File "LICENSES.txt"
  File "/oname=CREDITS.txt" "${CREDITS}"
  File "game.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Hunting Limited.lnk" "$INSTDIR\Hunting Limited.exe" "" "$INSTDIR\game.ico"
  WriteRegStr HKCU "${KEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\game.ico"
  WriteRegStr HKCU "${KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegStr HKCU "${KEY}" "URLInfoAbout" "https://github.com/JeremyTheEsh/Hunting-Limited"
  WriteRegDWORD HKCU "${KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
  WriteRegDWORD HKCU "${KEY}" "EstimatedSize" 410000
SectionEnd
Section "Desktop shortcut" S2
  CreateShortcut "$DESKTOP\Hunting Limited.lnk" "$INSTDIR\Hunting Limited.exe" "" "$INSTDIR\game.ico"
SectionEnd
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${S1} "The game, its controls page and a Start menu entry."
  !insertmacro MUI_DESCRIPTION_TEXT ${S2} "Put an icon on your desktop."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Section "Uninstall"
  Call un.WaitClosed
  ; only files the game or this installer made, by name, in case someone chose a folder with other things in it
  Delete "$INSTDIR\Hunting Limited.exe"
  Delete "$INSTDIR\Hunting Limited.pck"
  Delete "$INSTDIR\update.pck"
  Delete "$INSTDIR\update.new"
  Delete "$INSTDIR\override.cfg"
  Delete "$INSTDIR\hunt_log.txt"
  Delete "$INSTDIR\READ ME.txt"
  Delete "$INSTDIR\CREDITS.txt"
  Delete "$INSTDIR\LICENSES.txt"
  Delete "$INSTDIR\game.ico"
  Delete "$INSTDIR\Previous update\update.pck"
  Delete "$INSTDIR\Previous update\version.txt"
  RMDir "$INSTDIR\Previous update"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\Hunting Limited.lnk"
  Delete "$DESKTOP\Hunting Limited.lnk"
  DeleteRegKey HKCU "${KEY}"
  ${If} ${FileExists} "${SEASON}\*.*"
    MessageBox MB_YESNO|MB_ICONQUESTION|MB_DEFBUTTON2 "Do you want to erase your season too? That's your deer, tags, trail cameras and map marks.$\r$\n$\r$\nChoose No to keep them in case you play again." /SD IDNO IDNO keep
      RMDir /r "${SEASON}"
    keep:
  ${EndIf}
SectionEnd
