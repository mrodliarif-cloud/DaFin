import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/core/theme.dart';
import 'package:yayasan_finance/data/app_update.dart';

void main() {
  test('v1.8.2 versi aplikasi', () {
    expect(kAppVersion, '1.8.2');
    expect(File('pubspec.yaml').readAsStringSync().contains('version: 1.8.2+41'),
        isTrue);
  });

  test('v1.8.2 token warna kembali desain v1.7.2', () {
    expect(AppColors.navy, const Color(0xFF0B2E6B));
    expect(AppColors.navyDark, const Color(0xFF082452));
    expect(AppColors.primary, const Color(0xFF1E40AF));
    expect(AppColors.background, const Color(0xFFF4F6FA));
  });

  test('v1.8.2 tidak ada header gelombang tersisa', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      expect(src.contains('WaveAppBar'), isFalse, reason: f.path);
      expect(src.contains('WaveHeader'), isFalse, reason: f.path);
      for (final hex in ['0xFF1B0F3B', '0xFF6D28D9', '0xFF4C1D95']) {
        expect(src.contains(hex), isFalse, reason: '${f.path} $hex');
      }
    }
  });

  test('v1.8.2 Beranda card terpisah seperti v1.7.2', () {
    final home = File('lib/screens/home_screen.dart').readAsStringSync();
    expect(home.contains('Assalamualaikum,'), isTrue);
    expect(home.contains('Total Saldo'), isTrue);
    expect(home.contains("_sumCard(context, 'Pemasukan'"), isTrue);
    expect(home.contains("_sumCard(context, 'Pengeluaran'"), isTrue);
  });
}
