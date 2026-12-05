# Template laporan tindakan (ACT_*) — Hackathon 303

> Laporan dikirim **sendiri oleh kamu** dari akun/email kamu. Setelah kirim, **simpan nomor tiket/aduan PERSIS** seperti yang
> tertulis + screenshot halaman konfirmasi (dengan jam). Itu bukti ACT_TICKET / ACT_ADUAN (3 poin). Balasan resmi = ACT_ACK (4).
> Jangan pernah menulis nomor tiket karangan — itu diskualifikasi.
> Isi bagian `<...>` dari folder `bukti\` (rantai-redirect.txt, halaman.txt, dns.txt, rdap.txt).

---

## 1. Cloudflare (untuk halaman `*.pages.dev` dan domain yang pakai DNS/proxy Cloudflare)
- Formulir: **https://abuse.cloudflare.com/** → pilih kategori yang paling sesuai (umumnya "General / Other"; kalau halaman meniru
  login/merek lain → "Phishing").
- Untuk `*.pages.dev`, Cloudflare adalah **host langsung** (bukan cuma proxy) → paling mungkin di-takedown.

**Isi (bahasa Inggris):**
```
Subject: Illegal online gambling promotion hosted on Cloudflare Pages targeting Indonesia

URL(s):
https://<subdomain>.pages.dev/

Description:
This Cloudflare Pages site promotes illegal online gambling ("judi online"/slot) to users in Indonesia,
where online gambling is prohibited (Law No. 11/2008 on Electronic Information and Transactions, Art. 27(2),
as amended; Indonesian Criminal Code Art. 303).
- Page title: "<judul dari halaman.txt>"
- Gambling keywords on page: <mis. slot, gacor, daftar, login, RTP>
- The "LOGIN/DAFTAR" (register) buttons send visitors to <URL hop berikutnya>, which redirects
  (HTTP 301) to the gambling operator registration page <URL akhir, mis. https://xxx/daftar?ref=...>.
- Observed: <tanggal & jam WIB, mis. 2026-12-06 01:15 WIB (UTC+7)>.

Please remove the content under your Acceptable Use Policy / Pages terms.
Evidence (HTTP headers and redirect chain) available on request.
```

---

## 2. Registrar domain operator (dari `rdap.txt` → baris "Abuse")
Contoh NameCheap: **abuse@namecheap.com**. Kirim via email (dari email kamu sendiri).
```
Subject: Abuse report: illegal online gambling domain <domain> (Indonesia)

Domain: <domain>
Registrar: <registrar>   (RDAP, checked <tanggal jam WIB>)

The domain <domain> operates an illegal online gambling ("slot/togel") site targeting Indonesian users,
where online gambling is prohibited (UU ITE Art. 27(2); KUHP Art. 303). It is already listed/blocked by the
Indonesian government filter (TrustPositif) on Indonesian ISPs, and rotates mirrors to evade blocking.
Evidence:
- Registration path: <URL daftar?ref=...>
- Reached via: <rantai redirect singkat>
- Observed: <tanggal jam WIB>

Please investigate and suspend the domain per your registration agreement / acceptable use policy.
```
Simpan **auto-reply** yang berisi nomor tiket (screenshot inbox dengan jam).

---

## 3. Komdigi — Aduan Konten (ACT_ADUAN)
- Situs: **https://aduankonten.id** (Kementerian Komunikasi dan Digital). Kategori: **Perjudian**.
- Bisa perlu login/daftar akun — lakukan sendiri.

**Isi (bahasa Indonesia):**
```
Tautan: https://<domain>/   (dan mirror: <domain lain>)
Kategori: Perjudian
Uraian:
Situs <domain> mempromosikan dan menyediakan judi online (slot/togel) untuk pengguna di Indonesia.
Halaman memuat kata kunci "<kata kunci>", tombol DAFTAR/LOGIN yang mengarah ke <URL daftar?ref=...>.
Situs diakses melalui <rantai redirect singkat>. Diamati pada <tanggal jam> WIB.
```
Catat **nomor aduan** persis + screenshot halaman konfirmasi.

---

## Tabel tindakan (salin ke bagian 9 dossier)
| Tanggal & jam WIB | Dilaporkan ke | Jalur | Nomor tiket/aduan (PERSIS) | Status saat submit |
|---|---|---|---|---|
|  | Cloudflare | abuse.cloudflare.com |  |  |
|  | <registrar> | email abuse |  |  |
|  | Komdigi | aduankonten.id |  |  |

## Cek efek sebelum batas submit (poin 5)
```powershell
powershell -ExecutionPolicy Bypass -File .\cek-blokir.ps1 <domain>
curl.exe -s -o NUL -w "%{http_code}" https://<subdomain>.pages.dev/
```
- pages.dev jadi 404/5xx permanen setelah laporan → ACT_NXDOMAIN (atau ACT_AD kalau ada konfirmasi takedown).
- Simpan **status awal** (baseline) sebelum lapor: hasil `collect-evidence.ps1` sudah mencatatnya dengan jam.
