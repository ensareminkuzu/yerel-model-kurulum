@echo off
rem Cift tiklayarak calistirin. Kurulum betigi bu dosyanin icindedir.
setlocal DisableDelayedExpansion
title Yerel Yapay Zeka Kurulumu
set "KURULUM_BAT=%~f0"
set "KURULUM_PS1=%TEMP%\yerel-yapay-zeka-kurulum-%RANDOM%%RANDOM%.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t = [IO.File]::ReadAllText($env:KURULUM_BAT, [Text.Encoding]::UTF8); $i = $t.IndexOf('#KURULUM-' + 'BASI'); $s = $t.IndexOf([char]10, $i) + 1; [IO.File]::WriteAllText($env:KURULUM_PS1, $t.Substring($s), (New-Object Text.UTF8Encoding $true))"
if not exist "%KURULUM_PS1%" (
    echo [HATA] Kurulum hazirlanamadi.
    pause
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%KURULUM_PS1%"
set "SONUC=%ERRORLEVEL%"
del "%KURULUM_PS1%" >nul 2>&1
echo.
echo Pencereyi kapatmak icin bir tusa basin.
pause >nul
exit /b %SONUC%
#KURULUM-BASI
# ============================================================================
#  YEREL YAPAY ZEKA KURULUMU
#  Strata + Qwen4 35B A3B + OpenCode Desktop
#
#  Çalıştırma:
#      powershell -ExecutionPolicy Bypass -File .\kurulum.ps1
#
#  Bir adım hata verirse betik durur ve nedenini yazar.
#  Yeniden çalıştırıldığında kurulu programları atlar.
# ============================================================================

param(
    [int]$Port = 8080,
    [int]$UygulamaPort = 47831,
    [int]$ModelBeklemeSaniye = 900,
    [int]$KurulumBeklemeSaniye = 900
)

# ---- Ayarlar ---------------------------------------------------------------

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Baglam       = '256k'
$Kayit        = 'Yerel'
$StrataKurucu = 'https://github.com/Niko1221/Strata/releases/latest/download/install.ps1'
$StrataSurum  = 'https://api.github.com/repos/Niko1221/Strata/releases/latest'
$ModelAdi     = 'qwen4-35b-a3b-ud-q4_k_xl'
$StrataKok    = if ($env:STRATA_DATA_DIR) { $env:STRATA_DATA_DIR } else { Join-Path $env:LOCALAPPDATA 'Strata' }
$EnAzOpenCode = [version]'2.6.7'
$OpenCodeUrl  = 'https://opencode.ai/update/api/latest/desktop/opencode/opencode-desktop-win-x64.exe'

# ---- Ekran görünümü (yalnızca yazı yazar, kuruluma etkisi yoktur) ----------

$Cizgi = '─' * 74
$Kalin = '═' * 74

function Write-Giris {
    Write-Host ''
    Write-Host " $Kalin" -ForegroundColor Cyan
    Write-Host '   YEREL YAPAY ZEKA KURULUMU' -ForegroundColor White
    Write-Host '   Strata  +  Qwen4 35B A3B  +  OpenCode' -ForegroundColor Gray
    Write-Host " $Kalin" -ForegroundColor Cyan
    Write-Host ''
    Write-Host '   1  Strata altyapısı kurulur'
    Write-Host '   2  Yapay zeka modeli indirilir ve denenir   (yaklaşık 38 GB)'
    Write-Host '   3  Strata uygulaması kurulur'
    Write-Host '   4  OpenCode, Strata''ya bağlanır'
    Write-Host '   5  OpenCode kurulur                         ' -NoNewline
    Write-Host '► kurulumu siz tamamlarsınız' -ForegroundColor Yellow
    Write-Host '   6  Model yüklenir                           ' -NoNewline
    Write-Host '► düğmeye siz basarsınız' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '   Kurulum bitene kadar bu pencereyi kapatmayın.' -ForegroundColor Gray
}

function Write-Adim([int]$No, [string]$Baslik, [string]$Aciklama) {
    Write-Host ''
    Write-Host ''
    Write-Host " $Cizgi" -ForegroundColor Cyan
    Write-Host "   ADIM $No / 6   " -ForegroundColor Cyan -NoNewline
    Write-Host ('■' * $No) -ForegroundColor Green -NoNewline
    Write-Host ('□' * (6 - $No)) -ForegroundColor DarkGray -NoNewline
    Write-Host "   $Baslik" -ForegroundColor White
    Write-Host " $Cizgi" -ForegroundColor Cyan
    Write-Host "   $Aciklama" -ForegroundColor Gray
    Write-Host ''
}

function Write-Bilgi([string]$Metin) { Write-Host "   ...      $Metin" -ForegroundColor Gray }
function Write-Tamam([string]$Metin) { Write-Host '   [TAMAM]  ' -ForegroundColor Green -NoNewline; Write-Host $Metin }

# Başka programların kendi yazdığı satırları ayırır.
function Write-CiktiBasi([string]$Program) {
    Write-Host ''
    Write-Host "   ┌── $Program çıktısı (teknik ayrıntı, bir şey yapmanız gerekmez)" -ForegroundColor DarkCyan
}
function Write-CiktiSonu([string]$Program) {
    Write-Host "   └── $Program çıktısı bitti" -ForegroundColor DarkCyan
    Write-Host ''
}

function Write-SiraSizde([string]$Baslik, [string[]]$Maddeler) {
    Write-Host ''
    Write-Host "   $('═' * 70)" -ForegroundColor Yellow
    Write-Host "   ► SIRA SİZDE: $Baslik" -ForegroundColor Yellow
    Write-Host ''
    $no = 0
    foreach ($madde in $Maddeler) { $no++; Write-Host "     $no. $madde" -ForegroundColor White }
    Write-Host "   $('═' * 70)" -ForegroundColor Yellow
    Write-Host ''
}

function Write-Bitis {
    Write-Host ''
    Write-Host ''
    Write-Host " $Kalin" -ForegroundColor Green
    Write-Host '   KURULUM TAMAMLANDI' -ForegroundColor Green
    Write-Host " $Kalin" -ForegroundColor Green
    Write-SiraSizde 'OpenCode''u kullanmaya başlayın' @(
        'OpenCode Desktop''ı kapatıp yeniden açın.',
        'Model listesinde yalnızca Strata modelinin göründüğünü kontrol edin.',
        '"Qwen4-35B-A3B (Strata, local)" modelini seçin.',
        'Proje klasörünüzü açıp şunu gönderin: Bu projeyi kısaca özetle.'
    )
    Write-Host '   HER GÜN' -ForegroundColor Cyan
    Write-Host '     İşe başlarken   Strata uygulamasını açın, Load model düğmesine basın.'
    Write-Host '     İş bitince      Unload model düğmesine basın.'
    Write-Host ''
}

function Stop-Kurulum([string]$Metin) {
    Write-Host ''
    Write-Host "   $('═' * 70)" -ForegroundColor Red
    Write-Host '   [HATA]  KURULUM DURDU' -ForegroundColor Red
    Write-Host ''
    Write-Host "     $Metin" -ForegroundColor White
    Write-Host ''
    Write-Host '     Sorunu giderip betiği yeniden çalıştırın.' -ForegroundColor Gray
    Write-Host "   $('═' * 70)" -ForegroundColor Red
    Write-Host ''
    exit 1
}

# ---- Kontroller ------------------------------------------------------------

# strata komutunun yeri; kurulu değilse boş döner.
function Get-StrataYolu {
    $komut = Get-Command strata -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($komut) { return $komut.Name }
    $yol = Join-Path $StrataKok 'terminal\current\bin\strata.cmd'
    if (Test-Path $yol) { return $yol }
    return $null
}

# Terminalde başlatılan model yanıt veriyor mu?
function Test-ModelHazir {
    try {
        $durum = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/health" -TimeoutSec 5
        return ($durum.loaded -ne $false)
    } catch { return $false }
}

# Strata uygulamasında yüklü olan modelin kaydı; uygulama kapalıysa ya da model yüklü değilse boş döner.
function Get-UygulamaModeli {
    try {
        $liste = Invoke-RestMethod -Uri "http://127.0.0.1:$UygulamaPort/v1/models" -TimeoutSec 5
        return @($liste.data | Where-Object { $_.id -match 'ud-q4_k_xl$' })[0]
    } catch { return $null }
}

# Kurulu programın yeri; yoksa ya da istenen sürümden eskiyse boş döner.
function Get-KuruluProgram([string]$AdDeseni, [version]$EnAz) {
    $anahtarlar = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                  'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                  'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $kayitlar = Get-ItemProperty $anahtarlar -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match $AdDeseni -and $_.DisplayVersion -match '^\d+\.\d+\.\d+' }
    foreach ($k in $kayitlar) {
        if ([version]($k.DisplayVersion -replace '^(\d+\.\d+\.\d+).*$', '$1') -lt $EnAz) { continue }
        $exe = ([string]$k.DisplayIcon -replace ',\d+$', '').Trim('"')
        if ($exe -and (Test-Path $exe)) { return $exe }
    }
    return $null
}

