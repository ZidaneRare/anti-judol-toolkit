# Validator claims.json - Hackathon 303 (Anti-Judol IMPHNEN)
# Jalankan:  powershell -ExecutionPolicy Bypass -File .\validate-claims.ps1 .\submission-template\claims.json
# Cek: field wajib, item_code dikenal, found_at dalam 24 jam, seed_domain ternormalisasi,
#      aturan poin 5 butuh item 1-4, item JURI butuh item AUTO, estimasi skor kasar (1 submission).
# CATATAN: ini pengecekan LOKAL. Skor final tetap dari audit panitia. Estimasi = batas atas optimistis.

param([string]$Path = ".\submission-template\claims.json")

# Katalog item_code dari Lampiran A handbook (poin, kelas)
$CAT = @{
  EVID_BASIC=@(1,'AUTO'); EVID_ACTIVE=@(1,'AUTO'); EVID_KEYWORD=@(1,'AUTO'); EVID_FINGERPRINT=@(1,'AUTO'); LINK_ALT=@(2,'AUTO')
  KLASTER_SIG1=@(1,'AUTO'); KLASTER_SIG2=@(2,'AUTO'); KLASTER_3=@(3,'AUTO'); KLASTER_10=@(3,'AUTO'); KLASTER_DOSSIER=@(3,'SEMI')
  DEEP_DIRLIST=@(2,'AUTO'); DEEP_SOURCEMAP=@(2,'AUTO'); DEEP_GIT=@(3,'AUTO'); DEEP_LOG=@(3,'AUTO'); DEEP_ENV=@(3,'AUTO')
  DEEP_PMA=@(3,'SEMI'); DEEP_SQL=@(3,'AUTO'); DEEP_SOURCE=@(3,'SEMI'); DEEP_DATA=@(4,'SEMI'); DEEP_WRITE=@(4,'SEMI')
  LEGAL_CLAIM=@(2,'AUTO'); LEGAL_INCONSISTENT=@(3,'SEMI'); ADS_NETWORK=@(3,'AUTO'); ADS_REDIRECT=@(3,'AUTO'); ADS_AUDIT=@(3,'AUTO'); ADS_STORE=@(3,'AUTO')
  PAY_BANK=@(4,'SEMI'); PAY_EWALLET=@(4,'SEMI'); PAY_QRIS=@(4,'SEMI'); PAY_VA=@(4,'AUTO'); PAY_MAP=@(4,'SEMI'); PAY_DOSSIER=@(4,'JURI')
  ACT_TICKET=@(3,'SEMI'); ACT_ADUAN=@(3,'SEMI'); ACT_ACK=@(4,'SEMI'); ACT_AD=@(5,'JURI'); ACT_NXDOMAIN=@(5,'AUTO'); ACT_BLOCK=@(5,'AUTO'); ACT_MULTIRAIL=@(5,'SEMI'); ACT_FULL=@(5,'JURI')
}
$KAT_VALID = 'judol','penipuan','ilegal_lain','tidak_yakin'

if (-not (Test-Path $Path)) { Write-Host "File tidak ada: $Path" -ForegroundColor Red; exit 1 }
try { $j = Get-Content $Path -Raw | ConvertFrom-Json } catch { Write-Host "JSON tidak valid: $_" -ForegroundColor Red; exit 1 }

$err = @(); $warn = @()

# Field wajib
foreach ($f in 'seed_domain','category_claim','found_at','claims') {
  if (-not $j.PSObject.Properties.Name.Contains($f) -or -not "$($j.$f)") { $err += "Field wajib kosong: $f" }
}
if ($j.category_claim -and $j.category_claim -notin $KAT_VALID) { $err += "category_claim '$($j.category_claim)' tidak valid (judol/penipuan/ilegal_lain/tidak_yakin)" }

# seed_domain ternormalisasi
if ($j.seed_domain) {
  $s = "$($j.seed_domain)"
  if ($s -ne $s.ToLower())       { $err += "seed_domain harus huruf kecil" }
  if ($s -match '^https?://')    { $err += "seed_domain tanpa http(s)://" }
  if ($s -match '^www\.')        { $err += "seed_domain tanpa www." }
  if ($s -match '[/:?#]')        { $err += "seed_domain tanpa path/port/query" }
  if ($s -notmatch '\.')         { $err += "seed_domain bukan domain valid" }
}

# found_at dalam 24 jam
if ($j.found_at) {
  try {
    $t = [datetimeoffset]::Parse($j.found_at)
    $delta = ([datetimeoffset]::Now - $t).TotalHours
    if ($delta -gt 24)  { $err  += ("found_at mundur {0:N1} jam (>24 jam dari sekarang)" -f $delta) }
    if ($delta -lt -1)  { $warn += "found_at di masa depan - cek zona waktu (+07:00?)" }
  } catch { $err += "found_at bukan ISO 8601 (contoh: 2026-12-05T14:20:00+07:00)" }
}

# AI wajib
if (-not $j.ai_used -or @($j.ai_used).Count -eq 0) { $err += "ai_used kosong - DeepSeek via Netra WAJIB dipakai & dicatat" }

# Claims
$auto=0; $nonjuri=0; $raw=0; $estItems=@(); $actMax=0; $seen=@{}
foreach ($c in $j.claims) {
  $code = "$($c.item_code)"
  if (-not $CAT.ContainsKey($code)) { $err += "item_code tidak dikenal (tidak dinilai): $code"; continue }
  if ($seen.ContainsKey($code)) { $warn += "item_code dobel: $code" }
  $seen[$code] = $true
  if (-not $c.evidence_page) { $warn += "$code tanpa evidence_page" }
  $pts = $CAT[$code][0]; $cls = $CAT[$code][1]
  if ($cls -eq 'AUTO') { $auto++ }
  if ($pts -le 4) { $nonjuri++ }
  if ($code -like 'ACT_*') { if ($pts -gt $actMax) { $actMax = $pts } }   # ACT_* diambil tertinggi
  else { $raw += $pts; $estItems += "$code=$pts($cls)" }
}
$raw += $actMax

# Aturan bersyarat
$hasP5 = $j.claims | Where-Object { $CAT["$($_.item_code)"][0] -eq 5 }
if ($hasP5 -and $nonjuri -lt 1) { $warn += "Ada item poin 5 tapi belum ada item poin 1-4 valid -> poin 5 tidak sah" }
$hasJuri = $j.claims | Where-Object { $CAT["$($_.item_code)"][1] -eq 'JURI' }
if ($hasJuri -and $auto -lt 1) { $warn += "Ada item JURI tapi belum ada item AUTO -> item JURI tidak dinilai" }

Write-Host "== Validasi $Path ==" -ForegroundColor Cyan
if ($err.Count)  { Write-Host "`nERROR (wajib dibetulkan):" -ForegroundColor Red;    $err  | ForEach-Object { Write-Host "  - $_" } }
if ($warn.Count) { Write-Host "`nPERINGATAN:" -ForegroundColor Yellow;               $warn | ForEach-Object { Write-Host "  - $_" } }
if (-not $err.Count -and -not $warn.Count) { Write-Host "Tidak ada masalah." -ForegroundColor Green }

Write-Host ("`nEstimasi poin submission ini (kasar, batas atas): {0}" -f $raw) -ForegroundColor Green
Write-Host "  item: $($estItems -join ', ')$(if($actMax){ "; ACT(tertinggi)=$actMax" })"
Write-Host "  NB: cap 20/klaster & maks 4 klaster belum dihitung di sini. AUTO valid=$auto."
