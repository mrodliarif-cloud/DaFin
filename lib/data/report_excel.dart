import 'package:excel/excel.dart';
import 'report_pdf.dart';

/// Bangun file Excel (.xlsx) laporan keuangan (v1.4.2 — struktur sama
/// dengan PDF): 2 sheet —
/// 'Kesimpulan': A. Pemasukan (kategori + jumlah + %), B. Pengeluaran
/// (kategori + jumlah + %), C. Saldo (Saldo Awal, Total Pemasukan,
/// Total Pengeluaran, Saldo Akhir);
/// 'Rincian': A. Pemasukan dan B. Pengeluaran digolongkan per kategori
/// (subjudul kategori + subtotal + %, lalu transaksinya).
/// Mengembalikan byte .xlsx (atau null bila encode gagal) — pemanggil yang
/// menyimpan/membagikannya.
List<int>? buildReportExcel({
  required String orgName,
  String reportTitle = 'LAPORAN KEUANGAN KESELURUHAN YAYASAN',
  required String periodLabel,
  required int income,
  required int expense,
  required int balance,
  required List<CategoryRow> incomeByCategory,
  required List<CategoryRow> expenseByCategory,
  required int openingBalance,
  int transferNet = 0,
  required List<DetailRow> detailRows,
  String filterLabel = '',
}) {
  final excel = Excel.createExcel();

  void put(Sheet s, int col, int row, Object value) {
    final cell = s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = value is int ? IntCellValue(value) : TextCellValue(value.toString());
  }

  String pct(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%';
  String tgl(String ymd) =>
      ymd.length == 10 ? '${ymd.substring(8, 10)}-${ymd.substring(5, 7)}-${ymd.substring(0, 4)}' : ymd;

  // --- Kesimpulan ---
  final kesimpulan = excel['Kesimpulan'];
  var r = 0;
  put(kesimpulan, 0, r++, orgName);
  put(kesimpulan, 0, r++, reportTitle);
  put(kesimpulan, 0, r++, 'Periode $periodLabel');
  if (filterLabel.isNotEmpty) put(kesimpulan, 0, r++, 'Filter: $filterLabel');
  r++;
  put(kesimpulan, 0, r++, 'KESIMPULAN');
  r++;

  void categoryBlock(String title, List<CategoryRow> rows, int total, String totalLabel) {
    put(kesimpulan, 0, r++, title);
    put(kesimpulan, 0, r, 'Kategori');
    put(kesimpulan, 1, r, 'Jumlah (Rp)');
    put(kesimpulan, 2, r, '%');
    r++;
    for (final c in rows) {
      put(kesimpulan, 0, r, c.category);
      put(kesimpulan, 1, r, c.amount);
      put(kesimpulan, 2, r, pct(c.percent));
      r++;
    }
    put(kesimpulan, 0, r, totalLabel);
    put(kesimpulan, 1, r, total);
    put(kesimpulan, 2, r, '100,0%');
    r += 2;
  }

  categoryBlock('A. PEMASUKAN', incomeByCategory, income, 'Total Pemasukan');
  categoryBlock('B. PENGELUARAN', expenseByCategory, expense, 'Total Pengeluaran');

  put(kesimpulan, 0, r++, 'C. SALDO');
  final saldoRows = <List<Object>>[
    ['Saldo Awal', openingBalance],
    ['Total Pemasukan', income],
    ['Total Pengeluaran', -expense],
    if (transferNet != 0) ['Pindah Saldo antar Unit', transferNet],
    ['Saldo Akhir', balance],
  ];
  for (final row in saldoRows) {
    put(kesimpulan, 0, r, row[0] as String);
    put(kesimpulan, 1, r, row[1] as int);
    r++;
  }

  // --- Rincian per kategori ---
  final rincian = excel['Rincian'];
  var rr = 0;
  put(rincian, 0, rr, 'Tanggal');
  put(rincian, 1, rr, 'Uraian');
  put(rincian, 2, rr, 'Jumlah (Rp)');
  put(rincian, 3, rr, '%');
  rr++;

  void detailBlock(String title, List<CategoryDetail> groups, int total, String totalLabel, {required bool incomeType}) {
    put(rincian, 1, rr++, title);
    if (groups.isEmpty) {
      put(rincian, 1, rr++, incomeType ? 'Tidak ada pemasukan pada periode ini.' : 'Tidak ada pengeluaran pada periode ini.');
      return;
    }
    for (final g in groups) {
      put(rincian, 1, rr, g.category);
      put(rincian, 2, rr, g.subtotal);
      put(rincian, 3, rr, pct(g.percent));
      rr++;
      for (final d in g.rows) {
        put(rincian, 0, rr, tgl(d.date));
        put(rincian, 1, rr, d.description);
        put(rincian, 2, rr, incomeType ? d.debit : d.credit);
        rr++;
      }
    }
    put(rincian, 1, rr, totalLabel);
    put(rincian, 2, rr, total);
    rr++;
  }

  detailBlock('A. PEMASUKAN', groupDetailByCategory(detailRows, income: true), income, 'Total Pemasukan', incomeType: true);
  detailBlock('B. PENGELUARAN', groupDetailByCategory(detailRows, income: false), expense, 'Total Pengeluaran', incomeType: false);

  excel.delete('Sheet1');
  return excel.encode();
}
