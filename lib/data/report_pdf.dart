import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:vector_math/vector_math_64.dart';
import '../core/theme.dart';
import '../models/models.dart';

/// Satu baris rincian transaksi (saldo berjalan dihitung pemanggil).
/// [category] dipakai Rincian per kategori (v1.4.2); [description] adalah
/// uraian bersih (keterangan transaksi).
typedef DetailRow = ({String date, String number, String category, String description, String unit, int debit, int credit, int balance});

/// Satu baris kesimpulan per kategori (nominal + % dari total jenisnya).
typedef CategoryRow = ({String category, int amount, double percent});

/// Judul laporan per unit. Nama unit dipertahankan apa adanya (mis.
/// "MTs Al-Ihsan", bukan "MTS AL-IHSAN") dan pemisahnya memakai tanda
/// hubung ASCII: font bawaan PDF (Helvetica) tidak punya glyph em dash,
/// sehingga em dash tampil sebagai kotak kosong.
String reportTitleForUnit(String unit) => 'LAPORAN KEUANGAN - ${unit.trim()}';

/// Font bawaan PDF (Helvetica) tidak punya glyph bullet/em dash/dll.
/// Ganti karakter itu dengan padanan ASCII agar tidak tampil sebagai
/// kotak kosong pada kop, judul, label filter, kategori, dan uraian.
String _pdfSafe(String text) => text
    .replaceAll('•', '|')
    .replaceAll('—', '-')
    .replaceAll('–', '-')
    .replaceAll('≤', '<=')
    .replaceAll('≥', '>=')
    .replaceAll('“', '"')
    .replaceAll('”', '"')
    .replaceAll('‘', "'")
    .replaceAll('’', "'");

/// Satu batang grafik bulanan (pemasukan vs pengeluaran).
typedef MonthlyBar = ({String label, int income, int expense});

/// Rangkum transaksi TERCATAT per kategori (murni - bisa diuji).
/// Mengembalikan pemasukan & pengeluaran per kategori (urut terbesar dulu)
/// beserta total masing-masing.
/// Pindah Saldo antar unit DIKECUALIKAN (bukan pemasukan/pengeluaran nyata).
({List<CategoryRow> income, List<CategoryRow> expense, int totalIncome, int totalExpense}) summarizeByCategory(List<Tx> txs) {
  int totalIncome = 0, totalExpense = 0;
  final inMap = <String, int>{};
  final exMap = <String, int>{};
  for (final t in txs) {
    if (isInternalTransfer(t.category)) continue;
    if (t.isIncome) {
      totalIncome += t.amount;
      inMap[t.category] = (inMap[t.category] ?? 0) + t.amount;
    } else {
      totalExpense += t.amount;
      exMap[t.category] = (exMap[t.category] ?? 0) + t.amount;
    }
  }
  List<CategoryRow> rows(Map<String, int> m, int total) {
    final out = m.entries
        .map((e) => (category: e.key, amount: e.value, percent: total > 0 ? e.value / total * 100 : 0.0))
        .toList();
    out.sort((a, b) => b.amount.compareTo(a.amount));
    return out;
  }

  return (income: rows(inMap, totalIncome), expense: rows(exMap, totalExpense), totalIncome: totalIncome, totalExpense: totalExpense);
}

/// Hitung saldo berjalan dari transaksi TERCATAT yang sudah diurut tanggal
/// menaik (murni - bisa diuji). Debet = pemasukan, Kredit = pengeluaran.
/// Uraian bersih (v1.4.2): keterangan transaksi; bila kosong, nama pihak
/// (donatur/penerima); bila keduanya kosong, nama kategori.
List<DetailRow> statementRows(List<Tx> txs, int opening) {
  var running = opening;
  final out = <DetailRow>[];
  for (final t in txs) {
    final debit = t.isIncome ? t.amount : 0;
    final credit = t.isIncome ? 0 : t.amount;
    running += debit - credit;
    final desc = (t.description != null && t.description!.trim().isNotEmpty)
        ? t.description!.trim()
        : (t.party != null && t.party!.trim().isNotEmpty ? t.party!.trim() : t.category);
    out.add((date: t.date, number: t.number, category: t.category, description: desc, unit: t.unit, debit: debit, credit: credit, balance: running));
  }
  return out;
}

/// Satu kelompok kategori pada Rincian (v1.4.2): subtotal + % dari total
/// jenisnya + transaksi kategori itu (urut tanggal).
typedef CategoryDetail = ({String category, int subtotal, double percent, List<DetailRow> rows});

