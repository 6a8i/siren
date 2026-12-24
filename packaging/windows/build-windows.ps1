<#
.SYNOPSIS
Assembles the Windows x64 portable ZIP and Inno Setup installer for Siren Server.

.DESCRIPTION
Takes the `dotnet publish` output (win-x64 self-contained), the built web client (`web/dist`),
and an FFmpeg bin directory (`ffmpeg.exe` + `ffprobe.exe`), stages the Windows layout with
`Siren.exe` (renamed from `jellyfin.exe`), creates `siren-server_<version>_windows-x64.zip`,
and builds `siren-server_<version>_windows-x64-setup.exe` with Inno Setup (`ISCC.exe`).
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Version,

    [Parameter(Mandatory = $true)]
    [string]$ServerDir,

    [Parameter(Mandatory = $true)]
    [string]$WebDir,

    [Parameter(Mandatory = $true)]
    [string]$FfmpegDir,

    [Parameter(Mandatory = $true)]
    [string]$OutDir,

    [switch]$SkipInstaller
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$serverPath = (Resolve-Path $ServerDir).Path
$webPath = (Resolve-Path $WebDir).Path
$ffmpegPath = (Resolve-Path $FfmpegDir).Path

foreach ($required in @(
    (Join-Path $serverPath 'jellyfin.exe'),
    (Join-Path $serverPath 'jellyfin.dll'),
    (Join-Path $webPath 'index.html'),
    (Join-Path $ffmpegPath 'ffmpeg.exe'),
    (Join-Path $ffmpegPath 'ffprobe.exe')
)) {
    if (-not (Test-Path $required)) {
        throw "build-windows.ps1: missing required file: $required"
    }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$outPath = (Resolve-Path $OutDir).Path

$stageName = "siren-server_${Version}_windows-x64"
$workDir = Join-Path ([System.IO.Path]::GetTempPath()) ("siren-win-" + [System.Guid]::NewGuid().ToString('N'))
$stageDir = Join-Path $workDir $stageName

try {
    New-Item -ItemType Directory -Force -Path (Join-Path $stageDir 'web') | Out-Null

    Copy-Item -Path (Join-Path $serverPath '*') -Destination $stageDir -Recurse -Force
    Copy-Item -Path (Join-Path $webPath '*') -Destination (Join-Path $stageDir 'web') -Recurse -Force
    Copy-Item -Path (Join-Path $ffmpegPath 'ffmpeg.exe') -Destination $stageDir -Force
    Copy-Item -Path (Join-Path $ffmpegPath 'ffprobe.exe') -Destination $stageDir -Force
    Copy-Item -Path (Join-Path $repoRoot 'LICENSE') -Destination (Join-Path $stageDir 'LICENSE') -Force

    # Rename the apphost executable to Siren.exe (it still loads jellyfin.dll next to it).
    Move-Item -Path (Join-Path $stageDir 'jellyfin.exe') -Destination (Join-Path $stageDir 'Siren.exe') -Force

    # Remove debug symbols if any were copied.
    Get-ChildItem -Path $stageDir -Filter '*.pdb' | Remove-Item -Force

    $sirenBat = @'
@echo off
"%~dp0Siren.exe" --datadir "%LOCALAPPDATA%\Siren" --webdir "%~dp0web" --ffmpeg "%~dp0ffmpeg.exe" %*
'@
    Set-Content -Path (Join-Path $stageDir 'siren.bat') -Value $sirenBat -Encoding ASCII

    $startBgVbs = @'
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run """" & dir & "\siren.bat""", 0, False
'@
    Set-Content -Path (Join-Path $stageDir 'start-background.vbs') -Value $startBgVbs -Encoding ASCII

    $readmePkg = @'
# Siren Server (Windows)

Servidor de midia derivado do Jellyfin, empacotado com o runtime .NET 10, o cliente web (`web\`) e o `ffmpeg.exe`.

## Como executar

- **Segundo plano (sem janela de console):** abra `start-background.vbs` (ou use o atalho **Siren Server** no Menu Iniciar).
- **Com console (para ver logs):** execute `siren.bat`.

Acesse `http://localhost:8096` no navegador.

Dados, configuracao, cache e logs ficam em `%LOCALAPPDATA%\Siren`. Qualquer parametro extra do servidor pode ser passado ao `siren.bat` (por exemplo: `siren.bat --datadir D:\SirenData`).

Licenca: GPL-2.0 (ver `LICENSE`). Documentacao completa em https://github.com/6a8i/siren.
'@
    Set-Content -Path (Join-Path $stageDir 'README-package.md') -Value $readmePkg -Encoding UTF8

    # Portable ZIP
    $zipPath = Join-Path $outPath "$stageName.zip"
    if (Test-Path $zipPath) {
        Remove-Item $zipPath -Force
    }
    Compress-Archive -Path $stageDir -DestinationPath $zipPath -CompressionLevel Optimal
    Write-Host "built $zipPath"

    if ($SkipInstaller) {
        Write-Host "Inno Setup skipped (-SkipInstaller)"
        return
    }

    $iscc = Get-Command 'iscc' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
    if (-not $iscc) {
        $defaultIscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
        if (Test-Path $defaultIscc) {
            $iscc = $defaultIscc
        }
    }
    if (-not $iscc) {
        throw 'build-windows.ps1: ISCC.exe (Inno Setup 6) not found in PATH or C:\Program Files (x86)\Inno Setup 6\'
    }

    $numericVersion = ($Version -split '-')[0]
    if ($numericVersion -notmatch '^\d+\.\d+\.\d+$') {
        $numericVersion = '0.0.0'
    }

    $issPath = Join-Path $PSScriptRoot 'siren.iss'
    $iconPath = Join-Path $repoRoot 'Jellyfin.Server\Jellyfin.Server.ico'

    & $iscc `
        "/DMyAppVersion=$Version" `
        "/DMyAppNumericVersion=$numericVersion" `
        "/DStageDir=$stageDir" `
        "/DOutDir=$outPath" `
        "/DIconPath=$iconPath" `
        $issPath

    if ($LASTEXITCODE -ne 0) {
        throw "ISCC.exe failed with exit code $LASTEXITCODE"
    }

    Write-Host "built $(Join-Path $outPath "siren-server_${Version}_windows-x64-setup.exe")"
}
finally {
    if (Test-Path $workDir) {
        Remove-Item -Path $workDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
