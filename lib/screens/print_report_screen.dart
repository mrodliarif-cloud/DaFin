import 'dart:typed_data';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/logo.dart';
import '../core/theme.dart';
import '../data/logo_asset.dart';
import '../data/report_excel.dart';
import '../data/report_pdf.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';

/// Layar Cetak Laporan: pratinjau laporan resmi — kop berlogo, KESIMPULAN
/// (A. Pemasukan, B. Pengeluaran, C. Saldo), RINCIAN per kategori, tanda
/// tangan — lalu unduh PDF (A4) atau Excel.
///
/// v1.4.2 (permintaan user 2026-12-11): laporan terbagi beberapa jenis dan
/// JUDULNYA berbeda-beda — "Keseluruhan Yayasan" atau per Unit. Isi hanya
/// Kesimpulan + Rincian per kategori (tanpa grafik, tanpa paragraf).
/// PDF selalu A4 — pilihan F4 dihapus (v1.2.0).
class PrintReportScreen extends StatefulWidget {
  const PrintReportScreen({super.key});
  @override
  State<PrintReportScreen> createState() => _PrintReportScreenState();
}

class _PrintReportScreenState extends State<PrintReportScreen> {
  String _period = 'Bulanan';
  int _year = DateTime.now().year;
  int _month = DateTime.now().month;
  int _semester = 1;
  /// Jenis laporan: '' = Keseluruhan Yayasan; selain itu nama unit.
  String _unit = '';
  bool _exporting = false;
  Future<List<Object?>>? _future;

  static const _bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

  @override
  void initState() {
    super.initState();
    _future = _buildFuture();
  }

  String get periodLabel => switch (_period) {
        'Bulanan' => '${_bulan[_month - 1]} $_year',
        'Semester' => 'Semester $_semester $_year',
        _ => 'Tahun $_year',
      };

  /// Judul laporan per jenis (v1.4.2).
  String get reportTitle => _unit.isEmpty
      ? 'LAPORAN KEUANGAN KESELURUHAN YAYASAN'
      : reportTitleForUnit(_unit);

  String _periodStart() {
    if (_period == 'Bulanan') return '$_year-${_month.toString().padLeft(2, '0')}-01';
    if (_period == 'Semester') return _semester == 1 ? '$_year-01-01' : '$_year-07-01';
    return '$_year-01-01';
  }

  String _periodEnd() {
    if (_period == 'Bulanan') {
      final y = _month == 12 ? _year + 1 : _year;
      final m = _month == 12 ? 1 : _month + 1;
      return '$y-${m.toString().padLeft(2, '0')}-01';
    }
    if (_period == 'Semester') return _semester == 1 ? '$_year-07-01' : '${_year + 1}-01-01';
    return '${_year + 1}-01-01';
  }

  String get fileSuffix => switch (_period) {
        'Bulanan' => '$_year-${_month.toString().padLeft(2, '0')}',
        'Semester' => '$_year-semester-$_semester',
        _ => '$_year-tahun',
      };

  String get fileBase {
    if (_unit.isEmpty) return 'laporan-keuangan-keseluruhan-$fileSuffix';
    final slug = _unit.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    return 'laporan-keuangan-$slug-$fileSuffix';
  }

  Future<List<Object?>> _buildFuture() {
    final repo = context.read<AppState>().repo;
    return Future.wait([
      repo.listTransactions(),
      repo.cashFlow(_periodStart(), _periodEnd()),
      repo.orgProfile(),
      repo.nameByRole('bendahara'),
      repo.nameByRole('ketua'),
      repo.listMasterUnits(),
    ]);
  }

  void _refresh() => setState(() => _future = _buildFuture());

