#!/usr/bin/env python3
"""Cek dossier PDF: ukuran, jumlah halaman, text layer per halaman, judul bagian per halaman,
dan apakah evidence_page di claims.json menunjuk ke halaman yang ada.
Pakai: python pdfcheck.py <dossier.pdf> <claims.json>"""
import sys, os, json, re
from pypdf import PdfReader

pdf, claims_path = sys.argv[1], sys.argv[2]
size_mb = os.path.getsize(pdf) / 1024 / 1024
r = PdfReader(pdf)
n = len(r.pages)
print(f"Ukuran   : {size_mb:.2f} MB {'OK' if size_mb <= 25 else 'MELEBIHI 25 MB!'}")
print(f"Halaman  : {n}")

heads = {}
no_text = []
for i, p in enumerate(r.pages, 1):
    t = p.extract_text() or ""
    if len(t.strip()) < 20:
        no_text.append(i)
    m = re.search(r"^\s*(\d{1,2})\.\s+([^\n]{3,60})", t, re.M)
    if i == 1:
        heads[i] = "1. Sampul"
    elif m:
        heads[i] = f"{m.group(1)}. {m.group(2).strip()}"
    else:
        heads[i] = "(lanjutan bagian sebelumnya)"
print("Text layer: " + ("OK di semua halaman" if not no_text else f"TIDAK ADA teks di halaman {no_text}"))

print("\nPeta halaman:")
for i in range(1, n + 1):
    print(f"  Hal. {i:>2} : {heads[i]}")

c = json.load(open(claims_path, encoding="utf-8-sig"))
print("\nCek evidence_page:")
bad = 0
for cl in c.get("claims", []):
    pg = cl.get("evidence_page")
    code = cl.get("item_code")
    if not isinstance(pg, int) or pg < 1 or pg > n:
        print(f"  !! {code}: evidence_page {pg} tidak ada (PDF cuma {n} halaman)"); bad += 1
    else:
        print(f"  {code:<20} -> Hal. {pg} : {heads[pg]}")
print("\nPastikan tiap item menunjuk ke bagian yang benar-benar memuat buktinya." + (f"  ({bad} masalah)" if bad else ""))