/// Kelompokkan baris rincian per kategori (murni - bisa diuji).
/// [income] true = pemasukan saja (debit > 0), false = pengeluaran saja.
/// Kategori diurut terbesar dulu (subtotal); transaksi di dalamnya urut
/// tanggal lalu nomor. Pindah Saldo antar unit DIKECUALIKAN (bukan
/// pemasukan/pengeluaran nyata — sama seperti [summarizeByCategory]).
List<CategoryDetail> groupDetailByCategory(List<DetailRow> rows, {required bool income}) {
  final byCat = <String, List<DetailRow>>{};
  var total = 0;
  for (final r in rows) {
    if (isInternalTransfer(r.category)) continue;
    final amount = income ? r.debit : r.credit;
    if (amount <= 0) continue;
    total += amount;
    byCat.putIfAbsent(r.category, () => []).add(r);
  }
  final out = byCat.entries.map((e) {
    final sorted = [...e.value]
      ..sort((a, b) => a.date.compareTo(b.date) == 0 ? a.number.compareTo(b.number) : a.date.compareTo(b.date));
    final subtotal = sorted.fold<int>(0, (a, r) => a + (income ? r.debit : r.credit));
    return (
      category: e.key,
      subtotal: subtotal,
      percent: total > 0 ? subtotal / total * 100 : 0.0,
      rows: sorted,
    );
  }).toList();
  out.sort((a, b) => b.subtotal.compareTo(a.subtotal));
  return out;
}

/// Pilih bulan-bulan untuk grafik batang (murni - bisa diuji).
/// Bulanan = 6 bulan terakhir yang berakhir di bulan yang dipilih (bisa
/// menyeberang tahun, label bulan tahun lalu diberi akhiran '25 dsb.).
/// Semester = 6 bulan dalam semester itu. Tahunan/Kustom = 12 bulan tahun itu.
List<MonthlyBar> chartMonths({
  required List<MonthlyBar> thisYear,
  required List<MonthlyBar> prevYear,
  required int year,
  required int month,
  required String period,
  required int semester,
}) {
  MonthlyBar pick(int y, int m) {
    final src = y == year ? thisYear : prevYear;
    final base = (m >= 1 && m <= src.length)
        ? src[m - 1]
        : (label: '', income: 0, expense: 0);
    final label = y == year
        ? base.label
        : "${base.label} '${(y % 100).toString().padLeft(2, '0')}";
    return (label: label, income: base.income, expense: base.expense);
  }

  final out = <MonthlyBar>[];
  if (period == 'Bulanan') {
    for (var i = 5; i >= 0; i--) {
      final m = month - i;
      if (m <= 0) {
        out.add(pick(year - 1, m + 12));
      } else {
        out.add(pick(year, m));
      }
    }
  } else if (period == 'Semester') {
    final start = semester == 2 ? 7 : 1;
    for (var m = start; m < start + 6; m++) {
      out.add(pick(year, m));
    }
  } else {
    for (var m = 1; m <= 12; m++) {
      out.add(pick(year, m));
    }
  }
  return out;
}

/// Batasi donat ke kategori terbesar + gabungan "Lainnya" (murni - bisa diuji).
List<CategoryRow> topCategories(List<CategoryRow> rows, {int max = 5}) {
  if (rows.length <= max) return rows;
  final top = rows.take(max).toList();
  final rest = rows.skip(max).fold<int>(0, (a, r) => a + r.amount);
  final total = rows.fold<int>(0, (a, r) => a + r.amount);
  top.add((category: 'Lainnya', amount: rest, percent: total > 0 ? rest / total * 100 : 0.0));
  return top;
}

/// Jumlah transaksi per kategori (untuk legenda donat: "3 transaksi").
/// Kunci peta = nama kategori, nilai = jumlah transaksi jenis itu.
/// Pindah Saldo antar unit DIKECUALIKAN (bukan pemasukan/pengeluaran nyata).
({Map<String, int> income, Map<String, int> expense}) countByCategory(List<Tx> txs) {
  final inMap = <String, int>{};
  final exMap = <String, int>{};
  for (final t in txs) {
    if (isInternalTransfer(t.category)) continue;
    if (t.isIncome) {
      inMap[t.category] = (inMap[t.category] ?? 0) + 1;
    } else {
      exMap[t.category] = (exMap[t.category] ?? 0) + 1;
    }
  }
  return (income: inMap, expense: exMap);
}

/// Bulan terakhir yang punya transaksi (tanggal 'YYYY-MM-DD').
/// Dipakai layar Laporan untuk menyarankan periode berdata bila periode yang
/// dipilih kosong — supaya pengguna tidak melihat laporan kosong tanpa alasan.
({int year, int month})? latestDataMonth(List<Tx> txs) {
  String? latest;
  for (final t in txs) {
    if (latest == null || t.date.compareTo(latest) > 0) latest = t.date;
  }
  if (latest == null || latest.length < 7) return null;
  final year = int.tryParse(latest.substring(0, 4));
  final month = int.tryParse(latest.substring(5, 7));
  if (year == null || month == null || month < 1 || month > 12) return null;
  return (year: year, month: month);
}