# Eski OpenCode sürümleri sağlayıcı kuralını tanımayabilir; onların üzerine güncel sürüm kurulur.
function Get-OpenCodeYolu       { Get-KuruluProgram '^OpenCode( \d|$)' $EnAzOpenCode }
function Get-StrataUygulamaYolu { Get-KuruluProgram '^Strata( \d|$)' ([version]'0.2.41') }


Write-Giris

# ============================================================================
#  ADIM 1: STRATA ALTYAPISI
#  Modeli indiren ve ayarlayan strata komutunu kurar.
# ============================================================================
Write-Adim 1 'Strata altyapısı' 'Modeli indirecek ve ayarlayacak Strata komutu kuruluyor.'
$strata = Get-StrataYolu
if (-not $strata) {
    Write-CiktiBasi 'Strata kurulum'
    try { & { Invoke-RestMethod -Uri $StrataKurucu -TimeoutSec 120 | Invoke-Expression } }
    catch { Stop-Kurulum "Strata kurulamadı: $($_.Exception.Message)" }
    Write-CiktiSonu 'Strata kurulum'
    $strata = Get-StrataYolu
    if (-not $strata) { Stop-Kurulum 'Strata kuruldu ama strata komutu bulunamadı. Yeni bir PowerShell penceresi açın.' }
}
Write-Bilgi 'Strata sürümü kontrol ediliyor:'
& $strata --version
if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'Strata kurulu ama çalışmıyor (strata --version hata verdi).' }
Write-Tamam 'Strata altyapısı kurulu ve çalışıyor.'

