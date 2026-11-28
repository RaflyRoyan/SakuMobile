import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Two ways to receive QRIS. Only GoPay (the merchant's static QRIS, marked
/// paid by hand) works today; Midtrans (dynamic QR, paid automatically via
/// webhook, 0.7% fee) is waiting on the backend and the Midtrans business
/// approval, so picking it only explains that.
enum MetodeQris {
  gopay('QRIS GoPay', 'Tanpa biaya · lunas manual', Icons.qr_code_2_rounded),
  midtrans('QRIS Midtrans', 'Biaya 0,7% · lunas otomatis', Icons.bolt_rounded);

  const MetodeQris(this.label, this.info, this.icon);

  final String label;
  final String info;
  final IconData icon;

  bool get tersedia => this == MetodeQris.gopay;
}

/// Side-by-side method cards; tapping an unavailable one shows
/// [showMidtransSegera] and keeps [selected].
class MetodeQrisPicker extends StatelessWidget {
  const MetodeQrisPicker({super.key, this.selected = MetodeQris.gopay, this.onChanged});

  final MetodeQris selected;
  final ValueChanged<MetodeQris>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Metode QRIS',
      child: Row(children: [
        for (final (i, m) in MetodeQris.values.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _MetodeCard(
              m: m,
              on: m == selected,
              onTap: () => m.tersedia ? onChanged?.call(m) : showMidtransSegera(context),
            ),
          ),
        ],
      ]),
    );
  }
}

class _MetodeCard extends StatelessWidget {
  const _MetodeCard({required this.m, required this.on, required this.onTap});

  final MetodeQris m;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.transferBg : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: on ? AppColors.primary : AppColors.border, width: on ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(m.icon, size: 20, color: on ? AppColors.accent : AppColors.muted),
                const Spacer(),
                if (!m.tersedia) Pill('Segera', bg: AppColors.warnBg, fg: AppColors.warnText),
              ]),
              const SizedBox(height: 10),
              Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(m.info, maxLines: 2, style: TextStyle(fontSize: 12, height: 1.35, color: AppColors.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Fitur ini masih dalam pengembangan" for QRIS Midtrans.
Future<void> showMidtransSegera(BuildContext context) {
  return showSakuSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: IconTile(icon: Icons.construction_rounded, bg: AppColors.warnBg, fg: AppColors.warnStrong, size: 56)),
        const SizedBox(height: 14),
        Text('QRIS Midtrans masih dalam pengembangan', textAlign: TextAlign.center, style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(
          'Nantinya QR dibuat otomatis per tagihan dan langsung tercatat lunas begitu dibayar. '
          'Biaya admin Midtrans 0,7% per transaksi. '
          'Sementara ini pakai QRIS GoPay dulu, tanpa biaya.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.5, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        PrimaryButton('Mengerti', onPressed: () => Navigator.pop(ctx)),
      ],
    ),
  );
}
