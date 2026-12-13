import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/supabase_sync.dart';

void main() {
  final t0 = DateTime(2026, 12, 13, 10);
  final t1 = DateTime(2026, 12, 13, 11);

  test('banner sinkronisasi v1.6.1', () {
    // Tidak ada perubahan → tidak tampil.
    expect(shouldShowSyncBanner(lastChangeAt: null, lastSyncAt: t1), isFalse);
    expect(shouldShowSyncBanner(lastChangeAt: null, lastSyncAt: null), isFalse);
    // Ada perubahan, belum pernah sinkron → tampil.
    expect(shouldShowSyncBanner(lastChangeAt: t1, lastSyncAt: null), isTrue);
    // Perubahan sesudah sinkron terakhir → tampil.
    expect(shouldShowSyncBanner(lastChangeAt: t1, lastSyncAt: t0), isTrue);
    // Sinkron sesudah perubahan terakhir → tidak tampil.
    expect(shouldShowSyncBanner(lastChangeAt: t0, lastSyncAt: t1), isFalse);
    expect(shouldShowSyncBanner(lastChangeAt: t1, lastSyncAt: t1), isFalse);
  });
}
