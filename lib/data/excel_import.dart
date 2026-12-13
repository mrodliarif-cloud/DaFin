import 'package:excel/excel.dart';

/// Impor transaksi dari Excel (.xlsx) — v1.5.0.
///
/// Format kolom (baris pertama = judul kolom, urutan bebas):
/// Tanggal | Jenis | Unit | Kategori | Keterangan | Jumlah
/// - Tanggal: sel tanggal Excel, atau teks dd/mm/yyyy, dd-mm-yyyy,
///   yyyy-mm-dd.
/// - Jenis: Pemasukan / Pengeluaran (Masuk/Keluar juga diterima).
/// - Unit & Kategori: harus cocok Master Data aktif (tidak peka huruf
///   besar/kecil). Yang tidak cocok ditandai bermasalah; pengguna bisa
///   memetakannya ke nama Master Data di halaman pratinjau, atau baris
///   itu dilewati saat impor.
/// - Keterangan: bebas, boleh kosong.
/// - Jumlah: angka rupiah > 0 (sel angka, atau teks "Rp 1.500.000").
///
/// Parser ini murni (tanpa database/UI) supaya bisa diuji unit test.
/// Baris yang lolos dimasukkan lewat `insertTx` yang sama seperti input
/// manual, jadi saldo per unit, saldo global, dan jurnal ikut berjalan.

class ImportRow {
  /// Nomor baris di Excel (1-based, baris judul = 1).
  final int rowNumber;
  final String? date; // yyyy-MM-dd bila sah
  final String? type; // pemasukan | pengeluaran bila sah
  final String unitRaw;
  final String? unit; // nama Master Data hasil cocok/pemetaan
  final String categoryRaw;
  final String? category; // nama Master Data hasil cocok/pemetaan
  final String? description;
  final int? amount;
  final List<String> errors;

  const ImportRow({
    required this.rowNumber,
    required this.date,
    required this.type,
    required this.unitRaw,
    required this.unit,
    required this.categoryRaw,
    required this.category,
    required this.description,
    required this.amount,
    required this.errors,
  });

  bool get valid => errors.isEmpty;
}

class ExcelImportResult {
  final List<ImportRow> rows;

  /// Kesalahan fatal (file tidak terbaca / kolom wajib tidak ada).
  /// Bila terisi, [rows] kosong.
  final String? fatalError;

  const ExcelImportResult({required this.rows, this.fatalError});

  List<ImportRow> get validRows => rows.where((r) => r.valid).toList();
  List<ImportRow> get problemRows => rows.where((r) => !r.valid).toList();

  /// Nilai Unit di file yang tidak cocok Master Data (untuk pemetaan).
  Set<String> get unmatchedUnits => {
        for (final r in rows)
          if (r.unit == null && r.unitRaw.isNotEmpty) r.unitRaw,
      };

  /// Nilai Kategori di file yang tidak cocok Master Data jenisnya.
  Set<String> get unmatchedCategories => {
        for (final r in rows)
          if (r.category == null && r.categoryRaw.isNotEmpty) r.categoryRaw,
      };
}

const _headerAliases = <String, String>{
  'tanggal': 'tanggal',
  'tgl': 'tanggal',
  'date': 'tanggal',
  'jenis': 'jenis',
  'tipe': 'jenis',
  'type': 'jenis',
  'unit': 'unit',
  'lembaga': 'unit',
  'kategori': 'kategori',
  'category': 'kategori',
  'keterangan': 'keterangan',
  'uraian': 'keterangan',
  'deskripsi': 'keterangan',
  'catatan': 'keterangan',
  'jumlah': 'jumlah',
  'nominal': 'jumlah',
  'amount': 'jumlah',
  'rp': 'jumlah',
};

String _norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

String? _matchMaster(String raw, List<String> master, Map<String, String> mapping) {
  final mapped = mapping[raw] ?? mapping[_norm(raw)];
  final target = mapped ?? raw;
  for (final m in master) {
    if (_norm(m) == _norm(target)) return m;
  }
  return null;
}

String _cellText(CellValue? v) => switch (v) {
      null => '',
      TextCellValue() => v.value.toString().trim(),
      IntCellValue() => v.value.toString(),
      DoubleCellValue() => v.value.toString(),
      BoolCellValue() => v.value.toString(),
      FormulaCellValue() => v.formula.trim(),
      DateCellValue() =>
        '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}',
      DateTimeCellValue() =>
        '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}',
      TimeCellValue() => '',
    };

