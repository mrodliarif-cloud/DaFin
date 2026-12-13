#!/usr/bin/env python3
"""Desain Pencarian & Filter YaFi — 3 keadaan: normal, sedang mencari, panel filter terbuka."""
from PIL import Image, ImageDraw, ImageFont

W, H = 1230, 1030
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

FD = "/usr/share/fonts/truetype/dejavu/"
def F(sz, bold=False):
    return ImageFont.truetype(FD + ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"), sz)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

def rr(box, rad, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=rad, fill=fill, outline=outline, width=width)

def text(x, y, s, font, fill=INK):
    d.text((x, y), s, font=font, fill=fill)

d.text((30, 24), "Desain Pencarian & Filter — YaFi", font=F(34, True), fill=INK)
d.text((30, 72), "Pola profesional: ketik langsung mencari  •  filter tersembunyi, baru keluar saat dipilih",
       font=F(19), fill=MUT)

PW, PH = 370, 800
GX, GY = 30, 130
COLW = PW + 20
BW = PW - 36

def phone(cx, step, title, sub):
    x0, y0 = GX + cx * COLW, GY
    d.text((x0 + 6, y0), step, font=F(19, True), fill=TEAL)
    rr([x0, y0 + 32, x0 + PW, y0 + 32 + PH], 22, fill=WHITE, outline=LINE, width=2)
    d.rounded_rectangle([x0, y0 + 32, x0 + PW, y0 + 122], radius=22, fill=NAVY)
    d.rectangle([x0, y0 + 100, x0 + PW, y0 + 122], fill=NAVY)
    d.text((x0 + 18, y0 + 48), title, font=F(25, True), fill=WHITE)
    d.text((x0 + 18, y0 + 84), sub, font=F(16), fill=(127, 209, 192))
    return x0, y0 + 122

def sort_icon(x, y, color=INK):
    d.polygon([(x + 4, y + 8), (x + 12, y), (x + 20, y + 8)], fill=color)
    d.polygon([(x + 4, y + 12), (x + 12, y + 20), (x + 20, y + 12)], fill=color)

def sort_button(x, y, w):
    rr([x, y, x + w, y + 52], 10, fill=WHITE, outline=LINE, width=1)
    sort_icon(x + 22, y + 16)
    d.text((x + 52, y + 14), "Urutkan", font=F(19), fill=INK)

def magnifier(x, y, r=9, color=MUT):
    d.ellipse([x, y, x + 2 * r, y + 2 * r], outline=color, width=2)
    d.line([x + 2 * r - 3, y + 2 * r - 3, x + 2 * r + 7, y + 2 * r + 7], fill=color, width=2)

def searchbar(x, y, query=None, focused=False):
    rr([x, y, x + BW, y + 54], 12, fill=CARD if not focused else WHITE,
       outline=TEAL if focused else LINE, width=2 if focused else 1)
    magnifier(x + 14, y + 18)
    if query:
        d.text((x + 42, y + 15), query, font=F(19), fill=INK)
        d.text((x + BW - 30, y + 15), "✕", font=F(19), fill=MUT)
    else:
        d.text((x + 42, y + 15), "Cari transaksi…", font=F(19), fill=MUT)
    return y + 66

def chip(x, y, s, on=False):
    f = F(17, on)
    w = d.textlength(s, font=f) + 26
    rr([x, y, x + w, y + 40], 20, fill=TEAL if on else WHITE, outline=LINE, width=1)
    d.text((x + 13, y + 9), s, font=f, fill=WHITE if on else INK)
    return x + w + 8

def trx(x, y, w, name, meta, amt, color=INK):
    d.text((x, y), name, font=F(19, True), fill=INK)
    aw = d.textlength(amt, font=F(19, True))
    d.text((x + w - aw, y), amt, font=F(19, True), fill=color)
    d.text((x, y + 26), meta, font=F(16), fill=MUT)
    d.line([x, y + 52, x + w, y + 52], fill=LINE, width=1)
    return y + 62

def button(x, y, w, s, fill=TEAL, fg=WHITE):
    rr([x, y, x + w, y + 56], 10, fill=fill)
    tw = d.textlength(s, font=F(20, True))
    d.text((x + (w - tw) / 2, y + 14), s, font=F(20, True), fill=fg)
    return y + 66

# ================= 1 · KEADAAN NORMAL =================
x, y = phone(0, "A · NORMAL", "Rincian Transaksi", "Des 2026 · 42 transaksi")
yy = searchbar(x + 18, y + 14)
rr([x + 18, yy, x + 18 + 180, yy + 52], 10, fill=TEAL)
d.text((x + 36, yy + 14), "Filter  •  2", font=F(19, True), fill=WHITE)
sort_button(x + 18 + 190, yy, BW - 190)
yy += 64
cx = x + 18
for s in ["Des 2026  ✕", "MTs Al-Ihsan  ✕"]:
    cx = chip(cx, yy, s)
yy += 52
yy = trx(x + 18, yy, BW, "Syahriyah", "MTs Al-Ihsan · 01 Des", "+ 10.000.000", TEAL)
yy = trx(x + 18, yy, BW, "Gaji Staff", "Unit Pusat · 05 Des", "− 3.200.000", RED)
yy = trx(x + 18, yy, BW, "Listrik & Air", "Operasional · 10 Des", "− 1.500.000", RED)
yy = trx(x + 18, yy, BW, "Donasi", "Donatur · 15 Des", "+ 2.500.000", TEAL)
d.text((x + 18, yy + 6), "Total hasil filter: Rp 5.600.000", font=F(19, True), fill=INK)
button(x + 18, yy + 40, BW, "Export PDF (A4)")

# ================= 2 · SEDANG MENCARI =================
x, y = phone(1, "B · MENCARI", "Rincian Transaksi", "Mencari di 42 transaksi")
yy = searchbar(x + 18, y + 14, query="syahriyah", focused=True)
d.text((x + 18, yy + 4), "Pencarian terakhir", font=F(16, True), fill=MUT)
yy += 34
for s in ["Syahriyah", "Gaji Staff", "Listrik & Air"]:
    d.ellipse([x + 20, yy + 6, x + 34, yy + 20], outline=MUT, width=2)
    d.line([x + 27, yy + 7, x + 27, yy + 13], fill=MUT, width=2)
    d.line([x + 27, yy + 13, x + 31, yy + 16], fill=MUT, width=2)
    d.text((x + 44, yy), s, font=F(19), fill=INK)
    d.line([x + 18, yy + 34, x + 18 + BW, yy + 34], fill=LINE, width=1)
    yy += 44
d.text((x + 18, yy + 8), "4 hasil untuk “syahriyah”", font=F(19, True), fill=INK)
yy += 42
yy = trx(x + 18, yy, BW, "Syahriyah", "MTs Al-Ihsan · 01 Des", "+ 10.000.000", TEAL)
yy = trx(x + 18, yy, BW, "Syahriyah", "MA Al-Ihsan · 03 Des", "+ 8.500.000", TEAL)
yy = trx(x + 18, yy, BW, "Syahriyah", "MADIN · 07 Des", "+ 5.000.000", TEAL)
d.text((x + 18, yy + 6), "Hasil mengikuti filter yang aktif.", font=F(17), fill=MUT)

# ================= 3 · PANEL FILTER TERBUKA =================
x, y = phone(2, "C · FILTER TERBUKA", "Rincian Transaksi", "Filter: Des 2026 · Semua Unit")
yy = searchbar(x + 18, y + 14)
rr([x + 18, yy, x + 18 + 180, yy + 52], 10, fill=TEAL)
d.text((x + 36, yy + 14), "Filter  •  2", font=F(19, True), fill=WHITE)
sort_button(x + 18 + 190, yy, BW - 190)
yy += 64
cx = x + 18
for s in ["Des 2026  ✕", "MTs Al-Ihsan  ✕"]:
    cx = chip(cx, yy, s)
yy += 52
yy = trx(x + 18, yy, BW, "Syahriyah", "MTs Al-Ihsan · 01 Des", "+ 10.000.000", TEAL)
yy = trx(x + 18, yy, BW, "Gaji Staff", "Unit Pusat · 05 Des", "− 3.200.000", RED)

# bottom sheet overlay untuk layar C
ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
od = ImageDraw.Draw(ov)
sx0 = GX + 2 * COLW
od.rectangle([sx0, GY + 122, sx0 + PW, GY + 32 + PH], fill=(27, 42, 74, 110))
od.rounded_rectangle([sx0, GY + 430, sx0 + PW, GY + 32 + PH], radius=22, fill=(255, 255, 255, 255))
od.rounded_rectangle([sx0 + 155, GY + 444, sx0 + 215, GY + 450], radius=3, fill=(213, 221, 227, 255))
od.text((sx0 + 18, GY + 466), "Filter Transaksi", font=F(20, True), fill=INK)
od.text((sx0 + BW - 40, GY + 468), "Reset", font=F(18), fill=TEAL)
od.line([sx0 + 18, GY + 500, sx0 + 18 + BW, GY + 500], fill=LINE, width=1)
fy = GY + 514
for s in ["Periode — Bulan: Des 2026", "Tanggal — 01 s.d. 31 Des 2026",
          "Unit — MTs Al-Ihsan", "Kategori — Semua"]:
    od.rounded_rectangle([sx0 + 18, fy, sx0 + 18 + BW, fy + 52], radius=10, fill=CARD, outline=LINE, width=1)
    od.text((sx0 + 30, fy + 13), s, font=F(19), fill=INK)
    fy += 62
od.rounded_rectangle([sx0 + 18, fy + 6, sx0 + 18 + 150, fy + 58], radius=10, outline=LINE, width=1)
od.text((sx0 + 58, fy + 20), "Reset", font=F(19), fill=INK)
od.rounded_rectangle([sx0 + 18 + 160, fy + 6, sx0 + 18 + BW, fy + 58], radius=10, fill=TEAL)
od.text((sx0 + 18 + 160 + 38, fy + 20), "Terapkan", font=F(19, True), fill=WHITE)
img = Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")

d = ImageDraw.Draw(img)
d.text((30, H - 40), "Pencarian: ketik → hasil langsung  •  Filter: tombol + badge → panel → Terapkan  •  Urutkan: tombol ⇅ → menu",
       font=F(17), fill=MUT)

out = "/home/hatch/workspace/yayasan-finance/search-filter-design.png"
img.save(out)
print("saved", out, img.size)
