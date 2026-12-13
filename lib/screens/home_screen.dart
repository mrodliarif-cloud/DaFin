import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/logo.dart';
import '../core/theme.dart';
import '../data/home_balance.dart';
import '../data/local_notifications.dart';
import '../data/supabase_sync.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';
import 'app_update_screen.dart';
import 'category_analysis_screen.dart';
import 'transactions_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'splash_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // v1.3.6: BLOKIR WAJIB — versi terinstall < min_version: ganti
    // SELURUH Beranda (drawer + navigasi bawah ikut hilang) dengan
    // halaman Wajib Update sampai pengguna memperbarui.
    if (app.updateMandatory) return const AppUpdateScreen(forced: true);
    final user = app.user!;
    final pages = [
      DashboardTab(onMenu: () => _scaffoldKey.currentState?.openDrawer()),
      const TransactionsScreen(),
      const ReportsScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      key: _scaffoldKey,
      drawer: _AppDrawer(onNavigate: (tab) {
        Navigator.pop(context);
        setState(() => _tab = tab);
      }),
      body: pages[_tab],
      // FAB + di TENGAH bawah (centerDocked), menonjol ke atas dari bar
      // navigasi lewat notch BottomAppBar — seperti aplikasi profesional.
      // Tampil di semua tab selama peran boleh input (auditor: tidak ada).
      floatingActionButton: user.canInput
          ? FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/transaction-form'),
              backgroundColor: AppColors.gold,
              shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 3)),
              child: const Icon(Icons.add, color: Colors.white, size: 30),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: user.canInput ? const CircularNotchedRectangle() : null,
        notchMargin: 6,
        color: Colors.white,
        // Tinggi 80 dp sesuai standar (Material 3 NavigationBar); tiap item
        // memenuhi seluruh tinggi bar supaya target sentuh jauh di atas 48 dp.
        child: SizedBox(
          height: 80,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _navItem(0, Icons.home_outlined, Icons.home, 'Beranda'),
          _navItem(1, Icons.receipt_long_outlined, Icons.receipt_long, 'Transaksi'),
          if (user.canInput) const SizedBox(width: 64), // ruang untuk FAB tengah
          _navItem(2, Icons.bar_chart_outlined, Icons.bar_chart, 'Laporan'),
          _navItem(3, Icons.settings_outlined, Icons.settings, 'Pengaturan'),
          ]),
        ),
      ),
    );
  }

  /// Satu item navigasi bawah: 2 di kiri FAB, 2 di kanan FAB.
  Widget _navItem(int index, IconData icon, IconData activeIcon, String label) {
    final active = _tab == index;
    final color = active ? AppColors.primary : AppColors.muted;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = index),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          Icon(active ? activeIcon : icon, color: color, size: 24),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
        ]),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  final void Function(int tab) onNavigate;
  const _AppDrawer({required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user!;
    return Drawer(
      child: ListView(padding: EdgeInsets.zero, children: [
        DrawerHeader(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.purpleDeep, AppColors.purpleMid, AppColors.purple])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const YayasanLogo(size: 44),
              const SizedBox(width: 10),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('DaFin', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                const Text('v1.8.0', style: TextStyle(color: Colors.white70, fontSize: 11)),
              ])),
            ]),
            const SizedBox(height: 12),
            // Foto profil pengguna (v1.3.3) + nama & peran — foto tampil
            // bila ada, inisial bila tidak.
            Row(children: [
              UserAvatar(name: user.name, photoPath: user.photoPath, radius: 22),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(user.roleLabel, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
            ]),
          ]),
        ),
        _item(context, Icons.dashboard_outlined, 'Dashboard', () => onNavigate(0),
            trailing: app.updateAvailable ? _updateBadge() : null),
        _item(context, Icons.receipt_long_outlined, 'Transaksi', () => onNavigate(1)),
        _item(context, Icons.bar_chart_outlined, 'Laporan', () => onNavigate(2)),
        _item(context, Icons.pie_chart_outline, 'Analisis Kategori', () => Navigator.pushNamed(context, '/category-analysis')),
        ListTile(
          leading: const Icon(Icons.rule_outlined),
          title: const Text('Permintaan Perubahan'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            FutureBuilder<List<ChangeRequest>>(
              future: context.read<AppState>().repo.listChangeRequests(),
              builder: (context, snap) {
                final pending = (snap.data ?? []).where((r) => r.isPending).length;
                if (pending == 0) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(12)),
                  child: Text('$pending', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                );
              },
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
          ]),
          onTap: () => Navigator.pushNamed(context, '/change-requests'),
        ),
        _item(context, Icons.account_balance_wallet_outlined, 'Anggaran', () => Navigator.pushNamed(context, '/budgets')),
        _item(context, Icons.account_balance_outlined, 'Kas & Bank', () => Navigator.pushNamed(context, '/cash-bank')),
        _item(context, Icons.handshake_outlined, 'Piutang', () => Navigator.pushNamed(context, '/receivables')),
        _item(context, Icons.receipt_long_outlined, 'Utang', () => Navigator.pushNamed(context, '/payables')),
        _item(context, Icons.category_outlined, 'Master Data', () => Navigator.pushNamed(context, '/master-data')),
        _item(context, Icons.history_outlined, 'Audit Log', () => Navigator.pushNamed(context, '/audit-log')),
        _item(context, Icons.settings_outlined, 'Pengaturan', () => onNavigate(3)),
        const Divider(),
        _item(context, Icons.logout_outlined, 'Keluar', () async {
          Navigator.pop(context);
          await app.logout();
          // v1.3.0: JANGAN hardcode '/login' — pengguna terakhir ber-PIN
          // harus ke layar kunci ('/pin-unlock'), bukan form login.
          if (!context.mounted) return;
          final route = await resolveRouteAfterLogout();
          if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);
        }),
      ]),
    );
  }

  Widget _item(BuildContext context, IconData icon, String title, VoidCallback onTap, {Widget? trailing}) =>
      ListTile(leading: Icon(icon), title: Text(title), trailing: trailing ?? const Icon(Icons.chevron_right, size: 18, color: AppColors.muted), onTap: onTap);

  /// Lencana "Update" di drawer (v1.3.6): muncul di samping Dashboard
  /// bila ada versi baru — simbol update di aplikasi.
  Widget _updateBadge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: const Color(0xFFEF6C00),
            borderRadius: BorderRadius.circular(12)),
        child: const Text('Update',
            style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      );
}

