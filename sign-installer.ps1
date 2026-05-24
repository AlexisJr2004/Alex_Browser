param(
    [Parameter(Mandatory = $true)]
    [string]$CertificatePath,

    [Parameter(Mandatory = $true)]
    [securestring]$CertificatePassword,

    [string]$TimestampUrl = 'http://timestamp.digicert.com',

    [string]$SignToolPath
)

$ErrorActionPreference = 'Stop'

function Get-SignToolPath {
    param([string]$ExplicitPath)

    if ($ExplicitPath) {
        if (Test-Path $ExplicitPath) {
            return (Resolve-Path $ExplicitPath).Path
        }

        throw "No se encontró SignTool en la ruta especificada: $ExplicitPath"
    }

    $command = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($command) {
        return $command.Source
    }

    $commonPaths = @(
        "$env:ProgramFiles(x86)\Windows Kits\10\bin\*\x64\signtool.exe",
        "$env:ProgramFiles\Windows Kits\10\bin\*\x64\signtool.exe",
        "$env:ProgramFiles(x86)\Microsoft SDKs\Windows\v10.0A\bin\x64\signtool.exe"
    )

    foreach ($pattern in $commonPaths) {
        $match = Get-ChildItem -Path $pattern -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($match) {
            return $match.FullName
        }
    }

    throw 'No se encontró SignTool. Instala Windows SDK o pasa -SignToolPath con la ruta completa a signtool.exe.'
}

$signTool = Get-SignToolPath -ExplicitPath $SignToolPath
$exePath = Join-Path $PSScriptRoot 'dist-v133\Alex Browser Setup 1.2.3.exe'

if (-not (Test-Path $exePath)) {
    throw "No se encontró el instalador: $exePath"
}

$pfxPath = (Resolve-Path $CertificatePath).Path
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($CertificatePassword)
$plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)

try {
    & $signTool sign `
        /f $pfxPath `
        /p $plainPassword `
        /fd SHA256 `
        /tr $TimestampUrl `
        /td SHA256 `
        $exePath

    if ($LASTEXITCODE -ne 0) {
        throw "SignTool devolvió el código de salida $LASTEXITCODE"
    }

    Write-Host "Firma completada correctamente para: $exePath"
}
finally {
    if ($bstr -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}