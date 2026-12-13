import '../models/models.dart';

/// Logika murni Beranda v1.7.0: saldo pada tanggal yang sama bulan
/// kemarin + persentase perubahannya, dihitung dari transaksi nyata.
/// Tanpa data pembanding yang sah, persen = null (tampil netral,
/// bukan angka palsu).

bool _counted(Tx t) =>
    t.status == 'tercatat' &&
    t.category != 'Pindah Saldo' &&
    t.category != 'Reversal Pindah Saldo';

int _signed(Tx t) => t.type == 'pemasukan' ? t.amount : -t.amount;

DateTime? _date(Tx t) => DateTime.tryParse(t.date);

/// Tanggal yang sama pada bulan sebelumnya (mis. 31 Mar -> 28/29 Feb).
DateTime sameDayLastMonth(DateTime now) {
  final firstOfThisMonth = DateTime(now.year, now.month, 1);
  final lastDayPrevMonth =
      firstOfThisMonth.subtract(const Duration(days: 1)).day;
  final day = now.day > lastDayPrevMonth ? lastDayPrevMonth : now.day;
  return DateTime(now.year, now.month - 1, day);
}

/// Saldo pada akhir [cutoff]: saldo sekarang dikurangi mutasi tercatat
/// sesudah cutoff. Saldo awal dianggap tetap.
int balanceAsOf({
  required int currentBalance,
  required List<Tx> transactions,
  required DateTime cutoff,
}) {
  var after = 0;
  for (final t in transactions) {
    if (!_counted(t)) continue;
    final d = _date(t);
    if (d == null) continue;
    final day = DateTime(d.year, d.month, d.day);
    if (day.isAfter(cutoff)) after += _signed(t);
  }
  return currentBalance - after;
}

/// Persen perubahan saldo vs tanggal sama bulan kemarin.
/// Null bila saldo pembanding 0 (tidak ada dasar persen yang sah).
double? balanceChangePercent({
  required int currentBalance,
  required List<Tx> transactions,
  required DateTime now,
}) {
  final prev = balanceAsOf(
    currentBalance: currentBalance,
    transactions: transactions,
    cutoff: sameDayLastMonth(now),
  );
  if (prev == 0) return null;
  return (currentBalance - prev) / prev.abs() * 100;
}

/// Titik sparkline saldo harian [days] hari terakhir, berakhir di
/// saldo sekarang. Kosong bila tidak ada mutasi pada rentang itu.
List<double> balanceSparkline({
  required int currentBalance,
  required List<Tx> transactions,
  required DateTime now,
  int days = 30,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final start = today.subtract(Duration(days: days - 1));
  var hasMovement = false;
  final points = <double>[];
  for (var i = 0; i < days; i++) {
    final day = start.add(Duration(days: i));
    points.add(balanceAsOf(
      currentBalance: currentBalance,
      transactions: transactions,
      cutoff: day,
    ).toDouble());
  }
  for (final t in transactions) {
    if (!_counted(t)) continue;
    final d = _date(t);
    if (d == null) continue;
    final day = DateTime(d.year, d.month, d.day);
    if (!day.isBefore(start) && !day.isAfter(today)) hasMovement = true;
  }
  return hasMovement ? points : const [];
}
