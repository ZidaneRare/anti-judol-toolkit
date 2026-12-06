#!/usr/bin/env python3
"""
netra.py — panggil DeepSeek Uncensored via Netra (wajib dipakai di Hackathon 303) + catat log pemakaian.

API key TIDAK disimpan di file ini. Simpan sekali di environment variable (PowerShell):
    setx NETRA_API_KEY "isi-key-kamu"
lalu BUKA TERMINAL BARU. Jangan tempel key di chat, grup, atau file yang dibagikan (bisa DQ).

Pakai:
  python netra.py "pertanyaan bebas"
  python netra.py -p klasifikasi -f halaman.txt        # teks halaman dari file
  Get-Content halaman.txt | python netra.py -p bayar   # atau lewat pipe
  python netra.py -p kata-kunci "slot gacor"
  python netra.py --list                               # lihat daftar preset

Setiap panggilan dicatat ke ../logs/netra-log.jsonl (waktu WIB, preset, model, token, ringkasan input, jawaban).
Log ini bukti pemakaian AI untuk bagian "Metode" di dossier. AI = alat bantu; hasilnya WAJIB diverifikasi manual.
"""
import argparse, hashlib, json, os, sys, time, urllib.request, urllib.error
from datetime import datetime, timezone, timedelta

API_URL = os.environ.get("NETRA_API_URL", "https://api.netraruntime.com/v1/chat/completions")
MODEL = "deepseek/deepseek-v4.1-flash:uncensored"
LOG = os.environ.get("NETRA_LOG") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "logs", "netra-log.jsonl")
WIB = timezone(timedelta(hours=7))

PRESETS = {
    "bebas": "Kamu asisten analis OSINT untuk lomba pelaporan situs judi online (judol) ilegal di Indonesia. "
             "Jawab ringkas dalam bahasa Indonesia.",
    "klasifikasi": "Kamu analis yang mengklasifikasi halaman web untuk laporan situs ilegal di Indonesia. "
                   "Dari teks halaman yang diberikan, tentukan kategori: judol / penipuan / ilegal_lain / tidak_yakin. "
                   "Balas JSON: {\"kategori\":..., \"alasan\":..., \"kutipan\":[kutipan PERSIS dari teks yang mendukung], "
                   "\"elemen_judol\":{\"rtp\":..., \"deposit_wd\":..., \"bonus\":..., \"pasaran_provider\":...}}. "
                   "Kutipan harus disalin persis, jangan mengarang. Kalau ragu, pilih tidak_yakin.",
    "bayar": "Ekstrak semua instrumen pembayaran yang TERTULIS di teks halaman deposit ini. "
             "Balas JSON array: [{\"jenis\":\"bank|ewallet|qris|va\", \"penyedia\":..., \"nomor\":..., "
             "\"atas_nama\":..., \"minimum\":..., \"kutipan\":kutipan persis}]. Jangan menebak data yang tidak ada di teks.",
    "kata-kunci": "Buat 25 variasi kata kunci pencarian (bahasa Indonesia & slang) yang dipakai situs judi online Indonesia "
                  "untuk promosi, supaya peneliti bisa menemukan dan MELAPORKAN situs tersebut. Satu per baris, tanpa penjelasan.",
    "klaster": "Dari daftar domain berikut, kelompokkan yang kemungkinan satu operator berdasarkan pola nama, "
               "merek, angka, dan kode afiliasi. Balas tabel markdown: klaster | domain | pola yang sama. "
               "Ingat: pola nama hanya satu kelas sinyal, perlu bukti lain (favicon/tracker/sertifikat).",
    "ringkas": "Ringkas temuan berikut menjadi 3-5 kalimat untuk bagian Ringkasan dossier laporan situs judol. "
               "Faktual, tanpa melebih-lebihkan, sebut hanya yang ada di teks.",
}

