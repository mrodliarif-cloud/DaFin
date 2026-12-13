import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/data/app_update.dart';

/// Test dasar proyek. File ini SENGAJA ada: langkah CI menjalankan
/// `flutter create --platforms=android .` sebelum `flutter test`, dan
/// bila test/widget_test.dart tidak ada, flutter create membuat test
/// counter bawaan Flutter yang pasti gagal di aplikasi ini
/// (Actions run #1 di repo baru: 374 passed, 1 failed).
void main() {
  test('versi aplikasi terisi', () {
    expect(kAppVersion, isNotEmpty);
  });
}