/// Format rupiah ringkas untuk label grafik: Rp 47,1 jt / Rp 850 rb / Rp 1,2 M.
String formatCompact(int v) {
  if (v >= 1000000000) {
    return 'Rp ${(v / 1000000000).toStringAsFixed(1).replaceAll('.', ',')} M';
  }
  if (v >= 1000000) {
    return 'Rp ${(v / 1000000).toStringAsFixed(1).replaceAll('.', ',')} jt';
  }
  if (v >= 1000) {
    return 'Rp ${(v / 1000).toStringAsFixed(0)} rb';
  }
  return formatRp(v);
}

/// Agregasi seri grafik pemasukan vs pengeluaran (murni - bisa diuji).
/// [granularity]: 'harian' | 'mingguan' | 'bulanan' | 'tahunan'.
/// Rentang [start, end] tanggal 'yyyy-MM-dd' (inklusif). Pindah Saldo
/// antar unit DIKECUALIKAN (bukan uang masuk/keluar yayasan).
/// - harian: satu batang per hari dalam rentang (maks 366 hari).
/// - mingguan: satu batang per minggu (Senin–Minggu), label 'dd MMM'.
/// - bulanan: satu batang per bulan dalam rentang, label 'MMM yyyy'.
/// - tahunan: satu batang per tahun dalam rentang, label 'yyyy'.
List<MonthlyBar> aggregateSeries(List<Tx> txs, String granularity, String start, String end) {
  final s = DateTime.parse(start);
  final e = DateTime.parse(end);
  // v1.2.0: granularity 'rentang' memilih bucket otomatis dari panjang
  // rentang — ≤31 hari: harian; ≤370 hari: bulanan; selebihnya: tahunan.
  // (Sebelumnya 'rentang' jatuh ke bucket tahunan — menyesatkan untuk
  // rentang pendek seperti 7 hari.)
  final g = granularity == 'rentang'
      ? (e.difference(s).inDays <= 31
          ? 'harian'
          : e.difference(s).inDays <= 370
              ? 'bulanan'
              : 'tahunan')
      : granularity;
  final buckets = <String, ({String label, int income, int expense})>{};
  final order = <String>[];
  void ensure(String key, String label) {
    if (!buckets.containsKey(key)) {
      buckets[key] = (label: label, income: 0, expense: 0);
      order.add(key);
    }
  }

  const bulanSingkat = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  switch (g) {
    case 'harian':
      for (var d = s; !d.isAfter(e); d = d.add(const Duration(days: 1))) {
        final k = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        ensure(k, '${d.day} ${bulanSingkat[d.month - 1]}');
      }
    case 'mingguan':
      var d = s.subtract(Duration(days: s.weekday - 1)); // mundur ke Senin
      while (!d.isAfter(e)) {
        final k = 'w-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        ensure(k, '${d.day} ${bulanSingkat[d.month - 1]}');
        d = d.add(const Duration(days: 7));
      }
    case 'bulanan':
      var d = DateTime(s.year, s.month);
      while (!d.isAfter(DateTime(e.year, e.month))) {
        final k = '${d.year}-${d.month.toString().padLeft(2, '0')}';
        ensure(k, '${bulanSingkat[d.month - 1]} ${d.year}');
        d = DateTime(d.year, d.month + 1);
      }
    default: // tahunan
      for (var y = s.year; y <= e.year; y++) {
        ensure('$y', '$y');
      }
  }

  String keyOf(Tx t) {
    final d = DateTime.parse(t.date);
    switch (g) {
      case 'harian':
        return t.date;
      case 'mingguan':
        final monday = d.subtract(Duration(days: d.weekday - 1));
        return 'w-${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
      case 'bulanan':
        return '${d.year}-${d.month.toString().padLeft(2, '0')}';
      default:
        return '${d.year}';
    }
  }

  for (final t in txs) {
    if (t.status != 'tercatat' || isInternalTransfer(t.category)) continue;
    if (t.date.compareTo(start) < 0 || t.date.compareTo(end) > 0) continue;
    final k = keyOf(t);
    final b = buckets[k];
    if (b == null) continue;
    buckets[k] = t.isIncome
        ? (label: b.label, income: b.income + t.amount, expense: b.expense)
        : (label: b.label, income: b.income, expense: b.expense + t.amount);
  }
  return order.map((k) => (label: buckets[k]!.label, income: buckets[k]!.income, expense: buckets[k]!.expense)).toList();
}

