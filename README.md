# anti-judol-toolkit

Toolkit **OSINT pasif (read-only)** untuk menemukan, memverifikasi, dan mendokumentasikan situs judi online (judol)
yang menargetkan Indonesia, lalu menyusunnya menjadi paket bukti (dossier PDF + `claims.json`) untuk
**Hackathon 303 — Berantas Web Ilegal di Indo** (IMPHNEN, Desember 2026).

> Semua alat di sini **hanya membaca data publik** (DNS, RDAP, log sertifikat, halaman publik via GET/HEAD).
> Tidak ada pemindaian kerentanan, brute force, login, atau upaya menembus blokir. Domain yang sudah
> diblokir di jaringan pengguna otomatis dilewati.

## Alur kerja

```
temukan kandidat ──► saring blokir ──► kumpulkan bukti ──► analisis AI ──► dossier PDF ──► validasi ──► submit + laporan abuse
 (crt.sh, httpx)    (cek-blokir)     (collect-evidence)   (netra.py)     (build-dossier)  (validate-claims)
```

## Isi

| Berkas | Fungsi |
|---|---|
| `new-submission.ps1` | Buat folder submission: `claims.json` (seed ternormalisasi, `found_at` WIB), template dossier, `bukti/` |
| `collect-evidence.ps1` | Kumpulkan bukti pasif ber-timestamp: DNS ISP vs DoH, RDAP, crt.sh, header, kata kunci, link keluar (termasuk URL di script), rantai redirect, favicon hash, screenshot (Edge headless InPrivate), arsip |
| `cek-blokir.ps1` | Cek massal: BELUM DIBLOKIR / DIBLOKIR (TrustPositif) / MATI, dari DNS ISP vs Cloudflare DoH + status HTTP |
| `build-dossier.ps1` | Render `dossier.html` → PDF (Edge headless, text layer asli, nomor halaman otomatis) lalu cek ukuran, text layer, peta halaman, `evidence_page` |
| `validate-claims.ps1` | Validasi `claims.json` terhadap katalog `item_code` handbook, `found_at` ≤24 jam, aturan poin 5 & JURI, estimasi skor |
| `tools/osint.py` | `crtsh`, `favicon` (mmh3 gaya Shodan), `archive` (Wayback), `resolve` |
| `tools/netra.py` | DeepSeek Uncensored via Netra (OpenAI-compatible) dengan preset (klasifikasi, ekstrak pembayaran, kata kunci, klaster, ringkas), retry 429, log JSONL |
| `tools/pdfcheck.py` | Pemeriksa PDF (pypdf) |
| `siapkan-submit.ps1` | Normalisasi & dedup daftar domain |
| `dossier-template/` · `submission-template/` | Template dossier 10 bagian (Lampiran D handbook) dan `claims.json` |
| `laporan-template.md` | Template laporan ke Cloudflare, registrar, dan Komdigi (aduankonten.id) |
| `dossier-checklist.md` | Checklist sebelum submit |

## Kebutuhan

Windows 10/11 · PowerShell 5.1 · Python 3 + `pypdf` · `curl.exe` · Microsoft Edge ·
opsional: [httpx](https://github.com/projectdiscovery/httpx), [subfinder](https://github.com/projectdiscovery/subfinder)

## Pakai

```powershell
# API key Netra disimpan di environment, tidak pernah di file
setx NETRA_API_KEY "<key tim>"

.\cek-blokir.ps1 contoh.pages.dev contoh-lain.xyz
.\new-submission.ps1 contoh.pages.dev
.\collect-evidence.ps1 submissions\contoh.pages.dev
python tools\netra.py -p klasifikasi -f submissions\contoh.pages.dev\bukti\halaman.txt
.\build-dossier.ps1 submissions\contoh.pages.dev
```

## Etika

- Read-only: hanya GET/HEAD halaman publik dan sumber terbuka. Tidak menembus blokir pemerintah.
- Situs sah yang disusupi (mis. situs kampus/ormas yang dipakai sebagai redirect) dicatat sebagai **korban**, bukan dilaporkan sebagai judol.
- Data hasil lomba (bukti, daftar target, log AI) **tidak** disimpan di repo ini.
- Keluaran AI selalu diverifikasi manual; AI bukan penentu kesimpulan.

## Kredit

Disusun dengan bantuan Claude Code (Anthropic) sebagai asisten pemrograman. Analisis AI selama lomba memakai
DeepSeek Uncensored via Netra Runtime sesuai ketentuan panitia.
