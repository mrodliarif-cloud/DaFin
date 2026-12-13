import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/core/theme.dart';
import 'package:yayasan_finance/data/app_update.dart';

void main() {
  test('v1.8.1 versi aplikasi', () {
    expect(kAppVersion, '1.8.1');
    expect(File('pubspec.yaml').readAsStringSync().contains('version: 1.8.1+40'),
        isTrue);
  });

  test('v1.8.1 token warna kembali navy-emas', () {
    expect(AppColors.navyDeep, const Color(0xFF0A1F44));
    expect(AppColors.blue, const Color(0xFF123B8F));
    expect(AppColors.primary, const Color(0xFF123B8F));
    expect(AppColors.navy, const Color(0xFF0A1F44));
    expect(AppColors.gold, const Color(0xFFC9A227));
    expect(AppColors.background, const Color(0xFFF6F7F9));
  });

  testWidgets('v1.8.1 header gelombang navy tampil', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: WaveHeader(child: Text('Total Saldo'))),
    ));
    expect(find.text('Total Saldo'), findsOneWidget);
    expect(find.byType(ClipPath), findsWidgets);
  });

  testWidgets('v1.8.1 WaveAppBar gradasi bergelombang', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(appBar: WaveAppBar(title: Text('Transaksi'))),
    ));
    expect(find.text('Transaksi'), findsOneWidget);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.shape, isNotNull);
    expect(appBar.flexibleSpace, isA<Container>());
    final deco = (appBar.flexibleSpace! as Container).decoration! as BoxDecoration;
    expect(deco.gradient, isA<LinearGradient>());
    final gradient = deco.gradient! as LinearGradient;
    expect(gradient.colors.first, AppColors.navyDeep);
    expect(gradient.colors.last, AppColors.blue);
  });

  test('v1.8.1 semua halaman memakai WaveAppBar', () {
    final dir = Directory('lib/screens');
    for (final f in dir.listSync().whereType<File>()) {
      final src = f.readAsStringSync();
      expect(RegExp(r'(?<![A-Za-z])AppBar\(').hasMatch(src), isFalse,
          reason: f.path);
    }
  });

  test('v1.8.1 tidak ada ungu varian C tersisa', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      for (final hex in ['0xFF1B0F3B', '0xFF6D28D9', '0xFF4C1D95', '0xFF8B5CF6']) {
        expect(src.contains(hex), isFalse, reason: '${f.path} $hex');
      }
      expect(src.contains('PdfColors.purple'), isFalse, reason: f.path);
    }
    final home = File('lib/screens/home_screen.dart').readAsStringSync();
    expect(home.contains('WaveHeader'), isTrue);
    // Full-bleed: header Beranda tanpa margin card dan tanpa celah atas.
    expect(home.contains('EdgeInsets.fromLTRB(16, 12, 16, 0)'), isFalse);
    expect(home.contains('top: false'), isTrue);
    expect(home.contains('MediaQuery.of(context).padding.top + 16'), isTrue);
    expect(home.contains('backgroundColor: AppColors.gold'), isTrue);
  });
}
