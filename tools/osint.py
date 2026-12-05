#!/usr/bin/env python3
"""
Toolkit OSINT PASIF untuk Hackathon 303 (Anti-Judol).
Semua read-only: hanya membaca data publik. TIDAK melakukan serangan/login/perubahan.

Pakai:
  python osint.py crtsh  <domain>          # cari domain satu sertifikat / subdomain (crt.sh) -> sinyal klaster
  python osint.py favicon <url|domain>     # hash favicon gaya Shodan (mmh3) -> sinyal klaster
  python osint.py archive <url>            # snapshot terakhir di web.archive.org -> permalink bukti
  python osint.py resolve <domain>         # A/AAAA record (socket)

Catatan:
- Untuk NS/MX pakai PowerShell: Resolve-DnsName <domain> -Type NS   (NS/IP = sinyal lemah, jangan berdiri sendiri).
- Hormati rate limit layanan publik; beri jeda bila kena error.
- Hasil tool ini BUKAN bukti otomatis valid; tetap verifikasi & dokumentasikan di dossier.
"""
import sys, json, base64, socket, urllib.request, urllib.parse, ssl

import time
UA = "Mozilla/5.0 (compatible; OSINT-research)"
TIMEOUT = 25

def _get(url, as_json=False, binary=False, timeout=None, retries=1):
    ctx = ssl.create_default_context()
    last = None
    for attempt in range(retries + 1):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=timeout or TIMEOUT, context=ctx) as r:
                data = r.read(); final = r.geturl()
            if binary:
                return data, final
            text = data.decode("utf-8", "replace")
            return (json.loads(text) if as_json else text), final
        except Exception as e:
            last = e
            if attempt < retries:
                time.sleep(3)
    raise last

def murmur3_x86_32(data: bytes, seed: int = 0) -> int:
    c1, c2 = 0xcc9e2d51, 0x1b873593
    length = len(data); h1 = seed & 0xffffffff
    rounded = length & 0xfffffffc
    for i in range(0, rounded, 4):
        k1 = (data[i]) | (data[i+1] << 8) | (data[i+2] << 16) | (data[i+3] << 24)
        k1 = (k1 * c1) & 0xffffffff
        k1 = ((k1 << 15) | (k1 >> 17)) & 0xffffffff
        k1 = (k1 * c2) & 0xffffffff
        h1 ^= k1
        h1 = ((h1 << 13) | (h1 >> 19)) & 0xffffffff
        h1 = (h1 * 5 + 0xe6546b64) & 0xffffffff
    k1 = 0; tail = length & 3
    if tail == 3: k1 = (data[rounded+2] << 16)
    if tail >= 2: k1 |= (data[rounded+1] << 8)
    if tail >= 1:
        k1 |= data[rounded]
        k1 = (k1 * c1) & 0xffffffff
        k1 = ((k1 << 15) | (k1 >> 17)) & 0xffffffff
        k1 = (k1 * c2) & 0xffffffff
        h1 ^= k1
    h1 ^= length
    h1 ^= (h1 >> 16); h1 = (h1 * 0x85ebca6b) & 0xffffffff
    h1 ^= (h1 >> 13); h1 = (h1 * 0xc2b2ae35) & 0xffffffff
    h1 ^= (h1 >> 16)
    return h1 - 0x100000000 if h1 & 0x80000000 else h1

def cmd_crtsh(domain):
    domain = domain.strip().lower().lstrip("*.")
    url = "https://crt.sh/?q=" + urllib.parse.quote("%." + domain) + "&output=json"
    try:
        rows, _ = _get(url, as_json=True, timeout=70, retries=2)
    except Exception as e:
        print("crt.sh gagal:", e); return
    names = set()
    for row in rows:
        for n in str(row.get("name_value", "")).splitlines():
            n = n.strip().lower().lstrip("*.")
            if n: names.add(n)
    names = sorted(names)
    print(f"# crt.sh: {len(names)} nama unik untuk {domain}")
    for n in names:
        print(n)
    print(f"\n# {len(names)} hasil. Nama yang 'nyeleneh' dari pola seed = kandidat klaster. Verifikasi manual.")

def cmd_favicon(target):
    if not target.startswith(("http://", "https://")):
        target = "https://" + target
    base = target.rstrip("/")
    fav = base if base.lower().endswith(("favicon.ico", ".png", ".ico")) else base + "/favicon.ico"
    try:
        content, final = _get(fav, binary=True)
    except Exception as e:
        print("favicon gagal:", e); return
    b64 = base64.encodebytes(content)  # gaya Shodan (newline tiap 76 char)
    h = murmur3_x86_32(b64)
    print(f"URL      : {fav}")
    print(f"final    : {final}")
    print(f"bytes    : {len(content)}")
    print(f"mmh3 hash: {h}")
    print(f"Shodan   : http.favicon.hash:{h}")
    print(f"Censys   : same_service(... ) / cari favicon hash {h}")
    print("# Beberapa domain dengan hash favicon sama -> sinyal klaster (1 kelas). Butuh >=2 kelas independen.")

def cmd_archive(url):
    api = "https://archive.org/wayback/available?url=" + urllib.parse.quote(url)
    try:
        data, _ = _get(api, as_json=True, retries=2)
    except Exception as e:
        print("wayback gagal:", e); return
    snap = (data.get("archived_snapshots") or {}).get("closest")
    if snap and snap.get("available"):
        print("permalink arsip:", snap.get("url"))
        print("timestamp     :", snap.get("timestamp"))
        print("# Pakai sebagai bukti ber-permalink (EVID_ACTIVE). Kalau mau simpan baru: Save Page Now di web.archive.org.")
    else:
        print("Belum ada snapshot. Simpan lewat web.archive.org 'Save Page Now' agar punya permalink bukti.")

def cmd_resolve(domain):
    domain = domain.strip().lower()
    try:
        infos = socket.getaddrinfo(domain, None)
    except Exception as e:
        print("resolve gagal:", e); return
    ips = sorted({i[4][0] for i in infos})
    print(f"# {domain}")
    for ip in ips:
        print(ip)
    print("# NS/MX: pakai  Resolve-DnsName", domain, "-Type NS  (NS/IP = sinyal lemah).")

def main():
    if len(sys.argv) < 3:
        print(__doc__); sys.exit(1)
    cmd, arg = sys.argv[1], sys.argv[2]
    fn = {"crtsh": cmd_crtsh, "favicon": cmd_favicon, "archive": cmd_archive, "resolve": cmd_resolve}.get(cmd)
    if not fn:
        print("Subcommand tidak dikenal:", cmd); print(__doc__); sys.exit(1)
    fn(arg)

if __name__ == "__main__":
    main()