/// Data yang dibutuhkan laporan resmi (sudah dihitung dari DB oleh pemanggil).
///
/// Struktur laporan v1.4.2 (permintaan user 2026-12-11): KOP + judul per
/// jenis laporan, lalu KESIMPULAN (A. Pemasukan, B. Pengeluaran, C. Saldo)
/// dan RINCIAN per kategori. Tanpa grafik, tanpa paragraf kesimpulan.
/// Identitas saldo: balance (Saldo Akhir) = openingBalance (Saldo Awal)
/// + income - expense + transferNet.
class PdfReportData {
  final String orgName;
  final String orgAddress;
  final String orgPhone;
  final Uint8List? logoBytes;
  final String periodLabel;
  /// Judul per jenis laporan, mis. 'LAPORAN KEUANGAN KESELURUHAN YAYASAN'
  /// atau 'LAPORAN KEUANGAN - MTs Al-Ihsan' (lihat [reportTitleForUnit]).
  final String reportTitle;
  /// v1.2.0: PDF SELALU A4 — pilihan F4 dihapus (koreksi user 2026-12-09).
  final String reportDate; // mis. '8 Desember 2026'
  final int income; // total pemasukan (tanpa Pindah Saldo)
  final int expense; // total pengeluaran (tanpa Pindah Saldo)
  final int balance; // Saldo Akhir
  // Rincian transaksi periode (hanya Tercatat, urut tanggal menaik).
  final int openingBalance; // Saldo Awal
  /// Arus bersih Pindah Saldo antar unit pada periode (masuk - keluar).
  /// Untuk laporan keseluruhan nilainya 0 (kedua kaki di dalam yayasan);
  /// untuk laporan per unit bisa bukan 0 dan ditampilkan di C. SALDO
  /// supaya Saldo Awal + Pemasukan - Pengeluaran + Pindah Saldo = Saldo Akhir.
  final int transferNet;
  final List<DetailRow> detailRows;
  // Kesimpulan per kategori (nominal + %).
  final List<CategoryRow> incomeByCategory;
  final List<CategoryRow> expenseByCategory;
  // Tanda tangan.
  final String? bendaharaName;
  final String? ketuaName;
  /// Label filter yang dipakai (v1.2.0): dicetak di bawah periode supaya
  /// jelas data apa yang masuk laporan ini. Kosong = tanpa filter khusus.
  final String filterLabel;
  const PdfReportData({
    required this.orgName,
    this.orgAddress = '',
    this.orgPhone = '',
    this.logoBytes,
    required this.periodLabel,
    this.reportTitle = 'LAPORAN KEUANGAN KESELURUHAN YAYASAN',
    required this.reportDate,
    required this.income,
    required this.expense,
    required this.balance,
    required this.openingBalance,
    this.transferNet = 0,
    required this.detailRows,
    required this.incomeByCategory,
    required this.expenseByCategory,
    this.bendaharaName,
    this.ketuaName,
    this.filterLabel = '',
  });
}

/// Pembungkus "jangan pisahkan": me-layout anak sepenuhnya dan melaporkan
/// tingginya apa adanya.
///
/// PENTING: `pw.Container` TIDAK bisa dipakai untuk ini - di paket pdf,
/// `Container extends StatelessWidget`, dan `StatelessWidget` memakai mixin
/// `SpanningWidget`, sehingga isinya tetap bisa terpotong antar halaman
/// (terbukti: baris "Tanggal laporan" terpisah dari blok tanda tangan).
/// Widget ini extends `pw.Widget` langsung (tanpa SpanningWidget), jadi
/// MultiPage memindahkannya UTUH ke halaman berikut bila tidak muat di sisa
/// halaman - dan melempar error bila isinya lebih tinggi dari satu halaman
/// penuh (semua bagian di sini jauh lebih pendek dari itu).
class _KeepTogether extends pw.Widget {
  final pw.Widget child;
  _KeepTogether(this.child);

  @override
  void layout(pw.Context context, pw.BoxConstraints constraints, {bool parentUsesSize = false}) {
    child.layout(context, constraints, parentUsesSize: parentUsesSize);
    box = child.box;
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    // PENTING: geser kanvas sejauh offset box sendiri (seperti
    // StatelessWidget.paint) - tanpa ini anak selalu tergambar di pojok
    // kiri atas halaman dan menimpa bagian lain.
    final mat = Matrix4.identity();
    mat.translate(box!.x, box!.y);
    context.canvas
      ..saveContext()
      ..setTransform(mat);
    child.paint(context);
    context.canvas.restoreContext();
  }
}

