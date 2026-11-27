import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import 'budget_screen.dart';
import 'dashboard_screen.dart';
import 'savings_screen.dart';
import 'transactions_screen.dart';

/// Tab indices for the bottom navigation.
abstract final class HomeTab {
  static const beranda = 0;
  static const riwayat = 1;
  static const anggaran = 2;
  static const tabungan = 3;
}

/// Opens the Tabungan tab from anywhere: closes routes above the top-most home
/// route (not `isFirst`: `initialRoute` also stacks a `/` route under splash).
void bukaTabungan(BuildContext context) {
  final session = context.session;
  Navigator.of(context).popUntil(ModalRoute.withName(Routes.home));
  session.bukaTab(HomeTab.tabungan);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = HomeTab.beranda;

  void _select(int i) => setState(() => _index = i);

  ValueNotifier<int?>? _diminta;

  void _onDiminta() {
    final t = _diminta?.value;
    if (t != null && mounted) _select(t);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.read(context).tabDiminta;
    if (d != _diminta) {
      _diminta?.removeListener(_onDiminta);
      _diminta = d..addListener(_onDiminta);
    }
  }

  @override
  void dispose() {
    _diminta?.removeListener(_onDiminta);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: [
            DashboardScreen(onSelectTab: _select),
            const TransactionsScreen(),
            const BudgetScreen(),
            const SavingsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNav(index: _index, onSelect: _select),
    );
  }
}

/// Floating glass bar: label under each icon, a blue pill behind the active
/// icon and a round "tambah" button in the middle.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget item(int i, IconData icon, IconData activeIcon, String label) {
      final on = index == i;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          label: label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: () => onSelect(i),
            radius: 34,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  width: 48,
                  height: 30,
                  decoration: BoxDecoration(color: on ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(15)),
                  child: Icon(on ? activeIcon : icon, size: 21, color: on ? AppColors.onPrimary : AppColors.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                  style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? AppColors.ink : AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final fabBg = AppColors.ink;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: 76,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: AppColors.navBar,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  item(HomeTab.beranda, Icons.home_outlined, Icons.home_rounded, 'Beranda'),
                  item(HomeTab.riwayat, Icons.format_list_bulleted_rounded, Icons.format_list_bulleted_rounded, 'Riwayat'),
                  Expanded(
                    child: Center(
                      child: Tooltip(
                        message: 'Tambah transaksi',
                        child: Material(
                          color: fabBg,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(context).pushNamed(Routes.addTransaction),
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: Icon(Icons.add_rounded, size: 28, color: AppColors.background, semanticLabel: 'Tambah transaksi'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  item(HomeTab.anggaran, Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, 'Anggaran'),
                  item(HomeTab.tabungan, Icons.savings_outlined, Icons.savings_rounded, 'Tabungan'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