class DashboardTab extends StatefulWidget {
  final VoidCallback? onMenu;
  const DashboardTab({super.key, this.onMenu});
  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late Future<({int income, int expense, int balance})> _summary;
  late Future<List<({String label, int income, int expense})>> _monthly;
  late Future<List<Tx>> _latest;

  @override
  void initState() {
    super.initState();
    _load();
    // v1.3.4: jadwalkan ulang pengingat harian Bendahara setiap kali
    // aplikasi dibuka (Android menghapus jadwal saat HP restart).
    // Hanya dijadwalkan bila peran pengguna adalah Bendahara; diam bila
    // bukan / fitur dimatikan / izin belum diberikan.
    unawaited(LocalNotifications.scheduleDailyReminder(
      role: context.read<AppState>().user?.role,
    ));
    // v1.3.6: bila info update belum ada (mis. cek di splash gagal lunak
    // karena offline), coba cek lagi saat Beranda dibuka.
    if (context.read<AppState>().updateInfo == null) {
      unawaited(context.read<AppState>().checkForUpdate());
    }
    // v1.3.4: bila aplikasi dibuka lewat ketukan notifikasi sistem saat
    // sesi masih terkunci, payload tersimpan sebagai pendingRoute — buka
    // rute itu sekarang (pengguna sudah lolos kunci karena sudah di Beranda).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final route = LocalNotifications.consumePendingRoute();
      if (route != null && mounted) {
        Navigator.pushNamed(context, route);
      }
    });
  }

  void _load() {
    final repo = context.read<AppState>().repo;
    _summary = repo.summary();
    _monthly = repo.monthly(DateTime.now().year);
    _latest = repo.listTransactions();
  }

  Future<void> _refresh() async {
    setState(_load);
    await _summary;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user!;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder(
            future: Future.wait([_summary, _monthly, _latest]),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
                    children: const [
                      SkeletonBox(width: double.infinity, height: 56, radius: 16),
                      SizedBox(height: 20),
                      SkeletonBox(width: double.infinity, height: 168, radius: 20),
                      SizedBox(height: 14),
                      SkeletonKpiRow(),
                    ]);
              }
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.error_outline,
                          size: 48, color: AppColors.error),
                      const SizedBox(height: 12),
                      Text('Gagal memuat data: ${snap.error}',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi')),
                    ]),
                  ),
                );
              }
              final s = snap.data![0]
                  as ({int income, int expense, int balance});
              final monthly = snap.data![1]
                  as List<({String label, int income, int expense})>;
              final allTx = snap.data![2] as List<Tx>;
              final latest = allTx.take(5).toList();
              final now = DateTime.now();
              final monthRow = monthly[now.month - 1];
              final pct = balanceChangePercent(
                currentBalance: s.balance,
                transactions: allTx,
                now: now,
              );
              final spark = balanceSparkline(
                currentBalance: s.balance,
                transactions: allTx,
                now: now,
              );
              return ListView(
                  padding: const EdgeInsets.fromLTRB(0, 0, 0, 112),
                  children: [
                    // Header varian C: sapaan + Total Saldo menyatu di
                    // ungu gradasi bergelombang bertepi emas.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [BoxShadow(color: AppColors.purpleDeep.withOpacity(.10), blurRadius: 18, offset: const Offset(0, 8))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Column(children: [
                    PurpleWaveHeader(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                    // Sapaan: foto + Assalamualaikum + nama.
                    Row(children: [
                      UserAvatar(
                          name: user.name,
                          photoPath: user.photoPath,
                          radius: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Assalamualaikum,',
                                  style: TextStyle(
                                      color: Color(0xFFD8CCF5), fontSize: 13)),
                              Text(user.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white)),
                            ]),
                      ),
                      IconButton(
                        icon: const Icon(Icons.notifications_outlined,
                            color: Colors.white),
                        onPressed: () =>
                            Navigator.pushNamed(context, '/notifications'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.menu, color: Colors.white),
                        onPressed: widget.onMenu,
                      ),
                    ]),
                    const SizedBox(height: 20),
                    // Total Saldo.
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.pushNamed(context, '/units'),
                        child: Ink(
                          width: double.infinity,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('TOTAL SALDO YAYASAN',
                                    style: TextStyle(
                                        color: Color(0xFFD8CCF5),
                                        fontSize: 13)),
                                const SizedBox(height: 6),
                                Text(formatRp(s.balance),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 10),
                                Row(children: [
                                  _pctChip(pct),
                                  const SizedBox(width: 8),
                                  const Text('vs tanggal sama bulan kemarin',
                                      style: TextStyle(
                                          color: Color(0xFFD8CCF5),
                                          fontSize: 12)),
                                ]),
                                if (spark.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    height: 44,
                                    width: double.infinity,
                                    child: CustomPaint(
                                        painter: _SparklinePainter(spark)),
                                  ),
                                ],
                              ]),
                        ),
                      ),
                    ),
                          ]),
                    ),
                    // Pemasukan & Pengeluaran: satu card dengan Saldo,
                    // berdampingan dipisah garis tipis (usulan user).
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                      child: Row(children: [
                        Expanded(child: _sumSection(context, 'Pemasukan', monthRow.income, AppColors.teal, Icons.arrow_downward, true)),
                        Container(width: 1, height: 56, color: AppColors.border),
                        const SizedBox(width: 16),
                        Expanded(child: _sumSection(context, 'Pengeluaran', monthRow.expense, AppColors.error, Icons.arrow_upward, false)),
                      ]),
                    ),
                          ]),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Column(children: [
                    const _SyncReminderBanner(),
                    if (app.updateAvailable && app.updateInfo != null) ...[
                      AppUpdateBanner(
                        info: app.updateInfo!,
                        onUpdate: () =>
                            Navigator.pushNamed(context, '/app-update'),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const SizedBox(height: 8),
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Transaksi Terbaru',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy)),
                          TextButton(
                              style: TextButton.styleFrom(
                                  minimumSize: const Size(0, 48)),
                              onPressed: () =>
                                  Navigator.pushNamed(context, '/transactions'),
                              child: const Text('Lihat Semua')),
                        ]),
                    ...latest.map((t) => TxTile(t)),
                    if (latest.isEmpty)
                      const EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'Belum ada transaksi',
                          subtitle: ''),
                      ]),
                    ),
                  ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _pctChip(double? pct) {
    if (pct == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text('—',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      );
    }
    final up = pct >= 0;
    final text =
        '${up ? '▲' : '▼'} ${pct.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFC9A227).withOpacity(.22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Color(0xFFF2D57E), fontWeight: FontWeight.w800)),
    );
  }

  /// Bagian Pemasukan/Pengeluaran di dalam card Saldo (tanpa card sendiri).
  Widget _sumSection(BuildContext context, String label, int value, Color color, IconData icon, bool income) {
    return InkWell(
      onTap: () => Navigator.pushNamed(context, '/category-analysis', arguments: categoryAnalysisArgsForSumCard(income)),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 26, height: 26, decoration: BoxDecoration(color: color.withOpacity(.14), shape: BoxShape.circle), child: Icon(icon, size: 15, color: color)),
            const SizedBox(width: 7),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted))),
          ]),
          const SizedBox(height: 8),
          Text(formatRp(value), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy)),
        ]),
      ),
    );
  }

  Widget _sumCard(BuildContext context, String label, int value, Color color, IconData icon, bool income) {
    return InkWell(
      // v1.3.8: ketuk kartu → Analisis Kategori jenis itu dulu (semua
      // unit, bulan berjalan = default halaman itu), bukan langsung ke
      // Rincian Transaksi — alur konsisten Global → Kesimpulan →
      // Rincian → Detail (permintaan user 2026-12-11).
      onTap: () => Navigator.pushNamed(
        context,
        '/category-analysis',
        arguments: categoryAnalysisArgsForSumCard(income),
      ),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(.18)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(color: color.withOpacity(.14), shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted))),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.muted),
          ]),
          const SizedBox(height: 10),
          Text(formatRp(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
        ]),
      ),
    );
  }
}


