import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../data/excel_import.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';

/// Halaman penuh Impor Excel (v1.5.0) — bukan dialog, sesuai aturan
/// "Android sebaiknya halaman semua".
///
/// Alur: unduh template (opsional) → pilih file .xlsx → pratinjau baris
/// valid + baris bermasalah beserta alasannya → petakan Unit/Kategori
/// yang tidak cocok ke Master Data (atau biarkan, baris itu dilewati) →
/// Impor: baris valid dimasukkan satu per satu lewat `insertTx` yang
/// sama seperti input manual (saldo per unit, saldo global, jurnal).
/// Baris yang gagal saat impor (mis. saldo unit tidak mencukupi untuk
/// pengeluaran) dilaporkan, baris lain tetap masuk.
class ExcelImportScreen extends StatefulWidget {
  const ExcelImportScreen({super.key});

  @override
  State<ExcelImportScreen> createState() => _ExcelImportScreenState();
}

class _ExcelImportScreenState extends State<ExcelImportScreen> {
  bool _loadingMaster = true;
  bool _busy = false;
  List<String> _units = const [];
  List<String> _incomeCats = const [];
  List<String> _expenseCats = const [];

  String? _fileName;
  List<int>? _bytes;
  ExcelImportResult? _result;
  final Map<String, String> _unitMapping = {};
  final Map<String, String> _categoryMapping = {};

  @override
  void initState() {
    super.initState();
    _loadMaster();
  }

  Future<void> _loadMaster() async {
    final repo = context.read<AppState>().repo;
    final units = await repo.listUnits();
    final income = await repo.listActiveCategoryNames('pemasukan');
    final expense = await repo.listActiveCategoryNames('pengeluaran');
    if (!mounted) return;
    setState(() {
      _units = units;
      _incomeCats = income;
      _expenseCats = expense;
      _loadingMaster = false;
    });
  }

  void _reparse() {
    final bytes = _bytes;
    if (bytes == null) return;
    setState(() {
      _result = parseExcelImport(
        bytes,
        units: _units,
        incomeCategories: _incomeCats,
        expenseCategories: _expenseCats,
        unitMapping: _unitMapping,
        categoryMapping: _categoryMapping,
      );
    });
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;
    final file = res.files.single;
    final bytes = file.bytes ??
        (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) {
      if (mounted) showSnack(context, 'File tidak bisa dibaca.', error: true);
      return;
    }
    _unitMapping.clear();
    _categoryMapping.clear();
    setState(() {
      _fileName = file.name;
      _bytes = bytes;
    });
    _reparse();
  }

