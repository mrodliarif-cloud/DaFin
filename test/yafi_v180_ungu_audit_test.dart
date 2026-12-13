import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/core/theme.dart';
import 'package:yayasan_finance/data/app_update.dart';

void main() {
  test('v1.8.0 versi aplikasi', () {
    expect(kAppVersion, '1.8.0');
    expect(File('pubspec.yaml').readAsStringSync().contains('version: 1.8.0+39'),
        isTrue);
  });

  test('v1.8.0 token warna varian C Ungu Audit', () {
    expect(AppColors.purpleDeep, const Color(0xFF1B0F3B));
    expect(AppColors.purple, const Color(0xFF6D28D9));
    expect(AppColors.primary, const Color(0xFF6D28D9));
    expect(AppColors.gold, const Color(0xFFC9A227));
    expect(AppColors.background, const Color(0xFFF7F3FF));
  });

  testWidgets('v1.8.0 header gelombang ungu tampil', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: PurpleWaveHeader(child: Text('Total Saldo'))),
    ));
    expect(find.text('Total Saldo'), findsOneWidget);
    expect(find.byType(ClipPath), findsWidgets);
  });

  testWidgets('v1.8.0 WaveAppBar gradasi bergelombang', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(appBar: WaveAppBar(title: Text('Transaksi'))),
    ));
    expect(find.text('Transaksi'), findsOneWidget);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.shape, isNotNull);
    expect(appBar.flexibleSpace, isA<Container>());
    final deco = (appBar.flexibleSpace! as Container).decoration! as BoxDecoration;
    expect(deco.gradient, isA<LinearGradient>());
  });

  test('v1.8.0 semua halaman memakai WaveAppBar', () {
    final dir = Directory('lib/screens');
    for (final f in dir.listSync().whereType<File>()) {
      final src = f.readAsStringSync();
      expect(RegExp(r'(?<![A-Za-z])AppBar\(').hasMatch(src), isFalse,
          reason: f.path);
    }
  });

  test('v1.8.0 tidak ada navy lama di layar utama', () {
    for (final f in [
      'lib/core/theme.dart',
      'lib/screens/home_screen.dart',
      'lib/screens/splash_screen.dart',
    ]) {
      final src = File(f).readAsStringSync();
      expect(src.contains('0xFF0B2E6B'), isFalse, reason: f);
      expect(src.contains('0xFF1E40AF'), isFalse, reason: f);
      expect(src.contains('0xFF123A8F'), isFalse, reason: f);
    }
    final home = File('lib/screens/home_screen.dart').readAsStringSync();
    expect(home.contains('PurpleWaveHeader'), isTrue);
    expect(home.contains('backgroundColor: AppColors.gold'), isTrue);
  });
}
