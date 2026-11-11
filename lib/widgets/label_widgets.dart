import 'package:flutter/material.dart';

import '../api/models.dart';
import '../theme/app_colors.dart';

/// Small tag badge with a transaction's label, one line, ellipsized.
class LabelBadge extends StatelessWidget {
  const LabelBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: AppColors.inBg, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.sell_outlined, size: 12, color: AppColors.primaryDark),
        const SizedBox(width: 4),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryDark)),
        ),
      ]),
    );
  }
}

/// Marks a transaction created by the Tabungan menu (setor / tarik).
class TabunganBadge extends StatelessWidget {
  const TabunganBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(6)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.savings_outlined, size: 12, color: AppColors.deep),
        SizedBox(width: 4),
        Text('Tabungan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.deep)),
      ]),
    );
  }
}

/// Suggestion chips for a label input: tag icon, name, usage count. Tap fills the input.
class SaranLabelChips extends StatelessWidget {
  const SaranLabelChips({super.key, required this.saran, required this.onPilih});

  final List<LabelDipakai> saran;
  final ValueChanged<String> onPilih;

  @override
  Widget build(BuildContext context) {
    if (saran.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final s in saran)
        Material(
          color: AppColors.background,
          shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => onPilih(s.label),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.sell_outlined, size: 14, color: AppColors.primary),
                const SizedBox(width: 5),
                Flexible(child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink))),
                const SizedBox(width: 5),
                Text('${s.jumlah}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ),
          ),
        ),
    ]);
  }
}
