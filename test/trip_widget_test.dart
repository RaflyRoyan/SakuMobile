import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saku_mobile/app.dart';
import 'package:saku_mobile/screens/trip_nota_screen.dart';
import 'package:saku_mobile/services/app_services.dart';
import 'package:saku_mobile/services/media_services.dart';

import 'fake_server.dart';

class _Media extends NoopMediaServices {
  final teks = <String>[];

  @override
  Future<void> bagikanGambar(Uint8List png, {required String namaFile, required String teks}) async {}

  @override
  Future<void> bagikanTeks(String teks) async => this.teks.add(teks);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeServer server;
  late _Media media;

  Future<NavigatorState> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    server = FakeServer();
    media = _Media();
    await tester.pumpWidget(
      SakuApp(
        api: server.api(),
        services: AppServices.memori(media: media),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ryn');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    return tester.state<NavigatorState>(find.byType(Navigator).first);
  }

  Future<void> bukaDetail(WidgetTester tester) async {
    final nav = await start(tester);
    nav.pushNamed(Routes.tripDetail, arguments: 'TP-1');
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> lastBody(String method, String path) =>
      jsonDecode(server.requests.lastWhere((r) => r.method == method && r.url.path.endsWith(path)).body) as Map<String, dynamic>;

  Finder tombol(String label) => find.widgetWithText(TextButton, label);

  testWidgets('Daftar trip shows transfer / impas badges', (tester) async {
    final nav = await start(tester);
    nav.pushNamed(Routes.trip);
    await tester.pumpAndSettle();
    expect(find.text('Liburan ke Malang'), findsOneWidget);
    expect(find.text('4 transfer'), findsOneWidget);
    expect(find.text('Impas'), findsOneWidget);
    expect(find.text('15 Nov · 5 orang · 3 nota · Rp 260.000'), findsOneWidget);
  });

  testWidgets('Detail Trip shows saran transfer with names and amounts', (tester) async {
    await bukaDetail(tester);
    expect(find.text('Andi → Saya (kamu)'), findsOneWidget);
    expect(find.text('Rp 67.500'), findsOneWidget);
    expect(find.text('Budi → Saya (kamu)'), findsOneWidget);
    expect(find.text('Rp 32.500'), findsOneWidget);
    expect(find.text('Najib → Saya (kamu)'), findsOneWidget);
    expect(find.text('Rp 10.000'), findsOneWidget);
    expect(find.text('Najib → Ria'), findsOneWidget);
    expect(find.text('Rp 2.500'), findsOneWidget);
    expect(tombol('Lunas'), findsNWidgets(4));
  });

  testWidgets('Lunas posts the saran and disables buttons while running', (tester) async {
    await bukaDetail(tester);
    final tahan = Completer<void>();
    server.tahanBayar = tahan.future;

    await tester.tap(tombol('Lunas').first);
    await tester.pump();

    final body = lastBody('POST', '/trip/TP-1/bayar');
    expect(body['dariId'], 'TE-4');
    expect(body['keId'], 'TE-1');
    expect(body['nominal'], 67500);
    // Tapped row shows a spinner; every other Lunas button is disabled.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tombol('Lunas'), findsNWidgets(3));
    for (final b in tester.widgetList<TextButton>(tombol('Lunas'))) {
      expect(b.onPressed, isNull);
    }
    await tester.tap(tombol('Lunas').first, warnIfMissed: false);
    await tester.pump();
    expect(server.requests.where((r) => r.method == 'POST' && r.url.path.endsWith('/bayar')), hasLength(1));

    tahan.complete();
    await tester.pumpAndSettle();
    expect(tombol('Lunas'), findsNWidgets(3));
    for (final b in tester.widgetList<TextButton>(tombol('Lunas'))) {
      expect(b.onPressed, isNotNull);
    }
    expect(find.text('Budi → Saya (kamu)'), findsOneWidget);
    final scroll = find.byType(Scrollable).first;
    // Per orang: Andi now "impas".
    await tester.scrollUntilVisible(find.text('impas'), 200, scrollable: scroll);
    expect(find.text('impas'), findsOneWidget);
    // Sudah lunas: Andi → Saya with Batal.
    await tester.scrollUntilVisible(tombol('Batal'), 200, scrollable: scroll);
    expect(find.text('Andi → Saya (kamu)'), findsOneWidget);
    expect(find.text('Rp 67.500 · 15 Nov'), findsOneWidget);
  });

  testWidgets('Bagikan shares the WhatsApp summary', (tester) async {
    await bukaDetail(tester);
    await tester.tap(find.text('Bagikan'));
    await tester.pumpAndSettle();
    expect(media.teks.single, startsWith('*Liburan ke Malang*\nTotal Rp 260.000 · 5 orang'));
    expect(media.teks.single, contains('• Andi → Saya: Rp 67.500'));
  });

  testWidgets('Nota paid by a friend hides akun/kategori and does not send them', (tester) async {
    final nav = await start(tester);
    nav.pushNamed(Routes.tripNota, arguments: const TripNotaArgs(tripId: 'TP-1'));
    await tester.pumpAndSettle();

    expect(find.text('Dibayar dari'), findsOneWidget); // default pembayar = saya
    await tester.tap(find.widgetWithText(ChoiceChip, 'Najib'));
    await tester.pumpAndSettle();
    expect(find.text('Dibayar dari'), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Mis. Villa, Makan malam'), 'Bensin');
    await tester.enterText(find.widgetWithText(TextField, 'Nama item 1'), 'Bensin');
    await tester.enterText(find.widgetWithText(TextField, 'Harga total'), '50000');
    await tester.pumpAndSettle();
    // Preview: 5 orang, sisa pembulatan nol.
    await tester.scrollUntilVisible(find.text('Bagian Budi'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Bagian Najib'), findsOneWidget);
    expect(find.text('Rp 10.000'), findsNWidgets(5));

    await tester.ensureVisible(find.text('Simpan nota'));
    await tester.tap(find.text('Simpan nota'));
    await tester.pumpAndSettle();
    final body = lastBody('POST', '/trip/TP-1/nota');
    expect(body['pembayarId'], 'TE-2');
    expect(body.containsKey('akunId'), isFalse);
    expect(body.containsKey('kategoriId'), isFalse);
    expect(body['items'], [
      {
        'nama': 'Bensin',
        'qty': 1,
        'harga': 50000,
        'peserta': ['TE-1', 'TE-2', 'TE-3', 'TE-4', 'TE-5'],
      },
    ]);
  });

  testWidgets('Nota paid by saya sends the trip akun and kategori', (tester) async {
    final nav = await start(tester);
    nav.pushNamed(
      Routes.tripNota,
      arguments: const TripNotaArgs(tripId: 'TP-1', notaId: 'TN-1'),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan nota'));
    await tester.tap(find.text('Simpan nota'));
    await tester.pumpAndSettle();
    final body = lastBody('PUT', '/trip/TP-1/nota/TN-1');
    expect(body['pembayarId'], 'TE-1');
    expect(body['akunId'], 'AK-bca');
    expect(body['kategoriId'], 'KT-kopi');
  });
}
