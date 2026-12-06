#!/usr/bin/env python3
"""
Cari kandidat domain judol secara PASIF dari urlscan.io (database scan publik) + crt.sh.
Read-only: cuma query database publik, tidak menyentuh situs target.
Pakai:
  python cari-judol.py            # query default (slot gacor, togel, dll)
  python cari-judol.py "kangtoto" # query tambahan sendiri
Output: daftar domain kandidat (apex) yang belum pernah kita proses. Verifikasi tetap manual + cek-blokir.
"""
import sys, json, time, urllib.request, urllib.parse, ssl, os

CTX = ssl.create_default_context()
UA = "Mozilla/5.0 (compatible; OSINT-research)"
HERE = os.path.dirname(os.path.abspath(__file__))
SUBS = os.path.join(HERE, "..", "submissions")

# domain yang bukan operator (infra/CDN/legit) -> dibuang
SKIP = ("pages.dev","cloudflare","amazonaws","akamai","googleusercontent","github","vercel.app",
        "netlify.app","wordpress","blogspot","google","gstatic","fbcdn","cloudfront","workers.dev",
        "web.app","firebaseapp","wixsite","taylortelehealth")

def urlscan(q, size=100):
    url = "https://urlscan.io/api/v1/search/?q=" + urllib.parse.quote(q) + f"&size={size}"
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=40, context=CTX) as r:
            return json.loads(r.read().decode("utf-8","replace")).get("results", [])
    except Exception as e:
        print(f"  [urlscan gagal: {q} -> {e}]", file=sys.stderr); return []

def main():
    extra = sys.argv[1:]
    queries = [
        'page.title:"slot gacor"', 'page.title:gacor', 'page.title:togel',
        'page.title:"deposit qris"', 'page.title:maxwin', 'task.url:slot-gacor',
        'page.title:"situs slot"', 'page.title:"slot online"',
    ] + [f'page.title:"{e}"' for e in extra]

    # domain yang sudah kita proses
    done = set()
    if os.path.isdir(SUBS):
        for n in os.listdir(SUBS):
            done.add(n.lower()); done.add(n.lower().replace("www.",""))

    found = {}  # apex -> contoh judul
    for q in queries:
        for res in urlscan(q):
            page = res.get("page", {})
            dom = (page.get("domain") or "").lower().lstrip(".")
            apex = (page.get("apexDomain") or dom).lower()
            title = (page.get("title") or "")[:60]
            if not apex or any(s in apex for s in SKIP): continue
            if apex in done: continue
            found.setdefault(apex, title)
        time.sleep(2)

    rows = sorted(found.items())
    print(f"\n{len(rows)} kandidat domain baru (belum diproses):\n")
    for apex, title in rows:
        print(f"  {apex:<32} {title}")
    print("\nLangkah: saring dengan  cek-blokir.ps1 <domain...>  lalu  auto-build.ps1 <domain>")
    # simpan ke file biar gampang dicek massal
    out = os.path.join(HERE, "..", "kandidat-baru.txt")
    open(out, "w", encoding="utf-8").write("\n".join(a for a,_ in rows) + "\n")
    print(f"Daftar domain disimpan: kandidat-baru.txt ({len(rows)} domain)")

if __name__ == "__main__":
    main()
