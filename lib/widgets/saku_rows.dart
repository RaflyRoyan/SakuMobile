import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app.dart';
import '../screens/home_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';
import 'label_widgets.dart';

List<(Color, Color)> get _badgePalette => [
  (AppColors.transferBg, AppColors.transfer),
  (AppColors.warnBg, AppColors.warnStrong),
  (AppColors.violetBg, AppColors.violet),
  (AppColors.inBg, AppColors.masuk),
  (AppColors.outBg, AppColors.outText),
  (AppColors.track, AppColors.inkSoft),
];

/// Coloured square with the account code ("BCA", "MDR", …). Colour is stable per name.
class AkunBadge extends StatelessWidget {
  const AkunBadge(this.nama, {super.key, this.size = 28});

  final String nama;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _badgePalette[nama.toLowerCase().codeUnits.fold(0, (a, b) => a + b) % _badgePalette.length];
    return IconTile(text: kodeAkun(nama), bg: bg, fg: fg, size: size);
  }
}

String jenisAkunLabel(String jenis) => switch (jenis) { 'bank' => 'Bank', 'ewallet' => 'E-wallet', 'cash' => 'Tunai', _ => jenis };

/// One transaction line, used by the dashboard and history.
class TransaksiRow extends StatelessWidget {
  const TransaksiRow({super.key, required this.tx, this.showDate = false, this.horizontalPadding = 0, this.onTap, this.onLongPress, this.memilih = false, this.dipilih = false});

  final Transaksi tx;

  /// Overrides the default tap (open the edit form).
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Multi-select mode: shows a checkbox; [dipilih] highlights the row.
  final bool memilih;
  final bool dipilih;

  /// Inner horizontal padding (used when the card itself has none, e.g. swipeable rows).
  final double horizontalPadding;

  /// Append a relative date to the subtitle (dashboard).
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final amount = switch (tx.tipe) {
      TipeTransaksi.keluar => signed(-tx.nominal),
      TipeTransaksi.masuk => signed(tx.nominal),
      TipeTransaksi.transfer => thousands(tx.nominal),
    };
    final parts = tx.tipe == TipeTransaksi.transfer
        ? ['${tx.akunNama} → ${tx.akunTujuanNama ?? '?'}']
        : [if (tx.kategoriNama != null) tx.kategoriNama!, tx.akunNama, if (tx.berulangId != null && !showDate) 'berulang'];
    if (showDate) parts.add(tglRelatif(tx.tanggal));
    final ini = tx.tipe == TipeTransaksi.transfer ? 'TF' : inisial(tx.judul);

    final row = InkWell(
      onTap: onTap ??
          (tx.milikTabungan ? () => bukaTabungan(context) : () => Navigator.of(context).pushNamed(Routes.editTransaction, arguments: tx.id)),
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: horizontalPadding),
        child: Row(
          children: [
            if (memilih) ...[
              ExcludeSemantics(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(value: dipilih, onChanged: onTap == null ? null : (_) => onTap!(), activeColor: AppColors.primary),
                ),
              ),
              const SizedBox(width: 10),
            ],
            IconTile.forTx(tx.tipe, ini, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tx.judul, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(parts.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  if (tx.label != null || tx.milikTabungan) ...[
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (tx.milikTabungan) const TabunganBadge(),
                      if (tx.label != null) LabelBadge(tx.label!),
                    ]),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(amount, style: AppTheme.num(fontSize: 15, fontWeight: FontWeight.w600, color: txColor(tx.tipe))),
                if (tx.biayaAdmin > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('admin ${thousands(tx.biayaAdmin)}', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (!memilih) return row;
    return Semantics(
      checked: dipilih,
      child: ColoredBox(color: dipilih ? AppColors.transferBg : AppColors.surface, child: row),
    );
  }
}