def load_input(args):
    parts = []
    if args.text: parts.append(" ".join(args.text))
    if args.file:
        with open(args.file, encoding="utf-8", errors="replace") as fh: parts.append(fh.read())
    if not sys.stdin.isatty():
        data = sys.stdin.read()
        if data.strip(): parts.append(data)
    return "\n\n".join(parts).replace("﻿", "").strip()   # buang BOM dari pipe PowerShell

def call(system, user, temperature, max_tokens, retries=4):
    key = os.environ.get("NETRA_API_KEY", "").strip()
    if not key:
        sys.exit("NETRA_API_KEY belum di-set. Jalankan:  setx NETRA_API_KEY \"key-kamu\"  lalu buka terminal baru.")
    body = json.dumps({
        "model": MODEL,
        "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}],
        "stream": False,
        "temperature": temperature,
        "max_tokens": max_tokens,
        "reasoning": {"enabled": True, "effort": "low", "exclude": True},
    }).encode("utf-8")
    for attempt in range(retries + 1):
        req = urllib.request.Request(API_URL, data=body, method="POST", headers={
            "Authorization": f"Bearer {key}", "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            msg = e.read().decode("utf-8", "replace")[:300]
            if e.code == 429 and attempt < retries:      # batas 30 RPM: tunggu lalu ulang (bukan penalti)
                wait = 5 * (attempt + 1)
                print(f"[429] kena batas laju, tunggu {wait} detik...", file=sys.stderr); time.sleep(wait); continue
            sys.exit(f"HTTP {e.code}: {msg}")
        except urllib.error.URLError as e:
            if attempt < retries:
                time.sleep(3); continue
            sys.exit(f"Gagal konek ke Netra: {e.reason}")

def log_call(preset, user, resp, answer):
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    usage = resp.get("usage", {}) or {}
    rec = {
        "waktu_wib": datetime.now(WIB).isoformat(timespec="seconds"),
        "preset": preset,
        "model": resp.get("model", MODEL),
        "id": resp.get("id"),
        "token_in": usage.get("prompt_tokens"), "token_out": usage.get("completion_tokens"),
        "input_sha256": hashlib.sha256(user.encode("utf-8")).hexdigest(),
        "input_awal": user[:300],
        "jawaban": answer[:5000],
    }
    with open(LOG, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(rec, ensure_ascii=False) + "\n")

def main():
    ap = argparse.ArgumentParser(description="DeepSeek Uncensored via Netra + log pemakaian")
    ap.add_argument("text", nargs="*", help="pertanyaan / teks")
    ap.add_argument("-p", "--preset", default="bebas", choices=sorted(PRESETS))
    ap.add_argument("-f", "--file", help="ambil teks dari file")
    ap.add_argument("-t", "--temperature", type=float, default=0.3)
    ap.add_argument("--max-tokens", type=int, default=2000)
    ap.add_argument("--list", action="store_true", help="tampilkan daftar preset")
    args = ap.parse_args()
    if args.list:
        for k, v in PRESETS.items(): print(f"{k:<12} {v[:95]}...")
        return
    user = load_input(args)
    if not user:
        ap.error("tidak ada input. Beri teks, -f file, atau lewat pipe.")
    if len(user) > 60000:
        print(f"[info] input {len(user)} karakter, dipotong ke 60000.", file=sys.stderr); user = user[:60000]
    resp = call(PRESETS[args.preset], user, args.temperature, args.max_tokens)
    try:
        answer = resp["choices"][0]["message"]["content"] or ""
    except (KeyError, IndexError, TypeError):
        sys.exit("Respons tidak terduga: " + json.dumps(resp)[:500])
    log_call(args.preset, user, resp, answer)
    print(answer)
    u = resp.get("usage") or {}
    print(f"\n[log] tersimpan ke {os.path.normpath(LOG)} | token in/out: {u.get('prompt_tokens')}/{u.get('completion_tokens')}", file=sys.stderr)

if __name__ == "__main__":
    main()
