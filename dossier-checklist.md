# Checklist Dossier & Submission — Hackathon 303

Satu submission = **1 seed domain + claims.json + 1 dossier PDF** (maks 25 MB, wajib text layer, 1 PDF).

## Struktur dossier (Lampiran D handbook)
1. **Sampul** — submission ID, tim, seed domain, kategori, waktu temuan, ringkasan, tabel klaim, pernyataan integritas
2. **Blok `claims.json`** disalin persis
3. **Bukti aktif** — header HTTP, DNS, WHOIS, permalink arsip, screenshot utama (ber-URL + waktu)
4. **Elemen judol** — kata kunci, RTP, deposit/WD, pasaran
5. **Klaster** — tabel domain, sinyal per kelas, SAN, APK, peringatan metodologis
6. **Pembayaran** — tabel instrumen, screenshot halaman deposit
7. **Iklan** — ad network, tracker, rantai redirect
8. **Akses lebih dalam** — status `.git`/`.env`/log, kutipan log
9. **Tindakan** — tabel tiket abuse, nomor aduan, status efek saat submit
10. **Penutup + kontak**

## Checklist sebelum submit (Lampiran C)
- [ ] Domain ternormalisasi (tanpa www, tanpa path, huruf kecil)
- [ ] `found_at` benar & dalam 24 jam terakhir
- [ ] Situs masih aktif saat submit
- [ ] Sudah pakai DeepSeek Uncensored & dicatat di `ai_used`
- [ ] Tiap `item_code` punya halaman bukti yang benar-benar mendukung
- [ ] Klaster dari ≥2 kelas sinyal (bukan cuma NS pair / IP)
- [ ] Subdomain dikelompokkan ke domain terdaftar (anti-farming)
- [ ] Tidak ada NIK/no. HP/kredensial mentah milik KORBAN di dossier
- [ ] Screenshot menampilkan URL + waktu, tidak diedit
- [ ] Kalau pakai DEEP_WRITE: perubahan sudah dikembalikan
- [ ] PDF ≤25 MB & punya text layer
- [ ] Nomor tiket/aplikasi ditulis persis seperti di situs asal
- [ ] `claims.json` lolos `validate-claims.ps1`

## Prinsip
- **Read-only & sumber publik saja.** Tidak ada hacking/serangan. Satu-satunya pengecualian DEEP_WRITE (ubah kecil, wajib balikin).
- **Reproducible menang.** Klaim yang panitia tak bisa ambil-ulang = gugur.
- **Kedalaman > kuantitas.** Fokus 2–4 seed domain kuat + klaster.

Lihat juga vault: [[Anti-Judol IMPHNEN - Aturan]] · [[Anti-Judol IMPHNEN - Strategi]]
