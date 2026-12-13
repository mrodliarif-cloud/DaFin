#!/usr/bin/env python3
"""Render YaFi v1.2.0 concept storyboard as a PNG with real, readable text."""
from PIL import Image, ImageDraw, ImageFont

W, H = 1600, 1920
BG = (238, 242, 245)
NAVY = (27, 42, 74)
TEAL = (14, 124, 107)
TEAL_LT = (231, 246, 241)
RED = (192, 57, 43)
INK = (27, 42, 74)
MUT = (90, 107, 124)
LINE = (213, 221, 227)
CARD = (244, 247, 249)
WHITE = (255, 255, 255)
GOLD = (255, 201, 77)

FD = "/usr/share/fonts/truetype/dejavu/"
def F(sz, bold=False):
    return ImageFont.truetype(FD + ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"), sz)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

def rr(box, rad, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=rad, fill=fill, outline=outline, width=width)

def text(x, y, s, font, fill=INK):
    d.text((x, y), s, font=font, fill=fill)

def wrap(s, font, maxw):
    words, lines, cur = s.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=font) <= maxw:
            cur = t
        else:
            lines.append(cur); cur = w
    if cur:
        lines.append(cur)
    return lines

# ---- title ----
text(30, 26, "Konsep Visual YaFi v1.2.0", F(40, True))
text(30, 82, "Dari Spesifikasi Kebutuhan  •  Login sampai Cetak Laporan  •  PDF A4",
     F(22), MUT)

PW, PH = 370, 800
GX, GY = 30, 140
COLW, ROWH = PW + 20, PH + 56

def phone(cx, cy, step, title, sub):
    x0, y0 = GX + cx * COLW, GY + cy * ROWH
    text(x0 + 6, y0, step, F(20, True), TEAL)
    rr([x0, y0 + 34, x0 + PW, y0 + 34 + PH], 22, fill=WHITE, outline=LINE, width=2)
    # navy header
    d.rounded_rectangle([x0, y0 + 34, x0 + PW, y0 + 124], radius=22, fill=NAVY)
    d.rectangle([x0, y0 + 102, x0 + PW, y0 + 124], fill=NAVY)
    text(x0 + 18, y0 + 50, title, F(26, True), WHITE)
    text(x0 + 18, y0 + 86, sub, F(17), (127, 209, 192))
    return x0, y0 + 124  # body origin

def field(x, y, w, s, fs=19):
    rr([x, y, x + w, y + 52], 10, fill=CARD, outline=LINE, width=1)
    text(x + 12, y + 13, s, F(fs))
    return y + 62

def button(x, y, w, s, fill=TEAL, fg=WHITE, fs=20):
    rr([x, y, x + w, y + 56], 10, fill=fill)
    tw = d.textlength(s, font=F(fs, True))
    text(x + (w - tw) / 2, y + 14, s, F(fs, True), fg)
    return y + 66

def chips(x, y, items, maxw):
    cx, cy = x, y
    for s, on in items:
        f = F(17, on)
        w = d.textlength(s, font=f) + 26
        if cx + w > x + maxw:
            cx, cy = x, cy + 50
        rr([cx, cy, cx + w, cy + 40], 20, fill=TEAL if on else WHITE, outline=LINE, width=1)
        text(cx + 13, cy + 9, s, f, WHITE if on else INK)
        cx += w + 8
    return cy + 50

def bar(x, y, w, pct, color):
    rr([x, y, x + w, y + 12], 6, fill=(228, 233, 237))
    rr([x, y, x + w * pct / 100, y + 12], 6, fill=color)

def trx(x, y, w, name, meta, amt, color=INK):
    text(x, y, name, F(19, True))
    aw = d.textlength(amt, font=F(19, True))
    text(x + w - aw, y, amt, F(19, True), color)
    text(x, y + 26, meta, F(16), MUT)
    d.line([x, y + 52, x + w, y + 52], fill=LINE, width=1)
    return y + 62

BW = PW - 36  # body width

# ---------- 1 KUNCI LAYAR (buka aplikasi) ----------
x, y = phone(0, 0, "1 · BUKA APLIKASI", "YaFi", "Selamat datang kembali")
# avatar + nama
d.ellipse([x + 153, y + 14, x + 217, y + 78], fill=NAVY)
text(x + 168, y + 30, "AF", F(24, True), GOLD)
nm = "Ahmad Fauzi"
text(x + 18 + (BW - d.textlength(nm, font=F(22, True))) / 2, y + 90, nm, F(22, True))
rl = "Bendahara"
text(x + 18 + (BW - d.textlength(rl, font=F(17))) / 2, y + 120, rl, F(17), MUT)
# titik-titik PIN (6 digit, 4 sudah diisi)
for i in range(6):
    cx = x + 18 + 52 + i * 44
    d.ellipse([cx, y + 158, cx + 20, y + 178],
              fill=NAVY if i < 4 else None, outline=NAVY, width=2)
