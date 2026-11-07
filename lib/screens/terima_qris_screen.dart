import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app.dart';
import '../split/kartu_tagihan.dart';
import '../split/qris.dart';
import '../split/qris_store.dart';
import '../split/tagihan_qris.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/kategori_picker.dart';

/// Terima QRIS: tagihan QRIS tersimpan di server. Mode daftar (form + daftar
/// tagihan) dan mode detail (QR bernominal, tandai dibayar, bagikan, batal).
class TerimaQrisScreen extends StatefulWidget {
  const TerimaQrisScreen({super.key});

  @override
  State<TerimaQrisScreen> createState() => _TerimaQrisScreenState();
}

class _TerimaQrisScreenState extends State<TerimaQrisScreen> {
  final _nominal = TextEditingController();
  final _ket = TextEditingController();

  QrisTersimpan? _qris;
  List<TagihanQris>? _tagihan;
  List<Akun> _akun = [];
  List<Kategori> _kategori = [];
  List<KelompokKategori> _kelompok = [];
  bool _loading = true;
  Object? _loadError;
  int _version = -1;
  int _token = 0;

  /// Picked by the user; null = default (GoPay / last kategori).
  String? _akunPilih;
  String? _kategoriPilih;
  String? _kategoriTerakhir;

  Map<String, List<String>> _errors = {};
  bool _busy = false;

