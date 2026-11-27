import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:saku_mobile/app.dart';
import 'package:saku_mobile/services/app_prefs.dart';
import 'package:saku_mobile/state/app_scope.dart';
import 'package:saku_mobile/theme/app_colors.dart';
import 'package:saku_mobile/services/app_services.dart';
import 'package:saku_mobile/services/platform_services.dart';
import 'package:saku_mobile/screens/savings_screen.dart';
import 'package:saku_mobile/screens/settings_screen.dart';
import 'package:saku_mobile/screens/transactions_screen.dart';
import 'package:saku_mobile/screens/trip_nota_screen.dart';
import 'package:saku_mobile/widgets/common.dart';
import 'package:saku_mobile/widgets/label_widgets.dart';
import 'package:saku_mobile/widgets/saku_rows.dart';

import 'fake_server.dart';

class FakeDeviceAuth implements DeviceAuth {
  FakeDeviceAuth({this.hasil = true});
  bool hasil;
  int dipanggil = 0;

  @override
  Future<bool> didukung() async => true;

  @override
  Future<bool> autentikasi(String alasan) async {
    dipanggil++;
    return hasil;
  }
}

void main() {
  setUpAll(() {
    // No network in tests: fall back to the default font.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> login(WidgetTester tester, FakeServer server, {AppServices? services}) async {
    await tester.pumpWidget(SakuApp(api: server.api(), services: services));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ryn');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
  }

  testWidgets('Login leads to dashboard with live data', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    await login(tester, server);

    expect(find.text('Total saldo semua akun'), findsOneWidget);
    expect(find.text('Rp 6.389.500'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Gym Fit+'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Gym Fit+'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();
    final footer = find.text('Menampilkan 4 dari 4 transaksi');
    await tester.scrollUntilVisible(footer, 300, scrollable: find.descendant(of: find.byType(TransactionsScreen), matching: find.byType(Scrollable)).first);
    expect(footer, findsOneWidget);
  });

  testWidgets('Dashboard stat cards keep labels on one line', (tester) async {
    phoneSize(tester);
    await login(tester, FakeServer());
    final tops = [for (final l in ['Saldo awal', 'Masuk', 'Pengeluaran']) tester.getTopLeft(find.text(l)).dy];
    expect(tops.toSet().length, 1);
    final heights = [for (final l in ['Saldo awal', 'Masuk', 'Pengeluaran']) tester.getSize(find.text(l)).height];
    expect(heights.toSet().length, 1, reason: 'a wrapped label would be taller');
  });

  testWidgets('Long press a history row selects it without opening the form, then labels it', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    await login(tester, server);
    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();
    Finder riwayat(Finder f) => find.descendant(of: find.byType(TransactionsScreen), matching: f);

    expect(riwayat(find.text('Liburan Jogja')), findsOneWidget, reason: 'label badge on TR-2');

    await tester.longPress(riwayat(find.text('Kopi susu')));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaksi'), findsNothing, reason: 'long press must not open the form');
    expect(find.text('1 dipilih'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    final cek = tester.widget<Checkbox>(find.descendant(of: find.ancestor(of: riwayat(find.text('Kopi susu')), matching: find.byType(TransaksiRow)), matching: find.byType(Checkbox)));
    expect(cek.value, isTrue);

    // Tap toggles selection instead of opening the form.
    await tester.tap(riwayat(find.text('Proyek freelance')));
    await tester.pumpAndSettle();
    expect(find.text('2 dipilih'), findsOneWidget);
    expect(find.text('Edit transaksi'), findsNothing);

    await tester.tap(find.text('Beri label'));
    await tester.pumpAndSettle();
    expect(find.text('2 transaksi dipilih.'), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byType(BeriLabelSheet), matching: find.byType(TextField)), 'liburan JOGJA');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    final put = server.requests.lastWhere((r) => r.method == 'PUT' && r.url.path.endsWith('/transaksi/label'));
    expect(jsonDecode(put.body), {'ids': ['TR-1', 'TR-3'], 'label': 'liburan JOGJA'});
    expect(find.text('2 transaksi diberi label Liburan Jogja'), findsOneWidget, reason: 'label as saved by the server');
    expect(find.text('2 dipilih'), findsNothing, reason: 'select mode closed');
    expect(riwayat(find.text('Liburan Jogja')), findsNWidgets(3));

    // Filter by label: all periods + summary card; clearing goes back to the active period.
    await tester.ensureVisible(riwayat(find.text('Label')));
    await tester.pumpAndSettle();
    await tester.tap(riwayat(find.text('Label')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liburan Jogja').last);
    await tester.pumpAndSettle();
    final list = server.requests.lastWhere((r) => r.url.path.endsWith('/api/transaksi'));
    expect(list.url.queryParameters, containsPair('periodeId', 'semua'));
    expect(list.url.queryParameters, containsPair('label', 'Liburan Jogja'));
    expect(riwayat(find.text('Semua periode')), findsOneWidget);
    expect(riwayat(find.text('Transfer tidak dihitung.')), findsOneWidget);
    expect(riwayat(find.text('3 transaksi · 3 Nov 2026 – 5 Nov 2026')), findsOneWidget);
  });

  testWidgets('Setor sheet: "Semua saldo" fills the default account balance, then saves', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    await login(tester, server);
    await tester.scrollUntilVisible(find.text('Ditabung −100.000'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Ditabung −100.000'), findsOneWidget, reason: 'dashboard account card shows direct savings');

    await tester.tap(find.text('Tabungan').last);
    await tester.pumpAndSettle();
    Finder tabungan(Finder f) => find.descendant(of: find.byType(SavingsScreen), matching: f);
    expect(tabungan(find.text('Setor · Dana darurat')), findsOneWidget, reason: 'jenis simpan row');

    await tester.tap(tabungan(find.text('Setor sekarang')));
    await tester.pumpAndSettle();
    final sheet = find.byType(SetorSheet);
    expect(find.descendant(of: sheet, matching: find.text('BCA · Rp 2.943.500')), findsOneWidget, reason: 'first eligible account is the default');

    BusyButton tombol() => tester.widget<BusyButton>(find.descendant(of: sheet, matching: find.byType(BusyButton)));
    expect(tombol().onPressed, isNull, reason: 'empty nominal');
    final nominal = find.descendant(of: sheet, matching: find.byType(TextField)).first;
    await tester.enterText(nominal, '3000000');
    await tester.pumpAndSettle();
    expect(tombol().onPressed, isNull, reason: 'more than the balance');

    await tester.tap(find.text('Semua saldo'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(nominal).controller!.text, '2.943.500');
    expect(tombol().onPressed, isNotNull);

    await tester.tap(find.descendant(of: sheet, matching: find.byType(BusyButton)));
    await tester.pumpAndSettle();
    final post = server.requests.lastWhere((r) => r.method == 'POST' && r.url.path.endsWith('/tabungan/setor'));
    final body = jsonDecode(post.body) as Map<String, dynamic>;
    expect(body['akunId'], 'AK-bca');
    expect(body['nominal'], 2943500);
    expect(body.containsKey('keterangan'), isFalse, reason: 'empty keterangan uses the server default');
    expect(find.text('Disetor ke tabungan'), findsOneWidget);
    expect(find.byType(SetorSheet), findsNothing);
  });

  testWidgets('A Tabungan transaction opens the Tabungan tab, not the edit form', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    transaksiList.first['kodeSistem'] = 'SETOR_TABUNGAN';
    await login(tester, server);
    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();
    Finder riwayat(Finder f) => find.descendant(of: find.byType(TransactionsScreen), matching: f);
    expect(riwayat(find.byType(TabunganBadge)), findsOneWidget);

    await tester.tap(riwayat(find.text('Kopi susu')));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaksi'), findsNothing);
    expect(find.text('Setor sekarang').hitTestable(), findsOneWidget, reason: 'Tabungan tab is showing');

    // Deep link to the edit form: locked, with a way to the Tabungan menu.
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(Routes.editTransaction, arguments: 'TR-1');
    await tester.pumpAndSettle();
    expect(find.text('Transaksi setor tabungan hanya bisa diubah lewat menu Tabungan.'), findsOneWidget);
    await tester.tap(find.text('Buka Tabungan'));
    await tester.pumpAndSettle();
    expect(find.text('Buka Tabungan'), findsNothing);
    expect(find.text('Setor sekarang').hitTestable(), findsOneWidget);
  });

  testWidgets('Swipe left on a history row deletes it after confirmation', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    await login(tester, server);
    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();

    final row = find.descendant(of: find.byType(TransactionsScreen), matching: find.text('Bensin motor'));
    expect(row, findsOneWidget);
    await tester.drag(row, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(server.requests.any((r) => r.method == 'DELETE' && r.url.path.endsWith('/transaksi/TR-2')), isTrue);
    expect(find.descendant(of: find.byType(TransactionsScreen), matching: find.text('Bensin motor')), findsNothing);
  });

  testWidgets('Wrong password shows the server message', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(SakuApp(api: FakeServer().api()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ryn');
    await tester.enterText(find.byType(TextField).at(1), 'salah');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Username atau password salah.'), findsOneWidget);
  });

  for (final tema in [TemaApp.terang, TemaApp.gelap]) {
    testWidgets('Every screen builds without overflow (${tema.name})', (tester) async {
      phoneSize(tester);
      final server = FakeServer();
      await login(tester, server, services: AppServices.memori(prefs: MemoryPrefStore({'tema': tema.name})));
      expect(AppColors.isDark, tema == TemaApp.gelap);

      for (final tab in ['Anggaran', 'Tabungan', 'Riwayat', 'Beranda']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      for (final (route, args) in [
        (Routes.addTransaction, null),
        (Routes.editTransaction, 'TR-1'),
        (Routes.subscriptions, null),
        (Routes.closePeriod, null),
        (Routes.settings, null),
        (Routes.users, null),
        (Routes.statistics, null),
        (Routes.split, null),
        (Routes.splitBaru, null),
        (Routes.splitDetail, 'SP-1'),
        (Routes.splitUbah, 'SP-1'),
        (Routes.terimaQris, null),
        (Routes.qrisSettings, null),
        (Routes.trip, null),
        (Routes.tripBaru, null),
        (Routes.tripDetail, 'TP-1'),
        (Routes.tripUbah, 'TP-1'),
        (Routes.tripNota, const TripNotaArgs(tripId: 'TP-1')),
        (Routes.tripNota, const TripNotaArgs(tripId: 'TP-1', notaId: 'TN-1')),
      ]) {
        nav.pushNamed(route, arguments: args);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
        nav.pop();
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('Statistik shows spending per kelompok and switches to income', (tester) async {
    phoneSize(tester);
    await login(tester, FakeServer());
    final top = find.text('Pengeluaran terbesar');
    await tester.scrollUntilVisible(top, 300, scrollable: find.byType(Scrollable).first);
    expect(top, findsOneWidget);

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pushNamed(Routes.statistics);
    await tester.pumpAndSettle();
    expect(find.text('Rp 360.500'), findsOneWidget);
    expect(find.text('Transportasi'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('Pengeluaran per hari'), findsOneWidget);

    await tester.tap(find.text('Pemasukan'));
    await tester.pumpAndSettle();
    expect(find.text('Pemasukan lain'), findsOneWidget);
    expect(find.text('Pemasukan per hari'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('App lock covers a resumed session until the device unlocks it', (tester) async {
    phoneSize(tester);
    final server = FakeServer()..loggedIn = true;
    final auth = FakeDeviceAuth(hasil: false);
    final services = AppServices.memori(prefs: MemoryPrefStore({'kunci_aktif': true}), auth: auth);
    await tester.pumpWidget(SakuApp(api: server.api(token: 'jwt-abc'), services: services));
    await tester.pumpAndSettle();

    expect(find.text('Saku terkunci'), findsOneWidget);
    expect(auth.dipanggil, 1, reason: 'prompts automatically');

    auth.hasil = true;
    await tester.tap(find.text('Buka kunci'));
    await tester.pumpAndSettle();
    expect(find.text('Saku terkunci'), findsNothing);
    expect(find.text('Total saldo semua akun'), findsOneWidget);
  });

  testWidgets('App lock does not ask again right after typing the password', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    final auth = FakeDeviceAuth();
    await tester.pumpWidget(SakuApp(api: server.api(), services: AppServices.memori(prefs: MemoryPrefStore({'kunci_aktif': true}), auth: auth)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ryn');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Saku terkunci'), findsNothing);
    expect(auth.dipanggil, 0);
  });

  testWidgets('Turning on app lock in settings verifies the device first', (tester) async {
    phoneSize(tester);
    final prefs = MemoryPrefStore();
    final auth = FakeDeviceAuth();
    await tester.pumpWidget(SakuApp(api: FakeServer().api(), services: AppServices.memori(prefs: prefs, auth: auth)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ryn');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(Routes.settings);
    await tester.pumpAndSettle();
    final item = find.text('Kunci aplikasi');
    await tester.scrollUntilVisible(item, 200, scrollable: find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(auth.dipanggil, 1);
    expect(prefs.getBool('kunci_aktif'), isTrue);
  });

  testWidgets('Switching the theme repaints already-built screens', (tester) async {
    phoneSize(tester);
    final server = FakeServer();
    final services = AppServices.memori(prefs: MemoryPrefStore({'tema': 'terang'}));
    await login(tester, server, services: services);
    Color bg() => tester.widget<Material>(find.descendant(of: find.byType(Scaffold).first, matching: find.byType(Material)).first).color!;
    expect(AppColors.isDark, isFalse);
    final before = bg();

    final session = AppScope.read(tester.element(find.byType(Scaffold).first));
    await session.setTema(TemaApp.gelap);
    await tester.pumpAndSettle();
    expect(AppColors.isDark, isTrue);
    expect(bg(), isNot(before));
    expect(services.prefs.tema, TemaApp.gelap);
    expect(tester.takeException(), isNull);
  });
}
