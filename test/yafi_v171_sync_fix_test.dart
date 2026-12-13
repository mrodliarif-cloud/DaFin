import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/supabase_sync.dart';

void main() {
  test('v1.7.1 buka-tutup aplikasi tanpa perubahan: banner tidak tampil', () {
    final change = DateTime(2026, 12, 13, 10);
    final sync = DateTime(2026, 12, 13, 11);
    // Sinkron berhasil sesudah perubahan terakhir; buka aplikasi lagi
    // tanpa perubahan data baru → tidak ada pengingat.
    expect(shouldShowSyncBanner(lastChangeAt: change, lastSyncAt: sync),
        isFalse);
    expect(shouldShowSyncBanner(lastChangeAt: null, lastSyncAt: sync),
        isFalse);
  });

  test('v1.7.1 logout tidak menghapus sesi Supabase Auth', () {
    final src = File('lib/providers/app_state.dart').readAsStringSync();
    final logout = src.substring(src.indexOf('Future<void> logout()'));
    expect(logout.contains('clearSession'), isFalse);
    expect(logout.contains('clearCurrentUserId'), isFalse);
    expect(logout.contains('setCurrentUserId'), isTrue);
  });

  test('v1.7.1 perubahan lokal saja tidak memicu banner', () {
    final src = File('lib/data/database.dart').readAsStringSync();
    expect(src.contains("module NOT IN ('Profil','Pengaturan')"), isTrue);
  });
}