/// Format persen gaya Indonesia: 12,5%.
String _pct(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%';

/// Tanggal 'yyyy-MM-dd' -> 'dd-MM-yyyy' untuk kolom Tanggal Rincian.
String _tglSingkat(String ymd) =>
    ymd.length == 10 ? '${ymd.substring(8, 10)}-${ymd.substring(5, 7)}-${ymd.substring(0, 4)}' : ymd;

/// Bangun file PDF laporan resmi (v1.4.2, permintaan user 2026-12-11):
/// KOP berlogo di tiap halaman + judul per jenis laporan, lalu
///   KESIMPULAN — A. Pemasukan dan B. Pengeluaran sebagai BAR CHART
///   horizontal per kategori (nama + bar + jumlah Rp + %; koreksi user
///   13:46 WIB: "buat seindah mungkin kalo bisa berupa barcart jadi bukan
///   sekedar tabel — intinya mudah dibaca"), C. Saldo (Saldo Awal, Total
///   Pemasukan, Total Pengeluaran, Saldo Akhir ditegaskan);
///   RINCIAN — A. Pemasukan dan B. Pengeluaran, masing-masing digolongkan
///   per kategori (subjudul kategori + subtotal + %, lalu transaksinya:
///   Tanggal | Uraian | Jumlah);
///   tanda tangan (Bendahara Umum / Ketua Yayasan).
/// Tanpa donut, tanpa grafik bulanan, tanpa paragraf kesimpulan —
/// teks sesedikit mungkin.
///
/// Kualitas tata letak (disengaja, bukan bawaan):
/// - Tiap poin Kesimpulan dibungkus _KeepTogether (bukan SpanningWidget)
///   sehingga judul poin + tabelnya PINDAH UTUH ke halaman berikut bila
///   tidak muat — judul tidak pernah yatim, blok tanda tangan tidak terbelah.
/// - Tabel Rincian adalah satu pw.Table (SpanningWidget) yang boleh terpotong
///   antar halaman, dengan baris judul + baris header kolom `repeat: true`
///   sehingga keduanya berulang di tiap halaman lanjutan.
/// Mengembalikan byte PDF — pemanggil yang menyimpan/membagikannya.
/// Murni fungsi pembentuk dokumen (tanpa akses DB).
Future<Uint8List> buildReportPdf(PdfReportData d) async {
  final doc = pw.Document();
  final headerStyle = pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44));
  final sectionStyle = pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44));
  final subStyle = pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44));
  final cellStyle = pw.TextStyle(fontSize: 10);

  /// Bungkus bagian pendek agar judul + isi pindah utuh ke halaman berikut
  /// bila tidak muat (lihat _KeepTogether di atas).
  pw.Widget keepTogether(List<pw.Widget> children) => _KeepTogether(
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: children),
      );

  pw.Widget cell(String text, {bool bold = false, pw.TextAlign align = pw.TextAlign.left, double size = 10, PdfColor? color}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
        child: pw.Text(_pdfSafe(text),
            textAlign: align,
            style: pw.TextStyle(fontSize: size, color: color, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );

  /// Bar chart horizontal per kategori (v1.4.2, koreksi user 2026-12-11
  /// 13:46 WIB: "buat seindah mungkin kalo bisa berupa barcart jadi bukan
  /// sekedar tabel — intinya mudah dibaca"). Tiap kategori satu baris:
  /// nama kategori, jumlah Rp + % rata kanan, lalu bar (panjang sebanding
  /// jumlah, sudut membulat) di atas rel abu-abu. Urut terbesar dulu.
  pw.Widget categoryBars(List<CategoryRow> rows, PdfColor barColor) {
    final maxAmount = rows.fold<int>(1, (m, r) => r.amount > m ? r.amount : m);
    return pw.LayoutBuilder(builder: (ctx, constraints) {
      final width = constraints?.maxWidth ?? 531.0;
      return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        for (final r in rows) ...[
          pw.Row(children: [
            pw.Expanded(child: pw.Text(_pdfSafe(r.category), style: cellStyle)),
            pw.Text(formatRp(r.amount),
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(width: 8),
            pw.SizedBox(
              width: 52,
              child: pw.Text(_pct(r.percent),
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
            ),
          ]),
          pw.SizedBox(height: 3),
          pw.Stack(children: [
            pw.Container(
              width: width,
              height: 10,
              decoration: pw.BoxDecoration(color: PdfColors.grey200, borderRadius: pw.BorderRadius.circular(5)),
            ),
            pw.Positioned(
              left: 0,
              top: 0,
              child: pw.Container(
                width: math.max(10.0, width * r.amount / maxAmount),
                height: 10,
                decoration: pw.BoxDecoration(color: barColor, borderRadius: pw.BorderRadius.circular(5)),
              ),
            ),
          ]),
          pw.SizedBox(height: 9),
        ],
      ]);
    });
  }

  /// Baris total di bawah bar chart: garis pemisah + label & jumlah tebal.
  pw.Widget totalRow(String label, int total) => pw.Column(children: [
        pw.Divider(color: PdfColors.grey400, thickness: 0.7),
        pw.SizedBox(height: 2),
        pw.Row(children: [
          pw.Expanded(
              child: pw.Text(label,
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44)))),
          pw.Text(formatRp(total),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44))),
          pw.SizedBox(width: 60),
        ]),
      ]);

  /// Satu poin Kesimpulan (A. Pemasukan / B. Pengeluaran): judul + bar chart
  /// per kategori + total, atau teks kosong singkat bila tidak ada data.
  pw.Widget kesimpulanPoin(String title, List<CategoryRow> rows, int total, String totalLabel, String emptyText,
      {bool withSectionTitle = false, required PdfColor barColor}) {
    return keepTogether([
      if (withSectionTitle) ...[
        pw.Text('KESIMPULAN', style: sectionStyle),
        pw.SizedBox(height: 8),
      ],
      pw.Text(title, style: subStyle),
      pw.SizedBox(height: 6),
      if (rows.isEmpty)
        pw.Text(emptyText, style: cellStyle)
      else ...[
        categoryBars(rows, barColor),
        totalRow(totalLabel, total),
      ],
    ]);
  }

  /// C. SALDO: Saldo Awal, Total Pemasukan, Total Pengeluaran,
  /// [Pindah Saldo antar unit bila bukan 0], Saldo Akhir (ditegaskan:
  /// latar navy, teks putih tebal).
  pw.Widget saldoBlock() {
    pw.Widget row(String label, int value) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
          ),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text(label, style: cellStyle)),
            pw.Text(formatRp(value), style: cellStyle),
          ]),
        );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      row('Saldo Awal', d.openingBalance),
      row('Total Pemasukan', d.income),
      row('Total Pengeluaran', -d.expense),
      if (d.transferNet != 0) row('Pindah Saldo antar Unit', d.transferNet),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: pw.BoxDecoration(color: const PdfColor.fromInt(0xFF0A1F44), borderRadius: pw.BorderRadius.circular(4)),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Text('Saldo Akhir',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
          ),
          pw.Text(formatRp(d.balance),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
        ]),
      ),
    ]);
  }

  /// Tabel Rincian per kategori — satu pw.Table yang BOLEH terpotong antar
  /// halaman; baris judul + header kolom berulang (repeat: true).
  /// Kolom: Tanggal | Uraian | Jumlah.
  pw.Widget detailTable() {
    final incomeGroups = groupDetailByCategory(d.detailRows, income: true);
    final expenseGroups = groupDetailByCategory(d.detailRows, income: false);

    pw.TableRow subHeading(String text) => pw.TableRow(
          decoration: const pw.BoxDecoration(color: const PdfColor.fromInt(0xFFE3EAF7)),
          children: [
            cell('', size: 10),
            cell(text, bold: true, size: 10, color: const PdfColor.fromInt(0xFF0A1F44)),
            cell('', size: 10),
          ],
        );

    List<pw.TableRow> typeRows(String title, List<CategoryDetail> groups, int total, String totalLabel, String emptyText, {required bool income}) {
      final rows = <pw.TableRow>[subHeading(title)];
      if (groups.isEmpty) {
        rows.add(pw.TableRow(children: [
          cell('', size: 10),
          cell(emptyText, size: 10),
          cell('', size: 10),
        ]));
        return rows;
      }
      for (final g in groups) {
        rows.add(pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
          children: [
            cell('', size: 10),
            cell(g.category, bold: true, size: 10),
            cell('${formatRp(g.subtotal)} (${_pct(g.percent)})', bold: true, align: pw.TextAlign.right, size: 10),
          ],
        ));
        for (final r in g.rows) {
          rows.add(pw.TableRow(children: [
            cell(_tglSingkat(r.date), align: pw.TextAlign.center, size: 9),
            cell(r.description, size: 10),
            cell(formatRp(income ? r.debit : r.credit), align: pw.TextAlign.right, size: 10),
          ]));
        }
      }
      rows.add(pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          cell('', size: 10),
          cell(totalLabel, bold: true, size: 10),
          cell(formatRp(total), bold: true, align: pw.TextAlign.right, size: 10),
        ],
      ));
      return rows;
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(70),
        1: pw.FlexColumnWidth(3),
        2: pw.FixedColumnWidth(150),
      },
      children: [
        // Baris judul bagian — berulang di tiap halaman lanjutan.
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: const PdfColor.fromInt(0xFF0A1F44)),
          children: [
            cell('', size: 11),
            cell('RINCIAN', bold: true, size: 11, color: PdfColors.white),
            cell('', size: 11),
          ],
        ),
        // Baris header kolom — berulang di tiap halaman lanjutan.
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            cell('Tanggal', bold: true, align: pw.TextAlign.center),
            cell('Uraian', bold: true),
            cell('Jumlah', bold: true, align: pw.TextAlign.right),
          ],
        ),
        ...typeRows('A. PEMASUKAN', incomeGroups, d.income, 'Total Pemasukan', 'Tidak ada pemasukan pada periode ini.', income: true),
        ...typeRows('B. PENGELUARAN', expenseGroups, d.expense, 'Total Pengeluaran', 'Tidak ada pengeluaran pada periode ini.', income: false),
      ],
    );
  }

  pw.Widget signatureBlock(String roleTitle, String roleName, String? name) => pw.Column(
        children: [
          pw.Text(roleTitle, style: const pw.TextStyle(fontSize: 11)),
          pw.Text(roleName, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 48), // ruang tanda tangan basah
          pw.Container(
            width: 150,
            decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1))),
            child: pw.Center(
              child: pw.Text(_pdfSafe(name ?? '(............................)'), style: const pw.TextStyle(fontSize: 11)),
            ),
          ),
        ],
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4, // v1.2.0: PDF selalu A4 (F4 dihapus).
      margin: const pw.EdgeInsets.all(32),
      // Kop resmi di SETIAP halaman: logo + nama + alamat + telepon,
      // garis ganda, judul laporan (per jenis) + periode.
      header: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            if (d.logoBytes != null) pw.Image(pw.MemoryImage(d.logoBytes!), width: 52, height: 52),
            if (d.logoBytes != null) pw.SizedBox(width: 10),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(_pdfSafe(d.orgName.toUpperCase()), style: headerStyle),
                if (d.orgAddress.isNotEmpty)
                  pw.Text(_pdfSafe(d.orgAddress), style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
                if (d.orgPhone.isNotEmpty)
                  pw.Text('Telp ${d.orgPhone}', style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
              ]),
            ),
          ]),
          pw.SizedBox(height: 4),
          pw.Divider(color: const PdfColor.fromInt(0xFF0A1F44), thickness: 2),
          pw.SizedBox(height: 1),
          pw.Divider(color: const PdfColor.fromInt(0xFF0A1F44), thickness: 0.5),
          pw.SizedBox(height: 6),
          pw.Center(child: pw.Text(_pdfSafe(d.reportTitle), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44)))),
          pw.Center(child: pw.Text('Periode ${_pdfSafe(d.periodLabel)}', style: const pw.TextStyle(fontSize: 11))),
          if (d.filterLabel.isNotEmpty)
            pw.Center(child: pw.Text('Filter: ${_pdfSafe(d.filterLabel)}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
          pw.SizedBox(height: 8),
        ],
      ),
      footer: (ctx) => pw.Column(children: [
        pw.Divider(),
        pw.Text('DaFin | ${_pdfSafe(d.orgName)} - ${_pdfSafe(d.reportTitle)} | Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
      ]),
      build: (ctx) => [
        // 1) KESIMPULAN — A. Pemasukan, B. Pengeluaran (bar chart per
        //    kategori), C. Saldo.
        kesimpulanPoin('A. PEMASUKAN', d.incomeByCategory, d.income, 'Total Pemasukan', 'Tidak ada pemasukan pada periode ini.',
            withSectionTitle: true, barColor: PdfColors.teal700),
        pw.SizedBox(height: 12),
        kesimpulanPoin('B. PENGELUARAN', d.expenseByCategory, d.expense, 'Total Pengeluaran', 'Tidak ada pengeluaran pada periode ini.',
            barColor: PdfColors.amber800),
        pw.SizedBox(height: 12),
        keepTogether([
          pw.Text('C. SALDO', style: subStyle),
          pw.SizedBox(height: 6),
          saldoBlock(),
        ]),
        // 2) RINCIAN per kategori — mulai di lembaran berikutnya bila
        //    Kesimpulan muat satu halaman (permintaan user: "lembaran
        //    berikutnya Rincian"). Bila kategori banyak sehingga
        //    Kesimpulan sudah menyeberang halaman, Rincian langsung
        //    mengikuti C. Saldo agar tidak ada halaman nyaris kosong.
        //    Tabel boleh terpotong antar halaman; judul + header kolom
        //    berulang (di dalam tabel).
        if (d.incomeByCategory.length + d.expenseByCategory.length <= 9) pw.NewPage(),
        if (d.incomeByCategory.length + d.expenseByCategory.length > 9) pw.SizedBox(height: 16),
        detailTable(),
        pw.SizedBox(height: 18),
        // TANDA TANGAN — blok pindah utuh, tidak pernah terbelah.
        keepTogether([
          pw.Text('PENGESAHAN', style: sectionStyle),
          pw.SizedBox(height: 8),
          pw.Text('Tanggal laporan: ${_pdfSafe(d.reportDate)}', style: cellStyle),
          pw.SizedBox(height: 12),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: signatureBlock('Dibuat oleh,', 'Bendahara Umum', d.bendaharaName)),
              pw.Expanded(child: signatureBlock('Mengetahui,', 'Ketua Yayasan', d.ketuaName)),
            ],
          ),
        ]),
      ],
    ),
  );
  return doc.save();
}

