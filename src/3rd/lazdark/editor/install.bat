@echo off
setlocal
set "config=%LOCALAPPDATA%\lazarus"
if not "%~1"=="" set "config=%~f1"
set "dest=%config%\userschemes"
if not exist "%~dp0LazDark.xml" (
  echo Missing LazDark.xml next to install.bat.
  exit /b 1
)
if not exist "%dest%\" mkdir "%dest%" || exit /b 1
copy /Y "%~dp0LazDark.xml" "%dest%\LazDark.xml" >nul || exit /b 1
echo Installed "%dest%\LazDark.xml"
echo Restart Lazarus and select LazDark in Tools ^> Options ^> Editor ^> Display ^> Colors.
