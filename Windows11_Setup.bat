@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Windows 11 Setup
rem ============================================================
rem  WINDOWS 11 SETUP  -  generic edition 1.1
rem
rem  Double-click it and answer Yes to the Windows permission prompt.
rem  It shows a list of what it will do. Type a number to switch an
rem  item on or off, then press Enter to start.
rem
rem  It installs no apps and no certificates, and sends nothing to
rem  anyone. Its only downloads are from Windows Update.
rem  The clock item asks time.windows.com and time.cloudflare.com for
rem  the time.
rem  The log is saved to your Desktop. Nothing restarts by itself.
rem  The log names this PC, its user, accounts and network adapters:
rem  look through it before you post it anywhere.
rem
rem  Unattended:  Windows11_Setup.bat /auto
rem     no questions - uses the defaults below. Run it elevated, as the
rem     signed-in user. Exit code: 0 = fine, 1 = something failed,
rem     2 = did not start.
rem ============================================================

rem ---- DEFAULTS: 1 = on, 0 = off. The list on screen starts from these.
set "W11_TASKBAR=1"
set "W11_PINS=1"
set "W11_NOWEBSEARCH=1"
set "W11_NONAGS=1"
set "W11_CLIPBOARD=1"
set "W11_LOCK=1"
set "W11_NOSLEEP=1"
set "W11_PWNOEXPIRE=1"
set "W11_TIMESYNC=1"
set "W11_BITLOCKER256=1"
set "W11_NEWUSERS=1"
set "W11_UPDATES=1"
set "W11_OPTIONAL=1"
rem  Off by default: right for some people, wrong or risky for others.
set "W11_PRIVATENET=0"
set "W11_RDP=0"
set "W11_NOIPV6=0"

rem ---- Nothing below needs editing ----------------------------
set "W11_SELF=%~f0"
set "W11_ARG=%~1"
set "W11_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "W11_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%W11_PS%" -NoProfile -ExecutionPolicy Bypass -Command "iex (([IO.File]::ReadAllText($env:W11_SELF) -split ('#__WIN11_' + 'SETUP__'))[1])"
exit /b %errorlevel%

#__WIN11_SETUP__
# =====================================================================
#  The setup itself. cmd never gets here: the line above exits first.
#  Works in every display language: nothing depends on English output.
# =====================================================================
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Version = 'generic 1.1'
$Auto    = ($env:W11_ARG -match '^[/-]+auto$')
$PsExe   = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$Inv     = [Globalization.CultureInfo]::InvariantCulture
$LogFile = ''
$Count   = @{ OK = 0; FAIL = 0; WARN = 0; SKIP = 0 }
$CV      = 'Software\Microsoft\Windows\CurrentVersion'

function Stop-Setup([string]$Text) {
    Write-Host ''
    Write-Host (' STOPPED - ' + $Text) -ForegroundColor Yellow
    Write-Host ' Nothing was changed.' -ForegroundColor Yellow
    Write-Host ''
    if (-not $Auto) { [void](Read-Host ' Press Enter to close') }
    exit 2
}

# ------------------------------------------------------ launch checks ---
$Me = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($Me.IsSystem) { Stop-Setup 'this is running as SYSTEM. Run it as the signed-in user, elevated.' }
$Nt    = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$Build = [int]$Nt.CurrentBuildNumber
if ($Build -lt 22000 -or $Nt.InstallationType -ne 'Client') { Stop-Setup 'this setup is for Windows 11 only.' }