/// Banner pengingat sinkronisasi (v1.6.1): tampil hanya bila ada
/// perubahan lokal belum tersinkron, hilang setelah sinkron berhasil.
class _SyncReminderBanner extends StatefulWidget {
  const _SyncReminderBanner();
  @override
  State<_SyncReminderBanner> createState() => _SyncReminderBannerState();
}

class _SyncReminderBannerState extends State<_SyncReminderBanner> {
  late Future<bool> _pending;
  bool _syncing = false;

  Timer? _recheck;

  @override
  void initState() {
    super.initState();
    _pending = SupabaseSync().hasPendingChanges();
    // v1.7.2: auto-sync berjalan di latar saat aplikasi dibuka; periksa
    // ulang berkala sebentar supaya banner hilang sendiri setelah
    // sinkron awal berhasil, tidak tertinggal tampil.
    var tries = 0;
    _recheck = Timer.periodic(const Duration(seconds: 5), (t) async {
      tries++;
      if (!mounted || tries > 6) {
        t.cancel();
        return;
      }
      final pending = await SupabaseSync().hasPendingChanges();
      if (!mounted) return;
      setState(() => _pending = Future.value(pending));
      if (!pending) t.cancel();
    });
  }

  @override
  void dispose() {
    _recheck?.cancel();
    super.dispose();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final result =
        await SupabaseSync(userId: context.read<AppState>().user?.id)
            .syncNow();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _pending = SupabaseSync().hasPendingChanges();
    });
    showSnack(
      context,
      result.isSuccess
          ? 'Sinkronisasi berhasil — Terkirim: ${result.pushed} • Diterima: ${result.pulled}.'
          : result.message,
      error: result.isError,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _pending,
      builder: (context, snap) {
        if (snap.data != true) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: const Color(0xFFFFF3D6),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              child: Row(children: [
                const Icon(Icons.sync_problem, color: Color(0xFF8A6D1F)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Ada pembaruan data yang belum tersinkron.',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF5C4A12)),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _syncing ? null : _sync,
                  child: Text(_syncing ? 'Menyinkronkan…' : 'Sinkronkan Sekarang'),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Sparkline saldo 30 hari di card Total Saldo (data nyata).
class _SparklinePainter extends CustomPainter {
  final List<double> points;
  const _SparklinePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    var min = points.first, max = points.first;
    for (final v in points) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    final range = (max - min) == 0 ? 1.0 : (max - min);
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height - 4 - (points[i] - min) / range * (size.height - 8);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
        fill, Paint()..color = const Color(0xFFC9A227).withOpacity(.16));
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFF2D57E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => old.points != points;
}