/// PDF Analisis Kategori (v1.2.0): daftar kategori dengan total + %,
/// diurutkan sesuai pilihan pengguna. Selalu A4.
Future<Uint8List> buildCategoryPdf({
  required String orgName,
  required String orgAddress,
  required String orgPhone,
  Uint8List? logoBytes,
  required String periodLabel,
  required String typeLabel, // 'Pemasukan' atau 'Pengeluaran'
  required List<CategoryRow> rows,
  required int total,
  required String filterLabel,
  required String reportDate,
  String? bendaharaName,
  String? ketuaName,
}) async {
  final doc = pw.Document();
  final headerStyle = pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44));
  final sectionStyle = pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44));
  final cellStyle = pw.TextStyle(fontSize: 10);
  final cellBold = pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            if (logoBytes != null) pw.Image(pw.MemoryImage(logoBytes), width: 52, height: 52),
            if (logoBytes != null) pw.SizedBox(width: 10),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(_pdfSafe(orgName.toUpperCase()), style: headerStyle),
                if (orgAddress.isNotEmpty)
                  pw.Text(_pdfSafe(orgAddress), style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
                if (orgPhone.isNotEmpty)
                  pw.Text('Telp $orgPhone', style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
              ]),
            ),
          ]),
          pw.SizedBox(height: 4),
          pw.Divider(color: const PdfColor.fromInt(0xFF0A1F44), thickness: 2),
          pw.SizedBox(height: 1),
          pw.Divider(color: const PdfColor.fromInt(0xFF0A1F44), thickness: 0.5),
          pw.SizedBox(height: 6),
          pw.Center(child: pw.Text(_pdfSafe('ANALISIS KATEGORI $typeLabel'.toUpperCase()), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF0A1F44)))),
          pw.Center(child: pw.Text('Periode ${_pdfSafe(periodLabel)}', style: const pw.TextStyle(fontSize: 11))),
          if (filterLabel.isNotEmpty)
            pw.Center(child: pw.Text('Filter: ${_pdfSafe(filterLabel)}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
          pw.SizedBox(height: 8),
        ],
      ),
      footer: (ctx) => pw.Column(children: [
        pw.Divider(),
        pw.Text('${_pdfSafe(orgName)} - Analisis Kategori | Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
      ]),
      build: (ctx) => [
        pw.Text('Kategori ${_pdfSafe(typeLabel)}', style: sectionStyle),
        pw.SizedBox(height: 8),
        if (rows.isEmpty)
          pw.Text('Tidak ada data pada periode ini.', style: cellStyle)
        else
          pw.Table.fromTextArray(
            headers: const ['Kategori', 'Jumlah', '%'],
            data: [
              ...rows.map((r) => [_pdfSafe(r.category), formatRp(r.amount), _pct(r.percent)]),
              ['TOTAL', formatRp(total), '100,0%'],
            ],
            headerStyle: cellBold,
            cellStyle: cellStyle,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignment: pw.Alignment.centerLeft,
            cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
          ),
        pw.SizedBox(height: 24),
        pw.Text('Tanggal laporan: ${_pdfSafe(reportDate)}', style: cellStyle),
        pw.SizedBox(height: 12),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: pw.Column(children: [
              pw.Text('Dibuat oleh,', style: const pw.TextStyle(fontSize: 11)),
              pw.Text('Bendahara Umum', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 56),
              pw.Container(
                width: 150,
                decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1))),
                child: pw.Center(child: pw.Text(_pdfSafe(bendaharaName ?? '(............................)'), style: const pw.TextStyle(fontSize: 11))),
              ),
            ])),
            pw.Expanded(child: pw.Column(children: [
              pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 11)),
              pw.Text('Ketua Yayasan', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 56),
              pw.Container(
                width: 150,
                decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1))),
                child: pw.Center(child: pw.Text(_pdfSafe(ketuaName ?? '(............................)'), style: const pw.TextStyle(fontSize: 11))),
              ),
            ])),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}
