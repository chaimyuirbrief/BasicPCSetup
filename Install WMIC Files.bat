@echo off
setlocal EnableExtensions
title Install WMIC files
rem ============================================================
rem  Install WMIC Files.bat
rem
rem  WMIC is gone from recent Windows 11 builds. If wmic does not answer,
rem  this installs Windows' own WMIC feature from Windows Update. Only where
rem  that does not work, it puts back the files missing from
rem  C:\Windows\System32\wbem, from the BasicPCSetup repo. Files that are
rem  there are left alone - the core WMI ones belong to Windows and Windows
rem  Update. Whoever can write to that repo can put files into System32 on
rem  every PC this runs on - keep its access tight.
rem
rem  Your Install WMIC Files.bat as the WMIC window of the combined setup
rem  script, Set_Info_Combined_v10, on its own.
rem
rem  Machine-wide. Runs as the signed-in user or as SYSTEM, and asks for
rem  administrator rights itself when it does not have them.
rem  Exit code: 0 = WMIC works, 2 = files in place but wmic did not answer, 1 = failed.
rem  A log goes to the temp folder; its path is shown at the end.
rem ============================================================

rem ---- Settings - the default is fine ---------------------------
rem  WMIC_URL  the repo folder the files come from. Write a percent sign as
rem            two - cmd would eat a single one.
set "WMIC_URL=https://raw.githubusercontent.com/chaimyuirbrief/BasicPCSetup/main/WMIC%%20files"

