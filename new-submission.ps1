# Bikin folder submission baru dari template.
# Pakai:  powershell -ExecutionPolicy Bypass -File .\new-submission.ps1 contoh-slot.xyz [-Kategori judol]
# Hasil: submissions\<domain>\ berisi claims.json (seed + found_at terisi), dossier.html, bukti\

param(
  [Parameter(Mandatory=$true)][string]$Domain,
  [ValidateSet('judol','penipuan','ilegal_lain','tidak_yakin')][string]$Kategori = 'judol'
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

# Normalisasi seed domain: huruf kecil, tanpa skema, www, path, port
$d = $Domain.Trim().ToLower()
$d = $d -replace '^[a-z]+://', ''
$d = ($d -split '[/?#]')[0]
$d = ($d -split ':')[0]
if ($d.StartsWith('www.')) { $d = $d.Substring(4) }
if ($d -notmatch '^[a-z0-9.-]+\.[a-z]{2,}$') { throw "Domain tidak valid: '$Domain' -> '$d'" }

$dir = Join-Path $root "submissions\$d"
if (Test-Path $dir) { throw "Sudah ada: $dir" }
New-Item -ItemType Directory -Force (Join-Path $dir 'bukti') | Out-Null

# found_at = sekarang dalam WIB (+07:00)
$wib = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'SE Asia Standard Time')
$found = $wib.ToString('yyyy-MM-ddTHH:mm:ss') + '+07:00'

$c = Get-Content (Join-Path $root 'submission-template\claims.json') -Raw | ConvertFrom-Json
$c.seed_domain    = $d
$c.category_claim = $Kategori
$c.found_at       = $found
$cj = Join-Path $dir 'claims.json'
$c | ConvertTo-Json -Depth 6 | Set-Content $cj -Encoding UTF8
# Rapikan indentasi (ConvertTo-Json PS 5.1 berantakan)
python -c "import json,sys;p=sys.argv[1];d=json.load(open(p,encoding='utf-8-sig'));open(p,'w',encoding='utf-8').write(json.dumps(d,indent=2,ensure_ascii=False)+'\n')" $cj

Copy-Item (Join-Path $root 'dossier-template\dossier.html') $dir

Write-Host "Dibuat: $dir" -ForegroundColor Green
Write-Host "  seed_domain : $d"
Write-Host "  found_at    : $found   (harus disubmit < 24 jam dari ini)"
Write-Host ""
Write-Host "Langkah berikut:"
Write-Host "  1. Isi team, submission_id, contact, claims di claims.json"
Write-Host "  2. Taruh screenshot di bukti\, isi bagian 'ISI:' di dossier.html"
Write-Host "  3. Build:  powershell -ExecutionPolicy Bypass -File .\build-dossier.ps1 submissions\$d"
