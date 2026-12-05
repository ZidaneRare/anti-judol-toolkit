# Cek cepat banyak domain: sudah diblokir TrustPositif/ISP? masih hidup? (cuma DNS + status HTTP)
# Pakai:  powershell -ExecutionPolicy Bypass -File .\cek-blokir.ps1 domain1.xyz domain2.site ...
#    atau: Get-Content daftar.txt | powershell -ExecutionPolicy Bypass -File .\cek-blokir.ps1
# Hasil: BELUM DIBLOKIR (target bagus) / DIBLOKIR / MATI. Seed terbaik = BELUM DIBLOKIR + HTTP hidup.

$list = @($args) + @($input) | ForEach-Object { "$_".Trim().ToLower() -replace '^[a-z]+://','' -replace '[/?#].*$','' -replace '^www\.','' } | Where-Object { $_ -match '\.' } | Select-Object -Unique
if (-not $list) { Write-Host 'Beri domain sebagai argumen atau lewat pipe.'; exit 1 }

$hasil = foreach ($d in $list) {
  $isp = try { (Resolve-DnsName $d -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | ForEach-Object { if ($_.IPAddress) { $_.IPAddress } elseif ($_.NameHost) { $_.NameHost } }) -join ', ' } catch { '' }
  $doh = try { @((Invoke-RestMethod "https://cloudflare-dns.com/dns-query?name=$d&type=A" -Headers @{accept='application/dns-json'} -TimeoutSec 15).Answer | Where-Object type -eq 1 | ForEach-Object data) -join ', ' } catch { '' }
  if ($isp -match 'internetbaik|trustpositif|202\.3\.218|nawala|uzone|positif') { $st = 'DIBLOKIR'; $http = '-' }
  elseif (-not $doh -and -not $isp) { $st = 'MATI (tidak ada DNS)'; $http = '-' }
  else {
    $code = curl.exe -s -o NUL --max-time 15 -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -w '%{http_code}' "https://$d/"
    $http = $code
    $st = if ($code -match '^(2|3)') { 'BELUM DIBLOKIR' } else { "BELUM DIBLOKIR, HTTP $code" }
  }
  [pscustomobject]@{ Domain = $d; Status = $st; HTTP = $http; DNS_ISP = $isp; DNS_DoH = $doh }
}
$hasil | Sort-Object { $_.Status -notlike 'BELUM DIBLOKIR' }, Domain | Format-Table Domain, Status, HTTP, DNS_ISP -AutoSize | Out-String -Width 200
$t = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'SE Asia Standard Time').ToString('yyyy-MM-dd HH:mm:ss')
Write-Host "Dicek: $t WIB. Hasil DIBLOKIR = halaman blokir ISP kamu (Telkomsel); panitia mengecek dari jaringannya sendiri."
