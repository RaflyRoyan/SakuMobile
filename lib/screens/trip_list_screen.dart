import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';

/// Daftar trip & patungan (urut tanggal terbaru dari server).
class TripListScreen extends StatelessWidget {
  const TripListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SubPageHeader(title: 'Trip & Patungan'),
            Expanded(
              child: AsyncView<List<TripRingkas>>(
                load: () => context.api.trip(),
                builder: (context, list, _) => DefaultTextStyle.merge(
                  style: const TextStyle(fontFeatures: AppTheme.tabular),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                    children: [
                      if (list.isEmpty)
                        EmptyState(
                          icon: Icons.luggage_outlined,
                          title: 'Belum ada trip',
                          message: 'Catat nota dari beberapa pembayar, Saku hitung siapa transfer ke siapa.',
                          action: 'Trip baru',
                          onAction: () => nav.pushNamed(Routes.tripBaru),
                        )
                      else
                        for (final t in list) ...[
                          _TripCard(
                            t: t,
                            onTap: () => nav.pushNamed(Routes.tripDetail, arguments: t.id),
                          ),
                          const SizedBox(height: 10),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => nav.pushNamed(Routes.tripBaru),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Trip baru', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.t, required this.onTap});

  final TripRingkas t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final transfer = t.belumLunas.jumlah;
    return SakuCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        children: [
          const IconTile(icon: Icons.luggage_outlined, bg: AppColors.inBg, fg: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (t.jumlahNota > 0) ...[
                      const SizedBox(width: 8),
                      transfer > 0
                          ? Pill('$transfer transfer', bg: AppColors.warnBg, fg: AppColors.warnStrong)
                          : const Pill('Impas', bg: AppColors.inBg, fg: AppColors.primary),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${tglPendek(t.tanggal)} · ${t.jumlahPeserta} orang · ${t.jumlahNota} nota · ${rupiah(t.total)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.chevron_right_rounded, color: AppColors.dashed),
        ],
      ),
    );
  }
}