String? _parseDate(CellValue? v) {
  if (v is DateCellValue) {
    return _ymd(v.year, v.month, v.day);
  }
  if (v is DateTimeCellValue) {
    return _ymd(v.year, v.month, v.day);
  }
  final s = _cellText(v);
  if (s.isEmpty) return null;
  // yyyy-mm-dd (boleh diikuti jam).
  var m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
  if (m != null) {
    return _ymd(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
  }
  // dd/mm/yyyy atau dd-mm-yyyy (format Indonesia).
  m = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(s);
  if (m != null) {
    return _ymd(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
  }
  // Nomor seri tanggal Excel yang tersimpan sebagai angka polos.
  final serial = num.tryParse(s);
  if (serial != null && serial > 20000 && serial < 80000) {
    final d = DateTime.utc(1899, 12, 30).add(Duration(days: serial.floor()));
    return _ymd(d.year, d.month, d.day);
  }
  return null;
}

String? _ymd(int y, int mo, int d) {
  if (y < 2000 || y > 2100 || mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  final dt = DateTime.utc(y, mo, d);
  if (dt.year != y || dt.month != mo || dt.day != d) return null;
  return '$y-${mo.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
}

String? _parseType(String raw) => switch (_norm(raw)) {
      'pemasukan' || 'masuk' || 'income' || 'in' => 'pemasukan',
      'pengeluaran' || 'keluar' || 'expense' || 'out' => 'pengeluaran',
      _ => null,
    };

int? _parseAmount(CellValue? v) {
  if (v is IntCellValue) return v.value;
  if (v is DoubleCellValue) return v.value.round();
  var s = _cellText(v).toLowerCase();
  if (s.isEmpty) return null;
  s = s.replaceAll('rp', '').replaceAll(' ', '');
  // Format Indonesia: 1.500.000 atau 1.500.000,00.
  if (RegExp(r'^-?\d{1,3}(\.\d{3})+(,\d+)?$').hasMatch(s)) {
    s = s.replaceAll('.', '').split(',').first;
  } else {
    s = s.replaceAll(',', '');
  }
  final n = num.tryParse(s);
  return n?.round();
}

/// Baca byte .xlsx menjadi baris-baris tervalidasi terhadap Master Data.
///
/// [unitMapping]/[categoryMapping]: pemetaan nilai di file → nama Master
/// Data pilihan pengguna di halaman pratinjau.
ExcelImportResult parseExcelImport(
  List<int> bytes, {
  required List<String> units,
  required List<String> incomeCategories,
  required List<String> expenseCategories,
  Map<String, String> unitMapping = const {},
  Map<String, String> categoryMapping = const {},
}) {
  Excel excel;
  try {
    excel = Excel.decodeBytes(bytes);
  } catch (_) {
    return const ExcelImportResult(
      rows: [],
      fatalError: 'File tidak bisa dibaca. Pastikan file-nya Excel .xlsx yang sah.',
    );
  }
  if (excel.tables.isEmpty) {
    return const ExcelImportResult(rows: [], fatalError: 'File Excel tidak punya sheet.');
  }
  // Sheet pertama yang punya baris; sheet "Petunjuk" template dilewati
  // bila ada sheet lain.
  Sheet? sheet;
  for (final entry in excel.tables.entries) {
    if (entry.value.rows.isEmpty) continue;
    sheet ??= entry.value;
    if (_norm(entry.key) != 'petunjuk') {
      sheet = entry.value;
      break;
    }
  }
  if (sheet == null || sheet.rows.isEmpty) {
    return const ExcelImportResult(rows: [], fatalError: 'Sheet pertama kosong.');
  }

  final header = sheet.rows.first;
  final col = <String, int>{};
  for (var i = 0; i < header.length; i++) {
    final name = _headerAliases[_norm(_cellText(header[i]?.value))];
    if (name != null) col.putIfAbsent(name, () => i);
  }
  const required = ['tanggal', 'jenis', 'unit', 'kategori', 'jumlah'];
  final missing = required.where((k) => !col.containsKey(k)).toList();
  if (missing.isNotEmpty) {
    return ExcelImportResult(
      rows: const [],
      fatalError:
          'Kolom wajib tidak ditemukan: ${missing.join(', ')}. Baris pertama harus berisi judul kolom Tanggal, Jenis, Unit, Kategori, Keterangan, Jumlah (pakai template contoh).',
    );
  }

  CellValue? at(List<Data?> row, String key) {
    final i = col[key];
    if (i == null || i >= row.length) return null;
    return row[i]?.value;
  }

  final rows = <ImportRow>[];
  for (var r = 1; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    final texts = row.map((c) => _cellText(c?.value)).toList();
    if (texts.every((t) => t.isEmpty)) continue; // baris kosong dilewati

    final errors = <String>[];
    final date = _parseDate(at(row, 'tanggal'));
    if (date == null) errors.add('Tanggal tidak sah (pakai dd/mm/yyyy atau sel tanggal).');

    final typeRaw = _cellText(at(row, 'jenis'));
    final type = _parseType(typeRaw);
    if (type == null) errors.add('Jenis "$typeRaw" tidak dikenal (Pemasukan/Pengeluaran).');

    final unitRaw = _cellText(at(row, 'unit'));
    final unit = unitRaw.isEmpty ? null : _matchMaster(unitRaw, units, unitMapping);
    if (unitRaw.isEmpty) {
      errors.add('Unit kosong.');
    } else if (unit == null) {
      errors.add('Unit "$unitRaw" tidak ada di Master Data.');
    }

    final categoryRaw = _cellText(at(row, 'kategori'));
    final cats = type == 'pengeluaran' ? expenseCategories : incomeCategories;
    final category =
        categoryRaw.isEmpty ? null : _matchMaster(categoryRaw, cats, categoryMapping);
    if (categoryRaw.isEmpty) {
      errors.add('Kategori kosong.');
    } else if (type != null && category == null) {
      errors.add(
          'Kategori "$categoryRaw" tidak ada di Master Data ${type == 'pemasukan' ? 'Pemasukan' : 'Pengeluaran'}.');
    }

    final amount = _parseAmount(at(row, 'jumlah'));
    if (amount == null) {
      errors.add('Jumlah tidak terbaca sebagai angka.');
    } else if (amount <= 0) {
      errors.add('Jumlah harus lebih dari Rp 0.');
    }

    final desc = _cellText(at(row, 'keterangan'));
    rows.add(ImportRow(
      rowNumber: r + 1,
      date: date,
      type: type,
      unitRaw: unitRaw,
      unit: unit,
      categoryRaw: categoryRaw,
      category: category,
      description: desc.isEmpty ? null : desc,
      amount: amount,
      errors: errors,
    ));
  }

  if (rows.isEmpty) {
    return const ExcelImportResult(
      rows: [],
      fatalError: 'Tidak ada baris data di bawah judul kolom.',
    );
  }
  return ExcelImportResult(rows: rows);
}

/// Template contoh .xlsx: sheet "Transaksi" siap isi + sheet "Petunjuk"
/// berisi daftar Unit/Kategori Master Data saat ini.
List<int>? buildImportTemplateExcel({
  required List<String> units,
  required List<String> incomeCategories,
  required List<String> expenseCategories,
}) {
  final excel = Excel.createExcel();
  final sheet = excel['Transaksi'];

  void put(Sheet s, int col, int row, Object value) {
    final cell = s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = value is int ? IntCellValue(value) : TextCellValue(value.toString());
  }

  const headers = ['Tanggal', 'Jenis', 'Unit', 'Kategori', 'Keterangan', 'Jumlah'];
  for (var i = 0; i < headers.length; i++) {
    put(sheet, i, 0, headers[i]);
  }
  final contohUnit = units.isNotEmpty ? units.first : 'Nama Unit';
  final contohMasuk = incomeCategories.isNotEmpty ? incomeCategories.first : 'Kategori Pemasukan';
  final contohKeluar =
      expenseCategories.isNotEmpty ? expenseCategories.first : 'Kategori Pengeluaran';
  final contoh = <List<Object>>[
    ['13/12/2026', 'Pemasukan', contohUnit, contohMasuk, 'Contoh pemasukan — hapus baris ini', 1000000],
    ['13/12/2026', 'Pengeluaran', contohUnit, contohKeluar, 'Contoh pengeluaran — hapus baris ini', 250000],
  ];
  for (var r = 0; r < contoh.length; r++) {
    for (var c = 0; c < contoh[r].length; c++) {
      put(sheet, c, r + 1, contoh[r][c]);
    }
  }

  final petunjuk = excel['Petunjuk'];
  var r = 0;
  put(petunjuk, 0, r++, 'Cara mengisi template Impor Excel DaFin');
  put(petunjuk, 0, r++, 'Isi sheet Transaksi mulai baris 2. Jangan ubah judul kolom di baris 1.');
  put(petunjuk, 0, r++, 'Tanggal: dd/mm/yyyy. Jenis: Pemasukan atau Pengeluaran. Jumlah: angka rupiah tanpa titik/koma.');
  put(petunjuk, 0, r++, 'Unit dan Kategori harus sama persis dengan daftar di bawah (Master Data).');
  r++;
  put(petunjuk, 0, r++, 'Unit yang tersedia:');
  for (final u in units) {
    put(petunjuk, 0, r++, u);
  }
  r++;
  put(petunjuk, 0, r++, 'Kategori Pemasukan:');
  for (final c in incomeCategories) {
    put(petunjuk, 0, r++, c);
  }
  r++;
  put(petunjuk, 0, r++, 'Kategori Pengeluaran:');
  for (final c in expenseCategories) {
    put(petunjuk, 0, r++, c);
  }

  excel.delete('Sheet1');
  return excel.encode();
}