# keypad angka
keys = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["FP", "0", "DEL"]]
ky = y + 200
for row in keys:
    for j, k in enumerate(row):
        kx = x + 18 + j * 114
        rr([kx, ky, kx + 102, ky + 56], 12, fill=CARD, outline=LINE, width=1)
        if k == "FP":
            for r in range(3):
                d.arc([kx + 40 - r * 6, ky + 16 - r * 2, kx + 62 + r * 6, ky + 42 + r * 2],
                      start=195, end=345, fill=TEAL, width=2)
            d.line([kx + 51, ky + 34, kx + 51, ky + 44], fill=TEAL, width=2)
        elif k == "DEL":
            text(kx + 40, ky + 13, "←", F(22, True))
        else:
            tw = d.textlength(k, font=F(22, True))
            text(kx + (102 - tw) / 2, ky + 13, k, F(22, True))
    ky += 66
lnk = "Masuk dengan kata sandi"
text(x + 18 + (BW - d.textlength(lnk, font=F(17))) / 2, ky + 8, lnk, F(17), TEAL)
n1 = "Username + kata sandi hanya saat"
n2 = "login pertama kali."
text(x + 18 + (BW - d.textlength(n1, font=F(15))) / 2, ky + 38, n1, F(15), MUT)
text(x + 18 + (BW - d.textlength(n2, font=F(15))) / 2, ky + 60, n2, F(15), MUT)

# ---------- 2 DASHBOARD ----------
x, y = phone(1, 0, "2 · DASHBOARD", "Dashboard", "Desember 2026")
rr([x + 18, y + 14, x + 18 + BW, y + 118], 12, fill=NAVY)
text(x + 34, y + 28, "Saldo Total Yayasan", F(17), (255, 255, 255))
text(x + 34, y + 54, "Rp 55.530.000", F(30, True), WHITE)
text(x + 34, y + 90, "Saldo awal + pemasukan − pengeluaran", F(15), (200, 210, 225))
y2 = y + 134
for (lab, val, col, note) in [("Pemasukan", "Rp 24,5 jt", TEAL, "ketuk → rincian"),
                              ("Pengeluaran", "Rp 18,9 jt", RED, "ketuk → rincian")]:
    bx = x + 18 if lab == "Pemasukan" else x + 18 + BW // 2 + 5
    bw = BW // 2 - 5
    rr([bx, y2, bx + bw, y2 + 96], 12, fill=CARD, outline=LINE, width=1)
    text(bx + 12, y2 + 10, lab, F(17), MUT)
    text(bx + 12, y2 + 36, val, F(21, True), col)
    text(bx + 12, y2 + 66, note, F(15), MUT)
text(x + 18, y2 + 116, "Saldo per Unit", F(20, True))
text(x + 18, y2 + 148, "MTs Al-Ihsan — Rp 12.400.000", F(18))
text(x + 18, y2 + 176, "MA Al-Ihsan — Rp 9.800.000", F(18))
text(x + 18, y2 + 204, "Kesslog — Rp 18.300.000", F(18))
button(x + 18, y2 + 240, BW, "+ Tambah Transaksi")

# ---------- 3 INPUT ----------
x, y = phone(2, 0, "3 · INPUT TRANSAKSI", "Tambah Transaksi", "Uang sudah masuk / sudah keluar")
yy = y + 14
for s in ["1. Jenis — Pengeluaran", "2. Tanggal — 09 Des 2026", "3. Unit — MTs Al-Ihsan",
          "4. Kategori — ATK", "5. Keterangan — Beli kertas F4", "6. Jumlah — Rp 250.000",
          "7. Bukti (opsional)"]:
    yy = field(x + 18, yy, BW, s)
button(x + 18, yy + 6, BW, "8. Simpan — Tercatat")

# ---------- 4 RINCIAN ----------
x, y = phone(3, 0, "4 · RINCIAN + FILTER", "Rincian Transaksi", "Filter: Des 2026 · Semua Unit")
yy = y + 14
yy = field(x + 18, yy, BW, "Cari transaksi…")
# tombol Filter (tersembunyi secara default) + Urutkan
rr([x + 18, yy, x + 18 + 180, yy + 52], 10, fill=TEAL)
text(x + 36, yy + 14, "Filter  •  2 aktif", F(19, True), WHITE)
rr([x + 18 + 190, yy, x + 18 + BW, yy + 52], 10, fill=WHITE, outline=LINE, width=1)
text(x + 18 + 190 + 26, yy + 14, "Urutkan", F(19))
yy += 64
# chip filter aktif (kecil, bisa dihapus)
yy = chips(x + 18, yy, [("Des 2026  ✕", False), ("MTs Al-Ihsan  ✕", False)], BW)
yy += 4
yy = trx(x + 18, yy, BW, "Syahriyah", "MTs Al-Ihsan · 01 Des", "+ 10.000.000", TEAL)
yy = trx(x + 18, yy, BW, "Gaji Staff", "Unit Pusat · 05 Des", "− 3.200.000", RED)
yy = trx(x + 18, yy, BW, "Listrik & Air", "Operasional · 10 Des", "− 1.500.000", RED)
yy = trx(x + 18, yy, BW, "Donasi", "Donatur · 15 Des", "+ 2.500.000", TEAL)
text(x + 18, yy + 6, "Total hasil filter: Rp 5.600.000", F(19, True))
yy = button(x + 18, yy + 40, BW, "Export PDF (A4)")

