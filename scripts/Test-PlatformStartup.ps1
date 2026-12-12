[CmdletBinding()]
param([Parameter(Mandatory)][string]$GamePath, [Parameter(Mandatory)][datetime]$Since,
      [string]$PlayerLog, [switch]$IncludeSteam)
$ErrorActionPreference = 'Stop'
function Read-Stage([string]$File, [string]$Pattern) {
    if (!$File -or !(Test-Path -LiteralPath $File -PathType Leaf)) { return 'MISSING' }
    if ((Get-Item -LiteralPath $File).LastWriteTime -lt $Since) { return 'STALE' }
    if (Select-String -LiteralPath $File -Pattern $Pattern -Quiet) { return 'OBSERVED' }
    return 'UNOBSERVED'
}
$bep = Join-Path $GamePath 'BepInEx/LogOutput.log'
$steamRunning = $null
if ($IncludeSteam) { $steamRunning = @(Get-Process -Name steam -ErrorAction SilentlyContinue).Count -gt 0 }
$game = @(Get-Process -Name RecRoom -ErrorAction SilentlyContinue)
$exe = Join-Path $GamePath 'RecRoom.exe'
[pscustomobject]@{
    SteamRunningNow = $steamRunning
    SelectedGameRunningNow = $exe -in $game.Path
    GameExecutablePresent = Test-Path -LiteralPath $exe -PathType Leaf
    OpenVRFailure = Read-Stage $bep 'Could not initialize OpenVR|Init_PathRegistryNotFound'
    CertificateStage = Read-Stage $bep 'LegacyTlsAuthentication\.NotifyServerCertificate'
    DiscoveryTransportFailure = Read-Stage $bep 'Discovery failed before HTTP'
    SteamInitFailure = Read-Stage $PlayerLog 'Failed to initialize Steam Platform'
    PatchLoaded = Read-Stage $bep 'Loading \[KromaRec Patch'
    HooksInstalled = Read-Stage $bep 'KromaRec 0\.5\.5 hooks installed'
    DiscoveryAccepted = Read-Stage $bep 'RecNet discovery: service origins accepted'
}