  Future<void> _saveBytes(Uint8List bytes, String fileName, String ext, String label) async {
    final saved = await FilePicker.platform.saveFile(fileName: fileName, type: FileType.custom, allowedExtensions: [ext], bytes: bytes);
    if (saved != null) {
      if (mounted) showSnack(context, 'Laporan $label tersimpan: $saved');
      return;
    }
    final tmp = File('${Directory.systemTemp.path}/$fileName');
    await tmp.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(tmp.path)], text: 'Laporan Keuangan DaFin');
  }

  Future<void> _exportPdf(_PrintData d) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await buildReportPdf(PdfReportData(
        orgName: d.org.name,
        orgAddress: d.org.address,
        orgPhone: d.org.phone,
        logoBytes: yayasanLogoBytes,
        periodLabel: periodLabel,
        reportTitle: reportTitle,
        reportDate: formatTanggal(DateTime.now()),
        income: d.income, expense: d.expense, balance: d.balance,
        openingBalance: d.opening,
        transferNet: d.transferNet,
        detailRows: d.detailRows,
        incomeByCategory: d.summary.income,
        expenseByCategory: d.summary.expense,
        bendaharaName: d.bendaharaName,
        ketuaName: d.ketuaName,
      ));
      await _saveBytes(bytes, '$fileBase.pdf', 'pdf', 'PDF');
    } catch (e) {
      if (mounted) showSnack(context, 'Export PDF gagal: $e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel(_PrintData d) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = buildReportExcel(
        orgName: d.org.name,
        reportTitle: reportTitle,
        periodLabel: periodLabel,
        income: d.income, expense: d.expense, balance: d.balance,
        incomeByCategory: d.summary.income,
        expenseByCategory: d.summary.expense,
        openingBalance: d.opening,
        transferNet: d.transferNet,
        detailRows: d.detailRows,
      );
      if (bytes == null) throw StateError('Gagal membuat file Excel.');
      await _saveBytes(Uint8List.fromList(bytes), '$fileBase.xlsx', 'xlsx', 'Excel');
    } catch (e) {
      if (mounted) showSnack(context, 'Export Excel gagal: $e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final years = [for (var y = 2024; y <= now.year + 1; y++) y];
    return Scaffold(
      appBar: WaveAppBar(title: const Text('Cetak Laporan')),
      body: FutureBuilder<List<Object?>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return ListView(padding: scrollBottomPadding(context, base: 32), children: const [
              SkeletonBox(width: double.infinity, height: 48, radius: 12),
              SizedBox(height: 12),
              SkeletonBox(width: double.infinity, height: 300, radius: 14),
              SizedBox(height: 12),
              SkeletonBox(width: double.infinity, height: 48, radius: 12),
            ]);
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline, size: 48, color: AppColors.error),
                  const SizedBox(height: 12),
                  Text('Gagal memuat: ${snap.error}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Coba lagi')),
                ]),
              ),
            );
          }
          final txs = snap.data![0] as List<Tx>;
          final cf = snap.data![1] as ({
            int opening, int closing, int netChange, int check,
            List<({String label, int amount})> operatingIn,
            List<({String label, int amount})> operatingOut,
            List<({String label, int amount})> investingIn,
            List<({String label, int amount})> investingOut,
            List<({String label, int amount})> financingIn,
            List<({String label, int amount})> financingOut,
          });
          final org = snap.data![2] as OrgProfile;
          final bendaharaName = snap.data![3] as String?;
          final ketuaName = snap.data![4] as String?;
          final masterUnits = (snap.data![5] as List<MasterUnit>).where((u) => u.active).toList();
          // Bila unit terpilih sudah tidak ada (dihapus admin), kembali ke
          // Keseluruhan supaya pratinjau tidak kosong tanpa alasan.
          if (_unit.isNotEmpty && !masterUnits.any((u) => u.name == _unit)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _unit = '');
            });
          }
          final start = _periodStart();
          final end = _periodEnd();
          final recorded = txs.where((t) => t.status == 'tercatat').toList();
          final scoped = _unit.isEmpty ? recorded : recorded.where((t) => t.unit == _unit).toList();
          final inPeriodTxs = scoped.where((t) => t.date.compareTo(start) >= 0 && t.date.compareTo(end) < 0).toList()
            ..sort((a, b) => a.date.compareTo(b.date) == 0 ? a.number.compareTo(b.number) : a.date.compareTo(b.date));
          final summary = summarizeByCategory(inPeriodTxs);
          final income = summary.totalIncome;
          final expense = summary.totalExpense;
          // Pindah Saldo antar unit: dikecualikan dari pemasukan/pengeluaran,
          // tapi mengubah saldo unit — ditampilkan di C. SALDO bila bukan 0.
          final transferNet = inPeriodTxs
              .where((t) => isInternalTransfer(t.category))
              .fold<int>(0, (a, t) => a + (t.isIncome ? t.amount : -t.amount));
          final int opening;
          if (_unit.isEmpty) {
            opening = cf.opening;
          } else {
            // Saldo awal unit = saldo awal master + arus bersih unit sebelum
            // periode (termasuk kaki Pindah Saldo).
            final master = masterUnits.where((u) => u.name == _unit).firstOrNull;
            final preNet = scoped
                .where((t) => t.date.compareTo(start) < 0)
                .fold<int>(0, (a, t) => a + (t.isIncome ? t.amount : -t.amount));
            opening = (master?.openingBalance ?? 0) + preNet;
          }
          final balance = opening + income - expense + transferNet;
          final detailRows = statementRows(inPeriodTxs, opening);
          final d = _PrintData(
            income: income, expense: expense, balance: balance, opening: opening,
            transferNet: transferNet, summary: summary, detailRows: detailRows, org: org,
            bendaharaName: bendaharaName, ketuaName: ketuaName,
          );
          return Column(children: [
            // Jenis laporan (v1.4.2): Keseluruhan Yayasan atau per Unit.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: DropdownButtonFormField<String>(
                value: _unit,
                decoration: const InputDecoration(labelText: 'Jenis Laporan'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Keseluruhan Yayasan')),
                  ...masterUnits.map((u) => DropdownMenuItem(value: u.name, child: Text('Unit: ${u.name}'))),
                ],
                onChanged: (v) => setState(() => _unit = v ?? ''),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final p in ['Bulanan', 'Semester', 'Tahunan'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(p),
                        selected: _period == p,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(color: _period == p ? Colors.white : AppColors.ink),
                        onSelected: (_) => setState(() { _period = p; _refresh(); }),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                if (_period == 'Bulanan') ...[
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _month,
                      decoration: const InputDecoration(),
                      items: List.generate(12, (i) => DropdownMenuItem(value: i + 1, child: Text(_bulan[i]))),
                      onChanged: (v) { setState(() => _month = v ?? _month); _refresh(); },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _year,
                      decoration: const InputDecoration(),
                      items: years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                      onChanged: (v) { setState(() => _year = v ?? _year); _refresh(); },
                    ),
                  ),
                ] else if (_period == 'Semester') ...[
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _semester,
                      decoration: const InputDecoration(),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('Semester 1 (Jan–Jun)')),
                        DropdownMenuItem(value: 2, child: Text('Semester 2 (Jul–Des)')),
                      ],
                      onChanged: (v) { setState(() => _semester = v ?? _semester); _refresh(); },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _year,
                      decoration: const InputDecoration(),
                      items: years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                      onChanged: (v) { setState(() => _year = v ?? _year); _refresh(); },
                    ),
                  ),
                ] else
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _year,
                      decoration: const InputDecoration(),
                      items: years.map((y) => DropdownMenuItem(value: y, child: Text('Tahun $y'))).toList(),
                      onChanged: (v) { setState(() => _year = v ?? _year); _refresh(); },
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      // Kop.
                      Row(children: [
                        const YayasanLogo(size: 52),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(org.name.toUpperCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
                          if (org.address.isNotEmpty) Text(org.address, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                          if (org.phone.isNotEmpty) Text('Telp ${org.phone}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                        ])),
                      ]),
                      const Divider(height: 20, thickness: 2, color: AppColors.navy),
                      Center(child: Text(reportTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy))),
                      Center(child: Text('Periode $periodLabel', style: const TextStyle(fontSize: 13))),
                      const SizedBox(height: 14),
                      // KESIMPULAN — A. Pemasukan, B. Pengeluaran, C. Saldo.
                      const Text('KESIMPULAN', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
                      const SizedBox(height: 8),
                      _poinTitle('A. PEMASUKAN'),
                      if (summary.income.isEmpty)
                        const Text('Tidak ada pemasukan pada periode ini.', style: TextStyle(color: AppColors.muted))
                      else
                        ..._kesimpulanBars(summary.income, income, 'Total Pemasukan', AppColors.teal),
                      const SizedBox(height: 8),
                      _poinTitle('B. PENGELUARAN'),
                      if (summary.expense.isEmpty)
                        const Text('Tidak ada pengeluaran pada periode ini.', style: TextStyle(color: AppColors.muted))
                      else
                        ..._kesimpulanBars(summary.expense, expense, 'Total Pengeluaran', AppColors.navy),
                      const SizedBox(height: 8),
                      _poinTitle('C. SALDO'),
                      _previewRow('Saldo Awal', formatRp(opening)),
                      _previewRow('Total Pemasukan', formatRp(income)),
                      _previewRow('Total Pengeluaran', formatRp(-expense)),
                      if (transferNet != 0) _previewRow('Pindah Saldo antar Unit', formatRp(transferNet)),
                      _previewRow('Saldo Akhir', formatRp(balance), bold: true),
                      const Divider(height: 24),
                      // RINCIAN per kategori.
                      const Text('RINCIAN', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
                      const SizedBox(height: 8),
                      ..._rincianPreview(detailRows, income, expense),
                      const Divider(height: 24),
                      Text('Tanggal laporan: ${formatTanggal(DateTime.now())}', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(child: _ttd('Dibuat oleh,', 'Bendahara Umum', bendaharaName)),
                        Expanded(child: _ttd('Mengetahui,', 'Ketua Yayasan', ketuaName)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _exporting ? null : () => _exportPdf(d),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(_exporting ? 'Memproses...' : 'Unduh PDF (A4)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exporting ? null : () => _exportExcel(d),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Export Excel'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  String _pct(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%';

  Widget _poinTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.navy)),
      );

  /// Bar chart horizontal per kategori di pratinjau (cermin PDF v1.4.2):
  /// nama kategori, jumlah + % rata kanan, bar sebanding jumlah, lalu total.
  List<Widget> _kesimpulanBars(List<CategoryRow> rows, int total, String totalLabel, Color barColor) {
    final maxAmount = rows.fold<int>(1, (m, r) => r.amount > m ? r.amount : m);
    return [
      for (final c in rows) ...[
        Row(children: [
          Expanded(child: Text(c.category, style: const TextStyle(fontSize: 14))),
          Text(formatRp(c.amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          SizedBox(
            width: 52,
            child: Text(_pct(c.percent),
                textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ),
        ]),
        const SizedBox(height: 3),
        Stack(children: [
          Container(height: 10, decoration: BoxDecoration(color: const Color(0xFFE5E7EB), borderRadius: BorderRadius.circular(5))),
          FractionallySizedBox(
            widthFactor: (c.amount / maxAmount).clamp(0.02, 1.0),
            child: Container(height: 10, decoration: BoxDecoration(color: barColor, borderRadius: BorderRadius.circular(5))),
          ),
        ]),
        const SizedBox(height: 9),
      ],
      const Divider(height: 8, thickness: 0.7),
      Row(children: [
        Expanded(child: Text(totalLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy))),
        Text(formatRp(total), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(width: 60),
      ]),
    ];
  }

  /// Pratinjau Rincian per kategori (cermin PDF; dibatasi 30 transaksi
  /// supaya pratinjau tidak terlalu panjang — lengkapnya di PDF/Excel).
  List<Widget> _rincianPreview(List<DetailRow> detailRows, int income, int expense) {
    var shown = 0;
    const cap = 30;
    final totalTx = detailRows.where((r) => !isInternalTransfer(r.category)).length;

    List<Widget> block(String title, List<CategoryDetail> groups, int total, String totalLabel, String emptyText, {required bool incomeType}) {
      final out = <Widget>[_poinTitle(title)];
      if (groups.isEmpty) {
        out.add(Text(emptyText, style: const TextStyle(color: AppColors.muted)));
        out.add(const SizedBox(height: 8));
        return out;
      }
      for (final g in groups) {
        out.add(_previewRow(g.category, '${formatRp(g.subtotal)} • ${_pct(g.percent)}', bold: true));
        for (final r in g.rows) {
          if (shown >= cap) break;
          shown++;
          out.add(Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 4),
            child: Row(children: [
              Expanded(child: Text('${_tgl(r.date)} • ${r.description}', style: const TextStyle(fontSize: 13))),
              Text(formatRp(incomeType ? r.debit : r.credit), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ));
        }
        if (shown >= cap) break;
      }
      out.add(_previewRow(totalLabel, formatRp(total), bold: true));
      out.add(const SizedBox(height: 8));
      return out;
    }

    final widgets = <Widget>[
      ...block('A. PEMASUKAN', groupDetailByCategory(detailRows, income: true), income, 'Total Pemasukan',
          'Tidak ada pemasukan pada periode ini.', incomeType: true),
      ...block('B. PENGELUARAN', groupDetailByCategory(detailRows, income: false), expense, 'Total Pengeluaran',
          'Tidak ada pengeluaran pada periode ini.', incomeType: false),
    ];
    if (totalTx > cap) {
      widgets.add(Text('... dan ${totalTx - cap} transaksi lainnya (lengkap di PDF).',
          style: const TextStyle(fontSize: 12, color: AppColors.muted)));
    }
    return widgets;
  }

  String _tgl(String ymd) =>
      ymd.length == 10 ? '${ymd.substring(8, 10)}-${ymd.substring(5, 7)}-${ymd.substring(0, 4)}' : ymd;

  Widget _previewRow(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );

  Widget _ttd(String role, String title, String? name) => Column(children: [
        Text(role, style: const TextStyle(fontSize: 12)),
        Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 44),
        Text(name ?? '(............................)', style: const TextStyle(fontSize: 12)),
      ]);
}

class _PrintData {
  final int income;
  final int expense;
  final int balance;
  final int opening;
  final int transferNet;
  final ({List<CategoryRow> income, List<CategoryRow> expense, int totalIncome, int totalExpense}) summary;
  final List<DetailRow> detailRows;
  final OrgProfile org;
  final String? bendaharaName;
  final String? ketuaName;
  const _PrintData({
    required this.income,
    required this.expense,
    required this.balance,
    required this.opening,
    required this.transferNet,
    required this.summary,
    required this.detailRows,
    required this.org,
    this.bendaharaName,
    this.ketuaName,
  });
}
