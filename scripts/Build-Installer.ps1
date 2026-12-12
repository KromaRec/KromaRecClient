[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PatchDll,
    [string]$DepotManifest,
    [string]$BepInExZip,
    [string]$Iscc = 'ISCC.exe',
    [switch]$StageOnly
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$patch = (Resolve-Path -LiteralPath $PatchDll).Path
$defines = @()
if ($DepotManifest) {
    $manifest = Get-Content -LiteralPath $DepotManifest
    $depots = @($manifest -match '^Content Manifest for Depot\s+')
    $ids = @($manifest -match '^Manifest ID / date\s*:')
    if ($depots.Count -ne 1 -or $ids.Count -ne 1 -or
        $depots[0] -notmatch '^Content Manifest for Depot 471711\s*$' -or
        $ids[0] -notmatch '^Manifest ID / date\s*:\s*6426603215211043630\s*/') {
        throw 'Supply the text manifest produced by DepotDownloader 3.4.0 for depot 471711, manifest 6426603215211043630.'
    }
    $files = [ordered]@{
        RecRoomExe = 'RecRoom.exe'
        GameAssembly = 'GameAssembly.dll'
        UnityPlayer = 'UnityPlayer.dll'
        GlobalMetadata = 'RecRoom_Data\il2cpp_data\Metadata\global-metadata.dat'
    }
    $defines += foreach ($key in $files.Keys) {
        $name = [regex]::Escape($files[$key]).Replace('\\', '[\\/]')
        $line = @($manifest | Where-Object { $_ -match "^\s*\d+\s+\d+\s+([0-9a-f]{40})\s+[0-9a-f]+\s+$name\s*$" })
        if ($line.Count -ne 1) { throw "Expected exactly one depot SHA-1 for $($files[$key])." }
        $null = $line[0] -match '^\s*\d+\s+\d+\s+([0-9a-f]{40})\s+'
        '#define ' + $key + 'SHA1 "' + $Matches[1].ToLowerInvariant() + '"'
    }
}
$sourceHash = (Get-FileHash -LiteralPath $patch -Algorithm SHA256).Hash
$identity = [Reflection.AssemblyName]::GetAssemblyName($patch)
if ($identity.Name -cne 'KromaRec.Patch' -or $identity.Version.ToString() -ne '0.5.5.0') {
    throw 'Build KromaRec.Patch 0.5.5 against 20230414 and pass its release DLL.'
}

$stage = Join-Path $root 'stage'
$work = Join-Path $root ('stage-' + [guid]::NewGuid())
# Keep stage stable while the compiler reads it. The OS releases this lock on exit.
$lock = [IO.File]::Open((Join-Path $root '.installer-build.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
try {
    $null = New-Item -ItemType Directory -Path $work
    foreach ($name in @('Test-LocalGame.ps1', 'Test-InteropBindings.ps1', 'loader-core-sha256.json')) {
        Copy-Item -LiteralPath (Join-Path (Split-Path $root) "scripts/$name") -Destination $work
    }
    if (!$BepInExZip) {
        $BepInExZip = Join-Path $work 'BepInEx.zip'
        Invoke-WebRequest -UseBasicParsing -OutFile $BepInExZip -Uri 'https://github.com/BepInEx/BepInEx/releases/download/v6.0.0-pre.2/BepInEx-Unity.IL2CPP-win-x64-6.0.0-pre.2.zip'
    }
    if ((Get-FileHash -LiteralPath $BepInExZip).Hash -ne '616ec7eb06cf11b2a0000e8fcef04d1b12bb58e84a2e0bdac9523234fc193ceb') {
        throw 'BepInEx 6.0.0-pre.2 Windows x64 IL2CPP SHA-256 mismatch.'
    }
    $loader = Join-Path $work 'loader'
    Expand-Archive -LiteralPath $BepInExZip -DestinationPath $loader
    $expected = @('winhttp.dll', '.doorstop_version', 'doorstop_config.ini', 'dotnet/coreclr.dll',
                  'BepInEx/core/BepInEx.Unity.IL2CPP.dll', 'BepInEx/core/0Harmony.dll')
    foreach ($file in $expected) {
        if (!(Test-Path -LiteralPath (Join-Path $loader $file) -PathType Leaf)) {
            throw "BepInEx payload missing $file."
        }
    }
    $bundled = Get-ChildItem -LiteralPath $loader -File -Force -Recurse |
        Where-Object { $_.DirectoryName -ne $loader -or $_.Name -in @('winhttp.dll', '.doorstop_version', 'doorstop_config.ini') } |
        Sort-Object FullName
    $payload = Join-Path $work 'KromaRec.Patch.dll'
    Copy-Item -LiteralPath $patch -Destination $payload
    if ((Get-FileHash -LiteralPath $payload -Algorithm SHA256).Hash -ne $sourceHash) {
        throw 'The plugin changed during staging. Build the installer again.'
    }
    $stagedIdentity = [Reflection.AssemblyName]::GetAssemblyName($payload)
    if ($stagedIdentity.FullName -cne $identity.FullName) { throw 'Staged plugin identity mismatch.' }
    Set-Content -Encoding Ascii -LiteralPath (Join-Path $work 'installed.sha256') -Value ('0.5.5 ' + $sourceHash.ToLowerInvariant())
    $defines + @('#define PatchSHA256 "' + (Get-FileHash -LiteralPath $payload).Hash + '"') |
        Set-Content -Encoding Ascii -LiteralPath (Join-Path $work 'checksums.iss')
    $loaderEntries = foreach ($item in $bundled) {
        $relative = $item.FullName.Substring($loader.Length + 1).Replace('/', '\')
        $target = '{app}'
        $sub = [IO.Path]::GetDirectoryName($relative.Replace('\', '/'))
        if ($sub) { $target += '\' + $sub.Replace('/', '\') }
        'Source: "stage\loader\' + $relative + '"; DestDir: "' + $target + '"; Flags: ignoreversion; Check: InstallLoader'
    }
    $loaderEntries | Set-Content -Encoding Ascii -LiteralPath (Join-Path $work 'loader-files.iss')
    $bundled | ForEach-Object {
        (Get-FileHash -LiteralPath $_.FullName).Hash + ' ' + $_.FullName.Substring($loader.Length + 1).Replace('/', '\')
    } | Set-Content -Encoding Ascii -LiteralPath (Join-Path $work 'loader.sha256')

    Set-Content -Encoding Ascii -LiteralPath (Join-Path $work 'loader.owner') -Value 'KromaRec Client loader 6.0.0-pre.2'
    if ($BepInExZip -eq (Join-Path $work 'BepInEx.zip')) { Remove-Item -LiteralPath $BepInExZip }
    $previous = "$work.previous"
    if (Test-Path -LiteralPath $stage) { Move-Item -LiteralPath $stage -Destination $previous }
    try {
        Move-Item -LiteralPath $work -Destination $stage
        if (!$StageOnly) {
            & $Iscc (Join-Path $root 'KromaRecSetup.iss')
            if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit code $LASTEXITCODE." }
        }
    } catch {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
        if (Test-Path -LiteralPath $previous) { Move-Item -LiteralPath $previous -Destination $stage }
        throw
    }
    if (Test-Path -LiteralPath $previous) { Remove-Item -LiteralPath $previous -Recurse -Force }
} finally {
    try {
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
    } finally { $lock.Dispose() }
}
