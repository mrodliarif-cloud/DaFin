import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/home_balance.dart';
import 'package:yayasan_finance/models/models.dart';

Tx tx(String type, int amount, String date,
        {String status = 'tercatat', String category = 'Umum'}) =>
    Tx(
      id: '$type-$date-$amount',
      number: 'TRX-1',
      type: type,
      category: category,
      unit: 'MTs Al-Ihsan',
      amount: amount,
      paymentMethod: 'tunai',
      accountId: 'a1',
      accountName: 'Kas',
      date: date,
      status: status,
      createdBy: 'u1',
      createdByName: 'Bendahara',
      isSeed: 0,
    );

void main() {
  group('Beranda v1.7.0 — perbandingan saldo bulan kemarin', () {
    test('tanggal sama bulan kemarin, termasuk akhir bulan', () {
      expect(sameDayLastMonth(DateTime(2026, 12, 13)),
          DateTime(2026, 11, 13));
      expect(sameDayLastMonth(DateTime(2026, 3, 31)), DateTime(2026, 2, 28));
      expect(sameDayLastMonth(DateTime(2026, 1, 15)), DateTime(2025, 12, 15));
    });

    test('persen naik dari saldo tanggal sama bulan kemarin', () {
      // Saldo 13 Nov = 10.000.000, lalu masuk 2.000.000 -> +20%.
      final pct = balanceChangePercent(
        currentBalance: 12000000,
        transactions: [tx('pemasukan', 2000000, '2026-12-01')],
        now: DateTime(2026, 12, 13),
      );
      expect(pct, closeTo(20, 0.001));
    });

    test('persen turun', () {
      final pct = balanceChangePercent(
        currentBalance: 8000000,
        transactions: [tx('pengeluaran', 2000000, '2026-12-10')],
        now: DateTime(2026, 12, 13),
      );
      expect(pct, closeTo(-20, 0.001));
    });

    test('tanpa saldo pembanding -> null, bukan angka palsu', () {
      final pct = balanceChangePercent(
        currentBalance: 5000000,
        transactions: [tx('pemasukan', 5000000, '2026-12-01')],
        now: DateTime(2026, 12, 13),
      );
      expect(pct, isNull);
    });

    test('transaksi dibatalkan dan pindah saldo tidak dihitung', () {
      final pct = balanceChangePercent(
        currentBalance: 10000000,
        transactions: [
          tx('pengeluaran', 9000000, '2026-12-01', status: 'dibatalkan'),
          tx('pengeluaran', 9000000, '2026-12-02',
              category: 'Pindah Saldo'),
        ],
        now: DateTime(2026, 12, 13),
      );
      expect(pct, closeTo(0, 0.001));
    });

    test('sparkline kosong tanpa mutasi, terisi dengan mutasi nyata', () {
      expect(
        balanceSparkline(
          currentBalance: 10000000,
          transactions: const [],
          now: DateTime(2026, 12, 13),
        ),
        isEmpty,
      );
      final points = balanceSparkline(
        currentBalance: 12000000,
        transactions: [tx('pemasukan', 2000000, '2026-12-10')],
        now: DateTime(2026, 12, 13),
      );
      expect(points.length, 30);
      expect(points.first, 10000000);
      expect(points.last, 12000000);
    });
  });
}
