# Kumpulkan bukti PASIF untuk satu submission (read-only: DNS, RDAP, crt.sh, header, link keluar, redirect, favicon, screenshot).
# Pakai:  powershell -ExecutionPolicy Bypass -File .\collect-evidence.ps1 submissions\<domain>
# Hasil ditulis ke submissions\<domain>\bukti\ dengan jam WIB di setiap file. Tidak menembus blokir ISP.

param([Parameter(Mandatory=$true)][string]$Folder)
$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$dir = Resolve-Path (Join-Path $root $Folder) -ErrorAction SilentlyContinue
if (-not $dir) { $dir = Resolve-Path $Folder }
$dir = $dir.Path
$b = Join-Path $dir 'bukti'; New-Item -ItemType Directory -Force $b | Out-Null
$c = Get-Content (Join-Path $dir 'claims.json') -Raw | ConvertFrom-Json
$d = $c.seed_domain
$UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
$utf8 = New-Object Text.UTF8Encoding $false
function Now { [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'SE Asia Standard Time').ToString('yyyy-MM-dd HH:mm:ss') + ' WIB' }
function Save($name, $lines) { [IO.File]::WriteAllText((Join-Path $b $name), (($lines | Out-String)), $utf8); Write-Host "  + bukti\$name" }
function DoH($n, $t) { try { @((Invoke-RestMethod "https://cloudflare-dns.com/dns-query?name=$n&type=$t" -Headers @{accept='application/dns-json'} -TimeoutSec 15).Answer | ForEach-Object data) } catch { @() } }

Write-Host "== Kumpulkan bukti: $d ==" -ForegroundColor Cyan

# 1. DNS: resolver ISP vs Cloudflare DoH
$isp = try { (Resolve-DnsName $d -Type A -DnsOnly -ErrorAction Stop | ForEach-Object { if ($_.IPAddress) { $_.IPAddress } elseif ($_.NameHost) { $_.NameHost } }) -join ', ' } catch { 'gagal/NXDOMAIN' }
$dohA = DoH $d 'A'; $dohNS = DoH $d 'NS'
$blocked = $isp -match 'internetbaik|trustpositif|202\.3\.218|nawala|positif'
Save 'dns.txt' @("# DNS $d  diambil $(Now)", "DNS ISP (resolver lokal) : $isp", "DoH Cloudflare A        : $($dohA -join ', ')", "DoH Cloudflare NS       : $($dohNS -join ', ')", "Status                  : $(if($blocked){'DIBLOKIR di jaringan ISP ini'}else{'tidak diblokir di jaringan ISP ini'})")

# 2. RDAP (registrar, tanggal daftar, abuse)
$rd = $null
foreach ($q in @($d, (($d -split '\.')[-2..-1] -join '.'))) {
  try { $rd = Invoke-RestMethod "https://rdap.org/domain/$q" -TimeoutSec 30; $rdq = $q; break } catch {}
}
if ($rd) {
  $reg = $rd.entities | Where-Object { $_.roles -contains 'registrar' } | Select-Object -First 1
  $regName = ($reg.vcardArray[1] | Where-Object { $_[0] -eq 'fn' } | ForEach-Object { $_[3] }) -join ''
  $abuse = @($reg.entities | ForEach-Object { $_.vcardArray[1] | Where-Object { $_[0] -in 'email','tel' } | ForEach-Object { $_[3] } }) -join ', '
  $ev = ($rd.events | ForEach-Object { "$($_.eventAction)=$($_.eventDate.ToString().Substring(0,10))" }) -join '; '
  Save 'rdap.txt' @("# RDAP $rdq  diambil $(Now)", "Registrar : $regName", "Abuse     : $abuse", "Events    : $ev", "Status    : $($rd.status -join ', ')", "NS        : $(($rd.nameservers | ForEach-Object ldhName) -join ', ')")
} else { Save 'rdap.txt' @("# RDAP $d  diambil $(Now)", 'RDAP tidak tersedia') }

# 3. crt.sh (nama lain di sertifikat)
$crt = & python (Join-Path $root 'tools\osint.py') crtsh $d 2>&1
Save 'crt.txt' (@("# crt.sh $d  diambil $(Now)") + $crt)

