# CATATAN (5 Des): handbook resmi ternyata pakai skema "1 seed domain + claims.json + dossier PDF",
# BUKAN submit massal link. Script ini jadi alat bantu NORMALISASI & DEDUP daftar domain klaster
# (buat tabel klaster di dossier), bukan lagi untuk submit batch 20 link. Lihat vault: Anti-Judol IMPHNEN - Aturan.
#
# Siapkan/normalisasi daftar domain Hackathon Anti-Judol (IMPHNEN)
# 1. Tempel kandidat link/domain ke kandidat.txt (satu per baris, bebas format)
# 2. Jalankan:  powershell -ExecutionPolicy Bypass -File .\siapkan-submit.ps1
# 3. Copy isi batch-XX.txt ke form "submit banyak" (maks 20 link/kiriman, jeda 3 detik)
# 4. Setelah benar-benar disubmit, jalankan lagi dengan -TandaiTerkirim supaya masuk ke terkirim.txt

param([switch]$TandaiTerkirim)

$dir        = $PSScriptRoot
$kandidat   = Join-Path $dir 'kandidat.txt'
$terkirim   = Join-Path $dir 'terkirim.txt'
$antrian    = Join-Path $dir 'antrian.txt'
$ditolak    = Join-Path $dir 'ditolak-lokal.txt'
foreach ($f in $kandidat, $terkirim) { if (-not (Test-Path $f)) { New-Item -ItemType File $f | Out-Null } }

# Normalisasi persis aturan panitia: buang http/https, www., huruf besar di domain,
# query (?...), fragment (#...), slash di akhir. Path tetap & case-sensitive. Subdomain beda = link beda.
function Get-Kunci([string]$raw) {
    $s = $raw.Trim()
    if (-not $s) { return $null }
    if ($s -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') { $s = "https://$s" }
    try { $u = [Uri]$s } catch { return @{ alasan = 'format tidak valid' } }
    if ($u.Scheme -notin 'http','https')            { return @{ alasan = 'bukan http/https' } }
    if ($u.UserInfo)                                { return @{ alasan = 'ada username/password' } }
    if (-not $u.IsDefaultPort)                      { return @{ alasan = 'ada port' } }
    if ($u.HostNameType -ne 'Dns')                  { return @{ alasan = 'alamat IP' } }
    $h = $u.Host.ToLower()
    if ($h -eq 'localhost' -or $h -notmatch '\.')   { return @{ alasan = 'localhost/bukan domain' } }
    if ($h.StartsWith('www.')) { $h = $h.Substring(4) }
    $path = $u.AbsolutePath.TrimEnd('/')
    $kunci = "$h$path"
    $link  = "https://$kunci"
    if ($link.Length -gt 300)                       { return @{ alasan = 'lebih dari 300 karakter' } }
    return @{ kunci = $kunci; link = $link }
}

# Pakai pembanding Ordinal: path case-sensitive (/Daftar != /daftar), domain sudah di-lowercase
$sudah = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
Get-Content $terkirim | ForEach-Object { $k = Get-Kunci $_; if ($k.kunci) { [void]$sudah.Add($k.kunci) } }

if ($TandaiTerkirim) {
    if (-not (Test-Path $antrian)) { Write-Host 'Tidak ada antrian.txt.'; exit }
    Get-Content $antrian | Add-Content $terkirim
    Remove-Item $antrian, (Join-Path $dir 'batch-*.txt') -ErrorAction SilentlyContinue
    Clear-Content $kandidat
    Write-Host "Ditandai terkirim. Total sekarang: $((Get-Content $terkirim | Where-Object { $_ }).Count) link." -ForegroundColor Green
    exit
}

$baru = New-Object System.Collections.Specialized.OrderedDictionary ([StringComparer]::Ordinal); $tolak = @(); $dup = 0
foreach ($line in Get-Content $kandidat) {
    if (-not $line.Trim() -or $line.Trim().StartsWith('#')) { continue }
    $k = Get-Kunci $line
    if (-not $k)          { continue }
    if ($k.alasan)        { $tolak += "$line`t$($k.alasan)"; continue }
    if ($sudah.Contains($k.kunci) -or $baru.Contains($k.kunci)) { $dup++; continue }
    $baru[$k.kunci] = $k.link
}

Remove-Item (Join-Path $dir 'batch-*.txt') -ErrorAction SilentlyContinue
$links = @($baru.Values)
Set-Content $antrian $links -Encoding UTF8
Set-Content $ditolak $tolak -Encoding UTF8
for ($i = 0; $i -lt $links.Count; $i += 20) {
    $n = [int]($i / 20) + 1
    $links[$i..([Math]::Min($i + 19, $links.Count - 1))] | Set-Content (Join-Path $dir ('batch-{0:D2}.txt' -f $n)) -Encoding UTF8
}

Write-Host "Link baru siap submit : $($links.Count)  ($([Math]::Ceiling($links.Count / 20)) batch x 20)" -ForegroundColor Green
Write-Host "Duplikat (dibuang)    : $dup"
Write-Host "Tidak memenuhi format : $($tolak.Count)  -> lihat ditolak-lokal.txt"
Write-Host "Sudah terkirim total  : $($sudah.Count)"
