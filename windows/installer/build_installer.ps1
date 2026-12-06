$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$installerScript = Join-Path $PSScriptRoot 'SiPinjamFTI.iss'
$outputDirectory = Join-Path $projectRoot 'build\installer'
$windowsBuildDirectory = Join-Path $projectRoot 'build\windows'
$windowsEphemeralDirectory = Join-Path $projectRoot 'windows\flutter\ephemeral'
$runtimeInstaller = Join-Path $outputDirectory 'vc_redist.x64.exe'
$projectRootPrefix = $projectRoot.TrimEnd('\') + '\'

function Remove-GeneratedDirectory {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return
    }

    $resolvedPath = (Resolve-Path -LiteralPath $Path).Path.TrimEnd('\')
    if (-not $resolvedPath.StartsWith($projectRootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Direktori hasil build berada di luar proyek: $resolvedPath"
    }

    Remove-Item -LiteralPath $resolvedPath -Recurse -Force
}

$isccCandidates = @(
    (Get-Command ISCC.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1),
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
)
$iscc = $isccCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

if (-not $iscc) {
    throw 'Inno Setup 6 belum terpasang. Instal dengan: winget install --id JRSoftware.InnoSetup --exact'
}

Push-Location $projectRoot
try {
    Remove-GeneratedDirectory $windowsBuildDirectory
    Remove-GeneratedDirectory $outputDirectory
    Remove-GeneratedDirectory $windowsEphemeralDirectory

    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null

    & flutter build windows --release
    if ($LASTEXITCODE -ne 0) {
        throw "Build Flutter gagal dengan exit code $LASTEXITCODE."
    }

    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
    Write-Host 'Mengunduh Microsoft Visual C++ Runtime x64...'
    Invoke-WebRequest `
        -Uri 'https://aka.ms/vs/17/release/vc_redist.x64.exe' `
        -OutFile $runtimeInstaller

    & $iscc $installerScript
    if ($LASTEXITCODE -ne 0) {
        throw "Pembuatan installer gagal dengan exit code $LASTEXITCODE."
    }

    $setupExecutables = @(Get-ChildItem -LiteralPath $outputDirectory -Filter 'SiPinjamFTI-Windows-Setup-*.exe' -File)
    if ($setupExecutables.Count -ne 1) {
        throw "Installer tunggal tidak ditemukan. Jumlah file setup: $($setupExecutables.Count)."
    }

    Remove-GeneratedDirectory $windowsBuildDirectory
    Remove-GeneratedDirectory $windowsEphemeralDirectory
    Remove-Item -LiteralPath $runtimeInstaller -Force
    Write-Host "Installer siap: $($setupExecutables[0].FullName)"
}
finally {
    Pop-Location
}
