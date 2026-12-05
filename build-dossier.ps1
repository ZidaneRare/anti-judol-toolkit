# Render dossier.html -> dossier.pdf (text layer asli, nomor halaman otomatis) lalu cek hasilnya.
# Pakai:  powershell -ExecutionPolicy Bypass -File .\build-dossier.ps1 submissions\<domain>

param([Parameter(Mandatory=$true)][string]$Folder)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dir = (Resolve-Path (Join-Path $root $Folder) -ErrorAction SilentlyContinue)
if (-not $dir) { $dir = Resolve-Path $Folder }
$dir = $dir.Path
$claimsPath = Join-Path $dir 'claims.json'
$htmlPath   = Join-Path $dir 'dossier.html'

# 1. Validasi claims.json
Write-Host "== 1/4 Validasi claims.json ==" -ForegroundColor Cyan
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'validate-claims.ps1') $claimsPath

# Katalog poin & kelas (sama dengan Lampiran A)
$CAT = @{
  EVID_BASIC='1 AUTO'; EVID_ACTIVE='1 AUTO'; EVID_KEYWORD='1 AUTO'; EVID_FINGERPRINT='1 AUTO'; LINK_ALT='2 AUTO'
  KLASTER_SIG1='1 AUTO'; KLASTER_SIG2='2 AUTO'; KLASTER_3='3 AUTO'; KLASTER_10='3 AUTO'; KLASTER_DOSSIER='3 SEMI'
  DEEP_DIRLIST='2 AUTO'; DEEP_SOURCEMAP='2 AUTO'; DEEP_GIT='3 AUTO'; DEEP_LOG='3 AUTO'; DEEP_ENV='3 AUTO'
  DEEP_PMA='3 SEMI'; DEEP_SQL='3 AUTO'; DEEP_SOURCE='3 SEMI'; DEEP_DATA='4 SEMI'; DEEP_WRITE='4 SEMI'
  LEGAL_CLAIM='2 AUTO'; LEGAL_INCONSISTENT='3 SEMI'; ADS_NETWORK='3 AUTO'; ADS_REDIRECT='3 AUTO'; ADS_AUDIT='3 AUTO'; ADS_STORE='3 AUTO'
  PAY_BANK='4 SEMI'; PAY_EWALLET='4 SEMI'; PAY_QRIS='4 SEMI'; PAY_VA='4 AUTO'; PAY_MAP='4 SEMI'; PAY_DOSSIER='4 JURI'
  ACT_TICKET='3 SEMI'; ACT_ADUAN='3 SEMI'; ACT_ACK='4 SEMI'; ACT_AD='5 JURI'; ACT_NXDOMAIN='5 AUTO'; ACT_BLOCK='5 AUTO'; ACT_MULTIRAIL='5 SEMI'; ACT_FULL='5 JURI'
}

# 2. Isi placeholder
Write-Host "`n== 2/4 Isi template ==" -ForegroundColor Cyan
$raw = Get-Content $claimsPath -Raw -Encoding UTF8
$c = $raw | ConvertFrom-Json
function Esc([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
$rows = foreach ($cl in $c.claims) {
  $pk = "$($CAT["$($cl.item_code)"])" -split ' '
  $ref = if ($cl.ref_id) { " (ref: $(Esc $cl.ref_id))" } else { '' }
  "<tr><td>$(Esc $cl.item_code)$ref</td><td>$($pk[0])</td><td>$($pk[1])</td><td>$($cl.evidence_page)</td></tr>"
}
$table = "<table><tr><th>item_code</th><th>Poin</th><th>Kelas</th><th>Hal. bukti</th></tr>" + ($rows -join '') + "</table>"
$wib = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'SE Asia Standard Time')
$map = @{
  '{{SEED}}'          = Esc $c.seed_domain
  '{{CATEGORY}}'      = Esc $c.category_claim
  '{{FOUND_AT}}'      = Esc $c.found_at
  '{{TEAM}}'          = Esc $c.team
  '{{SUBMISSION_ID}}' = Esc $c.submission_id
  '{{GENERATED}}'     = $wib.ToString('yyyy-MM-dd HH:mm') + ' WIB'
  '{{CLAIMS_JSON}}'   = Esc $raw.Trim()
  '{{CLAIMS_TABLE}}'  = $table
  '{{AI_USED}}'       = Esc (@($c.ai_used) -join '; ')
  '{{TOOLS_USED}}'    = Esc (@($c.tools_used) -join ', ')
  '{{CONTACT}}'       = Esc $c.contact
}
$html = [IO.File]::ReadAllText($htmlPath, [Text.Encoding]::UTF8)
foreach ($k in $map.Keys) { $html = $html.Replace($k, $map[$k]) }
$rendered = Join-Path $dir '_dossier.rendered.html'
[IO.File]::WriteAllText($rendered, $html, (New-Object Text.UTF8Encoding $false))
$sisa = ([regex]::Matches($html, 'class="todo"')).Count
if ($sisa) { Write-Host "  Masih ada $sisa bagian 'ISI:' (teks merah) yang belum diisi." -ForegroundColor Yellow }

# 3. Render PDF via Edge headless
Write-Host "`n== 3/4 Render PDF ==" -ForegroundColor Cyan
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) { $edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
$pdf = Join-Path $dir 'dossier.pdf'
if (Test-Path $pdf) { Remove-Item $pdf }
$uri = ([Uri]$rendered).AbsoluteUri
$p = Start-Process $edge -ArgumentList @('--headless','--disable-gpu','--no-pdf-header-footer',"--print-to-pdf=`"$pdf`"",$uri) -PassThru -WindowStyle Hidden
if (-not $p.WaitForExit(90000)) { $p.Kill(); throw 'Edge timeout' }
if (-not (Test-Path $pdf)) { throw 'PDF tidak terbentuk' }
Write-Host "  -> $pdf" -ForegroundColor Green

# 4. Cek PDF
Write-Host "`n== 4/4 Cek PDF ==" -ForegroundColor Cyan
& python (Join-Path $root 'tools\pdfcheck.py') $pdf $claimsPath
