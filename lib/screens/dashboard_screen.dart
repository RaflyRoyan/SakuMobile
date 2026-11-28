import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app.dart';
import '../split/tagihan_qris.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/saku_rows.dart';
import 'home_shell.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    return AsyncView<(Dashboard, List<SplitRingkas>, List<TagihanQris>)>(
      load: () async {
        final api = context.api;
        // Split & QRIS lists are optional on Beranda: never fail the dashboard for them.
        final split = api.split().catchError((_) => <SplitRingkas>[]);
        final qris = api.tagihanQris().catchError((_) => <TagihanQris>[]);
        return (await api.dashboard(), await split, await qris);
      },
      builder: (context, data, _) {
        final (d, splits, tagihan) = data;
        final qrisMenunggu = tagihan.where((t) => !t.lunas).toList();
        final belum = splits.where((s) => s.belumLunas.jumlah > 0).toList();
        final nav = Navigator.of(context);
        final r = d.ringkasan;
        final anggaran = (d.anggaran?.kelompok ?? []).where((k) => k.anggaran != null).take(3).toList();
        return DefaultTextStyle.merge(
          style: const TextStyle(fontFeatures: AppTheme.tabular),
          child: Stack(children: [
            const Positioned(top: -140, left: -120, child: GlowBlob(size: 440)),
            ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 20, 20, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              _Header(adaPengingat: d.pengingat.isNotEmpty, onBell: () => nav.pushNamed(Routes.subscriptions), onAvatar: () => nav.pushNamed(Routes.settings)),
              const SizedBox(height: 20),
              if (r == null)
                EmptyState(
                  icon: Icons.event_available_rounded,
                  title: 'Belum ada periode',
                  message: 'Mulai periode pertama dan isi saldo awal tiap akun (gaji masuk di sini).',
                  action: 'Mulai periode pertama',
                  onAction: () => nav.pushNamed(Routes.closePeriod),
                )
              else ...[
                _BalanceHero(r: r, onCloseBook: () => nav.pushNamed(Routes.closePeriod)),
                const SizedBox(height: 16),
                _Shortcuts(actions: [
                  (Icons.qr_code_2_rounded, 'Terima QRIS', () => nav.pushNamed(Routes.terimaQris)),
                  (Icons.call_split_rounded, 'Split Bill', () => nav.pushNamed(Routes.split)),
                  (Icons.luggage_outlined, 'Trip', () => nav.pushNamed(Routes.trip)),
                  (Icons.donut_large_rounded, 'Statistik', () => nav.pushNamed(Routes.statistics)),
                  (Icons.event_repeat_rounded, 'Langganan', () => nav.pushNamed(Routes.subscriptions)),
                ]),
              ],
              if (belum.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SplitBelumCard(
                  orang: belum.fold<int>(0, (n, s) => n + s.belumLunas.jumlah),
                  nominal: belum.fold<int>(0, (n, s) => n + s.belumLunas.nominal),
                  onTap: () => nav.pushNamed(Routes.split),
                ),
              ],
              if (qrisMenunggu.isNotEmpty) ...[
                SizedBox(height: belum.isNotEmpty ? 10 : 16),
                _TagihanQrisCard(
                  jumlah: qrisMenunggu.length,
                  nominal: totalMenunggu(qrisMenunggu),
                  onTap: () => nav.pushNamed(Routes.terimaQris),
                ),
              ],
              if (d.pengingat.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader('Pengingat langganan', action: 'Semua', onAction: () => nav.pushNamed(Routes.subscriptions)),
                SakuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: DividedColumn(children: [
                    for (final p in d.pengingat.take(3)) _ReminderRow(p: p, onPay: () => nav.pushNamed(Routes.subscriptions)),
                  ]),
                ),
              ],
              if (r != null) ...[
                const SizedBox(height: 24),
                SectionHeader('Akun', action: 'Atur', onAction: () => nav.pushNamed(Routes.settings)),
                _AccountGrid(akun: r.perAkun),
              ],
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _TabunganCard(total: d.totalTabungan, onTap: () => onSelectTab(HomeTab.tabungan))),
                  const SizedBox(width: 12),
                  Expanded(child: _AnggaranTile(a: d.anggaran, onTap: () => onSelectTab(HomeTab.anggaran))),
                ]),
              ),
              if (anggaran.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader('Anggaran', action: 'Detail', onAction: () => onSelectTab(HomeTab.anggaran)),
                SakuCard(
                  child: Column(children: [
                    for (final (i, k) in anggaran.indexed) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _BudgetLine(k: k),
                    ],
                  ]),
                ),
              ],
              if (r != null) ...[
                const SizedBox(height: 24),
                SectionHeader('Pengeluaran terbesar', action: 'Statistik', onAction: () => nav.pushNamed(Routes.statistics)),
                _TopSpending(r: r, onTap: () => nav.pushNamed(Routes.statistics)),
              ],
              const SizedBox(height: 24),
              SectionHeader('Transaksi terakhir', action: 'Lihat semua', onAction: () => onSelectTab(HomeTab.riwayat)),
              if (d.transaksiTerakhir.isEmpty)
                SakuCard(child: Text('Belum ada transaksi.', style: TextStyle(color: AppColors.muted)))
              else
                SakuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: DividedColumn(children: [for (final t in d.transaksiTerakhir) TransaksiRow(tx: t, showDate: true)]),
                ),
            ],
          ),
          ]),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.adaPengingat, required this.onBell, required this.onAvatar});

  final bool adaPengingat;
  final VoidCallback onBell;
  final VoidCallback onAvatar;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(salam(), style: TextStyle(fontSize: 13, color: AppColors.muted)),
              const SizedBox(height: 2),
              Text(user?.nama ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.num(fontSize: 24, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        Stack(clipBehavior: Clip.none, children: [
          RoundIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: adaPengingat ? 'Pengingat langganan, ada yang baru' : 'Langganan',
            onPressed: onBell,
          ),
          if (adaPengingat)
            Positioned(
              top: 10,
              right: 11,
              child: IgnorePointer(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.out, shape: BoxShape.circle))),
            ),
        ]),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Pengaturan',
          child: Material(
            color: AppColors.primary,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onAvatar,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(child: Text(user?.inisial ?? '', style: AppTheme.num(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.onPrimary))),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BalanceHero extends StatelessWidget {
  const _BalanceHero({required this.r, required this.onCloseBook});

  final Ringkasan r;
  final VoidCallback onCloseBook;

  @override
  Widget build(BuildContext context) {
    // Money available this period = opening balances + income.
    final dana = r.totalSaldoAwal + r.totalMasuk;
    final persen = dana > 0 ? (r.totalPengeluaran * 100 / dana).round() : 0;
    Widget stat(String label, String value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Single line, shrinks instead of wrapping so all three cards stay aligned.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(label, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, color: AppColors.mintText)),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: AppTheme.num(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
                ),
              ],
            ),
          ),
        );

    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${r.periode.nama} · sejak ${tglPendek(r.periode.tanggalMulai)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextLink('Tutup buku', onTap: onCloseBook, fontSize: 12, color: Colors.white),
            ],
          ),
          const SizedBox(height: 18),
          Text('Total saldo semua akun', style: TextStyle(fontSize: 13, color: AppColors.mintText)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(rupiah(r.totalSaldoAkhir), style: AppTheme.num(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          if (dana > 0) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (r.totalPengeluaran / dana).clamp(0, 1),
                minHeight: 6,
                color: persen >= 90 ? AppColors.peachBright : Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
              ),
            ),
            const SizedBox(height: 6),
            Text('Terpakai $persen% dari dana periode ini', style: TextStyle(fontSize: 12, color: AppColors.mintText)),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              stat('Saldo awal', thousands(r.totalSaldoAwal), Colors.white),
              const SizedBox(width: 8),
              stat('Masuk', signed(r.totalMasuk), AppColors.mintBright),
              const SizedBox(width: 8),
              stat('Pengeluaran', signed(-r.totalPengeluaran), AppColors.peachBright),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountGrid extends StatelessWidget {
  const _AccountGrid({required this.akun});

  final List<RingkasanAkun> akun;

  @override
  Widget build(BuildContext context) {
    if (akun.isEmpty) {
      return SakuCard(child: Text('Belum ada akun. Pilih akun di Pengaturan.', style: TextStyle(color: AppColors.muted)));
    }
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final a in akun)
            SizedBox(
              width: w,
              child: SakuCard(
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      AkunBadge(a.nama),
                      const SizedBox(width: 8),
                      Text(jenisAkunLabel(a.jenis), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ]),
                    const SizedBox(height: 12),
                    Text(a.nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkSoft)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rupiah(a.saldoAkhir),
                        style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w600, color: a.saldoAkhir < 0 ? AppColors.out : AppColors.ink),
                      ),
                    ),
                    if (a.ditabung > 0) ...[
                      const SizedBox(height: 2),
                      Text('Ditabung ${signed(-a.ditabung)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accent)),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Status label/colours for a reminder.
(String, Color, Color, IconData) pengingatGaya(Pengingat p) => switch (p.status) {
      'terlambat' => ('Terlambat ${-p.sisaHari} hari · ${tglPendek(p.jatuhTempo)}', AppColors.out, AppColors.outBg, Icons.warning_amber_rounded),
      'hari_ini' => ('Jatuh tempo hari ini', AppColors.warnStrong, AppColors.warnBg, Icons.calendar_today_outlined),
      _ => ('${p.sisaHari} hari lagi · ${tglPendek(p.jatuhTempo)}', AppColors.muted, AppColors.track, Icons.repeat_rounded),
    };

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.p, required this.onPay});

  final Pengingat p;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final (note, fg, bg, icon) = pengingatGaya(p);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          IconTile(icon: icon, bg: bg, fg: p.status == 'akan_datang' ? AppColors.inkSoft : fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.berulang.nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(note, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(rupiah(p.berulang.nominal), style: AppTheme.num(fontSize: 15, fontWeight: FontWeight.w600)),
              TextLink('Bayar', onTap: onPay, fontSize: 12),
            ],
          ),
        ],
      ),
    );
  }
}