rem  DAMAGED-COPY GUARD - leave these lines exactly as they are. If the
rem  colons or quotes in this file were stripped on its way to this PC,
rem  GUARDBAD gets set and it stops here, before changing anything.
set GUARDBAD=
set GUARD1=x:
if %GUARD1%==x set GUARDBAD=1
set "GUARD2=x"y
if %GUARD2%==xy set GUARDBAD=1
if defined GUARDBAD (
    echo.
    echo  STOPPED - THIS COPY IS DAMAGED. Nothing was changed.
    echo  Its colons, quotes, slashes and similar characters were stripped
    echo  somewhere on the way to this PC, so it cannot run. Use an intact copy.
    echo.
    timeout 60
    exit 3
)
set GUARD1=
set GUARD2=
rem  A 32-bit agent may have started this in 32-bit cmd, which would write
rem  the HKLM SOFTWARE keys into WOW6432Node. Start again in 64-bit cmd.
if defined PROCESSOR_ARCHITEW6432 if exist "%SystemRoot%\Sysnative\cmd.exe" (
    "%SystemRoot%\Sysnative\cmd.exe" /d /c ""%~f0" %*"
    exit /b
)
set "SELF=%~f0"
set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PSEXE%" set "PSEXE=powershell.exe"
rem  Administrator rights. Not elevated: ask once with a UAC prompt and
rem  carry on in the new window. SYSTEM counts as elevated.
set "ISADMIN="
whoami /groups | find "S-1-16-12288" >nul 2>&1 && set "ISADMIN=1"
whoami /groups | find "S-1-16-16384" >nul 2>&1 && set "ISADMIN=1"
if defined ISADMIN goto :ELEV_OK
if /i "%~1"=="elevated" goto :ELEV_FAIL
echo  Administrator rights are needed - asking for them ...
"%PSEXE%" -NoProfile -Command "Start-Process -FilePath $env:ComSpec -ArgumentList ('/c \"\"' + $env:SELF + '\" elevated\"') -Verb RunAs" >nul 2>&1
if errorlevel 1 goto :ELEV_FAIL
exit /b 0
:ELEV_FAIL
echo.
echo  STOPPED - this needs administrator rights and did not get them.
echo  Nothing was changed. Right-click it and choose Run as administrator.
echo.
timeout /t 30 >nul 2>&1
exit /b 5
:ELEV_OK
rem  Log in the temp folder, shown at the end.
set "STAMP="
for /f "delims=" %%T in ('%PSEXE% -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "STAMP=%%T"
if not defined STAMP set "STAMP=%RANDOM%%RANDOM%"
set "LOG=%TEMP%\WmicFiles_%COMPUTERNAME%_%STAMP%.log"
set "OUT=%TEMP%\WmicFiles_%STAMP%_%RANDOM%.tmp"
set "OKCOUNT=0"
set "FAILCOUNT=0"
set "SKIPCOUNT=0"
>"%LOG%" echo ============================================================
>>"%LOG%" echo  Install WMIC files
>>"%LOG%" echo  Computer : %COMPUTERNAME%
>>"%LOG%" echo  Run as   : %USERDOMAIN%\%USERNAME%
>>"%LOG%" echo  Started  : %DATE% %TIME%
>>"%LOG%" echo ============================================================
echo.
echo  Install WMIC files
echo  Log: "%LOG%"
echo.

rem ============================================================
rem  The PowerShell part lives at the bottom of this file, after the
rem  payload marker. It is copied into its own temp folder and checked
rem  with the real PowerShell parser before anything runs it.
set "WORK=%TEMP%\WmicFiles_%RANDOM%%RANDOM%"
set "PS1=%WORK%\Restore-WmicFiles.ps1"
mkdir "%WORK%" >nul 2>&1
set "SKIP="
for /f "delims=:" %%A in ('findstr /n /b /c:":: ---PSPAYLOAD---" "%SELF%"') do if not defined SKIP set "SKIP=%%A"
if not defined SKIP goto :NO_PAYLOAD
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; try { $l=@(Get-Content -LiteralPath $env:SELF); $s=[int]$env:SKIP; [IO.File]::WriteAllLines($env:PS1, [string[]]$l[$s..($l.Count-1)], (New-Object Text.UTF8Encoding($true))); $t=$null; $e=$null; [void][Management.Automation.Language.Parser]::ParseFile($env:PS1, [ref]$t, [ref]$e); if ($e.Count -gt 0) { foreach ($x in $e) { Write-Output ('   line ' + ($x.Extent.StartLineNumber + $s) + ' of this file: ' + $x.Message) }; exit 4 }; exit 0 } catch { Write-Output ('   ' + $_.Exception.Message); exit 1 }" >"%OUT%" 2>&1
set "RC=%errorlevel%"
call :SHOWOUT
if not "%RC%"=="0" goto :BAD_PAYLOAD

set "CFG=%WORK%\wmic.json"
"%PSEXE%" -NoProfile -Command "[ordered]@{ BaseUrl = $env:WMIC_URL } | ConvertTo-Json | Set-Content -LiteralPath $env:CFG -Encoding UTF8"
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -ConfigPath "%CFG%" -LogPath "%LOG%"
set "RC=%errorlevel%"
goto :RUN_DONE

:NO_PAYLOAD
echo  STOPPED - the PowerShell part at the bottom of this file is missing.
>>"%LOG%" echo [FAIL]  The payload marker was not found - this copy is cut short.
set "RC=1"
goto :RUN_DONE

:BAD_PAYLOAD
echo  STOPPED - the PowerShell part at the bottom of this file is damaged.
>>"%LOG%" echo [FAIL]  The embedded PowerShell did not pass the syntax check - see above.
set "RC=1"
goto :RUN_DONE

:RUN_DONE
>>"%LOG%" echo.
>>"%LOG%" echo  Finished : %DATE% %TIME%   exit code %RC%
if exist "%OUT%" del /f /q "%OUT%" >nul 2>&1
if defined WORK rd /s /q "%WORK%" >nul 2>&1
set "FINAL=%RC%"
echo.
echo ============================================================
if "%FINAL%"=="0" echo  Done - OK.
if "%FINAL%"=="2" echo  Done - with warnings, see above.
if not "%FINAL%"=="0" if not "%FINAL%"=="2" echo  Done - FAILED, see above.
echo  Log: "%LOG%"
echo ============================================================
echo.
echo  This window closes in 20 seconds - press any key to close it now.
timeout /t 20 >nul 2>&1
endlocal & exit /b %FINAL%

rem ============================================================
rem  SUBROUTINES - never reached from the top.
rem ============================================================

:STATUS
rem  %1 = exit code, %2 = what was done. OK when 0, FAIL otherwise.
if "%~1"=="0" goto :STATUS_OK
echo    [FAIL]  %~2  ^(exit %~1^)
>>"%LOG%" echo [FAIL]  %~2  ^(exit %~1^)
set /a FAILCOUNT+=1
goto :eof
:STATUS_OK
echo    [ OK ]  %~2
>>"%LOG%" echo [ OK ]  %~2
set /a OKCOUNT+=1
goto :eof

:STATUSBE
rem  Best effort - MDM or Group Policy can lock these. Never a FAIL.
if "%~1"=="0" goto :STATUSBE_OK
echo    [skip]  %~2 - not set, blocked by policy or not present
>>"%LOG%" echo [skip]  %~2 - not set, blocked by policy or not present
set /a SKIPCOUNT+=1
goto :eof
:STATUSBE_OK
echo    [ OK ]  %~2
>>"%LOG%" echo [ OK ]  %~2
set /a OKCOUNT+=1
goto :eof

:SHOWOUT
rem  Shows what the last command printed and adds it to the log.
if not exist "%OUT%" goto :eof
type "%OUT%"
type "%OUT%" >>"%LOG%"
del /f /q "%OUT%" >nul 2>&1
goto :eof

:: ---PSPAYLOAD---
#Requires -Version 5.1
# =====================================================================
#  Restore-WmicFiles.ps1  -  the owner's "Install WMIC Files.bat", as a
#  background job of the Win11 setup batch. Runs in its own window; also
#  runs on its own from an elevated prompt.
#
#  Since v10 Windows' own WMIC feature is tried first. What follows is the
#  fallback for a PC where that does not install.
#
#  WMIC was removed/deprecated in recent Windows 11 builds. This restores
#  ONLY the files missing from C:\Windows\System32\wbem, downloaded from
#  the BasicPCSetup repo - much faster than the official DISM Feature on
#  Demand. The core WMI files (wbemcore.dll, wbemprox.dll, ...) already
#  exist, are owned by TrustedInstaller and locked by the running WMI
#  service; overwriting them would fail with "Access denied" and could
#  break WMI. Windows Update keeps those current, so files that are there
#  are left alone and only the gaps are filled.
#
#  The repo files are kept up to date by Publish-WMIC-Files.ps1, on a
#  machine that still has WMIC and receives Windows Updates. Whoever can
#  write to that repo can put files into System32 on every PC this runs
#  on - keep its access tight.
# =====================================================================
param(
    [string]$ConfigPath = '',
    [string]$LogPath = '',
    [string]$ResultPath = ''
)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
} catch {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$Cfg = @{ BaseUrl = 'https://raw.githubusercontent.com/chaimyuirbrief/BasicPCSetup/main/WMIC%20files' }
if ($ConfigPath -and (Test-Path -LiteralPath $ConfigPath)) {
    $j = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
    foreach ($p in $j.PSObject.Properties) {
        if ($null -ne $p.Value -and "$($p.Value)".Trim() -ne '') { $Cfg[$p.Name] = "$($p.Value)".Trim() }
    }
}
if (-not $LogPath) {
    $LogPath = Join-Path $env:TEMP ('Win11Setup_wmic_{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
}

function Write-Log([string]$Level, [string]$Message) {
    $tag = @{ OK = '[ OK ]'; FAIL = '[FAIL]'; WARN = '[WARN]'; STEP = '[ >> ]'; SKIP = '[skip]' }[$Level]
    if (-not $tag) { $tag = '[info]' }
    $line = '{0}  {1} {2}' -f (Get-Date -Format 'HH:mm:ss'), $tag, $Message
    $color = @{ OK = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; STEP = 'Cyan'; SKIP = 'DarkGray' }[$Level]
    if ($color) { Write-Host $line -ForegroundColor $color } else { Write-Host $line }
    try { Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8 } catch { }
}

function Set-Result([int]$Code, [string]$Message) {
    $lvl = 'FAIL'
    if ($Code -eq 0) { $lvl = 'OK' } elseif ($Code -eq 2) { $lvl = 'WARN' }
    Write-Log $lvl $Message
    if (-not $ResultPath) { return }
    $clean = ($Message -replace '[&|<>^%!"]', ' ')
    try {
        Set-Content -LiteralPath ($ResultPath + '.tmp') -Value ('{0}|{1}' -f $Code, $clean) -Encoding Ascii
        Move-Item -LiteralPath ($ResultPath + '.tmp') -Destination $ResultPath -Force
    } catch { }
}

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Set-Result 1 'RESULT: FAILED - the WMIC job was not elevated.'
    exit 1
}

$dest  = Join-Path $env:SystemRoot 'System32\wbem'
$files = @('WMIC.exe', 'WMIC.exe.mui', 'WMICOOKR.dll', 'WBEMCons.mof', 'WbemCons.mfl', 'wbemcntl.dll', 'wbemcntl.dll.mui',
           'wbemcons.dll', 'wbemcore.dll', 'wbemcore.dll.mui', 'wbemdisp.dll', 'wbemdisp.tlb', 'wbemess.dll', 'wbemprox.dll',
           'wbemsvc.dll', 'wbemtest.exe', 'wbemtest.exe.mui', 'wmiutils.dll', 'wmiutils.dll.mui')

# Language resources (.mui) and localized MOFs (.mfl) belong in the
# language folder - wbem\en-US - not next to the program: Windows looks for
# them there, and a WMIC.exe without its WMIC.exe.mui prints nothing. v06
# put them in wbem itself - most likely why wmic did not answer on the
# DESKTOP-MULOG30 test.
$lang = Join-Path $dest 'en-US'
$wmic = Join-Path $dest 'WMIC.exe'
function Test-Wmic {
    if (-not (Test-Path -LiteralPath $wmic)) { return $false }
    $ErrorActionPreference = 'Continue'
    foreach ($tail in @(@('os', 'get', 'caption'), @('os', 'get', 'caption', '/value'))) {
        try {
            $o = @(& $wmic @tail 2>&1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
            $rc = $LASTEXITCODE
            if ($rc -eq 0 -and ($o -join ' ') -match 'Windows') {
                Write-Log 'INFO' ('wmic {0}: {1}' -f ($tail -join ' '), ($o -join ' '))
                return $true
            }
            Write-Log 'INFO' ('wmic {0} did not answer - exit code {1}, output: "{2}"' -f ($tail -join ' '), $rc, ($o -join ' '))
        } catch {
            Write-Log 'INFO' ('wmic test did not run: ' + $_.Exception.Message)
        }
    }
    return $false
}
# Windows cannot add this feature while Hebrew packages are half installed.
# The Hebrew window sets this event once its features are in, and holds its
# display language back until this job is done. It opens a little after this
# window, so the event is looked for over 90 seconds.
function Wait-Hebrew {
    $ev = $null
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $ev -and $sw.Elapsed.TotalSeconds -lt 90) {
        try { $ev = [Threading.EventWaitHandle]::OpenExisting('Global\Win11Setup-HebrewFeatures') } catch { Start-Sleep -Seconds 3 }
    }
    if (-not $ev) { return }
    Write-Log 'INFO' 'Waiting for the Hebrew window to finish its features ...'
    [void]$ev.WaitOne([TimeSpan]::FromMinutes(30))
    $ev.Dispose()
    Write-Log 'INFO' 'Carrying on.'
}
# [S42] Windows' own WMIC feature first. It is signed, brings the .xsl
# format files wmic needs, and took seconds on A245-TEST-VM01. The repo files
# are for a PC where the feature cannot be installed.
$added = 0; $skipped = 0; $failed = 0
$how = ''
$works = Test-Wmic
if ($works) { $how = ' It was there already.' }
else {
    Write-Log 'STEP' 'Installing the Windows WMIC feature'
    try {
        $cap = Get-WindowsCapability -Online -Name 'WMIC~~~~' -ErrorAction Stop | Select-Object -First 1
        Write-Log 'INFO' ('Windows feature {0}: {1}' -f $cap.Name, $cap.State)
        if ("$($cap.State)" -ne 'Installed') {
            Wait-Hebrew
            foreach ($try in 1, 2, 3) {
                try { Add-WindowsCapability -Online -Name 'WMIC~~~~' -ErrorAction Stop | Out-Null; break }
                catch {
                    if ($try -eq 3) { throw }
                    Write-Log 'INFO' ('   attempt {0}: {1}' -f $try, $_.Exception.Message)
                    Start-Sleep -Seconds 60
                }
            }
        }
        $works = Test-Wmic
        if ($works) { $how = ' Installed as a Windows feature.' }
    } catch {
        Write-Log 'INFO' ('The Windows WMIC feature did not install: ' + $_.Exception.Message)
    }
}
if (-not $works) {
    Write-Log 'STEP' ('Restoring missing WMIC files into {0}' -f $dest)
    foreach ($d in $dest, $lang) { if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }
    foreach ($f in $files) {
        $out = Join-Path $dest $f
        if ($f -match '\.(mui|mfl)$') { $out = Join-Path $lang $f }
        if (Test-Path -LiteralPath $out) {
            Write-Log 'SKIP' ('{0} (already present - leaving the system copy)' -f $out.Substring($dest.Length + 1))
            $skipped++
            continue
        }
        $url = '{0}/{1}' -f $Cfg.BaseUrl.TrimEnd('/'), [uri]::EscapeDataString($f)
        try {
            Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing
            if ((Get-Item -LiteralPath $out).Length -eq 0) {
                Remove-Item -LiteralPath $out -Force
                throw 'the download was empty'
            }
            $sig = ''
            if ($f -match '\.(exe|dll)$') {
                $s = Get-AuthenticodeSignature -LiteralPath $out
                $sig = '  - signature: ' + $s.Status
                if ($s.SignerCertificate) { $sig += ', ' + $s.SignerCertificate.GetNameInfo('SimpleName', $false) }
            }
            Write-Log 'OK' ('ADD   {0}{1}' -f $out.Substring($dest.Length + 1), $sig)
            $added++
        } catch {
            Write-Log 'FAIL' ('FAIL  {0} : {1}' -f $f, $_.Exception.Message)
            $failed++
        }
    }
    $works = Test-Wmic
    if ($works) { $how = ' Restored from the repo files.' }
}

$counts = 'added {0}, already present {1}, failed {2}' -f $added, $skipped, $failed
if ($failed -gt 0 -and -not $works) {
    Set-Result 1 ('RESULT: FAILED - WMIC files: ' + $counts + '. Re-run as administrator.')
    exit 1
}
if ($works) {
    Set-Result 0 ('RESULT: OK - WMIC works.' + $how)
    exit 0
}
Set-Result 2 ('RESULT: WARNING - WMIC files in place (' + $counts + '), but wmic did not answer a test query.')
exit 2
