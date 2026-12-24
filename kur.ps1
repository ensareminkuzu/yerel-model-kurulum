# Yerel model kurulumunu baslatir: kurulum.ps1 dosyasini indirir, calistirir, siler.
#   irm https://raw.githubusercontent.com/ensareminkuzu/yerel-model-kurulum/main/kur.ps1 | iex
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $adres = 'https://raw.githubusercontent.com/ensareminkuzu/yerel-model-kurulum/main/kurulum.ps1'
    $dosya = Join-Path ([IO.Path]::GetTempPath()) "yerel-model-kurulum-$([guid]::NewGuid().ToString('N')).ps1"
    try {
        Invoke-WebRequest $adres -OutFile $dosya -UseBasicParsing -TimeoutSec 60
        powershell.exe -NoProfile -ExecutionPolicy Bypass -File $dosya
    }
    catch {
        Write-Host "[HATA] Kurulum baslatilamadi: $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        Remove-Item $dosya -Force -ErrorAction SilentlyContinue
    }
}
