import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api/api_client.dart';
import 'api/saku_api.dart';
import 'screens/add_transaction_screen.dart';
import 'screens/close_period_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/qris_settings_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/split_detail_screen.dart';
import 'screens/split_form_screen.dart';
import 'screens/split_list_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/subscriptions_screen.dart';
import 'screens/terima_qris_screen.dart';
import 'screens/trip_detail_screen.dart';
import 'screens/trip_form_screen.dart';
import 'screens/trip_list_screen.dart';
import 'screens/trip_nota_screen.dart';
import 'screens/users_screen.dart';
import 'services/app_prefs.dart';
import 'services/app_services.dart';
import 'services/platform_services.dart';
import 'state/app_scope.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/app_lock.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const home = '/';
  static const addTransaction = '/transaksi/tambah';
  static const editTransaction = '/transaksi/edit';
  static const subscriptions = '/langganan';
  static const closePeriod = '/periode/baru';
  static const settings = '/pengaturan';
  static const users = '/pengguna';
  static const statistics = '/statistik';
  static const split = '/split';
  static const splitBaru = '/split/baru';
  static const splitDetail = '/split/detail';
  static const splitUbah = '/split/ubah';
  static const trip = '/trip';
  static const tripBaru = '/trip/baru';
  static const tripDetail = '/trip/detail';
  static const tripUbah = '/trip/ubah';
  static const tripNota = '/trip/nota';
  static const terimaQris = '/qris';
  static const qrisSettings = '/pengaturan/qris';
}

class SakuApp extends StatefulWidget {
  const SakuApp({super.key, this.api, this.services});

  /// Injected in tests; defaults to the real API.
  final SakuApi? api;

  /// Device services (prefs, notifications, app lock). Defaults to in-memory
  /// no-op services, which is what tests want; `main()` passes the real ones.
  final AppServices? services;

  @override
  State<SakuApp> createState() => _SakuAppState();
}

class _SakuAppState extends State<SakuApp> with WidgetsBindingObserver {
  final _navKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final SessionController _session;

  @override
  void initState() {
    super.initState();
    final api = widget.api ?? SakuApi(ApiClient());
    _session = SessionController(api, widget.services ?? AppServices.memori());
    api.client.onUnauthorized = _onExpired;
    WidgetsBinding.instance.addObserver(this);
    _session.tema.addListener(_applyTema);
    _usePalette();
    _session.services.pengingat.init(onTap: _onNotifTap);
  }

  void _onExpired() {
    if (_session.user == null) return;
    _session.expire();
    _navKey.currentState?.pushNamedAndRemoveUntil(Routes.login, (_) => false);
    _messengerKey.currentState?.showSnackBar(SnackBar(
      content: const Text('Sesi berakhir, silakan login ulang.'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.danger,
    ));
  }

  void _onNotifTap(String? payload) {
    if (payload != payloadLangganan) return;
    // Cold start: the session is restored by the splash first; open after it.
    void open() => _navKey.currentState?.pushNamed(Routes.subscriptions);
    if (_session.user != null) {
      open();
    } else {
      void wait() {
        if (_session.user == null) return;
        _session.removeListener(wait);
        WidgetsBinding.instance.addPostFrameCallback((_) => open());
      }
      _session.addListener(wait);
    }
  }

  Future<void> _logoutFromLock() async {
    await _session.logout();
    _navKey.currentState?.pushNamedAndRemoveUntil(Routes.login, (_) => false);
  }

  /// Picks the palette for the theme setting; true when it changed.
  bool _usePalette() {
    final dark = switch (_session.tema.value) {
      TemaApp.terang => false,
      TemaApp.gelap => true,
      TemaApp.sistem => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
    };
    final p = dark ? SakuPalette.dark : SakuPalette.light;
    if (identical(p, AppColors.palette)) return false;
    AppColors.use(p);
    return true;
  }

  /// Colours are read from [AppColors] in build methods (many in const-free
  /// widgets that would not rebuild on their own), so rebuild every element.
  void _applyTema() {
    if (!_usePalette() || !mounted) return;
    setState(() {});
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }
    (context as Element).visitChildren(rebuild);
  }

  @override
  void didChangePlatformBrightness() => _applyTema();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.tema.removeListener(_applyTema);
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      session: _session,
      child: MaterialApp(
        title: 'Saku',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        themeAnimationDuration: Duration.zero,
        navigatorKey: _navKey,
        scaffoldMessengerKey: _messengerKey,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlay,
          child: AppLock(session: _session, onLogout: _logoutFromLock, child: child!),
        ),
        initialRoute: Routes.splash,
        routes: {
          Routes.splash: (_) => const SplashScreen(),
          Routes.login: (_) => const LoginScreen(),
          Routes.home: (_) => const HomeShell(),
          Routes.addTransaction: (_) => const AddTransactionScreen(),
          Routes.subscriptions: (_) => const SubscriptionsScreen(),
          Routes.closePeriod: (_) => const ClosePeriodScreen(),
          Routes.settings: (_) => const SettingsScreen(),
          Routes.users: (_) => const UsersScreen(),
          Routes.statistics: (_) => const StatisticsScreen(),
          Routes.split: (_) => const SplitListScreen(),
          Routes.splitBaru: (_) => const SplitFormScreen(),
          Routes.trip: (_) => const TripListScreen(),
          Routes.tripBaru: (_) => const TripFormScreen(),
          Routes.terimaQris: (_) => const TerimaQrisScreen(),
          Routes.qrisSettings: (_) => const QrisSettingsScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == Routes.editTransaction) {
            final id = settings.arguments as String;
            return MaterialPageRoute(builder: (_) => AddTransactionScreen(editId: id), settings: settings);
          }
          if (settings.name == Routes.splitDetail) {
            return MaterialPageRoute(builder: (_) => SplitDetailScreen(id: settings.arguments as String), settings: settings);
          }
          if (settings.name == Routes.splitUbah) {
            return MaterialPageRoute(builder: (_) => SplitFormScreen(editId: settings.arguments as String), settings: settings);
          }
          if (settings.name == Routes.tripDetail) {
            return MaterialPageRoute(builder: (_) => TripDetailScreen(id: settings.arguments as String), settings: settings);
          }
          if (settings.name == Routes.tripUbah) {
            return MaterialPageRoute(builder: (_) => TripFormScreen(editId: settings.arguments as String), settings: settings);
          }
          if (settings.name == Routes.tripNota) {
            return MaterialPageRoute(builder: (_) => TripNotaScreen(args: settings.arguments as TripNotaArgs), settings: settings);
          }
          return null;
        },
      ),
    );
  }
}
