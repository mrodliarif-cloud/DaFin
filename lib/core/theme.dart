import 'package:flutter/material.dart';

/// Design token DaFin v1.8.0 — varian C Ungu Audit (pilihan user
/// 2026-12-14): header ungu gradasi gelap #1B0F3B ke #6D28D9
/// bergelombang bertepi emas, aksen emas, badan terang ungu sangat muda.
/// Nama token lama (navy/primary) dipertahankan agar seluruh layar ikut
/// berubah tanpa mengubah logika.
class AppColors {
  static const purpleDeep = Color(0xFF1B0F3B);
  static const purple = Color(0xFF6D28D9);
  static const purpleMid = Color(0xFF4C1D95);
  static const gold = Color(0xFFC9A227);
  static const goldLight = Color(0xFFF2D57E);
  static const lavender = Color(0xFFEDE7FA);
  static const navy = Color(0xFF2A1454);
  static const navyDark = Color(0xFF1B0F3B);
  static const primary = Color(0xFF6D28D9);
  static const teal = Color(0xFF0E9F6E);
  static const green = Color(0xFF16A34A);
  static const lightGreen = Color(0xFF86EFAC);
  static const background = Color(0xFFF7F3FF);
  static const surface = Colors.white;
  static const ink = Color(0xFF1E1533);
  static const muted = Color(0xFF6F6785);
  static const border = Color(0xFFE9E2F7);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFDC2626);
}

class AppTheme {
  static ThemeData get light {
    const seed = AppColors.primary;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      primary: AppColors.primary,
      secondary: AppColors.gold,
      error: AppColors.error,
      surface: AppColors.surface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.purpleMid,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        // v1.2.1 — label floating WAJIB punya latar: tanpa backgroundColor,
        // garis border menembus teks label ("Nama lengkap", "Peran", dsb.
        // terlihat tertembus garis di dialog Ubah Administrator, 2026-12-10).
        // Latar putih = warna isi field; label duduk di atasnya.
        labelStyle: const TextStyle(color: AppColors.muted),
        floatingLabelStyle: const TextStyle(color: AppColors.primary, backgroundColor: Colors.white),
        hintStyle: const TextStyle(color: AppColors.muted),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.border)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.muted,
        type: BottomNavigationBarType.fixed,
        showUnselectedLabels: true,
      ),
    );
  }
}

/// Header ungu gradasi bergelombang bertepi emas (varian C).
class PurpleWaveHeader extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const PurpleWaveHeader({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 34)});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      ClipPath(
        clipper: _WaveClipper(),
        child: Container(
        width: double.infinity,
        padding: padding,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.purpleDeep, AppColors.purpleMid, AppColors.purple],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
          child: child,
        ),
      ),
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _WaveEdgePainter()))),
    ]);
  }
}

/// Tepi emas mengikuti gelombang header.
class _WaveEdgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height - 26)
      ..quadraticBezierTo(size.width * 0.30, size.height, size.width * 0.58, size.height - 18)
      ..quadraticBezierTo(size.width * 0.82, size.height - 32, size.width, size.height - 22);
    canvas.drawPath(path, Paint()..color = AppColors.gold..style = PaintingStyle.stroke..strokeWidth = 2.5);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// AppBar semua halaman: ungu gradasi gelap #1B0F3B ke #6D28D9,
/// bawah bergelombang bertepi emas (varian C, penegasan user 2026-12-14:
/// HARUS bergradasi dan bergelombang, bukan ungu datar/header lurus).
class WaveAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  const WaveAppBar({super.key, this.title, this.actions, this.automaticallyImplyLeading = true});
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 18);
  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: title,
      actions: actions,
      automaticallyImplyLeading: automaticallyImplyLeading,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: const _WaveShape(),
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.purpleDeep, AppColors.purpleMid, AppColors.purple],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
      ),
    );
  }
}

class _WaveShape extends ShapeBorder {
  const _WaveShape();
  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.only(bottom: 18);
  Path _path(Rect rect) => Path()
    ..lineTo(rect.left, rect.bottom - 18)
    ..quadraticBezierTo(rect.left + rect.width * 0.30, rect.bottom, rect.left + rect.width * 0.58, rect.bottom - 12)
    ..quadraticBezierTo(rect.left + rect.width * 0.82, rect.bottom - 22, rect.right, rect.bottom - 15)
    ..lineTo(rect.right, rect.top)
    ..close();
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final edge = Path()
      ..moveTo(rect.left, rect.bottom - 18)
      ..quadraticBezierTo(rect.left + rect.width * 0.30, rect.bottom, rect.left + rect.width * 0.58, rect.bottom - 12)
      ..quadraticBezierTo(rect.left + rect.width * 0.82, rect.bottom - 22, rect.right, rect.bottom - 15);
    canvas.drawPath(edge, Paint()..color = AppColors.gold..style = PaintingStyle.stroke..strokeWidth = 2.5);
  }
  @override
  ShapeBorder scale(double t) => this;
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final p = Path()
      ..lineTo(0, size.height - 26)
      ..quadraticBezierTo(size.width * 0.30, size.height, size.width * 0.58, size.height - 18)
      ..quadraticBezierTo(size.width * 0.82, size.height - 32, size.width, size.height - 22)
      ..lineTo(size.width, 0)
      ..close();
    return p;
  }
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Format Rupiah Indonesia: Rp 5.000.000 (tanpa desimal).
String formatRp(num value) {
  final n = value.round();
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}Rp ${buf.toString()}';
}

String formatTanggal(DateTime d) {
  const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  return '${d.day} ${bulan[d.month - 1]} ${d.year}';
}
