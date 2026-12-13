import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/logo.dart';
import '../data/database.dart';
import '../data/local_notifications.dart';
import '../data/pin_store.dart';
import '../data/supabase_sync.dart';
import '../providers/app_state.dart';

/// Keputusan rute awal (v1.2.1, dapat diuji lewat test/yafi_v121_test.dart):
/// - Sesi hidup + PIN aktif → '/pin-unlock' (layar kunci).
/// - Sesi hidup tanpa PIN → '/home'.
/// - TANPA sesi tapi pengguna terakhir sudah mengatur PIN → '/pin-unlock'
///   (layar kunci memulihkan sesi lewat loginAs setelah PIN benar).
///   Ini perbaikan bug v1.2.0: dulu tanpa sesi langsung '/login' dan PIN
///   diabaikan, sehingga layar kunci hanya muncul bila aplikasi ditutup
///   TANPA logout.
/// - Tanpa sesi dan tanpa PIN → '/login' (login pertama kali).
/// - Tanpa sesi, pengguna terakhir ada tapi tanpa PIN → '/login'.
Future<String> resolveStartRoute({
  required bool loggedIn,
  required String? sessionUserId,
  PinStore? store,
}) async {
  final pinStore = store ?? PinStore();
  if (loggedIn && sessionUserId != null) {
    return (await pinStore.hasPin(sessionUserId)) ? '/pin-unlock' : '/home';
  }
  final lastId = await pinStore.lastUserId();
  if (lastId != null && await pinStore.hasPin(lastId)) return '/pin-unlock';
  return '/login';
}

/// Rute setelah "Keluar" (v1.3.0): sesi sudah dihapus oleh logout(),
/// jadi keputusan hanya dari pengguna terakhir + PIN-nya — sama seperti
/// buka aplikasi tanpa sesi. Pengguna ber-PIN → '/pin-unlock' (layar
/// kunci), tanpa PIN → '/login'. Dipakai handler "Keluar" di drawer
/// (home_screen.dart) dan Pengaturan (settings_screen.dart) — JANGAN
/// hardcode '/login' di sana, karena itu melewati layar kunci (bug yang
/// dilaporkan user 2026-12-10: setelah Keluar muncul form login padahal
/// PIN sudah diatur).
Future<String> resolveRouteAfterLogout({PinStore? store}) =>
    resolveStartRoute(loggedIn: false, sessionUserId: null, store: store);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _route;
  bool _mandatory = false;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final app = context.read<AppState>();
    await app.restoreSession();
    // v1.2.5: sinkronisasi Supabase otomatis saat aplikasi dibuka.
    // Fire-and-forget: tidak di-await (tidak menunda navigasi) dan
    // syncInBackground() tidak pernah throw.
    unawaited(SupabaseSync().syncInBackground());
    // v1.3.6: cek versi aplikasi terbaru di Supabase (spanduk + lencana
    // + notifikasi update; blokir wajib bila di bawah min_version).
    // Fire-and-forget + GAGAL LUNAK (tabel belum ada / offline / tanpa
    // sesi → tidak ada info update, aplikasi jalan seperti biasa).
    unawaited(app.checkForUpdate());
    // v1.3.4: pengingat laporan bulanan (minggu pertama bulan, sekali
    // sebulan). Fire-and-forget; bila notifikasi sistem terkirim, catat
    // juga ke tabel notifications dalam aplikasi.
    unawaited(LocalNotifications.maybeShowMonthlyReportReminder()
        .then((shown) async {
      if (!shown) return;
      try {
        final c = monthlyReminderContent(now: DateTime.now());
        await AppDb.instance.notify(c.title, c.body);
      } catch (_) {
        // Pencatatan dalam aplikasi gagal — notifikasi sistem sudah tampil.
      }
    }));
    final route = await resolveStartRoute(
      loggedIn: app.loggedIn,
      sessionUserId: app.user?.id,
    );
    if (!mounted) return;
    // v1.6.0: welcome menunggu ketukan tombol Bismillahirrohmanirrohim;
    // rute tujuan (layar kunci/login/home) ditentukan seperti sebelumnya.
    setState(() {
      _route = route;
      _mandatory = app.updateMandatory;
    });
  }

  void _enter() {
    if (_route == null) return;
    if (_mandatory) {
      Navigator.pushReplacementNamed(context, '/app-update', arguments: true);
      return;
    }
    Navigator.pushReplacementNamed(context, _route!);
  }

  @override
  Widget build(BuildContext context) =>
      WelcomeView(onEnter: _route == null ? null : _enter);
}

class WelcomeView extends StatelessWidget {
  final VoidCallback? onEnter;
  const WelcomeView({super.key, required this.onEnter});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFC9A227);
    const goldLight = Color(0xFFE8CF8A);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1F5C), Color(0xFF123A8F), Color(0xFF8A6D1F), Color(0xFFD9B45B)],
            stops: [0.0, 0.45, 0.82, 1.0],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: goldLight, width: 2),
                  ),
                  child: const YayasanLogo(size: 104),
                ),
                const SizedBox(height: 26),
                const Text(
                  'Selamat datang di DaFin',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15),
                ),
                const SizedBox(height: 10),
                const Text(
                  'titi, toto, tatak, tutuk.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontStyle: FontStyle.italic, color: goldLight, letterSpacing: 0.4),
                ),
                const Spacer(flex: 1),
                const SizedBox(
                  height: 150,
                  width: double.infinity,
                  child: CustomPaint(painter: _RisingChartPainter()),
                ),
                const Spacer(flex: 1),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: onEnter,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0A1F5C),
                      disabledBackgroundColor: Colors.white70,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      elevation: 0,
                    ),
                    child: onEnter == null
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: gold))
                        : const Text('Bismillahirrohmanirrohim', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'MRA Digital Solution',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF3A2E08), letterSpacing: 1.2),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ilustrasi grafik naik emas-navy (dekorasi welcome, bukan data).
class _RisingChartPainter extends CustomPainter {
  const _RisingChartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Batang grafik.
    final bars = [0.28, 0.42, 0.36, 0.58, 0.74, 0.96];
    final barW = w * 0.085;
    for (var i = 0; i < bars.length; i++) {
      final x = w * 0.10 + i * w * 0.145;
      final bh = h * bars[i];
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, h - bh, barW, bh),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFF8A6D1F), Color(0xFFE8CF8A)],
          ).createShader(rect.outerRect),
      );
    }
    // Garis tren naik + titik + panah.
    final pts = <Offset>[
      Offset(w * 0.06, h * 0.82),
      Offset(w * 0.24, h * 0.66),
      Offset(w * 0.40, h * 0.72),
      Offset(w * 0.58, h * 0.46),
      Offset(w * 0.76, h * 0.30),
      Offset(w * 0.94, h * 0.08),
    ];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1], cur = pts[i];
      final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      line.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    line.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(
      line,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    for (final p in pts) {
      canvas.drawCircle(p, 4.5, Paint()..color = const Color(0xFFE8CF8A));
      canvas.drawCircle(p, 4.5, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.6);
    }
    final tip = pts.last;
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 16, tip.dy + 2)
      ..lineTo(tip.dx - 3, tip.dy + 14)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