  /// Open bill (detail mode); null = list mode.
  String? _detailId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload after any write elsewhere (and after our own lunas/hapus).
    final v = AppScope.of(context).dataVersion;
    if (v != _version) {
      _version = v;
      _load();
    }
  }

  @override
  void dispose() {
    _nominal.dispose();
    _ket.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final my = ++_token;
    final api = context.api;
    final prefs = context.services.prefs;
    // Cached QRIS first so the "belum diatur" check doesn't wait for the network.
    _qris ??= qrisDariCache(prefs);
    _kategoriTerakhir = prefs.kategoriQrisTerakhir;
    _loadError = null;
    try {
      final r = await Future.wait([
        muatQris(api, prefs),
        api.tagihanQris(),
        api.akun(),
        api.kategori(),
        api.kelompokKategori(),
      ]);
      if (!mounted || my != _token) return;
      setState(() {
        _qris = r[0] as QrisTersimpan?;
        _tagihan = r[1] as List<TagihanQris>;
        _akun = akunPenerima(r[2] as List<Akun>);
        _kategori = kategoriPemasukan(r[3] as List<Kategori>);
        _kelompok = r[4] as List<KelompokKategori>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || my != _token) return;
      setState(() {
        _loadError = e;
        _loading = false;
      });
    }
  }

  String? get _akunId => _akunPilih ?? akunDefault(_akun);
  String? get _kategoriId => _kategoriPilih ?? kategoriDefault(_kategori, _kategoriTerakhir);

  /// The open bill, or null when it no longer exists (e.g. deleted elsewhere).
  TagihanQris? get _detail => _tagihan?.where((t) => t.id == _detailId).firstOrNull;

  void _ganti(TagihanQris t) => setState(() => _tagihan = [for (final x in _tagihan ?? <TagihanQris>[]) x.id == t.id ? t : x]);

  void _hapusError(String field) => _errors = {..._errors}..remove(field);

  Future<void> _buat() async {
    final n = parseNominal(_nominal.text) ?? 0;
    final errors = <String, List<String>>{
      if (n <= 0) 'nominal': ['Isi nominal lebih dari 0.'],
      if (_akunId == null) 'akunId': ['Pilih akun penerima.'],
      if (_kategoriId == null) 'kategoriId': ['Pilih kategori pemasukan.'],
    };
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = {};
    });
    final prefs = context.services.prefs;
    try {
      final t = await context.api.buatTagihanQris(nominal: n, keterangan: _ket.text.trim(), akunId: _akunId!, kategoriId: _kategoriId!);
      await prefs.setKategoriQrisTerakhir(t.kategoriId);
      if (!mounted) return;
      setState(() {
        _tagihan = [t, ...?_tagihan];
        _kategoriTerakhir = t.kategoriId;
        _kategoriPilih = null;
        _nominal.clear();
        _ket.clear();
        _detailId = t.id;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.errors);
      if (e.errors.isEmpty) showToast(context, e.title, error: true);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Runs a bill mutation with toast + refresh; returns true on success.
  Future<bool> _aksi(Future<void> Function() action, String sukses) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return true;
      showToast(context, sukses);
      context.session.dataChanged();
      return true;
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sudahDibayar(TagihanQris t) async {
    final tanggal = await showSakuSheet<DateTime>(context, builder: (_) => _LunasSheet(tagihan: t));
    if (tanggal == null || !mounted) return;
    final api = context.api;
    final ok = await _aksi(() async => _ganti(await api.setLunasTagihanQris(t.id, true, tanggal: ymd(tanggal))), 'Pemasukan ${rupiah(t.nominal)} tercatat');
    if (ok && mounted) setState(() => _detailId = null);
  }

  Future<void> _belumDibayar(TagihanQris t) async {
    final api = context.api;
    await _aksi(() async => _ganti(await api.setLunasTagihanQris(t.id, false)), 'Ditandai belum dibayar');
  }

  Future<void> _hapus(TagihanQris t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(t.lunas ? 'Hapus tagihan?' : 'Batalkan tagihan?', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Text(t.lunas
            ? 'Pemasukan ${rupiah(t.nominal)} dari tagihan ini ikut terhapus.'
            : 'QRIS yang sudah dibagikan tetap bisa di-scan, tapi tidak tercatat lagi di sini.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kembali')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.out),
            child: Text(t.lunas ? 'Hapus' : 'Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final api = context.api;
    final berhasil = await _aksi(() async {
      await api.hapusTagihanQris(t.id);
      if (mounted) setState(() => _tagihan = _tagihan?.where((x) => x.id != t.id).toList());
    }, t.lunas ? 'Tagihan & pemasukannya dihapus' : 'Tagihan dibatalkan');
    if (berhasil && mounted) setState(() => _detailId = null);
  }

  Future<void> _bagikan(TagihanQris t) async {
    await bagikanKartu(
      context,
      kartu: KartuQris(nominal: t.nominal, keterangan: t.keterangan, qris: _qris!),
      namaFile: 'qris-${t.nominal}.png',
      teks: 'Pembayaran${t.keterangan.isEmpty ? '' : ' ${t.keterangan}'}: ${rupiah(t.nominal)}. Bayar lewat QRIS di gambar ya.',
    );
  }

  Future<void> _aturQris() async {
    await Navigator.of(context).pushNamed(Routes.qrisSettings);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return PopScope(
      canPop: detail == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _detailId = null);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            SubPageHeader(
              title: detail == null ? 'Terima QRIS' : 'Tagihan QRIS',
              leadingLabel: detail == null ? 'Kembali' : 'Semua tagihan',
            ),
            Expanded(
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontFeatures: AppTheme.tabular),
                child: _isi(detail),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _isi(TagihanQris? detail) {
    if (_loading && _tagihan == null) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    // Bills live on the server, so the screen needs the network.
    if (_tagihan == null) return ErrorState(message: errorMessage(_loadError ?? 'Gagal memuat.'), onRetry: _load);
    if (_qris == null) return _BelumAda(onAtur: _aturQris);
    return detail == null ? _daftar() : _tampilDetail(detail);
  }

  // ── Mode daftar

  Widget _daftar() {
    final q = _qris!;
    final nominal = parseNominal(_nominal.text) ?? 0;
    final (:menunggu, :lunas) = pisahTagihan(_tagihan!);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _MerchantStrip(qris: q, onGanti: _aturQris),
          const SizedBox(height: 16),
          SakuCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Nominal yang diterima', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted)),
              const SizedBox(height: 4),
              TextField(
                controller: _nominal,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsFormatter()],
                onChanged: (_) => setState(() => _hapusError('nominal')),
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: AppColors.ink),
                cursorColor: AppColors.primary,
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  prefixStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.muted),
                  hintText: '0',
                  hintStyle: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.borderStrong),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: const UnderlineInputBorder(),
                  enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.border, width: 1.5)),
                  focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.primary, width: 2)),
                  filled: false,
                  errorText: _errors['nominal']?.first,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in const [10000, 20000, 50000, 100000])
                  _Cepat(
                    label: '${v ~/ 1000}rb',
                    on: nominal == v,
                    onTap: () => setState(() {
                      _nominal.text = thousands(v);
                      _nominal.selection = TextSelection.collapsed(offset: _nominal.text.length);
                      _hapusError('nominal');
                    }),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Keterangan',
            child: TextField(
              controller: _ket,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: 'Opsional, mis. Kaos ukuran L', counterText: '', errorText: _errors['keterangan']?.first),
            ),
          ),
          const SizedBox(height: 16),
          ChipPilihan(
            label: 'Masuk ke akun',
            options: [for (final a in _akun) (a.id, a.nama)],
            value: _akunId,
            error: _errors['akunId']?.first,
            enabled: !_busy,
            onChanged: (v) => setState(() {
              _akunPilih = v;
              _hapusError('akunId');
            }),
          ),
          const SizedBox(height: 16),
          KategoriBertingkat(
            kategori: _kategori,
            kelompok: _kelompok,
            value: _kategoriId,
            bertingkat: false,
            error: _errors['kategoriId']?.first,
            enabled: !_busy,
            onChanged: (v) => setState(() {
              _kategoriPilih = v;
              _hapusError('kategoriId');
            }),
          ),
          const SizedBox(height: 20),
          BusyButton(label: 'Buat QRIS', busy: _busy, onPressed: _buat),
          if (menunggu.isNotEmpty) ...[
            const SizedBox(height: 28),
            _JudulBagian('Menunggu bayar', '${menunggu.length} · ${rupiah(totalMenunggu(menunggu))}'),
            SakuCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: DividedColumn(children: [
                for (final t in menunggu) _TagihanRow(t: t, onTap: () => setState(() => _detailId = t.id)),
              ]),
            ),
          ],
          if (lunas.isNotEmpty) ...[
            const SizedBox(height: 24),
            const _JudulBagian('Terakhir dibayar', null),
            SakuCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: DividedColumn(children: [
                for (final t in lunas) _TagihanRow(t: t, onTap: () => setState(() => _detailId = t.id)),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  // ── Mode detail

  Widget _tampilDetail(TagihanQris t) {
    final q = _qris!;
    return LayoutBuilder(builder: (context, c) {
      // Screen padding 20×2, card padding 16×2, QrisBox quiet zone 14×2.
      final size = (c.maxWidth - 40 - 32 - 28).clamp(200.0, 320.0);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
            decoration: BoxDecoration(color: AppColors.deep, borderRadius: BorderRadius.circular(24)),
            child: Column(children: [
              Text(t.lunas ? 'Sudah dibayar' : 'Scan untuk membayar',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.lunas ? AppColors.mintBright : AppColors.mintText)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(rupiah(t.nominal), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: Colors.white)),
              ),
              if (t.keterangan.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(t.keterangan, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: AppColors.mintText)),
              ],
              const SizedBox(height: 16),
              if (t.lunas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(color: AppColors.mintBright, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 52, color: AppColors.deep, semanticLabel: 'Sudah dibayar'),
                  ),
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: QrisBox(data: qrisDinamis(q.payload, t.nominal), size: size),
                ),
                const SizedBox(height: 12),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5)),
                    child: const Text('QRIS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1, color: AppColors.deep)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      [q.merchant.isEmpty ? 'Merchant' : q.merchant, if (q.kota.isNotEmpty) q.kota].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          Text(
            'Dibuat ${tglSedang(t.tanggal)} · masuk ke ${t.akunNama} · ${t.kategoriNama}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          if (!t.lunas) ...[
            BusyButton(label: 'Sudah dibayar', busy: _busy, onPressed: () => _sudahDibayar(t)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _AksiBtn(icon: Icons.ios_share_rounded, label: 'Bagikan', onPressed: _busy ? null : () => _bagikan(t))),
              const SizedBox(width: 10),
              Expanded(child: _AksiBtn(icon: Icons.close_rounded, label: 'Batalkan', danger: true, onPressed: _busy ? null : () => _hapus(t))),
            ]),
            const SizedBox(height: 14),
            const Text(
              'Cek dulu notifikasi pembayaran di aplikasi merchant sebelum menekan "Sudah dibayar".',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ] else ...[
            _AksiBtn(icon: Icons.undo_rounded, label: 'Tandai belum dibayar', onPressed: _busy ? null : () => _belumDibayar(t)),
            const SizedBox(height: 10),
            _AksiBtn(icon: Icons.delete_outline_rounded, label: 'Hapus', danger: true, onPressed: _busy ? null : () => _hapus(t)),
          ],
        ],
      );
    });
  }
}