# ============================================================================
#  ADIM 2: YAPAY ZEKA MODELİ
#  Modeli indirir, bir kez çalıştırıp dener ve kapatır.
#  Bağlamı (256K) ve CPU sınırlarını ortak model ayarına kaydeder.
# ============================================================================
Write-Adim 2 'Yapay zeka modeli' 'Qwen4 35B A3B indiriliyor, bir kez çalıştırılıp deneniyor.'
if (Get-UygulamaModeli) {
    Write-Tamam 'Model Strata uygulamasında zaten yüklü, bu adım atlandı.'
} else {
    Write-Bilgi 'İlk indirme yaklaşık 38 GB. En uzun süren adım budur.'
    Write-Bilgi 'Yarıda kalırsa betiği yeniden çalıştırın, kaldığı yerden devam eder.'
    Write-CiktiBasi 'Strata'
    & $strata launch --family qwen4-35b-a3b --model UD-Q4_K_XL --context $Baglam --vision off `
        --access local --port $Port --set STRATA_STAGER_SLEEP=1 --set pool-workers=4 --save-preset $Kayit --restart --yes --no-tui
    Write-CiktiSonu 'Strata'
    if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'Model başlatılamadı. Nedeni yukarıdaki Strata çıktısında yazıyor.' }

    $bitis = (Get-Date).AddSeconds($ModelBeklemeSaniye)
    while (-not (Test-ModelHazir)) {
        if ((Get-Date) -ge $bitis) { Stop-Kurulum "Model başlatıldı ama yanıt vermiyor (http://127.0.0.1:$Port)." }
        Start-Sleep -Seconds 3
    }
    Write-Bilgi 'Modele bir deneme sorusu ve bir araç çağrısı gönderiliyor.'
    Write-CiktiBasi 'Strata'
    & $strata connect opencode --context $Baglam --check
    Write-CiktiSonu 'Strata'
    if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'Model çalışıyor ama deneme sorusuna doğru yanıt vermedi.' }
    Write-Tamam 'Model indirildi ve deneme sorusunu doğru yanıtladı.'

    # Bundan sonra modeli Strata uygulaması yönetecek; terminaldeki kopya kapatılır.
    Write-Bilgi 'Deneme bitti, model kapatılıyor. Bundan sonra Strata uygulamasından açılacak.'
    & $strata launch --stop
    if ($LASTEXITCODE -ne 0 -or (Test-ModelHazir)) { Stop-Kurulum 'Deneme için açılan model kapatılamadı.' }

    # CPU sınırları, uygulamanın da kullandığı ortak model ayarına yazılır.
    $modelAyar = Join-Path $StrataKok "install\strata-$ModelAdi.json"
    try {
        $m = Get-Content $modelAyar -Raw -Encoding UTF8 | ConvertFrom-Json
        $secenek = @(); $atla = $false
        foreach ($a in @($m.user_args | Where-Object { $null -ne $_ })) {
            if ($a -eq '--pool-workers') { $atla = $true; continue }
            if ($atla) { $atla = $false; continue }
            $secenek += [string]$a
        }
        $m | Add-Member -NotePropertyName user_args -NotePropertyValue @($secenek + '--pool-workers' + '4') -Force
        if (-not $m.env) { $m | Add-Member -NotePropertyName env -NotePropertyValue ([pscustomobject]@{}) -Force }
        $m.env | Add-Member -NotePropertyName STRATA_STAGER_SLEEP -NotePropertyValue '1' -Force
        Copy-Item $modelAyar "$modelAyar.kurulum-yedek" -Force
        [IO.File]::WriteAllText($modelAyar, ($m | ConvertTo-Json -Depth 30))
        $m = Get-Content $modelAyar -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch { Stop-Kurulum "Model ayarı yazılamadı: $($_.Exception.Message)" }
    if (($m.user_args -join ' ') -notmatch '--pool-workers 4$' -or $m.env.STRATA_STAGER_SLEEP -ne '1') { Stop-Kurulum "CPU ayarları $modelAyar dosyasında bulunamadı." }
    if (($m.args -join ' ') -notmatch '--max-context 262144( |$)') { Stop-Kurulum "$modelAyar dosyasında bağlam 256K değil." }
    Write-Tamam 'Bağlam (256K) ve CPU sınırları kaydedildi.'
}

# ============================================================================
#  ADIM 3: STRATA UYGULAMASI
#  Modeli açıp kapatmak için kullanılan pencereli uygulamayı kurar.
# ============================================================================
Write-Adim 3 'Strata uygulaması' 'Modeli açıp kapatacağınız pencereli uygulama kuruluyor.'
$uygulama = Get-StrataUygulamaYolu
if (-not $uygulama) {
    Write-Bilgi 'Uygulama indiriliyor (yaklaşık 103 MB).'
    try { $paket = @((Invoke-RestMethod -Uri $StrataSurum -TimeoutSec 60).assets | Where-Object { $_.name -like 'Strata-*-windows-x64-setup.exe' })[0] }
    catch { Stop-Kurulum "Strata sürüm bilgisi alınamadı: $($_.Exception.Message)" }
    if (-not $paket) { Stop-Kurulum 'Son Strata sürümünde Windows kurulum dosyası bulunamadı.' }
    $kurucu = Join-Path $env:TEMP 'strata-setup.exe'
    Write-CiktiBasi 'İndirme'
    & curl.exe -fL --retry 3 -o $kurucu $paket.browser_download_url
    Write-CiktiSonu 'İndirme'
    if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'Strata uygulaması indirilemedi. İnternet bağlantısını kontrol edin.' }
    if ("sha256:$((Get-FileHash $kurucu -Algorithm SHA256).Hash)" -ne $paket.digest) { Stop-Kurulum 'İndirilen Strata kurulum dosyası, yayımlanan dosyayla uyuşmuyor. Dosya çalıştırılmadı.' }
    Write-Tamam 'Dosya indirildi ve doğrulandı.'
    Write-Bilgi 'Uygulama kuruluyor. Pencere açılmaz, birkaç saniye bekleyin.'
    Start-Process $kurucu -ArgumentList '/S'
    $bitis = (Get-Date).AddSeconds($KurulumBeklemeSaniye)
    while (-not ($uygulama = Get-StrataUygulamaYolu)) {
        if ((Get-Date) -ge $bitis) { Stop-Kurulum 'Strata uygulamasının kurulumu süresi içinde tamamlanmadı.' }
        Start-Sleep -Seconds 3
    }
}
Write-Tamam "Strata uygulaması kurulu: $uygulama"

# ============================================================================
#  ADIM 4: OPENCODE BAĞLANTISI
#  Strata'yı OpenCode'un ayar dosyasına ekler.
#  Strata dışındaki tüm sağlayıcıları kapatır.
# ============================================================================
Write-Adim 4 'OpenCode bağlantısı' 'OpenCode yalnızca bu bilgisayardaki modeli kullanacak şekilde ayarlanıyor.'
Write-CiktiBasi 'Strata'
& $strata connect opencode --url "http://127.0.0.1:$UygulamaPort" --model $ModelAdi --context $Baglam --write --if-unchanged --yes
Write-CiktiSonu 'Strata'
if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'OpenCode ayar dosyası yazılamadı.' }

$ayar = Join-Path $env:USERPROFILE '.config\opencode\opencode.json'
try { $icerik = Get-Content $ayar -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $icerik = $null }
if (-not $icerik.providers.strata) { Stop-Kurulum "Strata sağlayıcısı $ayar dosyasında bulunamadı." }
$adres = [string]$icerik.providers.strata.settings.baseURL
if ($adres -ne "http://127.0.0.1:$UygulamaPort/v1") { Stop-Kurulum "$ayar dosyasındaki adres Strata uygulamasının adresi değil: $adres" }
$model = $icerik.providers.strata.models.PSObject.Properties[$ModelAdi]
if (-not $model -or $icerik.model -ne "strata/$ModelAdi") { Stop-Kurulum "Varsayılan model Strata modeli değil: $($icerik.model)" }
if ($model.Value.limit.context -ne 262144) { Stop-Kurulum "$ayar dosyasında bağlam 256K değil: $($model.Value.limit.context)" }
Write-Tamam 'Strata modeli OpenCode''a eklendi (256K bağlam).'

# Yalnızca Strata: ücretsiz modeller dahil diğer tüm sağlayıcılar kapatılır.
$digerKurallar = @($icerik.policies | Where-Object { $_ -and $_.action -ne 'provider.use' })
$kurallar = $digerKurallar + @(
    [pscustomobject]@{ action = 'provider.use'; resource = '*'; effect = 'deny' },
    [pscustomobject]@{ action = 'provider.use'; resource = 'strata'; effect = 'allow' }
)
$icerik | Add-Member -NotePropertyName policies -NotePropertyValue $kurallar -Force
try {
    [IO.File]::WriteAllText($ayar, ($icerik | ConvertTo-Json -Depth 30))
    $kontrol = Get-Content $ayar -Raw -Encoding UTF8 | ConvertFrom-Json
} catch { Stop-Kurulum "Sağlayıcı kuralı $ayar dosyasına yazılamadı: $($_.Exception.Message)" }
$son = @($kontrol.policies | Where-Object { $_.action -eq 'provider.use' } | ForEach-Object { "$($_.resource)=$($_.effect)" }) -join ','
if ($son -ne '*=deny,strata=allow') { Stop-Kurulum "Sağlayıcı kuralı beklenen gibi değil: $son" }
Write-Tamam 'Ücretsiz ve internetteki diğer modeller kapatıldı.'

# ============================================================================
#  ADIM 5: OPENCODE DESKTOP
#  OpenCode Desktop'ı indirir ve kurulum penceresini açar.
# ============================================================================
Write-Adim 5 'OpenCode Desktop' 'Kod yazarken kullanacağınız uygulama kuruluyor.'
$opencode = Get-OpenCodeYolu
if (-not $opencode) {
    $kurucu = Join-Path $env:TEMP 'opencode-desktop.exe'
    Write-Bilgi 'Uygulama indiriliyor (yaklaşık 166 MB).'
    Write-CiktiBasi 'İndirme'
    & curl.exe -fL --retry 3 -o $kurucu $OpenCodeUrl
    Write-CiktiSonu 'İndirme'
    if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'OpenCode Desktop indirilemedi. İnternet bağlantısını kontrol edin.' }
    Write-SiraSizde 'OpenCode kurulumunu tamamlayın' @(
        'Açılan OpenCode kurulum penceresine geçin.',
        'Kurulumu tamamlayın.'
    )
    Write-Bilgi 'Kurulumun bitmesi bekleniyor. Bitince betik kendiliğinden devam eder.'
    Start-Process $kurucu
    $bitis = (Get-Date).AddSeconds($KurulumBeklemeSaniye)
    while (-not ($opencode = Get-OpenCodeYolu)) {
        if ((Get-Date) -ge $bitis) { Stop-Kurulum 'OpenCode Desktop kurulumu süresi içinde tamamlanmadı.' }
        Start-Sleep -Seconds 3
    }
}
Write-Tamam "OpenCode Desktop kurulu: $opencode"

# ============================================================================
#  ADIM 6: MODELİ YÜKLEME
#  Strata uygulamasını açar, Load model düğmesine basılmasını bekler.
#  Son olarak OpenCode'un kullanacağı bağlantıyı dener.
# ============================================================================
Write-Adim 6 'Modeli yükleme' 'Strata uygulaması açılıyor, modeli buradan siz yükleyeceksiniz.'
if (-not (Get-UygulamaModeli)) {
    Start-Process $uygulama
    Write-SiraSizde 'Strata penceresinde modeli yükleyin' @(
        'Models sayfasını açın.',
        'Qwen4-35B-A3B modelinin UD-Q4_K_XL sürümünü seçin.',
        'Conversation context değerini 256K yapın.',
        'Load model düğmesine basın.'
    )
    Write-Bilgi 'Modelin yüklenmesi bekleniyor. Yüklenince betik kendiliğinden devam eder.'
    $bitis = (Get-Date).AddSeconds($ModelBeklemeSaniye)
    while (-not (Get-UygulamaModeli)) {
        if ((Get-Date) -ge $bitis) { Stop-Kurulum "Model Strata uygulamasında süresi içinde yüklenmedi (http://127.0.0.1:$UygulamaPort)." }
        Start-Sleep -Seconds 3
    }
}
$yuklu = Get-UygulamaModeli
if ($yuklu.context_length -and $yuklu.context_length -ne 262144) {
    Stop-Kurulum "Model 256K yerine $($yuklu.context_length) token bağlamla yüklendi. Strata'da Unload model düğmesine basın, Conversation context değerini 256K yapıp yeniden yükleyin."
}
Write-Tamam 'Model Strata uygulamasında yüklü.'
Write-Bilgi 'OpenCode bağlantısı bir deneme sorusu ve bir araç çağrısıyla deneniyor.'
Write-CiktiBasi 'Strata'
& $strata connect opencode --url "http://127.0.0.1:$UygulamaPort" --model $ModelAdi --context $Baglam --check
Write-CiktiSonu 'Strata'
if ($LASTEXITCODE -ne 0) { Stop-Kurulum 'Strata uygulamasındaki model deneme sorusuna doğru yanıt vermedi.' }
Write-Tamam 'OpenCode bağlantısı çalışıyor.'

Write-Bitis
exit 0