class _BudgetLine extends StatelessWidget {
  const _BudgetLine({required this.k});

  final PosAnggaran k;

  @override
  Widget build(BuildContext context) {
    final over = k.status == StatusAnggaran.lewat;
    final limit = k.anggaran ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(k.nama, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
            Text(
              over ? 'Lewat ${rupiah(k.terpakai - limit)}' : '${k.persen ?? 0}%',
              style: TextStyle(fontSize: 13, fontWeight: over ? FontWeight.w700 : FontWeight.w600, color: over ? AppColors.out : AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ProgressBar(value: limit == 0 ? 0 : k.terpakai / limit, color: k.status == null ? AppColors.primary : budgetColor(k.status!)),
        const SizedBox(height: 4),
        Text('${rupiah(k.terpakai)} dari ${rupiah(limit)}', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    );
  }
}

/// Top 3 kelompok by spending, as a share of the period's spending.
class _TopSpending extends StatelessWidget {
  const _TopSpending({required this.r, required this.onTap});

  final Ringkasan r;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final top = r.pengeluaranPerKelompok.where((k) => k.total > 0).take(3).toList();
    final total = r.totalPengeluaran;
    if (top.isEmpty || total <= 0) {
      return SakuCard(
        onTap: onTap,
        child: Row(children: [
          IconTile(icon: Icons.insights_rounded, bg: AppColors.transferBg, fg: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(child: Text('Belum ada pengeluaran di periode ini.', style: TextStyle(color: AppColors.muted))),
        ]),
      );
    }
    return SakuCard(
      onTap: onTap,
      child: Column(children: [
        for (final (i, k) in top.indexed) ...[
          if (i > 0) const SizedBox(height: 14),
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: AppColors.chart[i], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Expanded(child: Text(k.nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            const SizedBox(width: 8),
            Text('${(k.total * 100 / total).round()}%', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(width: 10),
            Text(rupiah(k.total), style: AppTheme.num(fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          ProgressBar(value: k.total / total, color: AppColors.chart[i]),
        ],
      ]),
    );
  }
}

/// Quick actions: round buttons in one row, label under each. The first one
/// is the highlighted (blue) action.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.actions});

  final List<(IconData, String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, (icon, label, onTap)) in actions.indexed)
        Expanded(
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.primary : AppColors.surface,
                      shape: BoxShape.circle,
                      border: i == 0 ? null : Border.all(color: AppColors.border),
                    ),
                    child: Icon(icon, size: 24, color: i == 0 ? AppColors.onPrimary : AppColors.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.inkSoft)),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// Warning banner: friends who still owe from split bills.
class _SplitBelumCard extends StatelessWidget {
  const _SplitBelumCard({required this.orang, required this.nominal, required this.onTap});

  final int orang;
  final int nominal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warnBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: AppColors.warn.withValues(alpha: 0.3))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(children: [
            IconTile(icon: Icons.receipt_long_rounded, bg: AppColors.surface, fg: AppColors.warnStrong),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Split bill', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.warnStrong)),
                const SizedBox(height: 1),
                Text('$orang orang belum bayar · ${rupiah(nominal)}',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.warnText)),
              ]),
            ),
            Text('Tagih', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.warnStrong)),
            Icon(Icons.chevron_right_rounded, color: AppColors.warnStrong),
          ]),
        ),
      ),
    );
  }
}

