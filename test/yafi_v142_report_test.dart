import 'dart:convert';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/report_excel.dart';
import 'package:yayasan_finance/data/report_pdf.dart';
import 'package:yayasan_finance/models/models.dart';

Tx _tx({
  required String id,
  required String type,
  required String category,
  required int amount,
  String unit = 'MTs Al-Ihsan',
  String date = '2026-11-05',
  String? description,
  String? party,
}) =>
    Tx(
      id: id,
      number: 'TRX-2026-$id',
      type: type,
      category: category,
      party: party,
      unit: unit,
      amount: amount,
      paymentMethod: 'Tunai',
      accountId: 'acc-kas',
      accountName: 'Kas Tunai',
      date: date,
      description: description,
      status: 'tercatat',
      createdBy: 'u1',
      createdByName: 'Siti Masruha',
    );

void main() {
  group('Rincian per kategori (v1.4.2)', () {
    test('uraian bersih: keterangan, fallback pihak, fallback kategori', () {
      final rows = statementRows([
        _tx(id: '1', type: 'pengeluaran', category: 'Transportasi', amount: 150000, description: 'Beli Bensin'),
        _tx(id: '2', type: 'pengeluaran', category: 'Transportasi', amount: 200000, party: 'Sopir Dinas'),
        _tx(id: '3', type: 'pengeluaran', category: 'ATK', amount: 75000),
      ], 0);
      expect(rows[0].category, 'Transportasi');
      expect(rows[0].description, 'Beli Bensin');
      expect(rows[1].description, 'Sopir Dinas');
      expect(rows[2].description, 'ATK');
    });

    test('pengelompokan: subtotal, persen, urut terbesar, transaksi urut tanggal', () {
      final rows = statementRows([
        _tx(id: '1', type: 'pengeluaran', category: 'Transportasi', amount: 150000, date: '2026-11-10', description: 'Beli Bensin'),
        _tx(id: '2', type: 'pengeluaran', category: 'Bisyaroh', amount: 3000000, date: '2026-11-05', description: 'Bisyaroh Guru'),
        _tx(id: '3', type: 'pengeluaran', category: 'Transportasi', amount: 350000, date: '2026-11-03', description: 'Transport Perjalanan Dinas'),
        _tx(id: '4', type: 'pemasukan', category: 'Syahriyah', amount: 5000000, date: '2026-11-01', description: 'Syahriyah November'),
      ], 0);
      final expense = groupDetailByCategory(rows, income: false);
      expect(expense.length, 2);
      expect(expense.first.category, 'Bisyaroh');
      expect(expense.first.subtotal, 3000000);
      expect(expense.first.percent, closeTo(85.71, 0.01));
      expect(expense.last.category, 'Transportasi');
      expect(expense.last.subtotal, 500000);
      expect(expense.last.percent, closeTo(14.29, 0.01));
      // Transaksi dalam kategori urut tanggal menaik.
      expect(expense.last.rows.map((r) => r.description).toList(),
          ['Transport Perjalanan Dinas', 'Beli Bensin']);
      final income = groupDetailByCategory(rows, income: true);
      expect(income.length, 1);
      expect(income.first.category, 'Syahriyah');
      expect(income.first.percent, closeTo(100.0, 0.01));
    });

    test('Pindah Saldo antar unit dikecualikan dari Rincian', () {
      final rows = statementRows([
        _tx(id: '1', type: 'pemasukan', category: 'Pindah Saldo', amount: 1000000, description: 'Dari Kesslog'),
        _tx(id: '2', type: 'pemasukan', category: 'Donasi', amount: 500000, description: 'Donasi wali santri'),
        _tx(id: '3', type: 'pengeluaran', category: 'Pindah Saldo', amount: 250000, description: 'Ke MADIN'),
      ], 0);
      final income = groupDetailByCategory(rows, income: true);
      expect(income.length, 1);
      expect(income.first.category, 'Donasi');
      expect(groupDetailByCategory(rows, income: false), isEmpty);
    });

    test('tanpa transaksi: kelompok kosong, tidak bagi nol', () {
      expect(groupDetailByCategory([], income: true), isEmpty);
      expect(groupDetailByCategory([], income: false), isEmpty);
    });
  });

  group('PDF laporan per jenis (v1.4.2)', () {
    List<Tx> sampleTxs() => [
          _tx(id: '01', type: 'pemasukan', category: 'Syahriyah', amount: 7500000, date: '2026-11-03', description: 'Syahriyah November'),
          _tx(id: '02', type: 'pemasukan', category: 'Donasi', amount: 1000000, date: '2026-11-08', description: 'Donasi wali santri'),
          _tx(id: '03', type: 'pemasukan', category: 'Pindah Saldo', amount: 1000000, date: '2026-11-10', description: 'Dari Kesslog'),
          _tx(id: '04', type: 'pengeluaran', category: 'Bisyaroh', amount: 4200000, date: '2026-11-05', description: 'Bisyaroh Guru'),
          _tx(id: '05', type: 'pengeluaran', category: 'Transportasi', amount: 150000, date: '2026-11-12', description: 'Beli Bensin'),
          _tx(id: '06', type: 'pengeluaran', category: 'Transportasi', amount: 350000, date: '2026-11-15', description: 'Transport Perjalanan Dinas'),
          _tx(id: '07', type: 'pengeluaran', category: 'ATK', amount: 275000, date: '2026-11-18', description: 'Beli ATK'),
        ];

    PdfReportData data({required String title, required int transferNet}) {
      final txs = sampleTxs();
      final summary = summarizeByCategory(txs);
      const opening = 4250000;
      return PdfReportData(
        orgName: 'Yayasan Darul Fiqhi Abadi',
        orgAddress: 'Dusun Ngepung, Desa Rejosari, Kecamatan Deket, Kabupaten Lamongan, Kode Pos 62991',
        orgPhone: '(0322) 317328',
        periodLabel: 'November 2026',
        reportTitle: title,
        reportDate: '11 Desember 2026',
        income: summary.totalIncome,
        expense: summary.totalExpense,
        balance: opening + summary.totalIncome - summary.totalExpense + transferNet,
        openingBalance: opening,
        transferNet: transferNet,
        detailRows: statementRows(txs, opening),
        incomeByCategory: summary.income,
        expenseByCategory: summary.expense,
        bendaharaName: 'Siti Masruha',
      );
    }

    test('judul per unit mempertahankan nama unit dan bebas glyph kotak', () {
      expect(reportTitleForUnit('MTs Al-Ihsan'), 'LAPORAN KEUANGAN - MTs Al-Ihsan');
      expect(reportTitleForUnit('  Lazisda  '), 'LAPORAN KEUANGAN - Lazisda');
    });

    test('judul per unit + Pindah Saldo di C. SALDO: PDF terbentuk', () async {
      final bytes = await buildReportPdf(data(title: reportTitleForUnit('MTs Al-Ihsan'), transferNet: 1000000));
      expect(bytes.length, greaterThan(5000));
      expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    });

    test('judul keseluruhan yayasan: PDF terbentuk', () async {
      final bytes = await buildReportPdf(data(title: 'LAPORAN KEUANGAN KESELURUHAN YAYASAN', transferNet: 0));
      expect(bytes.length, greaterThan(5000));
      expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    });

    test('data kosong tidak crash (poin kosong tampil teks singkat)', () async {
      final bytes = await buildReportPdf(PdfReportData(
        orgName: 'Yayasan Darul Fiqhi Abadi',
        periodLabel: 'November 2026',
        reportTitle: reportTitleForUnit('Lazisda'),
        reportDate: '11 Desember 2026',
        income: 0,
        expense: 0,
        balance: 0,
        openingBalance: 0,
        detailRows: [],
        incomeByCategory: [],
        expenseByCategory: [],
      ));
      expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    });

    test('identitas saldo: Akhir = Awal + Pemasukan - Pengeluaran + Pindah Saldo', () {
      final d = data(title: reportTitleForUnit('MTs Al-Ihsan'), transferNet: 1000000);
      expect(d.balance, d.openingBalance + d.income - d.expense + d.transferNet);
      // Pemasukan/pengeluaran tidak memuat Pindah Saldo.
      expect(d.income, 8500000);
      expect(d.expense, 4975000);
    });
  });

  group('Excel laporan per jenis (v1.4.2)', () {
    test('sheet Kesimpulan + Rincian, judul per unit, subtotal kategori ada', () {
      final txs = [
        _tx(id: '01', type: 'pemasukan', category: 'Syahriyah', amount: 7500000, date: '2026-11-03', description: 'Syahriyah November'),
        _tx(id: '02', type: 'pengeluaran', category: 'Transportasi', amount: 150000, date: '2026-11-12', description: 'Beli Bensin'),
        _tx(id: '03', type: 'pengeluaran', category: 'Transportasi', amount: 350000, date: '2026-11-15', description: 'Transport Perjalanan Dinas'),
      ];
      final summary = summarizeByCategory(txs);
      final bytes = buildReportExcel(
        orgName: 'Yayasan Darul Fiqhi Abadi',
        reportTitle: reportTitleForUnit('MTs Al-Ihsan'),
        periodLabel: 'November 2026',
        income: summary.totalIncome,
        expense: summary.totalExpense,
        balance: 4250000 + summary.totalIncome - summary.totalExpense,
        incomeByCategory: summary.income,
        expenseByCategory: summary.expense,
        openingBalance: 4250000,
        detailRows: statementRows(txs, 4250000),
      );
      expect(bytes, isNotNull);
      final excel = Excel.decodeBytes(bytes!);
      expect(excel.tables.keys, containsAll(['Kesimpulan', 'Rincian']));
      final kesimpulan = excel['Kesimpulan'];
      final titleCell = kesimpulan.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value;
      expect(titleCell.toString(), contains('LAPORAN KEUANGAN - MTs Al-Ihsan'));
      // Subtotal Transportasi (500000) muncul di sheet Rincian.
      final rincian = excel['Rincian'];
      var foundSubtotal = false;
      for (final row in rincian.rows) {
        for (final cell in row) {
          if (cell?.value?.toString() == '500000') foundSubtotal = true;
        }
      }
      expect(foundSubtotal, isTrue);
    });
  });
}