class _JudulBagian extends StatelessWidget {
  const _JudulBagian(this.judul, this.info);

  final String judul;
  final String? info;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 2, right: 2),
      child: Row(children: [
        Expanded(child: Text(judul, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
        if (info != null) Text(info!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted)),
      ]),
    );
  }
}

class _TagihanRow extends StatelessWidget {
  const _TagihanRow({required this.t, required this.onTap});

  final TagihanQris t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          IconTile(
            icon: t.lunas ? Icons.check_rounded : Icons.qr_code_2_rounded,
            bg: t.lunas ? AppColors.inBg : AppColors.warnBg,
            fg: t.lunas ? AppColors.primary : AppColors.warnStrong,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rupiah(t.nominal), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 1),
              Text(
                [tglPendek(t.tanggal), if (t.keterangan.isNotEmpty) t.keterangan].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          t.lunas
              ? const Pill('Sudah dibayar', bg: AppColors.inBg, fg: AppColors.primaryDark)
              : const Pill('Menunggu', bg: AppColors.warnBg, fg: AppColors.warnText),
          const Icon(Icons.chevron_right_rounded, color: AppColors.dashed),
        ]),
      ),
    );
  }
}

/// Merchant QRIS yang dipakai, dengan pintasan ke pengaturan.
class _MerchantStrip extends StatelessWidget {
  const _MerchantStrip({required this.qris, required this.onGanti});