# ---------- 5 GRAFIK ----------
x, y = phone(0, 1, "5 · GRAFIK", "Grafik Keuangan", "Pemasukan vs Pengeluaran")
yy = y + 14
yy = chips(x + 18, yy, [("Batang", True), ("Garis", False)], BW)
# tombol Filter (periode Harian/Mingguan/Bulanan/Tahunan/Rentang ada di dalam panel)
rr([x + 18, yy + 6, x + 18 + BW, yy + 58], 10, fill=WHITE, outline=LINE, width=1)
text(x + 34, yy + 20, "Filter: Bulanan  •  Des 2026", F(19))
yy += 64
# bars
base = yy + 190
heights = [45, 60, 50, 80, 88, 100]
labels = ["Jul", "Agu", "Sep", "Okt", "Nov", "Des"]
bx = x + 34
for hgt, lab in zip(heights, labels):
    bh = hgt * 1.5
    rr([bx, base - bh, bx + 30, base], 5, fill=TEAL)
    text(bx + 2, base + 10, lab, F(16), MUT)
    bx += 52
text(x + 18, base + 40, "Hijau = masuk  ·  Merah = keluar", F(17), MUT)
text(x + 18, base + 76, "Donat kategori", F(20, True))
text(x + 18, base + 106, "Syahriyah 55% · Donasi 30%", F(18))
text(x + 18, base + 132, "Lainnya 15%", F(18))
button(x + 18, base + 168, BW, "Lihat Analisis Kategori")

# ---------- 6 KATEGORI ----------
x, y = phone(1, 1, "6 · ANALISIS KATEGORI", "Analisis Kategori", "Pengeluaran · Des 2026")
yy = y + 14
# toolbar: status urutan (kecil) + SATU tombol ikon Urutkan
text(x + 18, yy + 12, "Diurutkan: Nominal ↓", F(17), MUT)
rr([x + 18 + BW - 138, yy, x + 18 + BW, yy + 48], 10, fill=WHITE, outline=LINE, width=1)
text(x + 18 + BW - 138 + 16, yy + 11, "⇅  Urutkan", F(18, True))
yy += 60
for name, pct, amt, col in [("Syahriyah", 45, "Rp 11.025.000", TEAL),
                            ("Operasional", 20, "Rp 4.900.000", NAVY),
                            ("Gaji", 18, "Rp 4.410.000", RED),
                            ("Lainnya", 17, "Rp 4.165.000", (122, 138, 153))]:
    text(x + 18, yy, f"{name} — {pct}%", F(19, True))
    text(x + 18, yy + 26, amt, F(17), MUT)
    bar(x + 18, yy + 52, BW, pct, col)
    yy += 78
rr([x + 18, yy + 6, x + 18 + BW, yy + 116], 12, fill=TEAL_LT)
text(x + 34, yy + 20, "Surplus Rp 5.600.000", F(20, True), TEAL)
for i, ln in enumerate(wrap("Pemasukan lebih besar dari pengeluaran. Keuangan sehat.", F(17), BW - 32)):
    text(x + 34, yy + 52 + i * 24, ln, F(17))
text(x + 18, yy + 132, "Ketuk kategori → rincian transaksinya.", F(17), MUT)
text(x + 18, yy + 158, "Edit/hapus hanya lewat admin.", F(17), MUT)
# menu dropdown "Urutkan" (muncul saat tombol ⇅ diketuk) — menutupi daftar di atasnya
my = y + 74
rr([x + 18, my, x + 18 + BW, my + 150], 12, fill=WHITE, outline=LINE, width=1)
text(x + 34, my + 12, "Urutkan berdasarkan", F(17, True))
for i, (opt, on) in enumerate([("Nominal: Besar → Kecil", True),
                               ("Nominal: Kecil → Besar", False),
                               ("Nama: A → Z", False)]):
    oy = my + 42 + i * 36
    text(x + 34, oy, opt, F(18), TEAL if on else INK)
    if on:
        text(x + 18 + BW - 42, oy, "✓", F(19, True), TEAL)