  Future<void> _downloadTemplate() async {
    final bytes = buildImportTemplateExcel(
      units: _units,
      incomeCategories: _incomeCats,
      expenseCategories: _expenseCats,
    );
    if (bytes == null) {
      if (mounted) showSnack(context, 'Template gagal dibuat.', error: true);
      return;
    }
    const fileName = 'template-impor-dafin.xlsx';
    final saved = await FilePicker.platform.saveFile(
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      bytes: Uint8List.fromList(bytes),
    );
    if (saved != null) {
      if (mounted) showSnack(context, 'Template tersimpan: $saved');
      return;
    }
    final tmp = File('${Directory.systemTemp.path}/$fileName');
    await tmp.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(tmp.path)], text: 'Template Impor Excel DaFin');
  }

  Future<void> _import() async {
    final result = _result;
    if (result == null || result.validRows.isEmpty || _busy) return;
    final user = context.read<AppState>().user!;
    final repo = context.read<AppState>().repo;
    final ok = await confirmDialog(
      context,
      'Impor ${result.validRows.length} transaksi?',
      'Baris valid akan dicatat seperti input manual (saldo dan jurnal ikut berubah). '
          '${result.problemRows.length} baris bermasalah dilewati.',
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    var success = 0;
    final failures = <String>[];
    for (final r in result.validRows) {
      try {
        await repo.insertTx(
          Tx(
            id: '',
            number: '',
            type: r.type!,
            category: r.category!,
            party: null,
            unit: r.unit!,
            amount: r.amount!,
            paymentMethod: 'Tunai',
            accountId: '',
            accountName: '',
            date: r.date!,
            description: r.description,
            status: 'tercatat',
            createdBy: user.id,
            createdByName: user.name,
          ),
          user,
        );
        success++;
      } catch (e) {
        failures.add('Baris ${r.rowNumber}: $e');
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (failures.isEmpty) {
      showSnack(context, 'Impor selesai: $success transaksi tercatat.');
      Navigator.pop(context, true);
    } else {
      showSnack(
        context,
        'Impor selesai: $success masuk, ${failures.length} gagal. ${failures.first}',
        error: true,
      );
      // Pratinjau dibersihkan supaya baris yang sudah masuk tidak
      // terimpor dua kali; pengguna bisa memilih file lagi bila perlu.
      setState(() {
        _result = null;
        _bytes = null;
        _fileName = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().user!;
    final result = _result;
    return Scaffold(
      appBar: WaveAppBar(title: const Text('Impor Excel')),
      body: _loadingMaster
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Impor transaksi dari file Excel (.xlsx) dengan kolom '
                  'Tanggal, Jenis, Unit, Kategori, Keterangan, Jumlah. '
                  'Baris yang tidak cocok Master Data ditandai dan bisa '
                  'dipetakan atau dilewati.',
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _downloadTemplate,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Unduh Template Contoh'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: (_busy || !user.canInput) ? null : _pickFile,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(_fileName == null ? 'Pilih File Excel' : 'Pilih File Lain'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
                if (!user.canInput) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Peran Anda tidak bisa menginput transaksi, jadi impor dinonaktifkan.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
                if (_fileName != null) ...[
                  const SizedBox(height: 12),
                  Text('File: $_fileName', style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
                if (result?.fatalError != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: const Color(0xFFFEE2E2),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(result!.fatalError!),
                    ),
                  ),
                ],
                if (result != null && result.fatalError == null) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Pratinjau: ${result.validRows.length} baris valid, '
                    '${result.problemRows.length} baris bermasalah.',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  if (result.unmatchedUnits.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Petakan Unit yang tidak cocok',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    for (final raw in result.unmatchedUnits)
                      _mappingRow(
                        raw: raw,
                        options: _units,
                        value: _unitMapping[raw],
                        onChanged: (v) {
                          setState(() {
                            if (v == null) {
                              _unitMapping.remove(raw);
                            } else {
                              _unitMapping[raw] = v;
                            }
                          });
                          _reparse();
                        },
                      ),
                  ],
                  if (result.unmatchedCategories.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Petakan Kategori yang tidak cocok',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    for (final raw in result.unmatchedCategories)
                      _mappingRow(
                        raw: raw,
                        options: [..._incomeCats, ..._expenseCats],
                        value: _categoryMapping[raw],
                        onChanged: (v) {
                          setState(() {
                            if (v == null) {
                              _categoryMapping.remove(raw);
                            } else {
                              _categoryMapping[raw] = v;
                            }
                          });
                          _reparse();
                        },
                      ),
                  ],
                  const SizedBox(height: 16),
                  for (final r in result.rows) _rowCard(r),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: (_busy || result.validRows.isEmpty) ? null : _import,
                    icon: _busy
                        ? const SizedBox(
                            width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_circle_outline),
                    label: Text('Impor ${result.validRows.length} Baris Valid'),
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _mappingRow({
    required String raw,
    required List<String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(child: Text('"$raw" →')),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Pilih dari Master Data (kosong = lewati)',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('Lewati baris ini')),
                for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(ImportRow r) {
    final valid = r.valid;
    final title = [
      if (r.date != null) r.date!,
      if (r.type != null) r.type == 'pemasukan' ? 'Pemasukan' : 'Pengeluaran',
      r.unit ?? r.unitRaw,
      r.category ?? r.categoryRaw,
    ].where((s) => s.isNotEmpty).join(' • ');
    return Card(
      color: valid ? null : const Color(0xFFFFF7ED),
      child: ListTile(
        leading: Icon(
          valid ? Icons.check_circle_outline : Icons.error_outline,
          color: valid ? AppColors.success : AppColors.error,
        ),
        title: Text('Baris ${r.rowNumber}: $title'),
        subtitle: Text([
          if (r.description != null) r.description!,
          if (r.amount != null) formatRp(r.amount!),
          ...r.errors,
        ].join('\n')),
        isThreeLine: r.errors.isNotEmpty || r.description != null,
      ),
    );
  }
}