  final QrisTersimpan qris;
  final VoidCallback onGanti;

  @override
  Widget build(BuildContext context) {
    return SakuCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(children: [
        const IconTile(icon: Icons.storefront_rounded, bg: AppColors.inBg, fg: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Diterima ke QRIS', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            Text(
              [qris.merchant.isEmpty ? 'Merchant' : qris.merchant, if (qris.kota.isNotEmpty) qris.kota].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ]),
        ),
        TextButton(
          onPressed: onGanti,
          style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
          child: const Text('Ganti'),
        ),
      ]),
    );
  }
}

/// Quick-amount chip.
class _Cepat extends StatelessWidget {
  const _Cepat({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? AppColors.primary : AppColors.background,
      shape: StadiumBorder(side: BorderSide(color: on ? AppColors.primary : AppColors.border)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.white : AppColors.inkSoft)),
        ),
      ),
    );
  }
}

class _AksiBtn extends StatelessWidget {
  const _AksiBtn({required this.icon, required this.label, required this.onPressed, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? AppColors.out : AppColors.ink,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        side: BorderSide(color: danger ? AppColors.out.withValues(alpha: 0.4) : AppColors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _BelumAda extends StatelessWidget {
  const _BelumAda({required this.onAtur});

  final VoidCallback onAtur;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(20), children: [
      EmptyState(
        icon: Icons.qr_code_2_rounded,
        title: 'QRIS belum diatur',
        message: 'Upload gambar QRIS merchant-mu dulu, lalu buat QRIS bernominal di sini.',
        action: 'Atur QRIS',
        onAction: onAtur,
      ),
    ]);
  }
}

/// "Sudah dibayar": pilih tanggal bayar; pops the chosen date.
class _LunasSheet extends StatefulWidget {
  const _LunasSheet({required this.tagihan});

  final TagihanQris tagihan;

  @override
  State<_LunasSheet> createState() => _LunasSheetState();
}

class _LunasSheetState extends State<_LunasSheet> {
  DateTime _tanggal = todayWib();

  @override
  Widget build(BuildContext context) {
    final t = widget.tagihan;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Sudah dibayar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('Catat ${rupiah(t.nominal)} sebagai pemasukan ke ${t.akunNama} · ${t.kategoriNama}.',
          style: const TextStyle(fontSize: 14, color: AppColors.inkSoft, height: 1.4)),
      const SizedBox(height: 14),
      SakuCard(
        padding: EdgeInsets.zero,
        child: SelectRow(
          label: 'Tanggal bayar',
          value: tglPanjang(_tanggal),
          onTap: () async {
            final d = await pickDate(context, _tanggal, last: todayWib());
            if (d != null) setState(() => _tanggal = d);
          },
        ),
      ),
      const SizedBox(height: 18),
      PrimaryButton('Simpan pemasukan', onPressed: () => Navigator.pop(context, _tanggal)),
    ]);
  }
}
