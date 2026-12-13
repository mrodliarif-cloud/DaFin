import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayasan_finance/screens/splash_screen.dart';

void main() {
  testWidgets('welcome v1.6.0: motto, tombol Bismillah, branding',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: WelcomeView(onEnter: () => tapped = true),
    ));
    expect(find.text('Selamat datang di DaFin'), findsOneWidget);
    expect(find.text('titi, toto, tatak, tutuk.'), findsOneWidget);
    expect(find.text('Bismillahirrohmanirrohim'), findsOneWidget);
    expect(find.text('MRA Digital Solution'), findsOneWidget);
    await tester.tap(find.text('Bismillahirrohmanirrohim'));
    expect(tapped, isTrue);
  });
}
