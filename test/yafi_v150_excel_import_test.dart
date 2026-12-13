import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/excel_import.dart';

List<int> _xlsx(List<List<Object?>> rows) {
  final excel = Excel.createExcel();
  final sheet = excel['Transaksi'];
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final v = rows[r][c];
      if (v == null) continue;
      final cell =
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r));
      cell.value = switch (v) {
        int() => IntCellValue(v),
        double() => DoubleCellValue(v),
        DateCellValue() => v,
        _ => TextCellValue(v.toString()),
      };
    }
  }
  excel.delete('Sheet1');
  return excel.encode()!;
}

ExcelImportResult _parse(
  List<List<Object?>> rows, {
  Map<String, String> unitMapping = const {},
  Map<String, String> categoryMapping = const {},
}) =>
    parseExcelImport(
      _xlsx(rows),
      units: const ['MTs Al-Ihsan', 'Pondok Pesantren Putra'],
      incomeCategories: const ['Syahriyah', 'Donasi'],
      expenseCategories: const ['Transportasi', 'ATK'],
      unitMapping: unitMapping,
      categoryMapping: categoryMapping,
    );

const _header = ['Tanggal', 'Jenis', 'Unit', 'Kategori', 'Keterangan', 'Jumlah'];

void main() {
  group('Impor Excel v1.5.0', () {
    test('baris valid: tanggal teks, jenis, master cocok, jumlah angka', () {
      final res = _parse([
        _header,
        ['13/12/2026', 'Pemasukan', 'MTs Al-Ihsan', 'Syahriyah', 'Desember', 1500000],
        ['2026-12-13', 'Pengeluaran', 'pondok pesantren putra', 'transportasi', 'Beli bensin', 'Rp 250.000'],
      ]);
      expect(res.fatalError, isNull);
      expect(res.validRows.length, 2);
      expect(res.problemRows, isEmpty);
      expect(res.rows[0].date, '2026-12-13');
      expect(res.rows[0].type, 'pemasukan');
      expect(res.rows[0].amount, 1500000);
      // Nama Master Data kanonis dipakai walau file huruf kecil.
      expect(res.rows[1].unit, 'Pondok Pesantren Putra');
      expect(res.rows[1].category, 'Transportasi');
      expect(res.rows[1].amount, 250000);
    });

    test('sel tanggal Excel dan jumlah desimal terbaca', () {
      final res = _parse([
        _header,
        [DateCellValue(year: 2026, month: 12, day: 1), 'Masuk', 'MTs Al-Ihsan', 'Donasi', null, 500000.0],
      ]);
      expect(res.validRows.length, 1);
      expect(res.rows.single.date, '2026-12-01');
      expect(res.rows.single.amount, 500000);
      expect(res.rows.single.description, isNull);
    });

    test('baris bermasalah ditandai dengan alasan, baris kosong dilewati', () {
      final res = _parse([
        _header,
        ['32/13/2026', 'Pemasukan', 'MTs Al-Ihsan', 'Syahriyah', '', 1000],
        ['13/12/2026', 'Transfer', 'MTs Al-Ihsan', 'Syahriyah', '', 1000],
        ['13/12/2026', 'Pemasukan', 'Unit Asing', 'Syahriyah', '', 1000],
        ['13/12/2026', 'Pemasukan', 'MTs Al-Ihsan', 'Transportasi', '', 1000],
        ['13/12/2026', 'Pengeluaran', 'MTs Al-Ihsan', 'ATK', '', 0],
        [null, null, null, null, null, null],
        ['13/12/2026', 'Pemasukan', 'MTs Al-Ihsan', 'Donasi', 'Sah', 75000],
      ]);
      expect(res.rows.length, 6);
      expect(res.validRows.length, 1);
      expect(res.problemRows.length, 5);
      expect(res.rows[0].errors.join(), contains('Tanggal'));
      expect(res.rows[1].errors.join(), contains('Jenis'));
      expect(res.rows[2].errors.join(), contains('Unit "Unit Asing"'));
      // Kategori pengeluaran dipakai untuk pemasukan = tidak cocok.
      expect(res.rows[3].errors.join(), contains('Kategori "Transportasi"'));
      expect(res.rows[4].errors.join(), contains('lebih dari Rp 0'));
      expect(res.unmatchedUnits, {'Unit Asing'});
    });

    test('pemetaan unit/kategori membuat baris jadi valid', () {
      final rows = [
        _header,
        ['13/12/2026', 'Pengeluaran', 'Pondok Putra', 'Transport', 'Bensin', 100000],
      ];
      final sebelum = _parse(rows);
      expect(sebelum.validRows, isEmpty);
      expect(sebelum.unmatchedUnits, {'Pondok Putra'});
      expect(sebelum.unmatchedCategories, {'Transport'});

      final sesudah = _parse(
        rows,
        unitMapping: const {'Pondok Putra': 'Pondok Pesantren Putra'},
        categoryMapping: const {'Transport': 'Transportasi'},
      );
      expect(sesudah.validRows.length, 1);
      expect(sesudah.rows.single.unit, 'Pondok Pesantren Putra');
      expect(sesudah.rows.single.category, 'Transportasi');
    });

    test('kolom wajib hilang = kesalahan fatal yang jelas', () {
      final res = _parse([
        ['Tanggal', 'Jenis', 'Jumlah'],
        ['13/12/2026', 'Pemasukan', 1000],
      ]);
      expect(res.rows, isEmpty);
      expect(res.fatalError, contains('unit'));
      expect(res.fatalError, contains('kategori'));
    });

    test('file bukan Excel = kesalahan fatal, bukan crash', () {
      final res = parseExcelImport(
        'bukan excel'.codeUnits,
        units: const [],
        incomeCategories: const [],
        expenseCategories: const [],
      );
      expect(res.fatalError, isNotNull);
      expect(res.rows, isEmpty);
    });

    test('template contoh bisa diimpor balik (contoh valid)', () {
      final bytes = buildImportTemplateExcel(
        units: const ['MTs Al-Ihsan'],
        incomeCategories: const ['Syahriyah'],
        expenseCategories: const ['ATK'],
      )!;
      final res = parseExcelImport(
        bytes,
        units: const ['MTs Al-Ihsan'],
        incomeCategories: const ['Syahriyah'],
        expenseCategories: const ['ATK'],
      );
      expect(res.fatalError, isNull);
      expect(res.validRows.length, 2);
    });
  });
}
