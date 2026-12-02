// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:birdfly2/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('Aplikasi menampilkan navigasi utama', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const BirdFlyApp());
    await tester.pump();

    expect(find.byType(BottomAppBar), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Katalog'), findsOneWidget);
    expect(find.text('Observasi'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });
}
