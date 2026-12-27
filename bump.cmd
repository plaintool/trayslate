
@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem Get project name from the current directory
for %%I in ("%CD%") do set "PROJECT=%%~nxI"

set "VERSION_FILE=VERSION"
set "XML_FILE=installer\%PROJECT%.xml"
set "LPI_FILE=%PROJECT%.lpi"

rem Default version component
set "COMPONENT=revision"

if not "%~1"=="" set "COMPONENT=%~1"

if /i not "!COMPONENT!"=="major" if /i not "!COMPONENT!"=="minor" if /i not "!COMPONENT!"=="revision" (
    echo Error: Invalid parameter "!COMPONENT!"
    echo Usage: bump.cmd [major^|minor^|revision]
    pause
    exit /b 1
)

rem Check required files
for %%F in ("%VERSION_FILE%" "%XML_FILE%" "%LPI_FILE%") do (
    if not exist "%%~F" (
        echo Error: File not found: %%~F
        pause
        exit /b 1
    )
)

rem Read current version
set /p VERSION=<"%VERSION_FILE%"

rem Validate version format
echo(!VERSION!| findstr /r "^[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*$" >nul
if errorlevel 1 goto InvalidVersion

rem Parse version components
for /f "tokens=1-3 delims=." %%A in ("!VERSION!") do (
    set "MAJOR=%%A"
    set "MINOR=%%B"
    set "REVISION=%%C"
)

rem Increment selected component
if /i "!COMPONENT!"=="major" (
    set /a MAJOR+=1
    set "MINOR=0"
    set "REVISION=0"
)

if /i "!COMPONENT!"=="minor" (
    set /a MINOR+=1
    set "REVISION=0"
)

if /i "!COMPONENT!"=="revision" (
    set /a REVISION+=1
)

set "NEW_VERSION=!MAJOR!.!MINOR!.!REVISION!"

echo.
echo Project: !PROJECT!
echo Previous version: !VERSION!
echo New version: !NEW_VERSION!
echo.

rem Pass configuration through environment variables
set "BUMP_VERSION_FILE=%VERSION_FILE%"
set "BUMP_XML_FILE=%XML_FILE%"
set "BUMP_LPI_FILE=%LPI_FILE%"
set "BUMP_OLD_VERSION=!VERSION!"
set "BUMP_NEW_VERSION=!NEW_VERSION!"
set "BUMP_MAJOR=!MAJOR!"
set "BUMP_MINOR=!MINOR!"
set "BUMP_REVISION=!REVISION!"

rem Prepare and update all files
powershell -NoProfile -Command ^
 "$ErrorActionPreference='Stop'; " ^
 "$paths=@($env:BUMP_VERSION_FILE,$env:BUMP_XML_FILE,$env:BUMP_LPI_FILE); " ^
 "$originals=@{}; $temps=@(); $committed=@(); " ^
 "try { " ^
 "foreach($p in $paths) { $originals[$p]=[IO.File]::ReadAllBytes($p) }; " ^
 "$versionText=[IO.File]::ReadAllText($paths[0]).Trim(); " ^
 "if($versionText -cne $env:BUMP_OLD_VERSION) { throw 'VERSION file changed during execution' }; " ^
 "$xml=[IO.File]::ReadAllText($paths[1]); " ^
 "if(-not $xml.Contains($env:BUMP_OLD_VERSION)) { throw 'Previous version not found in XML' }; " ^
 "$xml=$xml.Replace($env:BUMP_OLD_VERSION,$env:BUMP_NEW_VERSION); " ^
 "$lpi=[IO.File]::ReadAllText($paths[2]); " ^
 "$q=[char]34; " ^
 "$fields=@(@('MajorVersionNr',$env:BUMP_MAJOR),@('MinorVersionNr',$env:BUMP_MINOR),@('RevisionNr',$env:BUMP_REVISION)); " ^
 "foreach($field in $fields) { " ^
 "$pattern='(?s)(<' + $field[0] + '\s+Value=)' + $q + '[^' + $q + ']+' + $q; " ^
 "if([regex]::Matches($lpi,$pattern).Count -ne 1) { throw ('Expected exactly one LPI field: ' + $field[0]) }; " ^
 "$replacement='$1' + $q + $field[1] + $q; " ^
 "$lpi=[regex]::Replace($lpi,$pattern,$replacement) " ^
 "}; " ^
 "$pattern='(ProductVersion=)' + $q + '[^' + $q + ']+' + $q; " ^
 "if([regex]::Matches($lpi,$pattern).Count -ne 1) { throw 'Expected exactly one ProductVersion attribute' }; " ^
 "$lpi=[regex]::Replace($lpi,$pattern,('$1' + $q + $env:BUMP_NEW_VERSION + $q)); " ^
 "$texts=@($env:BUMP_NEW_VERSION,$xml,$lpi); " ^
 "for($i=0;$i -lt $paths.Count;$i++) { " ^
 "$bytes=$originals[$paths[$i]]; " ^
 "$hasBom=($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191); " ^
 "$encoding=[Text.UTF8Encoding]::new($hasBom); " ^
 "$temp=$paths[$i] + '.' + [guid]::NewGuid().ToString('N') + '.tmp'; " ^
 "[IO.File]::WriteAllText($temp,$texts[$i],$encoding); $temps+=,$temp " ^
 "}; " ^
 "for($i=0;$i -lt $paths.Count;$i++) { " ^
 "[IO.File]::Copy($temps[$i],$paths[$i],$true); $committed+=,$paths[$i] " ^
 "}; " ^
 "foreach($t in $temps) { [IO.File]::Delete($t) }; " ^
 "Write-Output ('Successfully updated all files to ' + $env:BUMP_NEW_VERSION); " ^
 "} catch { " ^
 "Write-Error $_; " ^
 "foreach($p in $committed) { try { [IO.File]::WriteAllBytes($p,$originals[$p]) } catch { Write-Error ('Rollback failed: ' + $p) } }; " ^
 "foreach($t in $temps) { if([IO.File]::Exists($t)) { [IO.File]::Delete($t) } }; " ^
 "exit 1 " ^
 "}"

if errorlevel 1 goto UpdateError

echo.
echo Version successfully updated to !NEW_VERSION!
pause
exit /b 0

:InvalidVersion
echo Error: Invalid VERSION format. Expected MAJOR.MINOR.REVISION
pause
exit /b 1

:UpdateError
echo.
echo Error: Failed to update version files.
pause
exit /b 1
