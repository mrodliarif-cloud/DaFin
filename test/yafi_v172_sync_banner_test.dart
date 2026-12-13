import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/supabase_sync.dart';

void main() {
  test('v1.7.2 restart aplikasi tanpa perubahan data: banner tidak tampil', () {
    // Sinkron berhasil pukul 11.00. Aplikasi ditutup, dibuka lagi
    // pukul 12.00 dan login tercatat di audit — itu BUKAN perubahan
    // data, jadi waktu perubahan terakhir tetap sebelum sinkron.
    final lastDataChange = DateTime(2026, 12, 13, 10);
    final lastSync = DateTime(2026, 12, 13, 11);
    expect(
        shouldShowSyncBanner(
            lastChangeAt: lastDataChange, lastSyncAt: lastSync),
        isFalse);
  });

  test('v1.7.2 audit login tidak terhitung perubahan data', () {
    final src = File('lib/data/database.dart').readAsStringSync();
    final fn = src.substring(src.indexOf('latestChangeAt()'));
    final query = fn.substring(fn.indexOf('rawQuery'), fn.indexOf(');'));
    // Daftar putih modul data tersinkron; Autentikasi tidak termasuk.
    expect(query.contains("module IN ('Transaksi'"), isTrue);
    expect(query.contains('Autentikasi'), isFalse);
    expect(query.contains('Sistem'), isFalse);
  });

  test('v1.7.2 perubahan data nyata sesudah sinkron: banner tampil', () {
    final lastSync = DateTime(2026, 12, 13, 11);
    final change = DateTime(2026, 12, 13, 12);
    expect(
        shouldShowSyncBanner(lastChangeAt: change, lastSyncAt: lastSync),
        isTrue);
    // Belum pernah sinkron + ada perubahan data: tampil sekali sampai
    // sinkron berhasil, sesudah itu timestamp tersimpan persisten.
    expect(shouldShowSyncBanner(lastChangeAt: change, lastSyncAt: null),
        isTrue);
    expect(shouldShowSyncBanner(lastChangeAt: null, lastSyncAt: null),
        isFalse);
  });
}
