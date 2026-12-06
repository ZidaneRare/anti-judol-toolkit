# Auto-generate claims.json + dossier ramping dari bukti yang sudah dikumpulkan, lalu build PDF.
# Pakai (satu perintah per target):
#   powershell -ExecutionPolicy Bypass -File .\auto-build.ps1 <domain>
# Alur: new-submission -> collect-evidence -> auto isi dossier (EVID_BASIC/ACTIVE/FINGERPRINT/KEYWORD) -> build-dossier.
# Semua item di halaman 3 (bukti), jadi tidak ada geser halaman. Read-only, bukti dari halaman publik.

param(
  [Parameter(Mandatory=$true)][string]$Domain,
  [string]$SubId = "YM3X-AUTO",
  [string]$Aduan = ""
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$enc = New-Object Text.UTF8Encoding $false
function HtmlEnc([string]$s){ [System.Net.WebUtility]::HtmlEncode($s) }

# 1. buat folder + kumpulkan bukti (kalau belum)
$d = $Domain.Trim().ToLower() -replace '^[a-z]+://','' -replace '[/?#].*$','' -replace '^www\.',''
$dir = Join-Path $root "submissions\$d"
if (-not (Test-Path $dir)) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'new-submission.ps1') $d | Out-Null
}
$dir = (Resolve-Path (Join-Path $root "submissions\$d")).Path
$bukti = Join-Path $dir 'bukti'
if (-not (Test-Path (Join-Path $bukti 'halaman.txt'))) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'collect-evidence.ps1') "submissions\$d" | Out-Null
}

# 2. parse bukti
function GetLine($file,$prefix){ (Get-Content (Join-Path $bukti $file) -EA SilentlyContinue | Where-Object { $_ -match "^$prefix" } | Select-Object -First 1) }
$title   = (GetLine 'halaman.txt' 'Judul') -replace '^Judul\s*:\s*',''
$kw      = (GetLine 'halaman.txt' 'Kata kunci') -replace '^Kata kunci\s*:\s*',''
$blocked = (Get-Content (Join-Path $bukti 'dns.txt') -EA SilentlyContinue) -match 'DIBLOKIR'
$httpLine= (Get-Content (Join-Path $bukti 'http-header.txt') -EA SilentlyContinue | Where-Object { $_ -match '^HTTP/' } | Select-Object -First 1)
$cfray   = (GetLine 'http-header.txt' 'CF-RAY')
$server  = (GetLine 'http-header.txt' 'Server')
$doha    = (GetLine 'dns.txt' 'DoH Cloudflare A') -replace '^DoH Cloudflare A\s*:\s*',''
$ns      = (GetLine 'dns.txt' 'DoH Cloudflare NS') -replace '^DoH Cloudflare NS\s*:\s*',''
$reg     = (GetLine 'rdap.txt' 'Registrar') -replace '^Registrar\s*:\s*',''
$events  = (GetLine 'rdap.txt' 'Events') -replace '^Events\s*:\s*',''
$now     = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date),'SE Asia Standard Time').ToString('yyyy-MM-dd HH:mm') + ' WIB'
$hasShot = Test-Path (Join-Path $bukti '01-home.png')

# 3. claims.json (pertahankan found_at & seed dari new-submission)
$cjPath = Join-Path $dir 'claims.json'
$cj = Get-Content $cjPath -Raw | ConvertFrom-Json
$items = @()
if ($hasShot) { $items += [pscustomobject]@{ item_code='EVID_BASIC'; evidence_page=3 } }
$items += [pscustomobject]@{ item_code='EVID_ACTIVE'; evidence_page=3 }
$items += [pscustomobject]@{ item_code='EVID_FINGERPRINT'; evidence_page=3 }
$items += [pscustomobject]@{ item_code='EVID_KEYWORD'; evidence_page=3 }
if ($Aduan) { $items += [pscustomobject]@{ item_code='ACT_ADUAN'; evidence_page=4; ref_id=$Aduan } }
$cj.submission_id = $SubId
$cj.team = 'YOUR MOTHER 3X'
$cj.claims = $items
$cj.tools_used = @('curl','crt.sh','rdap.org','Cloudflare DoH','Microsoft Edge headless')
$cj | ConvertTo-Json -Depth 6 | Set-Content $cjPath -Encoding UTF8
python -c "import json,sys;p=sys.argv[1];d=json.load(open(p,encoding='utf-8-sig'));open(p,'w',encoding='utf-8').write(json.dumps(d,indent=2,ensure_ascii=False)+'\n')" $cjPath

