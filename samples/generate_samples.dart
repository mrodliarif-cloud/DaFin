/// Generator CONTOH Laporan PDF (v1.4.2) untuk persetujuan user.
///
/// Membuat 2 file contoh dengan data contoh yang realistis (kategori user:
/// Transportasi, Operasional, Bisyaroh, ATK, Konsumsi, Syahriyah, Donasi):
///   samples/contoh-laporan-per-unit.pdf      (MTs Al-Ihsan)
///   samples/contoh-laporan-keseluruhan.pdf   (Keseluruhan Yayasan)
///
/// Data contoh HANYA untuk file contoh ini — tidak masuk aplikasi/database.
/// Jalankan: flutter test samples/generate_samples.dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/logo_asset.dart';
import 'package:yayasan_finance/data/report_pdf.dart';
import 'package:yayasan_finance/models/models.dart';

Tx _tx({
  required String id,
  required String type,
  required String category,
  required int amount,
  required String unit,
  required String date,
  required String description,
}) =>
    Tx(
      id: id,
      number: 'TRX-2026-$id',
      type: type,
      category: category,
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

/// Transaksi contoh MTs Al-Ihsan — November 2026.
List<Tx> _mtsTxs() => [
      _tx(id: '0101', type: 'pemasukan', category: 'Syahriyah', amount: 7500000, unit: 'MTs Al-Ihsan', date: '2026-11-03', description: 'Syahriyah November'),
      _tx(id: '0102', type: 'pengeluaran', category: 'Bisyaroh', amount: 4200000, unit: 'MTs Al-Ihsan', date: '2026-11-05', description: 'Bisyaroh Guru'),
      _tx(id: '0103', type: 'pengeluaran', category: 'Bisyaroh', amount: 900000, unit: 'MTs Al-Ihsan', date: '2026-11-05', description: 'Bisyaroh TU'),
      _tx(id: '0104', type: 'pengeluaran', category: 'Operasional', amount: 685000, unit: 'MTs Al-Ihsan', date: '2026-11-06', description: 'Listrik & Air'),
      _tx(id: '0105', type: 'pemasukan', category: 'Donasi', amount: 1000000, unit: 'MTs Al-Ihsan', date: '2026-11-08', description: 'Donasi wali santri'),
      _tx(id: '0106', type: 'pengeluaran', category: 'Konsumsi', amount: 320000, unit: 'MTs Al-Ihsan', date: '2026-11-09', description: 'Konsumsi Rapat Guru'),
      _tx(id: '0107', type: 'pemasukan', category: 'Pindah Saldo', amount: 1000000, unit: 'MTs Al-Ihsan', date: '2026-11-10', description: 'Dari Kesslog'),
      _tx(id: '0108', type: 'pengeluaran', category: 'Transportasi', amount: 150000, unit: 'MTs Al-Ihsan', date: '2026-11-12', description: 'Beli Bensin'),
      _tx(id: '0109', type: 'pemasukan', category: 'Infaq', amount: 350000, unit: 'MTs Al-Ihsan', date: '2026-11-14', description: 'Infaq Jumat'),
      _tx(id: '0110', type: 'pengeluaran', category: 'Transportasi', amount: 350000, unit: 'MTs Al-Ihsan', date: '2026-11-15', description: 'Transport Perjalanan Dinas'),
      _tx(id: '0111', type: 'pemasukan', category: 'Syahriyah', amount: 1250000, unit: 'MTs Al-Ihsan', date: '2026-11-17', description: 'Syahriyah November (susulan)'),
      _tx(id: '0112', type: 'pengeluaran', category: 'ATK', amount: 275000, unit: 'MTs Al-Ihsan', date: '2026-11-18', description: 'Beli ATK'),
      _tx(id: '0113', type: 'pengeluaran', category: 'Operasional', amount: 150000, unit: 'MTs Al-Ihsan', date: '2026-11-20', description: 'Kebersihan & Sampah'),
      _tx(id: '0114', type: 'pengeluaran', category: 'Konsumsi', amount: 200000, unit: 'MTs Al-Ihsan', date: '2026-11-21', description: 'Konsumsi Tamu'),
      _tx(id: '0115', type: 'pemasukan', category: 'Donasi', amount: 500000, unit: 'MTs Al-Ihsan', date: '2026-11-22', description: 'Donasi alumni'),
      _tx(id: '0116', type: 'pengeluaran', category: 'ATK', amount: 180000, unit: 'MTs Al-Ihsan', date: '2026-11-25', description: 'Fotokopi Soal Ujian'),
      _tx(id: '0117', type: 'pengeluaran', category: 'Transportasi', amount: 100000, unit: 'MTs Al-Ihsan', date: '2026-11-26', description: 'Beli Bensin'),
      _tx(id: '0118', type: 'pemasukan', category: 'Infaq', amount: 275000, unit: 'MTs Al-Ihsan', date: '2026-11-28', description: 'Infaq Jumat'),
    ];

/// Transaksi contoh seluruh yayasan — November 2026 (termasuk MTs di atas
/// + unit lain; kaki Pindah Saldo berpasangan sehingga bersih 0).
List<Tx> _yayasanTxs() => [
      ..._mtsTxs(),
      _tx(id: '0201', type: 'pemasukan', category: 'Syahriyah', amount: 6250000, unit: 'MA Al-Ihsan', date: '2026-11-03', description: 'Syahriyah November'),
      _tx(id: '0202', type: 'pemasukan', category: 'Syahriyah', amount: 3750000, unit: 'MADIN', date: '2026-11-04', description: 'Syahriyah November'),
      _tx(id: '0203', type: 'pemasukan', category: 'Syahriyah', amount: 3000000, unit: 'Pondok Pesantren Putra', date: '2026-11-04', description: 'Syahriyah November'),
      _tx(id: '0204', type: 'pemasukan', category: 'Syahriyah', amount: 2850000, unit: 'Pondok Pesantren Putri', date: '2026-11-04', description: 'Syahriyah November'),
      _tx(id: '0205', type: 'pemasukan', category: 'Syahriyah', amount: 27000000, unit: 'Kesslog', date: '2026-11-05', description: 'Syahriyah November'),
      _tx(id: '0206', type: 'pengeluaran', category: 'Bisyaroh', amount: 3900000, unit: 'MA Al-Ihsan', date: '2026-11-05', description: 'Bisyaroh Guru'),
      _tx(id: '0207', type: 'pengeluaran', category: 'Bisyaroh', amount: 1800000, unit: 'MADIN', date: '2026-11-06', description: 'Bisyaroh Ustadz'),
      _tx(id: '0208', type: 'pengeluaran', category: 'Bisyaroh', amount: 2000000, unit: 'Pondok Pesantren Putra', date: '2026-11-06', description: 'Bisyaroh Pengasuh'),
      _tx(id: '0209', type: 'pengeluaran', category: 'Operasional', amount: 540000, unit: 'Pondok Pesantren Putri', date: '2026-11-07', description: 'Listrik & Air'),
      _tx(id: '0210', type: 'pengeluaran', category: 'Pindah Saldo', amount: 1000000, unit: 'Kesslog', date: '2026-11-10', description: 'Ke MTs Al-Ihsan'),
      _tx(id: '0211', type: 'pengeluaran', category: 'Kesehatan', amount: 650000, unit: 'Kesehatan', date: '2026-11-11', description: 'Obat-obatan'),
      _tx(id: '0212', type: 'pengeluaran', category: 'Konsumsi', amount: 4500000, unit: 'Kesslog', date: '2026-11-12', description: 'Beras'),
      _tx(id: '0213', type: 'pengeluaran', category: 'Konsumsi', amount: 2750000, unit: 'Kesslog', date: '2026-11-13', description: 'Lauk Pauk'),
      _tx(id: '0214', type: 'pemasukan', category: 'Infaq', amount: 1200000, unit: 'Lazisda', date: '2026-11-15', description: 'Infaq'),
      _tx(id: '0215', type: 'pengeluaran', category: 'Transportasi', amount: 400000, unit: 'Litbang', date: '2026-11-16', description: 'Transport Pelatihan'),
      _tx(id: '0216', type: 'pemasukan', category: 'Donasi', amount: 5000000, unit: 'Pembangunan', date: '2026-11-19', description: 'Donasi pembangunan masjid'),
      _tx(id: '0217', type: 'pemasukan', category: 'Zakat', amount: 2500000, unit: 'Lazisda', date: '2026-11-20', description: 'Zakat mal'),
      _tx(id: '0218', type: 'pengeluaran', category: 'Pembangunan', amount: 3850000, unit: 'Pembangunan', date: '2026-11-22', description: 'Material Bangunan'),
      _tx(id: '0219', type: 'pengeluaran', category: 'Kesehatan', amount: 300000, unit: 'Kesehatan', date: '2026-11-23', description: 'Vitamin Santri'),
      _tx(id: '0220', type: 'pengeluaran', category: 'ATK', amount: 210000, unit: 'MA Al-Ihsan', date: '2026-11-25', description: 'Fotokopi Soal Ujian'),
    ];

PdfReportData _data({
  required String title,
  required List<Tx> txs,
  required int opening,
}) {
  final sorted = [...txs]
    ..sort((a, b) => a.date.compareTo(b.date) == 0 ? a.number.compareTo(b.number) : a.date.compareTo(b.date));
  final summary = summarizeByCategory(sorted);
  final transferNet = sorted
      .where((t) => isInternalTransfer(t.category))
      .fold<int>(0, (a, t) => a + (t.isIncome ? t.amount : -t.amount));
  return PdfReportData(
    orgName: 'Yayasan Darul Fiqhi Abadi',
    orgAddress: 'Dusun Ngepung, Desa Rejosari, Kecamatan Deket, Kabupaten Lamongan, Kode Pos 62991',
    orgPhone: '(0322) 317328',
    logoBytes: yayasanLogoBytes,
    periodLabel: 'November 2026',
    reportTitle: title,
    reportDate: '11 Desember 2026',
    income: summary.totalIncome,
    expense: summary.totalExpense,
    balance: opening + summary.totalIncome - summary.totalExpense + transferNet,
    openingBalance: opening,
    transferNet: transferNet,
    detailRows: statementRows(sorted, opening),
    incomeByCategory: summary.income,
    expenseByCategory: summary.expense,
    bendaharaName: 'Siti Masruha',
  );
}

void main() {
  test('buat contoh laporan per unit + keseluruhan', () async {
    final dir = Directory('samples');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    final perUnit = await buildReportPdf(_data(
      title: reportTitleForUnit('MTs Al-Ihsan'),
      txs: _mtsTxs(),
      opening: 4250000,
    ));
    await File('samples/contoh-laporan-per-unit.pdf').writeAsBytes(perUnit);

    final keseluruhan = await buildReportPdf(_data(
      title: 'LAPORAN KEUANGAN KESELURUHAN YAYASAN',
      txs: _yayasanTxs(),
      opening: 18750000,
    ));
    await File('samples/contoh-laporan-keseluruhan.pdf').writeAsBytes(keseluruhan);

    // ignore: avoid_print
    print('contoh per unit: ${perUnit.length} byte; keseluruhan: ${keseluruhan.length} byte');
    expect(perUnit.length, greaterThan(5000));
    expect(keseluruhan.length, greaterThan(5000));
  });
}