if (-not (New-Object Security.Principal.WindowsPrincipal($Me)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($Auto) { Stop-Setup '/auto has to be started from an elevated window.' }
    # An elevated window cannot see mapped network drives.
    if ($env:W11_SELF -match '^[A-Za-z]:' -and (New-Object IO.DriveInfo($env:W11_SELF.Substring(0, 1))).DriveType -eq 'Network') {
        Stop-Setup 'copy this file from the network drive to this PC first, then run it.'
    }
    Write-Host ' Asking Windows for administrator permission ...'
    try { Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\cmd.exe') -ArgumentList ('/d /c ""{0}""' -f $env:W11_SELF) -Verb RunAs }
    catch { Stop-Setup 'administrator permission was not given.' }
    exit 0
}

# ------------------------------------------- whose desktop is this ---
# When a standard user types an administrator's password, this window runs as
# that administrator. The settings and the log still belong to the person who
# is signed in: the owner of the desktop (explorer.exe) in this session.
$Session = (Get-Process -Id $PID).SessionId
$Sid = $Me.User.Value
try {
    $shell = Get-CimInstance Win32_Process -Filter ("Name='explorer.exe' AND SessionId={0}" -f $Session) | Select-Object -First 1
    $owner = [string](Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid).Sid
    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey($owner)
    if ($owner -and $k) { $Sid = $owner; $k.Dispose() }
} catch { }
$UserName = $Sid
try { $UserName = (New-Object Security.Principal.SecurityIdentifier($Sid)).Translate([Security.Principal.NTAccount]).Value } catch { }
$UserDir = [string](Get-ItemProperty -LiteralPath ('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $Sid) -ErrorAction SilentlyContinue).ProfileImagePath
if (-not $UserDir) { $UserDir = $env:USERPROFILE }

# ------------------------------------------------------------- the list ---
$Items = @(
    @('TASKBAR',      'Tidy taskbar and clock: left-aligned, no Widgets, End task, date and time'),
    @('PINS',         'Taskbar pins: File Explorer, Edge, Copilot (your own pins are kept)'),
    @('NOWEBSEARCH',  'No Bing / web results in Start menu search'),
    @('NONAGS',       'No backup reminders, suggestions and "finish setting up" screens; blocks OneDrive folder backup'),
    @('CLIPBOARD',    'Clipboard history (Win+V)'),
    @('LOCK',         'Lock the screen after 30 minutes without use'),
    @('NOSLEEP',      'Never sleep while plugged in (desktop PCs: hibernation off too)'),
    @('PWNOEXPIRE',   'Passwords of local accounts never expire'),
    @('TIMESYNC',     'Set the clock from internet time servers'),
    @('BITLOCKER256', 'BitLocker uses 256-bit when a drive is encrypted from now on'),
    @('NEWUSERS',     'New accounts on this PC start with these settings too'),
    @('UPDATES',      'Install Windows updates (can take an hour)'),
    @('OPTIONAL',     '   ... optional updates (previews too) and drivers as well'),
    @('PRIVATENET',   'Treat the current network as Private - only at home or at work'),
    @('RDP',          'Allow Remote Desktop into this PC (not on Home) - needs strong passwords'),
    @('NOIPV6',       'Turn off IPv6 - can break the internet with some providers')
)
$On = @{}
foreach ($i in $Items) { $On[$i[0]] = ([Environment]::GetEnvironmentVariable('W11_' + $i[0]) -eq '1') }

if (-not $Auto) {
    while ($true) {
        Clear-Host
        Write-Host ' WINDOWS 11 SETUP' -ForegroundColor Cyan
        Write-Host (' PC: {0}     Settings are for: {1}' -f $env:COMPUTERNAME, $UserName)
        Write-Host ''
        for ($n = 0; $n -lt $Items.Count; $n++) {
            $mark = '[ ]'; $hue = 'DarkGray'
            if ($On[$Items[$n][0]]) { $mark = '[X]'; $hue = 'White' }
            Write-Host (' {0,2} {1} {2}' -f ($n + 1), $mark, $Items[$n][1]) -ForegroundColor $hue
        }
        Write-Host ''
        Write-Host ' Save your work first: the taskbar restarts and open folders close.'
        Write-Host ' Nothing restarts the PC by itself.'
        Write-Host ''
        $a = ([string](Read-Host ' Number = switch on/off,  Enter = start,  Q = quit')).Trim()
        if ($a -eq '') { break }
        if ($a -match '^[qQ]$') { exit 2 }
        foreach ($w in ($a -split '[ ,;]+')) {
            $x = 0
            if ([int]::TryParse($w, [ref]$x) -and $x -ge 1 -and $x -le $Items.Count) { $key = $Items[$x - 1][0]; $On[$key] = -not $On[$key] }
        }
    }
    Clear-Host
}

# ------------------------------------------------ the log, on the Desktop ---
# The Desktop may live in OneDrive or on a server; Windows keeps the real place
# in the registry.
$places = @()
try {
    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Sid\$CV\Explorer\User Shell Folders")
    $raw = [string]$k.GetValue('Desktop', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $k.Dispose()
    if ($raw) { $places += [Environment]::ExpandEnvironmentVariables(($raw -ireplace '%USERPROFILE%', $UserDir.Replace('$', '$$'))) }
} catch { }
$places += (Join-Path $UserDir 'Desktop')
$places += [Environment]::GetFolderPath('CommonDesktopDirectory')
$logName = 'Windows11_Setup_Log_{0}_{1}.txt' -f $env:COMPUTERNAME, [DateTime]::Now.ToString('yyyy-MM-dd_HHmmss', $Inv)
foreach ($p in $places) {
    try {
        if (-not (Test-Path -LiteralPath $p -PathType Container)) { continue }
        $f = Join-Path $p $logName
        [IO.File]::WriteAllBytes($f, [byte[]](0xEF, 0xBB, 0xBF))
        $LogFile = $f
        break
    } catch { }
}
if (-not $LogFile) { Stop-Setup 'the log could not be created on the Desktop.' }

function Add-LogLine([string]$Line) { try { [IO.File]::AppendAllText($LogFile, $Line + "`r`n", (New-Object Text.UTF8Encoding($false))) } catch { } }
function Write-Log([string]$Level, [string]$Text) {
    $tag = @{ OK = '[ OK ]'; FAIL = '[FAIL]'; WARN = '[WARN]'; SKIP = '[skip]'; INFO = '[info]' }[$Level]
    $hue = @{ OK = 'Green'; FAIL = 'Red'; WARN = 'Yellow'; SKIP = 'DarkGray'; INFO = 'Gray' }[$Level]
    Write-Host ('{0}  {1}' -f $tag, $Text) -ForegroundColor $hue
    Add-LogLine ('{0}  {1}  {2}' -f [DateTime]::Now.ToString('HH:mm:ss', $Inv), $tag, $Text)
    if ($Count.ContainsKey($Level)) { $Count[$Level]++ }
}
function Write-Head([string]$Text) {
    Write-Host ''; Write-Host ('---- ' + $Text + ' ----') -ForegroundColor Cyan
    Add-LogLine ''; Add-LogLine ('---- ' + $Text + ' ----')
}
# Runs one item of the list. An error in it is logged and the rest carries on.
function Invoke-Step([string]$Key, [string]$Title, [scriptblock]$Body) {
    Write-Head $Title
    if (-not $On[$Key]) { Write-Log 'SKIP' 'switched off'; return }
    try { & $Body } catch { Write-Log 'FAIL' $_.Exception.Message }
}
# Runs a Windows program quietly and returns its exit code. What it printed is
# logged only when it failed.
function Invoke-Native([string]$Exe, [string[]]$ArgList) {
    $ErrorActionPreference = 'Continue'
    $out = @(& (Join-Path $env:SystemRoot ('System32\' + $Exe)) @ArgList 2>&1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    $rc = $LASTEXITCODE
    if ($rc -ne 0) { foreach ($o in $out) { Add-LogLine ('              ' + $o) } }
    return $rc
}
# One registry value. Hive is LocalMachine or Users.
function Set-Reg([string]$Hive, [string]$Path, [string]$Name, [string]$Kind, $Value) {
    $k = [Microsoft.Win32.Registry]::$Hive.CreateSubKey($Path)
    try { $k.SetValue($Name, $Value, [Microsoft.Win32.RegistryValueKind]$Kind) } finally { $k.Dispose() }
}
# A list of values; logs one line for all of them, plus one per failure.
function Set-RegList([string]$Hive, [string]$Prefix, $Rows, [string]$What) {
    $bad = 0
    foreach ($r in $Rows) {
        try { Set-Reg $Hive ($Prefix + $r[1]) $r[2] $r[3] $r[4] }
        catch { $bad++; Write-Log 'INFO' ('{0} was refused: {1}' -f $r[2], $_.Exception.Message) }
    }
    if ($bad) { Write-Log 'WARN' ('{0} - {1} of {2} values could not be set' -f $What, $bad, @($Rows).Count) }
    else { Write-Log 'OK' $What }
}
# One computer policy (a DWord), set the way gpedit.msc does: in the local Group
# Policy, which Windows then applies itself. Uses the policy file functions of the
# BitLocker part at the end of this file. Other policies in there are kept.
function Set-LocalPolicy([string]$Path, [string]$Name, [int]$Value) {
    $part = ([IO.File]::ReadAllText($env:W11_SELF) -split ('#__WIN11_' + 'BITLOCKER__'))[1]
    . ([scriptblock]::Create(($part -split '(?m)^# -+ (?:Registry\.pol I/O|verification) -+\s*$')[1]))
    $root = Join-Path $env:SystemRoot 'System32\GroupPolicy'
    $pol = Join-Path $root 'Machine\Registry.pol'
    New-Item -ItemType Directory -Path (Join-Path $root 'Machine') -Force | Out-Null
    $old = Read-PolFile -Path $pol
    if (Test-Path -LiteralPath $pol) { Copy-Item -LiteralPath $pol -Destination ('{0}.bak-{1}' -f $pol, [DateTime]::Now.ToString('yyyyMMdd-HHmmss', $Inv)) -Force }
    $new = @($old | Where-Object { -not ($_.Key -ieq $Path -and $_.ValueName -ieq $Name) })
    $new += [PSCustomObject]@{ Key = $Path; ValueName = $Name; Type = 4; Data = [BitConverter]::GetBytes([int]$Value) }
    [void](Write-PolFile -Path $pol -Entries $new)
    [void](Update-GptIni -Path (Join-Path $root 'gpt.ini'))
    [void](Invoke-Native 'gpupdate.exe' @('/target:computer', '/force'))
}
# Starts something as the signed-in user, without administrator rights.
function Start-AsUser([string]$Exe, [string]$Arguments) {
    $n = 'Win11Setup-' + [guid]::NewGuid().ToString('N')
    try {
        if ($Arguments) { $act = New-ScheduledTaskAction -Execute $Exe -Argument $Arguments } else { $act = New-ScheduledTaskAction -Execute $Exe }
        $pri = New-ScheduledTaskPrincipal -UserId $Sid -LogonType Interactive -RunLevel Limited
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
        Register-ScheduledTask -TaskName $n -Action $act -Principal $pri -Settings $set -Force | Out-Null
        Start-ScheduledTask -TaskName $n
        Start-Sleep -Seconds 3
    } finally { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue }
}

Add-LogLine '============================================================'
Add-LogLine ' Windows 11 setup log'
Add-LogLine (' Computer : ' + $env:COMPUTERNAME)
Add-LogLine (' User     : ' + $UserName)
Add-LogLine (' Windows  : {0} {1}, build {2}.{3}' -f $Nt.EditionID, $Nt.DisplayVersion, $Build, $Nt.UBR)
Add-LogLine (' Started  : ' + [DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss', $Inv))
Add-LogLine (' Script   : ' + $Version)
Add-LogLine ' Note     : this log names your PC, user, accounts and network adapters. Check it before you share it.'
Add-LogLine '============================================================'
Write-Host (' Log: ' + $LogFile)

$Laptop = $false
try { foreach ($c in @(Get-CimInstance Win32_SystemEnclosure | ForEach-Object { $_.ChassisTypes })) { if (8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 -contains $c) { $Laptop = $true } } } catch { }
try { if (Get-CimInstance Win32_Battery) { $Laptop = $true } } catch { }
$Domain = $false
try { $Domain = [bool](Get-CimInstance Win32_ComputerSystem).PartOfDomain } catch { }

# --------------------------------------------------- per-user settings ---
# item, key, name, type, value - used for this user and for new accounts.
$adv = "$CV\Explorer\Advanced"
$cdm = "$CV\ContentDeliveryManager"
$ntf = "$CV\Notifications\Settings"
$PerUser = @(
    @('TASKBAR', $adv, 'TaskbarAl', 'DWord', 0),
    @('TASKBAR', $adv, 'IconSizePreference', 'DWord', 1),
    @('TASKBAR', $adv, 'ShowSystrayDateTimeValueName', 'DWord', 1),
    @('TASKBAR', $adv, 'ShowClockInNotificationCenter', 'DWord', 1),
    @('TASKBAR', $adv, 'ShowSecondsInSystemClock', 'DWord', [int](-not $Laptop)),
    @('TASKBAR', "$adv\TaskbarDeveloperSettings", 'TaskbarEndTask', 'DWord', 1),
    @('TASKBAR', 'Software\Microsoft\TabletTip\1.7', 'EmojiAndMoreIconVisibilityState', 'DWord', 2),
    @('NOWEBSEARCH', 'Software\Policies\Microsoft\Windows\Explorer', 'DisableSearchBoxSuggestions', 'DWord', 1),
    @('NONAGS', "$CV\UserProfileEngagement", 'ScoobeSystemSettingEnabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SystemPaneSuggestionsEnabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContentEnabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContent-310093Enabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContent-338389Enabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContent-338393Enabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContent-353694Enabled', 'DWord', 0),
    @('NONAGS', $cdm, 'SubscribedContent-353696Enabled', 'DWord', 0),
    @('NONAGS', $adv, 'Start_IrisRecommendations', 'DWord', 0),
    @('NONAGS', "$CV\SystemSettings\AccountNotifications", 'EnableAccountNotifications', 'DWord', 0),
    @('NONAGS', "$ntf\Windows.SystemToast.BackupReminder", 'Enabled', 'DWord', 0),
    @('CLIPBOARD', 'Software\Microsoft\Clipboard', 'EnableClipboardHistory', 'DWord', 1),
    @('LOCK', 'Control Panel\Desktop', 'ScreenSaveActive', 'String', '1'),
    @('LOCK', 'Control Panel\Desktop', 'ScreenSaveTimeOut', 'String', '1800'),
    @('LOCK', 'Control Panel\Desktop', 'SCRNSAVE.EXE', 'String', (Join-Path $env:SystemRoot 'System32\scrnsave.scr')),
    @('LOCK', 'Software\Policies\Microsoft\Windows\Control Panel\Desktop', 'ScreenSaverIsSecure', 'String', '1')
)
if ($Laptop) { $PerUser += , @('TASKBAR', $adv, 'IsBatteryPercentageEnabled', 'DWord', 1) }
function Get-Rows([string]$Key) { return , @($PerUser | Where-Object { $_[0] -eq $Key }) }

# The Settings button next to Power in Start: one 16-byte id per button.
$SettingsButton = [byte[]](0x86, 0x08, 0x73, 0x52, 0xAA, 0x51, 0x43, 0x42, 0x9F, 0x7B, 0x27, 0x76, 0x58, 0x46, 0x59, 0xD4)

Invoke-Step 'TASKBAR' 'Taskbar, clock and Start' {
    Set-RegList 'Users' "$Sid\" (Get-Rows 'TASKBAR') 'Taskbar on the left, End task, emoji icon, date and time in the clock'
    # Newer Windows builds refuse this value from a script, so there it goes
    # through the local Group Policy.
    $dsh = 'SOFTWARE\Policies\Microsoft\Dsh'
    try {
        try { Set-Reg 'LocalMachine' $dsh 'AllowNewsAndInterests' 'DWord' 0 }
        catch { Write-Log 'INFO' 'Windows refused the direct Widgets setting; using Group Policy'; Set-LocalPolicy $dsh 'AllowNewsAndInterests' 0 }
        $got = (Get-ItemProperty -LiteralPath ('HKLM:\' + $dsh) -ErrorAction SilentlyContinue).AllowNewsAndInterests
        if ($null -eq $got -or $got -ne 0) { throw 'the policy did not arrive' }
        Write-Log 'OK' 'Widgets off'
    } catch { Write-Log 'WARN' ('Widgets are still on ({0}). Turn them off in Settings > Personalization > Taskbar.' -f $_.Exception.Message) }
    $k = [Microsoft.Win32.Registry]::Users.CreateSubKey("$Sid\$CV\Start")
    try {
        $now = [byte[]]@($k.GetValue('VisiblePlaces') | Where-Object { $null -ne $_ })
        $ids = @(for ($i = 0; $i + 16 -le $now.Length; $i += 16) { [BitConverter]::ToString($now, $i, 16) })
        if ($ids -notcontains [BitConverter]::ToString($SettingsButton)) { $k.SetValue('VisiblePlaces', [byte[]]($SettingsButton + $now), [Microsoft.Win32.RegistryValueKind]::Binary) }
    } finally { $k.Dispose() }
    Write-Log 'OK' 'Settings button next to Power in the Start menu'
}

$script:ResetPins = $false
$PinDir = Join-Path $UserDir 'AppData\Roaming\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
Invoke-Step 'PINS' 'Taskbar pins' {
    $pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'
    $layout = Join-Path $env:ProgramData 'Win11Setup\TaskbarLayout.xml'
    $was = [string](Get-ItemProperty -LiteralPath $pol -Name StartLayoutFile -ErrorAction SilentlyContinue).StartLayoutFile
    if ($was -and [Environment]::ExpandEnvironmentVariables($was) -ne $layout) { Write-Log 'SKIP' ('another taskbar layout is in place already: ' + $was); return }
    # PinGeneration lets people unpin these for good. A Windows build that does
    # not know it would ignore the whole file, so it is left out there.
    $gen = ''
    if ($Build -gt 26100 -or ($Build -eq 26100 -and $Nt.UBR -ge 4652) -or ($Build -eq 22631 -and $Nt.UBR -ge 5624)) { $gen = ' PinGeneration="1"' }
    $fav = ''
    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Sid\$CV\Explorer\Taskband")
    if ($k) {
        $b = [byte[]]$k.GetValue('Favorites')
        if ($b) { $fav = [Text.Encoding]::GetEncoding(28591).GetString($b).Replace([string][char]0, '') }
        $k.Dispose()
    }
    $pins = @(('        <taskbar:DesktopApp DesktopApplicationID="Microsoft.Windows.Explorer"{0}/>' -f $gen),
              ('        <taskbar:DesktopApp DesktopApplicationID="MSEdge"{0}/>' -f $gen))
    $names = 'File Explorer, Edge'
    # Copilot or Microsoft 365 Copilot: the one on the taskbar now, else the one installed.
    $apps = @(@('Microsoft.Copilot', 'App'), @('Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftOfficeHub'))
    $apps = @($apps | Sort-Object { if ($fav.Contains($_[0] + '_')) { 0 } else { 1 } }, { $_[0] })
    foreach ($a in $apps) {
        $pk = Get-AppxPackage -User $Sid -Name $a[0] -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($pk) { $pins += ('        <taskbar:UWA AppUserModelID="{0}!{1}"{2}/>' -f $pk.PackageFamilyName, $a[1], $gen); $names += ', Copilot'; break }
    }
    $xml = @('<?xml version="1.0" encoding="utf-8"?>',
             '<LayoutModificationTemplate',
             '    xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification"',
             '    xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout"',
             '    xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout"',
             '    xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout"',
             '    Version="1">',
             '  <CustomTaskbarLayoutCollection PinListPlacement="Replace">',
             '    <defaultlayout:TaskbarLayout>',
             '      <taskbar:TaskbarPinList>') + $pins + @(
             '      </taskbar:TaskbarPinList>',
             '    </defaultlayout:TaskbarLayout>',
             '  </CustomTaskbarLayoutCollection>',
             '</LayoutModificationTemplate>')
    New-Item -ItemType Directory -Path (Split-Path -Parent $layout) -Force | Out-Null
    [IO.File]::WriteAllLines($layout, [string[]]$xml, (New-Object Text.UTF8Encoding($false)))
    Set-Reg 'LocalMachine' 'SOFTWARE\Policies\Microsoft\Windows\Explorer' 'StartLayoutFile' 'ExpandString' $layout
    Set-Reg 'LocalMachine' 'SOFTWARE\Policies\Microsoft\Windows\Explorer' 'LockedStartLayout' 'DWord' 1
    # Only a taskbar nobody has changed yet is rebuilt from the list.
    $own = @(Get-ChildItem -LiteralPath $PinDir -Filter '*.lnk' -File -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -notmatch '^(File Explorer|Microsoft Edge)( \(\d+\))?$' } | ForEach-Object { $_.BaseName })
    $own += @([regex]::Matches($fav, '[A-Za-z0-9.]+_[a-z0-9]{13}![A-Za-z0-9.]+') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch 'Microsoft\.(WindowsStore|OutlookForWindows|MicrosoftOfficeHub|Copilot)_' } | Select-Object -Unique)
    if ($own.Count -eq 0) { $script:ResetPins = $true } else { Write-Log 'INFO' ('You have pins of your own, so they and their order are kept: ' + ($own -join ', ')) }
    Write-Log 'OK' ('Taskbar pins: {0}. Microsoft Store and Outlook are not on the list' -f $names)
}

Invoke-Step 'NOWEBSEARCH' 'Start menu search' {
    Set-Reg 'LocalMachine' 'SOFTWARE\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'DWord' 1
    Set-RegList 'Users' "$Sid\" (Get-Rows 'NOWEBSEARCH') 'Bing / web results off'
}

# OneDrive itself keeps working, and folders already in it stay there.
Invoke-Step 'NONAGS' 'Reminders and suggestions' {
    $rows = @(
        @('', 'SOFTWARE\Policies\Microsoft\OneDrive', 'KFMBlockOptIn', 'DWord', 1),
        @('', 'SOFTWARE\Policies\Microsoft\OneDrive', 'DisableNewAccountDetection', 'DWord', 1),
        @('', 'SOFTWARE\Policies\Microsoft\Windows\CloudContent', 'DisableWindowsConsumerFeatures', 'DWord', 1),
        @('', 'SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsBackup', 'DisableMonitoring', 'DWord', 1),
        @('', 'SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement', 'ScoobeSystemSettingEnabled', 'DWord', 0)
    )
    Set-RegList 'LocalMachine' '' $rows 'Backup prompts and suggested apps off for this PC'
    Set-RegList 'Users' "$Sid\" (Get-Rows 'NONAGS') 'Reminders and suggestions off for this user'
}

Invoke-Step 'CLIPBOARD' 'Clipboard history' { Set-RegList 'Users' "$Sid\" (Get-Rows 'CLIPBOARD') 'Clipboard history on - press Win+V' }

# Windows ignores the time-out when no screen saver is chosen, so the blank one is
# set. A screen saver this user picked already is kept.
Invoke-Step 'LOCK' 'Screen lock' {
    $rows = Get-Rows 'LOCK'
    $now = ''
    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Sid\Control Panel\Desktop")
    if ($k) { $now = [string]$k.GetValue('SCRNSAVE.EXE'); $k.Dispose() }
    if ($now -and (Test-Path -LiteralPath $now)) { $rows = @($rows | Where-Object { $_[2] -ne 'SCRNSAVE.EXE' }) }
    Set-RegList 'Users' "$Sid\" $rows 'Locks after 30 minutes without use'
}

# A laptop that never sleeps on battery runs flat, or hot in a bag, and without
# hibernation it loses open work when it does. So there only the plugged-in
# times change.
Invoke-Step 'NOSLEEP' 'Power' {
    $bad = 0
    foreach ($a in 'standby-timeout-ac', 'monitor-timeout-ac', 'hibernate-timeout-ac', 'disk-timeout-ac') {
        if ((Invoke-Native 'powercfg.exe' @('/change', $a, '0')) -ne 0) { $bad++ }
    }
    $what = 'Never sleeps while plugged in; on battery nothing changed'
    if (-not $Laptop) {
        $what = 'Never sleeps, hibernation off'
        if ((Invoke-Native 'powercfg.exe' @('/hibernate', 'off')) -ne 0) { $bad++ }
    }
    if ($bad) { Write-Log 'WARN' ('{0} power setting(s) were refused' -f $bad) } else { Write-Log 'OK' $what }
}

Invoke-Step 'PWNOEXPIRE' 'Local account passwords' {
    $n = 0
    foreach ($u in @(Get-LocalUser | Where-Object { $_.Enabled -and "$($_.PrincipalSource)" -ne 'MicrosoftAccount' })) {
        try { Set-LocalUser -Name $u.Name -PasswordNeverExpires $true; $n++ }
        catch { Write-Log 'WARN' ('{0}: {1}' -f $u.Name, $_.Exception.Message) }
    }
    Write-Log 'OK' ('Set to never expire on {0} local account(s)' -f $n)
}

Invoke-Step 'TIMESYNC' 'Clock' {
    if ($Domain) { Write-Log 'SKIP' 'this PC is in a company domain and gets its time from there'; return }
    Set-Service -Name W32Time -StartupType Automatic
    Start-Service -Name W32Time
    if ((Invoke-Native 'w32tm.exe' @('/config', '/manualpeerlist:time.windows.com,0x9 time.cloudflare.com,0x9', '/syncfromflags:manual', '/update')) -ne 0) { throw 'the time servers could not be set' }
    Restart-Service -Name W32Time -Force
    # The source is a server name once it has synced - the same in every language.
    $src = ''
    foreach ($try in 1, 2, 3, 4) {
        Start-Sleep -Seconds 3
        [void](Invoke-Native 'w32tm.exe' @('/resync', '/force'))
        $src = "$(& (Join-Path $env:SystemRoot 'System32\w32tm.exe') /query /source)".Trim()
        if ($src -match 'time\.(windows|cloudflare)\.com') { break }
    }
    if ($src -match 'time\.(windows|cloudflare)\.com') { Write-Log 'OK' ('Clock synced from ' + $src) }
    else { Write-Log 'WARN' 'Time servers set, but none answered yet. The network may block them (UDP port 123); Windows keeps trying.' }
}

Invoke-Step 'PRIVATENET' 'Network profile' {
    $p = @(Get-NetConnectionProfile | Where-Object { "$($_.NetworkCategory)" -ne 'DomainAuthenticated' })
    if ($p.Count -eq 0) { Write-Log 'SKIP' 'no network to change'; return }
    foreach ($x in $p) { Set-NetConnectionProfile -InterfaceIndex $x.InterfaceIndex -NetworkCategory Private; Write-Log 'OK' ('{0} is now Private' -f $x.Name) }
}

Invoke-Step 'RDP' 'Remote Desktop' {
    if ($Nt.EditionID -like 'Core*') { Write-Log 'SKIP' 'Windows Home cannot be reached by Remote Desktop'; return }
    Set-Reg 'LocalMachine' 'SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'UserAuthentication' 'DWord' 1
    Set-Reg 'LocalMachine' 'SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections' 'DWord' 0
    # The rule group by its id: its name is translated on each language's Windows.
    Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28752'
    Write-Log 'OK' 'Remote Desktop allowed, with Network Level Authentication'
}

Invoke-Step 'NOIPV6' 'IPv6' {
    $a = @(Get-NetAdapter | Where-Object { $_.HardwareInterface -or $_.InterfaceDescription -like '*Bluetooth*' })
    if ($a.Count -eq 0) { Write-Log 'SKIP' 'no network adapter found'; return }
    foreach ($x in $a) {
        try { Disable-NetAdapterBinding -Name $x.Name -ComponentID ms_tcpip6; Write-Log 'OK' ('IPv6 off on ' + $x.Name) }
        catch { Write-Log 'FAIL' ('{0}: {1}' -f $x.Name, $_.Exception.Message) }
    }
}

Invoke-Step 'BITLOCKER256' 'BitLocker 256-bit policy' {
    $dir = Join-Path $env:SystemRoot ('Temp\Win11Setup_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null
    try {
        $ps1 = Join-Path $dir 'BitLocker256.ps1'
        $txt = Join-Path $dir 'BitLocker256.log'
        $part = ([IO.File]::ReadAllText($env:W11_SELF) -split ('#__WIN11_' + 'BITLOCKER__'))[1]
        [IO.File]::WriteAllText($ps1, $part.Trim(), (New-Object Text.UTF8Encoding($true)))
        & $PsExe -NoProfile -ExecutionPolicy Bypass -File $ps1 -LogPath $txt | Out-Host
        $rc = $LASTEXITCODE
        if (Test-Path -LiteralPath $txt) { foreach ($l in [IO.File]::ReadAllLines($txt)) { Add-LogLine ('              ' + $l) } }
        if ($rc -eq 0) { Write-Log 'OK' 'BitLocker set to 256-bit. Drives that are encrypted already stay as they are' }
        elseif ($rc -eq 2) { Write-Log 'WARN' 'BitLocker set to 256-bit, but the Group Policy refresh reported an error' }
        else { Write-Log 'FAIL' 'The BitLocker policy was not set, or a company policy overrides it' }
    } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

Invoke-Step 'NEWUSERS' 'New accounts' {
    $rows = @($PerUser | Where-Object { $On[$_[0]] })
    if ($On['TASKBAR']) { $rows += , @('TASKBAR', "$CV\Start", 'VisiblePlaces', 'Binary', $SettingsButton) }
    if ($rows.Count -eq 0) { Write-Log 'SKIP' 'no settings to copy'; return }
    $def = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList').Default
    if ((Invoke-Native 'reg.exe' @('load', 'HKU\Win11SetupDefault', (Join-Path $def 'NTUSER.DAT'))) -ne 0) { throw 'the profile for new accounts could not be opened' }
    try { Set-RegList 'Users' 'Win11SetupDefault\' $rows ('{0} settings copied for new accounts' -f $rows.Count) }
    finally {
        # It has to be closed again, or new accounts cannot be made.
        $rc = 1
        foreach ($try in 1, 2, 3, 4, 5) {
            [gc]::Collect(); [gc]::WaitForPendingFinalizers()
            $rc = Invoke-Native 'reg.exe' @('unload', 'HKU\Win11SetupDefault')
            if ($rc -eq 0) { break }
            Start-Sleep -Seconds 2
        }
        if ($rc -ne 0) { Write-Log 'WARN' 'The profile for new accounts is still open. Restart this PC before adding an account.' }
    }
}

# ------------------------------------------------- restart the taskbar ---
if ($On['TASKBAR'] -or $On['PINS'] -or $On['NOWEBSEARCH']) {
    Write-Head 'Restarting the taskbar'
    try {
        $mine = { @(Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $Session }) }
        Get-Process -Name StartMenuExperienceHost -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $Session } | Stop-Process -Force -ErrorAction SilentlyContinue
        & $mine | Stop-Process -Force -ErrorAction SilentlyContinue
        if ($script:ResetPins) {
            # While Explorer is down: it builds the pins again from the list.
            [Microsoft.Win32.Registry]::Users.DeleteSubKeyTree("$Sid\$CV\Explorer\Taskband", $false)
            Get-ChildItem -Path (Join-Path $PinDir '*') -Include 'File Explorer*.lnk', 'Microsoft Edge*.lnk' -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        }
        # Windows brings it back by itself; start it only if it did not.
        Start-Sleep -Seconds 5
        if (@(& $mine).Count -eq 0) { Start-AsUser (Join-Path $env:SystemRoot 'explorer.exe') '' }
        Write-Log 'OK' 'Taskbar restarted'
    } catch { Write-Log 'WARN' ('Sign out and back in to see the changes: ' + $_.Exception.Message) }
}

# ------------------------------------------------------ Windows Update ---
# Drives the same service as the Settings page. Feature updates (a new Windows
# version) are left out, and nothing restarts by itself.
$script:Wu = @{ In = 0; Bad = 0; Left = 0; Reboot = $false; Tried = @{} }
function Invoke-UpdateRound($Search, [string]$Criteria, [string]$What) {
    Write-Log 'INFO' ('Searching for {0} ...' -f $What)
    $todo = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $Search.CreateUpdateSearcher().Search($Criteria).Updates) {
        $uid = $u.Identity.UpdateID
        if ($script:Wu.Tried.ContainsKey($uid)) { continue }
        if ($u.BrowseOnly -and -not $On['OPTIONAL']) { continue }
        $upgrade = $false
        foreach ($c in $u.Categories) { if ($c.CategoryID -eq '3689bdc8-b205-4af4-8d4a-a63924c5e9d5') { $upgrade = $true } }
        if ($upgrade) { $script:Wu.Tried[$uid] = $true; Write-Log 'SKIP' ('{0} - a new Windows version, install it from Settings if you want it' -f $u.Title); continue }
        if ($u.InstallationBehavior.CanRequestUserInput) { $script:Wu.Tried[$uid] = $true; $script:Wu.Left++; Write-Log 'SKIP' ('{0} - asks questions, install it from Settings' -f $u.Title); continue }
        if (-not $u.EulaAccepted) { try { [void]$u.AcceptEula() } catch { } }
        Write-Log 'INFO' ('   ' + $u.Title)
        [void]$todo.Add($u)
    }
    if ($todo.Count -eq 0) { Write-Log 'INFO' '   nothing new'; return 0 }

    Write-Log 'INFO' ('Downloading {0} update(s) ...' -f $todo.Count)
    $dl = $Search.CreateUpdateDownloader()
    $dl.Updates = $todo
    try { [void]$dl.Download() } catch { Write-Log 'INFO' ('   download: ' + $_.Exception.Message) }
    $ready = New-Object -ComObject Microsoft.Update.UpdateColl
    for ($i = 0; $i -lt $todo.Count; $i++) {
        $u = $todo.Item($i)
        $script:Wu.Tried[$u.Identity.UpdateID] = $true
        if ($u.IsDownloaded) { [void]$ready.Add($u) } else { $script:Wu.Bad++; Write-Log 'FAIL' ('{0} - did not download' -f $u.Title) }
    }
    if ($ready.Count -eq 0) { return $todo.Count }

    $ins = $Search.CreateUpdateInstaller()
    $ins.Updates = $ready
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($ins.IsBusy -and $sw.Elapsed.TotalMinutes -lt 30) { Start-Sleep -Seconds 10 }
    Write-Log 'INFO' ('Installing {0} update(s) ...' -f $ready.Count)
    $res = $null
    foreach ($try in 1, 2, 3) {
        try { $res = $ins.Install(); break }
        catch { Write-Log 'INFO' ('   attempt {0}: {1}' -f $try, $_.Exception.Message); if ($try -lt 3) { Start-Sleep -Seconds 60 } }
    }
    for ($i = 0; $i -lt $ready.Count; $i++) {
        $t = $ready.Item($i).Title
        if (-not $res) { $script:Wu.Bad++; Write-Log 'FAIL' $t; continue }
        $r = $res.GetUpdateResult($i)
        # 2 = succeeded, 3 = succeeded with errors
        if ($r.ResultCode -eq 2 -or $r.ResultCode -eq 3) { $script:Wu.In++; Write-Log 'OK' $t }
        else { $script:Wu.Bad++; Write-Log 'FAIL' ('{0}  (0x{1:X8})' -f $t, $r.HResult) }
        if ($r.RebootRequired) { $script:Wu.Reboot = $true }
    }
    return $ready.Count
}
Invoke-Step 'UPDATES' 'Windows Update' {
    Write-Log 'INFO' 'This is the slow part. Everything else is done; you can use the PC meanwhile.'
    $s = New-Object -ComObject Microsoft.Update.Session
    $s.ClientApplicationID = 'Windows 11 setup'
    $soft = "IsInstalled=0 and IsHidden=0 and Type='Software'"
    try {
        [void](Invoke-UpdateRound $s $soft 'Windows updates')
        if ($On['OPTIONAL']) { [void](Invoke-UpdateRound $s "IsInstalled=0 and IsHidden=0 and Type='Driver'" 'driver updates') }
        # Some updates only show up once others are in.
        foreach ($n in 2, 3) { if ((Invoke-UpdateRound $s $soft ('Windows updates, round {0}' -f $n)) -eq 0) { break } }
    } catch {
        $e = $_.Exception
        while ($e.InnerException) { $e = $e.InnerException }
        throw ('Windows Update stopped: {0} (0x{1:X8}). Check the internet connection and the clock, then run Windows Update from Settings.' -f $e.Message, $e.HResult)
    }
    Write-Log 'INFO' ('Installed {0}, failed {1}, left for you {2}' -f $script:Wu.In, $script:Wu.Bad, $script:Wu.Left)
}

# ------------------------------------------------------------- summary ---
$last = 'Restart this PC when it suits you, so that everything takes effect.'
if ($script:Wu.Reboot) { $last = 'RESTART this PC to finish the Windows updates.' }
foreach ($l in @('', '============================================================', ' DONE',
                 ('   Succeeded : {0}' -f $Count.OK), ('   Failed    : {0}' -f $Count.FAIL),
                 ('   Warnings  : {0}' -f $Count.WARN), ('   Skipped   : {0}' -f $Count.SKIP),
                 (' Finished : ' + [DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss', $Inv)), (' ' + $last),
                 '============================================================')) { Write-Host $l -ForegroundColor Cyan; Add-LogLine $l }
Write-Host (' The log is on your Desktop: ' + $LogFile)
if (-not $Auto) {
    try { Start-AsUser (Join-Path $env:SystemRoot 'explorer.exe') ('"{0}"' -f $LogFile) } catch { }
    Write-Host ''
    [void](Read-Host ' Press Enter to close')
}
if ($Count.FAIL -gt 0) { exit 1 }
exit 0
#__WIN11_SETUP__
#__WIN11_BITLOCKER__
#Requires -Version 5.1
<#
================================================================================
 Set-BitLocker256Policy.ps1                                     v2  2026-11-18
--------------------------------------------------------------------------------
 Scripted equivalent of the manual gpedit.msc walkthrough:

   Computer Configuration
     > Administrative Templates
       > Windows Components
         > BitLocker Drive Encryption

   1. "Choose drive encryption method and cipher strength
       (Windows Vista, Windows Server 2008, Windows 7, Windows Server 2008 R2)"
       -> Enabled  /  AES 256-bit
          HKLM\SOFTWARE\Policies\Microsoft\FVE  EncryptionMethod           = 4

   2. "Choose drive encryption method and cipher strength
       (Windows 8, Windows Server 2012, Windows 8.1, Windows Server 2012 R2,
        Windows 10 [Version 1507])"
       -> Enabled  /  AES 256-bit
          HKLM\SOFTWARE\Policies\Microsoft\FVE  EncryptionMethodNoDiffuser = 4

   3. "Choose drive encryption method and cipher strength
       (Windows 10 [Version 1511] and later)"
       -> Enabled  /  XTS-AES 256-bit for OS, fixed and removable drives
          HKLM\SOFTWARE\Policies\Microsoft\FVE  EncryptionMethodWithXtsOs  = 7
          HKLM\SOFTWARE\Policies\Microsoft\FVE  EncryptionMethodWithXtsFdv = 7
          HKLM\SOFTWARE\Policies\Microsoft\FVE  EncryptionMethodWithXtsRdv = 7

 What it actually does
 ---------------------
   1. Merges those five values into the Local GPO store
      (%SystemRoot%\System32\GroupPolicy\Machine\Registry.pol), so gpedit.msc
      shows the policies as *Enabled*, and setting them back to Not configured
      in gpedit later removes them cleanly. Any other local policy already in
      that file is preserved. The old file is backed up first.
   2. Bumps the machine version in gpt.ini and registers the Registry CSE, which
      is what tells the Group Policy engine there is something new to apply.
   3. Mirrors the values into the live policy hive so they are effective
      immediately.
   4. Reads all five back and reports pass/fail per value.
   5. Reports the current encryption state of every volume on the box.
   6. LAST STEP: gpupdate /force - a full refresh, computer and user, the same
      as GPupdate-force.bat - then a quick re-read to confirm the refresh did
      not undo anything.

 v2: gpupdate /force is now a full refresh and the final step (v1 ran a
     computer-only refresh in the middle). Also safe to launch from a 32-bit
     host: System32\GroupPolicy is reached through Sysnative so Windows cannot
     quietly redirect the local policy into SysWOW64.

 Exit codes:  0 = all five values verified and Group Policy refreshed
              1 = a value did not stick (see the [FAIL] lines)
              2 = values verified, but gpupdate /force returned an error
================================================================================
#>

[CmdletBinding()]
param(
    # Undo: sets all three policies back to "Not configured" and clears the hive.
    [switch]$Revert,

    # Write and verify the policy, but leave out the final gpupdate /force.
    # The .bat uses this, then runs gpupdate /force itself as its last step.
    [switch]$NoGpUpdate,

    # Only re-read the five values and report. The .bat runs this straight
    # after its gpupdate /force to confirm the refresh did not undo anything.
    [switch]$VerifyOnly,

    # Removable drives are the one debatable choice - see the note at the end of
    # the run. AES-CBC-256 keeps USB sticks readable on pre-1511 Windows.
    # (No spaces in these values on purpose, so the .bat can pass them through
    #  powershell.exe -File without any quoting games.)
    [ValidateSet('XTS-AES-256','AES-CBC-256')]
    [string]$RemovableMethod = 'XTS-AES-256',

    [string]$LogPath
)

$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------ logging --
if (-not $LogPath) {
    $stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
    $LogPath = Join-Path $env:TEMP ("BitLocker256_{0}_{1}.log" -f $env:COMPUTERNAME, $stamp)
}

function Write-Log {
    param([string]$Message, [ValidateSet('OK','FAIL','INFO','WARN','STEP')][string]$Level = 'INFO')
    if ([string]::IsNullOrEmpty($Message)) {
        Write-Host ''
        try { Add-Content -LiteralPath $LogPath -Value '' -Encoding UTF8 } catch { }
        return
    }
    $tag = switch ($Level) {
        'OK'   { '[ OK ]' }
        'FAIL' { '[FAIL]' }
        'WARN' { '[WARN]' }
        'STEP' { '[ >> ]' }
        default { '[info]' }
    }
    $line = '{0}  {1} {2}' -f (Get-Date -Format 'HH:mm:ss'), $tag, $Message
    switch ($Level) {
        'OK'   { Write-Host $line -ForegroundColor Green }
        'FAIL' { Write-Host $line -ForegroundColor Red }
        'WARN' { Write-Host $line -ForegroundColor Yellow }
        'STEP' { Write-Host $line -ForegroundColor Cyan }
        default { Write-Host $line }
    }
    try { Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8 } catch { }
}

# --------------------------------------------------------- Registry.pol I/O --
# Format is [MS-GPREG]: "PReg" + DWORD version 1, then repeating records of
#   [ key\0 ; value\0 ; <DWORD type> ; <DWORD size> ; <size bytes of data> ]
# where the brackets and semicolons are UTF-16LE characters.

$script:U16 = [System.Text.Encoding]::Unicode

function Read-PolString {
    param([byte[]]$Bytes, [ref]$Offset)
    $start = $Offset.Value
    while ($Offset.Value + 1 -lt $Bytes.Length -and
          -not ($Bytes[$Offset.Value] -eq 0 -and $Bytes[$Offset.Value + 1] -eq 0)) {
        $Offset.Value += 2
    }
    $text = $script:U16.GetString($Bytes, $start, $Offset.Value - $start)
    $Offset.Value += 2                      # step over the NUL terminator
    return $text
}

function Expect-PolChar {
    param([byte[]]$Bytes, [ref]$Offset, [string]$Char)
    $got = $script:U16.GetString($Bytes, $Offset.Value, 2)
    if ($got -ne $Char) {
        throw ("Registry.pol is malformed: expected '{0}' at offset {1} but found '{2}'." -f $Char, $Offset.Value, $got)
    }
    $Offset.Value += 2
}

function Read-PolFile {
    param([string]$Path)
    $entries = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $Path)) { return , $entries }

    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -eq 0) { return , $entries }
    if ($bytes.Length -lt 8) { throw "Registry.pol is too short to be valid." }
    if ([System.Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'PReg') {
        throw "Registry.pol does not start with the PReg signature."
    }

    $i = 8
    while ($i -lt $bytes.Length) {
        # tolerate trailing padding
        if ($i + 1 -ge $bytes.Length) { break }
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char '['
        $key   = Read-PolString -Bytes $bytes -Offset ([ref]$i)
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char ';'
        $value = Read-PolString -Bytes $bytes -Offset ([ref]$i)
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char ';'
        $type  = [System.BitConverter]::ToUInt32($bytes, $i); $i += 4
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char ';'
        $size  = [System.BitConverter]::ToUInt32($bytes, $i); $i += 4
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char ';'
        $data  = New-Object byte[] $size
        if ($size -gt 0) { [Array]::Copy($bytes, $i, $data, 0, $size) }
        $i += $size
        Expect-PolChar -Bytes $bytes -Offset ([ref]$i) -Char ']'

        [void]$entries.Add([PSCustomObject]@{
            Key       = $key
            ValueName = $value
            Type      = $type
            Data      = $data
        })
    }
    return , $entries
}

function Write-PolFile {
    param([string]$Path, $Entries)
    $ms = New-Object System.IO.MemoryStream
    $write = {
        param([byte[]]$b)
        $ms.Write($b, 0, $b.Length)
    }
    & $write ([byte[]](0x50, 0x52, 0x65, 0x67))              # "PReg"
    & $write ([System.BitConverter]::GetBytes([UInt32]1))     # version 1

    foreach ($e in $Entries) {
        & $write $script:U16.GetBytes('[')
        & $write $script:U16.GetBytes($e.Key)
        & $write ([byte[]](0, 0))
        & $write $script:U16.GetBytes(';')
        & $write $script:U16.GetBytes($e.ValueName)
        & $write ([byte[]](0, 0))
        & $write $script:U16.GetBytes(';')
        & $write ([System.BitConverter]::GetBytes([UInt32]$e.Type))
        & $write $script:U16.GetBytes(';')
        & $write ([System.BitConverter]::GetBytes([UInt32]$e.Data.Length))
        & $write $script:U16.GetBytes(';')
        if ($e.Data.Length -gt 0) { & $write ([byte[]]$e.Data) }
        & $write $script:U16.GetBytes(']')
    }
    $bytes = $ms.ToArray()
    $ms.Dispose()
    [System.IO.File]::WriteAllBytes($Path, $bytes)
    return $bytes.Length
}

# ---------------------------------------------------------------- gpt.ini ----
# Version is a DWORD: high word = user version, low word = computer version.
# Bumping the computer half is what makes the GP engine treat the local GPO as
# changed. The two GUIDs are the Registry client-side extension and the
# Administrative Templates snap-in - the same pair gpedit.msc writes.

$script:RegistryCse = '[{35378EAC-683F-11D2-A89A-00C04FBBCFA2}{D02B1F72-3407-48AE-BA88-E8213C6761F1}]'

function Update-GptIni {
    param([string]$Path)

    $general = @{}
    $order   = New-Object System.Collections.ArrayList
    if (Test-Path -LiteralPath $Path) {
        foreach ($line in (Get-Content -LiteralPath $Path)) {
            if ($line -match '^\s*\[') { continue }
            if ($line -match '^\s*([^=]+?)\s*=\s*(.*)$') {
                $k = $Matches[1]; $v = $Matches[2]
                if (-not $general.ContainsKey($k)) { [void]$order.Add($k) }
                $general[$k] = $v
            }
        }
    }

    # Bump the computer half of the version.  UInt32, not Int32: a box whose user
    # version is above 32767 makes the combined number overflow a signed int, and
    # [int]::TryParse then silently fails and resets the version to 1.
    [uint32]$current = 0
    foreach ($k in @($general.Keys)) {
        if ($k -ieq 'Version') { [void][uint32]::TryParse($general[$k].Trim(), [ref]$current) }
    }
    $userVer    = [uint32](($current -shr 16) -band 0xFFFF)
    $machineVer = [uint32](($current -band 0xFFFF) + 1)
    if ($machineVer -gt 0xFFFF) { $machineVer = [uint32]1 }
    $newVersion = [uint32](($userVer -shl 16) -bor $machineVer)

    # make sure the Registry CSE is registered
    $cse = ''
    foreach ($k in @($general.Keys)) {
        if ($k -ieq 'gPCMachineExtensionNames') { $cse = $general[$k] }
    }
    if ([string]::IsNullOrWhiteSpace($cse)) {
        $cse = $script:RegistryCse
    } elseif ($cse -notmatch '35378EAC-683F-11D2-A89A-00C04FBBCFA2') {
        $cse = $cse + $script:RegistryCse
    }

    $out = New-Object System.Collections.ArrayList
    [void]$out.Add('[General]')
    foreach ($k in $order) {
        if ($k -ieq 'Version' -or $k -ieq 'gPCMachineExtensionNames') { continue }
        [void]$out.Add(('{0}={1}' -f $k, $general[$k]))
    }
    [void]$out.Add(('gPCMachineExtensionNames={0}' -f $cse))
    [void]$out.Add(('Version={0}' -f $newVersion))

    Set-Content -LiteralPath $Path -Value $out -Encoding ASCII -Force
    return [PSCustomObject]@{ Old = $current; New = $newVersion; User = $userVer; Machine = $machineVer }
}

# ----------------------------------------------------------- verification ----
# Compares the live policy hive with what this run expects. -Quiet only speaks
# up about values that are wrong. Returns 0 when everything matches, 1 if not.

function Test-FvePolicy {
    param([switch]$Quiet)
    $bad = 0
    foreach ($t in $Targets) {
        $actual = $null
        try { $actual = (Get-ItemProperty -LiteralPath $FveHive -Name $t.Name -ErrorAction Stop).$($t.Name) } catch { }

        if ($Revert) {
            if ($null -eq $actual) {
                if (-not $Quiet) { Write-Log ('{0,-27} cleared' -f $t.Name) 'OK' }
            } else {
                $bad = 1
                Write-Log ('{0,-27} still present (= {1})' -f $t.Name, $actual) 'FAIL'
            }
        } elseif ($actual -eq $t.Value) {
            if (-not $Quiet) { Write-Log ('{0,-27} = {1}  {2,-16}  <- {3}' -f $t.Name, $actual, $t.Means, $t.Policy) 'OK' }
        } else {
            $bad = 1
            $shown = if ($null -eq $actual) { '<missing>' } else { $actual }
            Write-Log ('{0,-27} = {1}  (expected {2})  <- {3}' -f $t.Name, $shown, $t.Value, $t.Policy) 'FAIL'
        }
    }
    return $bad
}

# Run straight after gpupdate /force: one line when all is well, an explanation
# when the refresh put something else back.
function Confirm-AfterRefresh {
    $bad = Test-FvePolicy -Quiet
    if ($bad -eq 0) {
        if ($Revert) { Write-Log 'Confirmed after the refresh: the five values are still cleared.' 'OK' }
        else         { Write-Log 'Confirmed after the refresh: all five values are still in place.' 'OK' }
    } else {
        Write-Log 'The refresh changed the values above, so something else is overriding' 'FAIL'
        Write-Log 'local policy on this machine - most likely a domain GPO or an MDM' 'FAIL'
        Write-Log 'BitLocker profile. Check gpresult /h and the MDM profile.' 'FAIL'
    }
    return $bad
}

# ---------------------------------------------------------------- gpupdate ---
# A full gpupdate /force - computer AND user - the same as GPupdate-force.bat.
# "N" goes in on stdin so a "log off / restart now? (Y/N)" prompt is answered
# No: an unattended run can never hang on it or kick the user out. Output is
# streamed to the console and the log as it arrives.

function Invoke-GpUpdateForce {
    $exe    = Join-Path $script:Sys32 'gpupdate.exe'
    $rc     = -1
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'      # stderr text must not become a terminating error
    try {
        'N' | & $exe /force 2>&1 | ForEach-Object {
            $text = "$_".Trim()
            if ($text) { Write-Log ('  {0}' -f $text) }
        }
        $rc = $LASTEXITCODE
    } catch {
        Write-Log ('gpupdate could not be started: {0}' -f $_.Exception.Message) 'FAIL'
    } finally {
        $ErrorActionPreference = $oldEap
    }
    return $rc
}

# ================================================================== settings ==

$FveKey     = 'SOFTWARE\Policies\Microsoft\FVE'      # relative form, for Registry.pol
$FveHive    = 'HKLM:\SOFTWARE\Policies\Microsoft\FVE'
if ($RemovableMethod -eq 'AES-CBC-256') { $RdvValue = 4; $RdvLabel = 'AES-CBC 256-bit' }
else                                    { $RdvValue = 7; $RdvLabel = 'XTS-AES 256-bit' }

$Targets = @(
    [PSCustomObject]@{ Name = 'EncryptionMethod';            Value = 4;         Means = 'AES 256-bit';        Policy = 'Vista / 2008 / 7 / 2008 R2' }
    [PSCustomObject]@{ Name = 'EncryptionMethodNoDiffuser';  Value = 4;         Means = 'AES 256-bit';        Policy = 'Win 8 / 2012 / 8.1 / 2012 R2 / Win10 1507' }
    [PSCustomObject]@{ Name = 'EncryptionMethodWithXtsOs';   Value = 7;         Means = 'XTS-AES 256-bit';    Policy = 'Win10 1511+  (operating system drives)' }
    [PSCustomObject]@{ Name = 'EncryptionMethodWithXtsFdv';  Value = 7;         Means = 'XTS-AES 256-bit';    Policy = 'Win10 1511+  (fixed data drives)' }
    [PSCustomObject]@{ Name = 'EncryptionMethodWithXtsRdv';  Value = $RdvValue; Means = $RdvLabel;            Policy = 'Win10 1511+  (removable data drives)' }
)

# A 32-bit host (some RMM agents) has System32 silently redirected to SysWOW64,
# and System32\GroupPolicy is not exempt - the local policy would land where
# the GP engine never looks. Sysnative is the documented way back to the real
# System32 from a 32-bit process. (HKLM\SOFTWARE\Policies is a shared key, so
# the registry side needs no such help.)
$script:Sys32 = Join-Path $env:SystemRoot 'System32'
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $script:Sys32 = Join-Path $env:SystemRoot 'Sysnative'
}

# ====================================================================== run ===

# -- verify-only: what the .bat runs straight after its gpupdate /force -------
# (Reading the policy hive needs no elevation, so this comes first.)
if ($VerifyOnly) {
    exit (Confirm-AfterRefresh)
}

$mode = if ($Revert) { 'REVERT' } else { 'APPLY' }
Write-Log ('BitLocker 256-bit policy - {0} on {1}' -f $mode, $env:COMPUTERNAME) 'STEP'
Write-Log ("Log file: {0}" -f $LogPath)

# -- elevation --------------------------------------------------------------
$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Log 'Not running elevated. Re-run this as administrator.' 'FAIL'
    exit 1
}
$bits = if ([Environment]::Is64BitProcess) { '64-bit' } else { '32-bit' }
Write-Log ('Running as {0} (elevated, {1} PowerShell)' -f $identity.Name, $bits)

$gpRoot  = Join-Path $script:Sys32 'GroupPolicy'
$polDir  = Join-Path $gpRoot 'Machine'
$polFile = Join-Path $polDir 'Registry.pol'
$gptIni  = Join-Path $gpRoot 'gpt.ini'

# -- 1. Local GPO store -----------------------------------------------------
Write-Log 'Step 1 - updating the Local Group Policy store (Registry.pol)' 'STEP'

if (-not (Test-Path -LiteralPath $polDir)) {
    New-Item -Path $polDir -ItemType Directory -Force | Out-Null
    Write-Log ('Created {0}' -f $polDir)
}
if (-not (Test-Path -LiteralPath $gpRoot)) {
    New-Item -Path $gpRoot -ItemType Directory -Force | Out-Null
}
& attrib.exe +h +s "$gpRoot" 2>$null | Out-Null

$entries = Read-PolFile -Path $polFile
Write-Log ('Existing policy entries found: {0}' -f $entries.Count)

if (Test-Path -LiteralPath $polFile) {
    $backup = '{0}.bak-{1}' -f $polFile, (Get-Date -Format 'yyyyMMdd-HHmmss')
    Copy-Item -LiteralPath $polFile -Destination $backup -Force
    Write-Log ('Backed up existing Registry.pol to {0}' -f $backup)
}

# drop any previous copies of our five values, whatever they were set to
$names = $Targets | ForEach-Object { $_.Name }
$kept  = New-Object System.Collections.ArrayList
foreach ($e in $entries) {
    $isOurs = ($e.Key -ieq $FveKey) -and ($names -contains $e.ValueName)
    if ($isOurs) {
        Write-Log ('Removing previous entry {0} = {1}' -f $e.ValueName, ([System.BitConverter]::ToUInt32($e.Data,0)))
    } else {
        [void]$kept.Add($e)
    }
}

if (-not $Revert) {
    foreach ($t in $Targets) {
        [void]$kept.Add([PSCustomObject]@{
            Key       = $FveKey
            ValueName = $t.Name
            Type      = 4                                    # REG_DWORD
            Data      = [System.BitConverter]::GetBytes([UInt32]$t.Value)
        })
        Write-Log ('  {0,-27} = {1}   ({2})' -f $t.Name, $t.Value, $t.Means)
    }
}

$size = Write-PolFile -Path $polFile -Entries $kept
Write-Log ('Wrote {0} ({1} entries, {2} bytes)' -f $polFile, $kept.Count, $size) 'OK'

# sanity: read our own file back before we rely on it
$verifyPol = Read-PolFile -Path $polFile
$polOk = $true
foreach ($t in $Targets) {
    $hit = $verifyPol | Where-Object { $_.Key -ieq $FveKey -and $_.ValueName -ieq $t.Name }
    if ($Revert) {
        if ($hit) { $polOk = $false }
    } elseif (-not $hit -or [System.BitConverter]::ToUInt32($hit.Data, 0) -ne $t.Value) {
        $polOk = $false
    }
}
if ($polOk) { Write-Log 'Registry.pol re-read and verified' 'OK' }
else        { Write-Log 'Registry.pol did not read back as expected' 'FAIL' }

# -- 2. gpt.ini -------------------------------------------------------------
Write-Log 'Step 2 - bumping gpt.ini so the GP engine picks the change up' 'STEP'
$ver = Update-GptIni -Path $gptIni
Write-Log ('gpt.ini Version {0} -> {1}  (user {2}, machine {3})' -f $ver.Old, $ver.New, $ver.User, $ver.Machine) 'OK'

# -- 3. live policy hive ----------------------------------------------------
Write-Log 'Step 3 - mirroring the values into the live policy hive' 'STEP'
if ($Revert) {
    if (Test-Path -LiteralPath $FveHive) {
        foreach ($t in $Targets) {
            Remove-ItemProperty -LiteralPath $FveHive -Name $t.Name -Force -ErrorAction SilentlyContinue
        }
        Write-Log 'Cleared the five encryption-method values from HKLM\SOFTWARE\Policies\Microsoft\FVE' 'OK'
    } else {
        Write-Log 'FVE policy key does not exist - nothing to clear'
    }
} else {
    if (-not (Test-Path -LiteralPath $FveHive)) {
        New-Item -Path $FveHive -Force | Out-Null
        Write-Log 'Created HKLM\SOFTWARE\Policies\Microsoft\FVE'
    }
    foreach ($t in $Targets) {
        New-ItemProperty -LiteralPath $FveHive -Name $t.Name -Value $t.Value -PropertyType DWord -Force | Out-Null
    }
    Write-Log 'Live values written' 'OK'
}

# -- 4. verify --------------------------------------------------------------
Write-Log 'Step 4 - verifying HKLM\SOFTWARE\Policies\Microsoft\FVE' 'STEP'
$fail = Test-FvePolicy
if (-not $polOk) { $fail = 1 }

# -- 5. what this does and does not change ----------------------------------
Write-Log 'Step 5 - current BitLocker state on this machine' 'STEP'
$vols = $null
try { $vols = Get-BitLockerVolume -ErrorAction Stop } catch { }

if ($vols) {
    foreach ($v in $vols) {
        $method = "$($v.EncryptionMethod)"
        if (-not $method -or $method -eq 'None') { $method = '-' }
        Write-Log ('{0,-4} {1,-18} {2,3}%  method: {3}' -f $v.MountPoint, $v.VolumeStatus, $v.EncryptionPercentage, $method)
    }
    $already = $vols | Where-Object { $_.VolumeStatus -ne 'FullyDecrypted' -and "$($_.EncryptionMethod)" -notmatch '256' }
    if ($already) {
        Write-Log ''
        Write-Log 'These volumes are ALREADY encrypted with a non-256-bit method:' 'WARN'
        foreach ($v in $already) { Write-Log ('   {0}  {1}' -f $v.MountPoint, $v.EncryptionMethod) 'WARN' }
        Write-Log 'The policy does not re-encrypt them. It only applies the next time a' 'WARN'
        Write-Log 'drive is turned on, so those need decrypting and re-encrypting to move' 'WARN'
        Write-Log 'to 256-bit:  manage-bde -off <drive>  then re-enable BitLocker.' 'WARN'
    }
} else {
    Write-Log 'Get-BitLockerVolume is not available here (Home edition, BitLocker feature'
    Write-Log 'not installed, or a 32-bit PowerShell). Skipping the volume report.'
}

if (-not $Revert -and $RemovableMethod -eq 'XTS-AES-256') {
    Write-Log ''
    Write-Log 'Note: removable drives are set to XTS-AES 256-bit, so a'
    Write-Log 'USB stick encrypted from now on cannot be unlocked on Windows older than'
    Write-Log '10 v1511.'
}

# -- 6. LAST STEP: gpupdate /force --------------------------------------------
# Skipped with -NoGpUpdate - that is how the .bat calls this, because the .bat
# runs gpupdate /force itself as its own final step.
$refreshFail = 0
if (-not $NoGpUpdate) {
    Write-Log ''
    Write-Log 'Step 6 - gpupdate /force  (final step)' 'STEP'
    $gpRc = Invoke-GpUpdateForce
    if ($gpRc -eq 0) {
        Write-Log 'gpupdate /force completed' 'OK'
    } else {
        $refreshFail = 1
        Write-Log ('gpupdate /force returned exit code {0}' -f $gpRc) 'WARN'
    }
    if ((Confirm-AfterRefresh) -ne 0) { $fail = 1 }
}

# -- summary ----------------------------------------------------------------
Write-Log ''
if ($fail -ne 0) {
    Write-Log 'DONE WITH ERRORS - see the [FAIL] lines above.' 'FAIL'
    $code = 1
} elseif ($NoGpUpdate) {
    if ($Revert) { Write-Log 'Policy cleared and verified.' 'OK' }
    else         { Write-Log 'Policy written and verified.' 'OK' }
    $code = 0
} elseif ($refreshFail -ne 0) {
    Write-Log 'Policy written and verified, but gpupdate /force reported an error.' 'WARN'
    $code = 2
} else {
    if ($Revert) { Write-Log 'DONE - policies back to Not configured, Group Policy refreshed.' 'OK' }
    else         { Write-Log 'DONE - all five values verified, Group Policy refreshed.' 'OK' }
    $code = 0
}
if (-not $NoGpUpdate) { Write-Log ("Log: {0}" -f $LogPath) }

exit $code
