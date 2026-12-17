; NSIS installer script for VoltLauncher (unified native Novus application).
; Invoked via:
;   makensis /DAPP_VERSION=0.3.0 /DSTAGE_DIR=... /DICON_FILE=... /DOUT_FILE=... packaging/windows/installer.nsi

!include "MUI2.nsh"
!include "x64.nsh"

Name "VoltLauncher ${APP_VERSION}"
OutFile "${OUT_FILE}"
InstallDir "$LOCALAPPDATA\Programs\VoltLauncher"
InstallDirRegKey HKCU "Software\VoltLauncher" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma

!define MUI_ICON "${ICON_FILE}"
!define MUI_UNICON "${ICON_FILE}"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\volt-launcher.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Launch VoltLauncher"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "German"

Section "Install"
    SetOutPath "$INSTDIR"
    File /r "${STAGE_DIR}\*.*"

    WriteRegStr HKCU "Software\VoltLauncher" "InstallDir" "$INSTDIR"
    WriteUninstaller "$INSTDIR\Uninstall.exe"

    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "DisplayName" "VoltLauncher"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "DisplayVersion" "${APP_VERSION}"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "Publisher" "VoltLauncher"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "DisplayIcon" "$INSTDIR\voltlauncher.ico"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "UninstallString" '"$INSTDIR\Uninstall.exe"'
    WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "NoModify" 1
    WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher" "NoRepair" 1

    CreateDirectory "$SMPROGRAMS\VoltLauncher"
    CreateShortcut "$SMPROGRAMS\VoltLauncher\VoltLauncher.lnk" "$INSTDIR\volt-launcher.exe" "" "$INSTDIR\voltlauncher.ico"
    CreateShortcut "$SMPROGRAMS\VoltLauncher\Uninstall VoltLauncher.lnk" "$INSTDIR\Uninstall.exe" "" "$INSTDIR\voltlauncher.ico"
    CreateShortcut "$DESKTOP\VoltLauncher.lnk" "$INSTDIR\volt-launcher.exe" "" "$INSTDIR\voltlauncher.ico"
SectionEnd

Section "Uninstall"
    Delete "$DESKTOP\VoltLauncher.lnk"
    RMDir /r "$SMPROGRAMS\VoltLauncher"
    RMDir /r "$INSTDIR"
    DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\VoltLauncher"
    DeleteRegKey HKCU "Software\VoltLauncher"
SectionEnd
