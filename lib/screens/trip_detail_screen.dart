import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app.dart';
import '../split/trip_hitung.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import 'trip_nota_screen.dart';

/// Rincian trip: saran transfer (+ Lunas), saldo per orang, pelunasan, nota.
class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  Trip? _trip;
  Object? _error;

  /// Key of the pelunasan request in flight (`saran:dari>ke` or `bayar:id`).
  /// While set, every Lunas / Batal button is disabled.
  String? _busy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final t = await context.api.detailTrip(widget.id);
      if (mounted) setState(() => _trip = t);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Runs a pelunasan mutation, then shows the server warnings.
  Future<void> _mutasi(String key, Future<Trip> Function() f, {String? sukses}) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    try {
      final t = await f();
      if (!mounted) return;
      setState(() => _trip = t);
      context.session.dataChanged();
      if (sukses != null) showToast(context, sukses);
      await showPeringatan(context, t.peringatan);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _lunas(Trip t, TripTransfer s) => _mutasi(
    'saran:${s.dariId}>${s.keId}',
    () => context.api.bayarTrip(t.id, TripTransfer(dariId: s.dariId, keId: s.keId, nominal: s.nominal, tanggal: ymd(todayWib()))),
    sukses: 'Pelunasan dicatat.',
  );

  void _batalBayar(Trip t, TripBayar b) => _mutasi('bayar:${b.id}', () => context.api.batalBayarTrip(t.id, b.id), sukses: 'Pelunasan dibatalkan.');

  Future<void> _bagikan(Trip t) async {
    final teks = teksRingkasanTrip(t);
    try {
      await context.services.media.bagikanTeks(teks);
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: teks));
      if (mounted) showToast(context, 'Ringkasan disalin, tempel di grup WhatsApp');
    }
  }

  Future<void> _hapus(Trip t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus trip ini?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: const Text('Semua nota, pelunasan, dan transaksi yang dibuat trip ini ikut terhapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.out),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    if (await runAction(context, () => context.api.hapusTrip(t.id), success: 'Trip dihapus.')) nav.pop();
  }

  Future<void> _ubah(Trip t) async {
    final hasil = await Navigator.of(context).pushNamed(Routes.tripUbah, arguments: t.id);
    if (hasil is Trip && mounted) setState(() => _trip = hasil);
  }

  Future<void> _nota(Trip t, [TripNota? n]) async {
    final hasil = await Navigator.of(context).pushNamed(
      Routes.tripNota,
      arguments: TripNotaArgs(tripId: t.id, notaId: n?.id),
    );
    if (hasil is Trip && mounted) setState(() => _trip = hasil);
  }

  @override
  Widget build(BuildContext context) {
    final t = _trip;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubPageHeader(
              title: 'Trip',
              trailing: t == null
                  ? null
                  : PopupMenuButton<String>(
                      tooltip: 'Menu',
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (v) => v == 'ubah' ? _ubah(t) : _hapus(t),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'ubah', child: Text('Ubah trip')),
                        PopupMenuItem(
                          value: 'hapus',
                          child: Text('Hapus trip', style: TextStyle(color: AppColors.out)),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: _error != null
                  ? ErrorState(message: errorMessage(_error!), onRetry: _load)
                  : t == null
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(onRefresh: _load, child: _body(t)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(Trip t) {
    final saya = t.saya;
    String nama(String id) => id == saya?.id ? '${t.namaPeserta(id)} (kamu)' : t.namaPeserta(id);

    return DefaultTextStyle.merge(
      style: const TextStyle(fontFeatures: AppTheme.tabular),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          _Hero(t: t),
          const SizedBox(height: 16),
          if (t.nota.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada nota',
              message: 'Catat nota dari siapa pun yang bayar duluan. Tiap item hanya ditanggung yang memakainya.',
              action: 'Tambah nota',
              onAction: () => _nota(t),
            )
          else ...[
            Row(
              children: [
                const Expanded(child: OverlineLabel('Siapa transfer ke siapa')),
                TextButton.icon(
                  onPressed: () => _bagikan(t),
                  icon: const Icon(Icons.ios_share_rounded, size: 16),
                  label: const Text('Bagikan'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            SakuCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: t.saran.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded, size: 18, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('Semua sudah impas.', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    )
                  : DividedColumn(
                      children: [
                        for (final s in t.saran)
                          _TransferRow(
                            dari: nama(s.dariId),
                            ke: nama(s.keId),
                            nominal: s.nominal,
                            warna: s.dariId == saya?.id ? AppColors.out : (s.keId == saya?.id ? AppColors.primary : AppColors.ink),
                            aksi: 'Lunas',
                            semantik: 'Lunas ${t.namaPeserta(s.dariId)} ke ${t.namaPeserta(s.keId)}',
                            busy: _busy == 'saran:${s.dariId}>${s.keId}',
                            onAksi: _busy != null ? null : () => _lunas(t, s),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tandai lunas setelah uang benar-benar ditransfer. Yang melibatkanmu tercatat sebagai pemasukan atau pengeluaran di ${t.akunNama}.',
              style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 22),
            const OverlineLabel('Per orang'),
            SakuCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: DividedColumn(children: [for (final p in t.peserta) _PesertaRow(p: p)]),
            ),
            if (t.bayar.isNotEmpty) ...[
              const SizedBox(height: 22),
              const OverlineLabel('Sudah lunas'),
              SakuCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: DividedColumn(
                  children: [
                    for (final b in t.bayar)
                      _TransferRow(
                        dari: nama(b.dariId),
                        ke: nama(b.keId),
                        nominal: b.nominal,
                        keterangan: tglPendek(b.tanggal),
                        warna: AppColors.muted,
                        aksi: 'Batal',
                        semantik: 'Batal pelunasan ${t.namaPeserta(b.dariId)} ke ${t.namaPeserta(b.keId)}',
                        busy: _busy == 'bayar:${b.id}',
                        outline: true,
                        onAksi: _busy != null ? null : () => _batalBayar(t, b),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(child: OverlineLabel('Nota (${t.nota.length})')),
                TextButton(
                  onPressed: () => _nota(t),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  child: const Text('+ Nota'),
                ),
              ],
            ),
            SakuCard(
              padding: EdgeInsets.zero,
              child: DividedColumn(
                children: [
                  for (final n in t.nota)
                    _NotaRow(n: n, pembayar: nama(n.pembayarId), bagianmu: saya == null ? 0 : n.bagian[saya.id] ?? 0, onTap: () => _nota(t, n)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.t});

  final Trip t;

  @override
  Widget build(BuildContext context) {
    final tgl = parseYmd(t.tanggal);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.deep, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
            child: Text(
              tgl == null ? t.tanggal : tglPanjang(tgl),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t.nama,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              rupiah(t.total),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: Colors.white),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${t.peserta.length} orang · ${t.nota.length} nota · ${t.akunNama}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: AppColors.mintText),
          ),
        ],
      ),
    );
  }
}

/// "Dari → Ke", nominal and one action button (Lunas / Batal).
class _TransferRow extends StatelessWidget {
  const _TransferRow({
    required this.dari,
    required this.ke,
    required this.nominal,
    required this.warna,
    required this.aksi,
    required this.semantik,
    required this.busy,
    required this.onAksi,
    this.keterangan,
    this.outline = false,
  });

  final String dari;
  final String ke;
  final int nominal;
  final Color warna;
  final String aksi;
  final String semantik;
  final bool busy;
  final VoidCallback? onAksi;
  final String? keterangan;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$dari → $ke',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  keterangan == null ? rupiah(nominal) : '${rupiah(nominal)} · $keterangan',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: warna),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 76,
            height: 36,
            child: busy
                ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)))
                : Semantics(
                    label: semantik,
                    button: true,
                    excludeSemantics: true,
                    child: TextButton(
                      onPressed: onAksi,
                      style: TextButton.styleFrom(
                        foregroundColor: outline ? AppColors.out : Colors.white,
                        backgroundColor: outline ? AppColors.surface : AppColors.primary,
                        disabledForegroundColor: AppColors.muted,
                        disabledBackgroundColor: AppColors.track,
                        side: outline ? const BorderSide(color: AppColors.borderStrong) : null,
                        padding: EdgeInsets.zero,
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      child: Text(aksi),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PesertaRow extends StatelessWidget {
  const _PesertaRow({required this.p});

  final TripPeserta p;

  @override
  Widget build(BuildContext context) {
    final (status, warna) = p.sisa > 0
        ? ('terima ${rupiah(p.sisa)}', AppColors.primary)
        : p.sisa < 0
        ? ('kurang ${rupiah(-p.sisa)}', AppColors.out)
        : ('impas', AppColors.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.saya ? '${p.nama} (kamu)' : p.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text('Bayar ${rupiah(p.dibayar)} · bagian ${rupiah(p.bagian)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: warna),
          ),
        ],
      ),
    );
  }
}

class _NotaRow extends StatelessWidget {
  const _NotaRow({required this.n, required this.pembayar, required this.bagianmu, required this.onTap});

  final TripNota n;
  final String pembayar;
  final int bagianmu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${tglPendek(n.tanggal)} · dibayar $pembayar · ${n.items.length} item · bagianmu ${rupiah(bagianmu)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(rupiah(n.total), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const Icon(Icons.chevron_right_rounded, color: AppColors.dashed),
          ],
        ),
      ),
    );
  }
}