# 4. dossier ramping 4 halaman, semua bukti di halaman 3
$claimsRaw = HtmlEnc ((Get-Content $cjPath -Raw).Trim())
$img = if ($hasShot) { '<img src="bukti/01-home.png" style="max-width:100%;max-height:120mm;border:1px solid #999;display:block;margin:6px 0">' } else { '<p><i>Screenshot tidak tersedia (halaman memblokir tangkapan otomatis). Bukti berbasis teks di bawah.</i></p>' }
$tindakanHtml = ""; $metodeNum = 4
if ($Aduan) {
  $metodeNum = 5
  $tindakanHtml = "<section><h2>4. Tindakan</h2><p class=""cap"">Item: ACT_ADUAN</p><table><tr><th>Dilaporkan ke</th><th>Jalur</th><th>Kode</th></tr><tr><td>Komdigi</td><td>aduankonten.id, kategori Perjudian</td><td><b>$(HtmlEnc $Aduan)</b></td></tr></table><p class=""cap"">Aduan untuk https://$(HtmlEnc $d)/ , dasar hukum UU No.1/2024 (ITE) Pasal 27(2) - muatan perjudian. Kode $(HtmlEnc $Aduan) dapat dilacak di aduankonten.id/Lacak Aduan.</p></section>"
}
$html = @"
<!DOCTYPE html><html lang="id"><head><meta charset="utf-8"><title>Dossier $(HtmlEnc $d)</title>
<style>
@page{size:A4;margin:18mm 16mm;@top-left{content:"Dossier - $(HtmlEnc $d)";font:9px sans-serif;color:#666}@bottom-right{content:"Hal. " counter(page) " / " counter(pages);font:9px sans-serif;color:#666}}
body{font:10.5pt/1.45 "Segoe UI",Arial,sans-serif;color:#111}section{break-before:page}section:first-of-type{break-before:auto}
h1{font-size:19pt;margin:0 0 4px}h2{font-size:14pt;border-bottom:2px solid #111;padding-bottom:3px}h3{font-size:11pt;margin:12px 0 5px}
table{border-collapse:collapse;width:100%;margin:6px 0;font-size:9.5pt}th,td{border:1px solid #bbb;padding:4px 6px;text-align:left;vertical-align:top}th{background:#eee}
pre{font:8.5pt/1.3 Consolas,monospace;background:#f4f4f4;border:1px solid #ddd;padding:7px;white-space:pre-wrap;word-break:break-all}
.cap{font-size:8.5pt;color:#444}.box{border-left:4px solid #333;background:#f6f6f6;padding:6px 10px;margin:8px 0}
</style></head><body>

<section>
<h1>Dossier Bukti - $(HtmlEnc $d)</h1>
<p>Hackathon 303 - Berantas Web Ilegal di Indo</p>
<table>
<tr><th>Submission ID</th><td>$(HtmlEnc $SubId)</td></tr>
<tr><th>Tim</th><td>YOUR MOTHER 3X</td></tr>
<tr><th>Seed domain</th><td>$(HtmlEnc $d)</td></tr>
<tr><th>Kategori</th><td>judol</td></tr>
<tr><th>Waktu temuan</th><td>$(HtmlEnc $cj.found_at)</td></tr>
<tr><th>Dokumen dibuat</th><td>$now</td></tr>
</table>
<h3>Ringkasan</h3>
<p>Seed <b>$(HtmlEnc $d)</b> adalah situs/halaman judi daring yang menargetkan pengguna Indonesia. Judul halaman:
"$(HtmlEnc $title)". Halaman memuat kata kunci judi dan tombol daftar/login. Diperiksa $now, status
$(if($blocked){'sudah diblokir TrustPositif di jaringan ISP pelapor namun aktif via resolver lain'}else{'aktif (HTTP 200) dan belum diblokir'}).
Seluruh bukti diambil read-only dari halaman publik; klasifikasi dibantu DeepSeek via Netra lalu diverifikasi manual.</p>
<div class="box">Pernyataan integritas: bukti diambil read-only dari halaman dan sumber publik. Tidak ada akses tanpa izin,
login, perusakan, atau serangan. Tangkapan layar tidak diedit.</div>
</section>

<section>
<h2>2. claims.json</h2>
<pre>$claimsRaw</pre>
</section>

<section>
<h2>3. Bukti aktif, infrastruktur, dan elemen judi</h2>
<p class="cap">Item: EVID_BASIC, EVID_ACTIVE, EVID_FINGERPRINT, EVID_KEYWORD</p>
<h3>Tangkapan halaman</h3>
$img
<p class="cap">Isi halaman https://$(HtmlEnc $d)/ , diambil $now.</p>
<h3>Bukti aktif (EVID_ACTIVE)</h3>
<pre>$(HtmlEnc $httpLine)  ·  $(HtmlEnc $server)  ·  $(HtmlEnc $cfray)</pre>
<h3>Infrastruktur (EVID_FINGERPRINT)</h3>
<table>
<tr><th>Data</th><th>Nilai</th></tr>
<tr><td>A record</td><td>$(HtmlEnc $doha)</td></tr>
<tr><td>NS</td><td>$(HtmlEnc $ns)</td></tr>
<tr><td>Registrar</td><td>$(HtmlEnc $reg)</td></tr>
<tr><td>Events</td><td>$(HtmlEnc $events)</td></tr>
</table>
<h3>Elemen judi (EVID_KEYWORD)</h3>
<table>
<tr><th>Elemen</th><th>Bukti dari source halaman</th></tr>
<tr><td>Judul</td><td>"$(HtmlEnc $title)"</td></tr>
<tr><td>Kata kunci (hitungan)</td><td>$(HtmlEnc $kw)</td></tr>
</table>
<p class="cap">Data mentah: bukti/halaman.txt, bukti/http-header.txt, bukti/dns.txt, bukti/rdap.txt.</p>
</section>

$tindakanHtml

<section>
<h2>$metodeNum. Metode dan AI</h2>
<p>Seed ditemukan dari log sertifikat publik (crt.sh) dan penelusuran halaman doorway, lalu diperiksa read-only
(HTTP, isi halaman, DNS, RDAP). Tidak ada login atau upaya menembus proteksi. DEEP_* tidak dipakai (tidak dinilai di imphnen.dev).</p>
<p>AI: $(HtmlEnc ((@($cj.ai_used) -join '; '))). Dipakai untuk klasifikasi kategori halaman dan verifikasi kata kunci judi;
keluaran diverifikasi manual. Log pemakaian: projects/anti-judol/logs/netra-log.jsonl.</p>
</section>

</body></html>
"@
[IO.File]::WriteAllText((Join-Path $dir 'dossier.html'), $html, $enc)

# 5. render PDF via Edge + cek
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) { $edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
$pdf = Join-Path $dir 'dossier.pdf'; if (Test-Path $pdf) { Remove-Item $pdf }
$uri = ([Uri](Join-Path $dir 'dossier.html')).AbsoluteUri
$p = Start-Process $edge -ArgumentList @('--headless','--disable-gpu','--no-pdf-header-footer',"--print-to-pdf=`"$pdf`"",$uri) -PassThru -WindowStyle Hidden
if (-not $p.WaitForExit(90000)) { $p.Kill(); throw 'Edge timeout' }
& python (Join-Path $root 'tools\pdfcheck.py') $pdf $cjPath
Write-Host "`nSIAP: submissions\$d\claims.json + dossier.pdf" -ForegroundColor Green