/// Unpaid QRIS bills (Terima QRIS).
class _TagihanQrisCard extends StatelessWidget {
  const _TagihanQrisCard({required this.jumlah, required this.nominal, required this.onTap});

  final int jumlah;
  final int nominal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SakuCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(children: [
        IconTile(icon: Icons.qr_code_2_rounded, bg: AppColors.transferBg, fg: AppColors.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tagihan QRIS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
            const SizedBox(height: 1),
            Text('$jumlah belum dibayar · ${rupiah(nominal)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: AppColors.dashed),
      ]),
    );
  }
}

class _TabunganCard extends StatelessWidget {
  const _TabunganCard({required this.total, required this.onTap});

  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.savings_outlined, color: AppColors.onPrimary, size: 22),
            const SizedBox(height: 18),
            Text('Total tabungan', style: TextStyle(fontSize: 12, color: AppColors.onPrimary.withValues(alpha: 0.85))),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(rupiah(total), style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Share of this period's total budget already used (ring + percentage).
class _AnggaranTile extends StatelessWidget {
  const _AnggaranTile({required this.a, required this.onTap});

  final AnggaranPeriode? a;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = a?.total;
    final limit = t?.anggaran ?? 0;
    final ada = (a?.ada ?? false) && limit > 0;
    final persen = ada ? (t!.persen ?? (t.terpakai * 100 / limit).round()) : 0;
    final color = !ada || t!.status == null ? AppColors.primary : budgetColor(t.status!);
    return SakuCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(value: ada ? (persen / 100).clamp(0.0, 1.0) : 0, strokeWidth: 4, color: color, backgroundColor: AppColors.track),
        ),
        const SizedBox(height: 16),
        Text('Anggaran', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 2),
        Text(ada ? '$persen% terpakai' : 'Belum diatur', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