if ($blocked) {
  Write-Host "  ! $d DIBLOKIR di jaringan ini: lewati langkah HTTP/screenshot (tidak menembus blokir)." -ForegroundColor Yellow
} else {
  # 4. Header HTTP + rantai redirect seed
  $hdr = curl.exe -s -I -L --max-redirs 5 --max-time 25 -A $UA "https://$d/" 2>&1 | Select-String -Pattern '^(HTTP|server|location|date|cf-ray|x-powered-by)' -CaseSensitive:$false | ForEach-Object { $_.Line }
  Save 'http-header.txt' (@("# HEAD https://$d/ (ikuti redirect, maks 5)  diambil $(Now)") + $hdr)

  # 5. Halaman: judul, kata kunci judol, link keluar
  $tmp = Join-Path $env:TEMP "ce-page.html"
  curl.exe -s -L --max-time 30 -A $UA -o $tmp "https://$d/" 2>$null
  $html = if (Test-Path $tmp) { [IO.File]::ReadAllText($tmp) } else { '' }
  $title = ([regex]::Match($html, '<title[^>]*>(.*?)</title>', 'Singleline,IgnoreCase')).Groups[1].Value.Trim()
  $kw = 'slot','gacor','togel','toto','maxwin','rtp','deposit','withdraw','wd ','bonus','daftar','login','pragmatic','pg soft','scatter','casino','judi','bandar','link alternatif','qris'
  $plain = ($html -replace '<script[\s\S]*?</script>','' -replace '<style[\s\S]*?</style>','' -replace '<[^>]+>',' ') -replace '\s+',' '
  $kwHit = foreach ($k in $kw) { $n = ([regex]::Matches($plain, [regex]::Escape($k), 'IgnoreCase')).Count; if ($n) { "$k=$n" } }
  # semua URL di halaman: href biasa + yang disembunyikan di script (redirect acak/JS)
  $links = [regex]::Matches($html, 'https?://[a-z0-9.-]+\.[a-z]{2,}[^"''\s<>)\\]*', 'IgnoreCase') | ForEach-Object { $_.Value } | Select-Object -Unique
  $hosts = $links | ForEach-Object { try { ([Uri]$_).Host.ToLower() } catch {} } | Where-Object { $_ -and $_ -ne $d -and $_ -notmatch 'ampproject|googleapis|gstatic|w3\.org|schema\.org|facebook|twitter|instagram|google\.com|youtube' } | Group-Object | Sort-Object Count -Descending
  Save 'halaman.txt' (@("# Halaman https://$d/  diambil $(Now)", "Ukuran HTML : $($html.Length) byte", "Judul       : $title", "Kata kunci  : $($kwHit -join ', ')", "", "Link keluar (host, jumlah):") + ($hosts | Select-Object -First 20 | ForEach-Object { "  $($_.Name) ($($_.Count))" }))

  # 6. Rantai redirect tombol/link keluar teratas (status + URL akhir saja)
  $chain = @("# Rantai redirect link keluar  diambil $(Now)")
  $seen = @{}
  foreach ($u in $links) {
    try { $h = ([Uri]$u).Host.ToLower() } catch { continue }
    if ($h -eq $d -or $seen.ContainsKey($h) -or $h -match 'ampproject|googleapis|gstatic|w3\.org|schema\.org|facebook|twitter|instagram|google\.com|youtube|postimg|imgur') { continue }
    $seen[$h] = 1
    $r = curl.exe -s -o NUL -L --max-redirs 5 --max-time 20 -A $UA -w '%{http_code} | hop:%{num_redirects} | akhir: %{url_effective}' $u
    $chain += "$u"; $chain += "   -> $r"
    if ($seen.Count -ge 6) { break }
  }
  Save 'rantai-redirect.txt' $chain

  # 7. Favicon hash (sinyal klaster)
  $fav = & python (Join-Path $root 'tools\osint.py') favicon $d 2>&1
  Save 'favicon.txt' (@("# Favicon $d  diambil $(Now)") + $fav)

  # 8. Screenshot (Edge headless InPrivate; bar URL tidak ada -> versi final ambil dari browser)
  $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
  $shot = Join-Path $env:TEMP 'ce-shot.png'; Remove-Item $shot -ErrorAction SilentlyContinue
  $p = Start-Process $edge -ArgumentList @('--headless','--inprivate','--disable-gpu','--window-size=1280,1600',"--screenshot=$shot","https://$d/") -PassThru -WindowStyle Hidden
  [void]$p.WaitForExit(60000)
  if (Test-Path $shot) { Move-Item $shot (Join-Path $b '01-home.png') -Force; Save '01-home.waktu.txt' @("Screenshot https://$d/ diambil $(Now) (Edge headless InPrivate)"); }
  else { Write-Host '  ! screenshot gagal' -ForegroundColor Yellow }
}

# 9. Arsip
$arc = & python (Join-Path $root 'tools\osint.py') archive "https://$d/" 2>&1
Save 'arsip.txt' (@("# Arsip $d  diambil $(Now)") + $arc)

Write-Host "`nSelesai $(Now). Cek folder bukti\, lalu isi dossier.html." -ForegroundColor Green