# ---------- 7 CETAK ----------
x, y = phone(2, 1, "7 · CETAK LAPORAN (A4)", "Cetak Laporan", "Pratinjau PDF · Kertas A4")
rr([x + 18, y + 14, x + 18 + BW, y + 470], 12, fill=CARD, outline=LINE, width=1)
text(x + 18, y + 34, "YAYASAN DARUL FIQHI ABADI", F(17, True))
for i, ln in enumerate(wrap("Dusun Ngepung, Desa Rejosari, Kec. Deket, Kab. Lamongan 62991", F(15), BW - 40)):
    text(x + 18, y + 64 + i * 22, ln, F(15), MUT)
text(x + 18, y + 126, "LAPORAN KEUANGAN BULANAN", F(18, True))
text(x + 18, y + 154, "Periode Desember 2026", F(17))
d.line([x + 18, y + 186, x + 18 + BW, y + 186], fill=LINE, width=1)
text(x + 18, y + 202, "Pemasukan: Rp 24.500.000", F(18))
text(x + 18, y + 230, "Pengeluaran: Rp 18.900.000", F(18))
text(x + 18, y + 258, "Saldo: Rp 5.600.000 (Surplus)", F(18, True))
text(x + 18, y + 296, "Rincian transaksi mengikuti", F(17))
text(x + 18, y + 320, "filter yang aktif.", F(17))
text(x + 18, y + 380, "Ketua Yayasan", F(16))
text(x + 18, y + 428, "( H. Mahmud Yunus )", F(15))
text(x + 18 + BW - 150, y + 380, "Bendahara Umum", F(16))
text(x + 18 + BW - 150, y + 428, "( Ahmad Fauzi )", F(15))
button(x + 18, y + 486, BW, "Unduh / Cetak PDF (A4)")

# ---------- 8 PENGATURAN ----------
x, y = phone(3, 1, "8 · PENGATURAN", "Pengaturan", "Profil & Keamanan")
yy = y + 14
yy = field(x + 18, yy, BW, "Nama — Ahmad Fauzi")
yy = field(x + 18, yy, BW, "Username — bendahara")
yy = field(x + 18, yy, BW, "Peran — Bendahara")
for s in ["Ubah Kata Sandi", "Atur PIN", "Aktifkan Sidik Jari"]:
    rr([x + 18, yy, x + 18 + BW, yy + 56], 10, fill=WHITE, outline=LINE, width=1)
    text(x + 30, yy + 15, s, F(19))
    yy += 66
for ln in wrap("Notifikasi: transaksi baru, permintaan perubahan, persetujuan admin. Loading skeleton saat data dimuat.", F(17), BW):
    text(x + 18, yy + 6, ln, F(17), MUT)
    yy += 24

# footer
text(30, H - 44, "YaFi · Aplikasi Keuangan Yayasan · Konsep visual dari Spesifikasi Kebutuhan (2026-12-09)", F(19), MUT)

# ---- bottom sheet: panel Filter di layar Rincian (muncul saat tombol Filter diketuk) ----
ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
od = ImageDraw.Draw(ov)
sx0, sx1 = 1200, 1200 + PW
od.rectangle([sx0, 264, sx1, 974], fill=(27, 42, 74, 110))
od.rounded_rectangle([sx0, 560, sx1, 974], radius=22, fill=(255, 255, 255, 255))
od.rounded_rectangle([sx0 + 155, 574, sx0 + 215, 580], radius=3, fill=(213, 221, 227, 255))
od.text((sx0 + 18, 596), "Filter Transaksi", font=F(20, True), fill=INK)
od.text((sx0 + BW - 40, 598), "Reset", font=F(18), fill=TEAL)
od.line([sx0 + 18, 630, sx0 + 18 + BW, 630], fill=LINE, width=1)
fy = 644
for s in ["Periode — Bulan: Desember 2026", "Tanggal — 01 s.d. 31 Des 2026",
          "Unit — MTs Al-Ihsan", "Kategori — Semua"]:
    od.rounded_rectangle([sx0 + 18, fy, sx0 + 18 + BW, fy + 52], radius=10, fill=CARD, outline=LINE, width=1)
    od.text((sx0 + 30, fy + 13), s, font=F(19), fill=INK)
    fy += 62
od.rounded_rectangle([sx0 + 18, fy + 6, sx0 + 18 + 150, fy + 58], radius=10, outline=LINE, width=1)
od.text((sx0 + 58, fy + 20), "Reset", font=F(19), fill=INK)
od.rounded_rectangle([sx0 + 18 + 160, fy + 6, sx0 + 18 + BW, fy + 58], radius=10, fill=TEAL)
od.text((sx0 + 18 + 160 + 18, fy + 20), "Terapkan Filter", font=F(19, True), fill=WHITE)
img = Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")

out = "/home/hatch/workspace/yayasan-finance/concept-v120.png"
img.save(out)
print("saved", out, img.size)
