import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/label.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/label_widgets.dart';
import '../widgets/saku_rows.dart';

const _ukuran = 50;

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  TipeTransaksi? _tipe;
  String _q = '';
  FilterRiwayat _filter = const FilterRiwayat();
  Akun? _akun;

  final List<Transaksi> _items = [];
  int _total = 0;
  int _halaman = 1;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _version = -1;
  int _req = 0;

  List<LabelDipakai> _labels = [];
  RingkasanLabel? _ringkasan;

  /// Multi-select mode ("Beri label").
  bool _memilih = false;
  final Set<String> _dipilih = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = AppScope.of(context).dataVersion;
    if (v != _version) {
      _version = v;
      _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final my = ++_req;
    final api = context.api;
    final label = _filter.label;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    if (!more) {
      // Labels and the label summary are extras: never fail the list for them.
      api.labelTransaksi().then((l) {
        if (mounted && my == _req) setState(() => _labels = l);
      }, onError: (_) {});
      if (label == null) {
        _ringkasan = null;
      } else {
        api.ringkasanLabel(label).then((r) {
          if (mounted && my == _req) setState(() => _ringkasan = r);
        }, onError: (_) {
          if (mounted && my == _req) setState(() => _ringkasan = null);
        });
      }
    }
    try {
      final page = await api.transaksi(
        periodeId: _filter.periodeId,
        akunId: _akun?.id,
        tipe: _tipe?.name,
        q: _q,
        label: label,
        halaman: more ? _halaman + 1 : 1,
        ukuran: _ukuran,
      );
      if (!mounted || my != _req) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.data);
        _total = page.total;
        _halaman = page.halaman;
        _dipilih.retainWhere((id) => _items.any((t) => t.id == id));
      });
    } catch (e) {
      if (mounted && my == _req) {
        if (more) {
          showToast(context, errorMessage(e), error: true);
        } else {
          setState(() => _error = e);
        }
      }
    } finally {
      if (mounted && my == _req) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  /// Swipe-to-delete: confirm, call the API, and only let the row go on success.
  Future<bool> _konfirmasiHapus(Transaksi t) async {
    if (t.isTarikTabungan) {
      showToast(context, 'Transaksi Tarik Tabungan dihapus lewat menu Tabungan.', error: true);
      return false;
    }
    final ok = await showSakuSheet<bool>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Hapus transaksi ini?', style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Text(
            '${t.judul} · ${rupiah(t.nominal)} (${tglSedang(t.tanggal)}). Saldo akun dihitung ulang dan transaksi tidak bisa dikembalikan.',
            style: TextStyle(fontSize: 14, color: AppColors.inkSoft, height: 1.5),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: OutlineBtn('Batal', height: 50, radius: 14, fontSize: 15, onPressed: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton('Hapus', height: 50, color: AppColors.danger, onPressed: () => Navigator.pop(ctx, true))),
          ]),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    try {
      await context.api.hapusTransaksi(t.id);
      if (!mounted) return true;
      showToast(context, 'Transaksi dihapus.');
      // Refresh dashboard/budget/etc. after the row animates out.
      final session = context.session;
      Future.delayed(const Duration(milliseconds: 400), session.dataChanged);
      return true;
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
      return false;
    }
  }

  void _setTipe(TipeTransaksi? t) {
    setState(() => _tipe = t);
    _load();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _q = v.trim();
      _load();
    });
  }

  Future<void> _pilihPeriode() async {
    try {
      final list = await context.api.periode();
      if (!mounted) return;
      final aktifId = list.where((p) => p.aktif).firstOrNull?.id;
      const semua = '__semua__';
      final picked = await pickOne<String>(
        context,
        title: 'Periode',
        selected: _filter.semuaPeriode ? semua : _filter.periode?.id ?? aktifId,
        options: [
          for (final p in list)
            PickOption(p.id, p.nama, subtitle: '${tglSedang(p.tanggalMulai)} – ${p.tanggalSelesai == null ? 'sekarang' : tglSedang(p.tanggalSelesai!)}'),
          const PickOption(semua, 'Semua periode'),
        ],
      );
      if (picked == null || !mounted) return;
      setState(() => _filter = picked == semua
          ? _filter.pilihSemuaPeriode()
          : _filter.pilihPeriode(picked == aktifId ? null : list.firstWhere((p) => p.id == picked)));
      _load();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
    }
  }

  Future<void> _pilihAkun() async {
    try {
      final list = await context.api.akun(termasukNonaktif: true);
      if (!mounted) return;
      const semua = '__semua__';
      final picked = await pickOne<String>(
        context,
        title: 'Filter akun',
        selected: _akun?.id ?? semua,
        options: [const PickOption(semua, 'Semua akun'), for (final a in list) PickOption(a.id, a.nama, subtitle: jenisAkunLabel(a.jenis))],
      );
      if (picked == null || !mounted) return;
      setState(() => _akun = picked == semua ? null : list.firstWhere((a) => a.id == picked));
      _load();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
    }
  }

  Future<void> _pilihLabel() async {
    const semua = '__semua__';
    final picked = await pickOne<String>(
      context,
      title: 'Filter label',
      selected: _filter.label ?? semua,
      options: [
        const PickOption(semua, 'Semua label'),
        for (final l in _labels) PickOption(l.label, l.label, subtitle: '${l.jumlah} transaksi'),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() {
      _filter = picked == semua ? _filter.hapusLabel() : _filter.pilihLabel(picked);
      _ringkasan = null;
    });
    _load();
  }

  // ── Mode pilih

  void _mulaiPilih(Transaksi t) {
    HapticFeedback.lightImpact();
    setState(() {
      _memilih = true;
      _dipilih.add(t.id);
    });
  }

  void _toggle(Transaksi t) => setState(() => _dipilih.contains(t.id) ? _dipilih.remove(t.id) : _dipilih.add(t.id));

  void _keluarPilih() => setState(() {
        _memilih = false;
        _dipilih.clear();
      });

  Future<void> _beriLabel() async {
    final dipilih = _items.where((t) => _dipilih.contains(t.id)).toList();
    if (dipilih.isEmpty) return;
    final hasil = await showSakuSheet<({String? label, int jumlah})>(
      context,
      builder: (_) => BeriLabelSheet(dipilih: dipilih, labels: _labels),
    );
    if (hasil == null || !mounted) return;
    showToast(context, hasil.label == null ? 'Label ${hasil.jumlah} transaksi dihapus' : '${hasil.jumlah} transaksi diberi label ${hasil.label}');
    _keluarPilih();
    context.session.dataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final days = <String, List<Transaksi>>{};
    for (final t in _items) {
      days.putIfAbsent(t.tanggal, () => []).add(t);
    }
    final adaFilter = _tipe != null || _akun != null || _q.isNotEmpty || _filter.label != null;
    final semuaDipilih = _items.isNotEmpty && _items.every((t) => _dipilih.contains(t.id));
    final ringkasan = _ringkasan;

    final pill = OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: AppColors.border));
    return PopScope(
      // Hidden tabs (IndexedStack) have tickers off: don't swallow back there.
      canPop: !(_memilih && TickerMode.valuesOf(context).enabled),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _keluarPilih();
      },
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFeatures: AppTheme.tabular),
        child: Column(children: [
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, 20, 20, 24 + MediaQuery.paddingOf(context).bottom),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Riwayat', style: AppTheme.num(fontSize: 28, fontWeight: FontWeight.w700))),
                      if (_memilih || _items.isNotEmpty)
                        TextButton(
                          onPressed: _memilih ? _keluarPilih : () => setState(() => _memilih = true),
                          style: TextButton.styleFrom(foregroundColor: AppColors.accent, textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          child: Text(_memilih ? 'Batal' : 'Pilih'),
                        ),
                      const SizedBox(width: 4),
                      // Shrink-wraps its label and sits flush right; long names ellipsize.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: SizedBox(
                          height: 40,
                          child: OutlinedButton.icon(
                            onPressed: _pilihPeriode,
                            iconAlignment: IconAlignment.end,
                            icon: const Icon(Icons.expand_more_rounded, size: 18),
                            label: Text(_filter.namaPeriode, overflow: TextOverflow.ellipsis),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.ink,
                              backgroundColor: AppColors.surface,
                              side: BorderSide(color: AppColors.borderStrong),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: 'Cari deskripsi…',
                      prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: pill,
                      enabledBorder: pill,
                      focusedBorder: pill.copyWith(borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
                    ),
                    textInputAction: TextInputAction.search,
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _Chip(label: 'Semua', on: _tipe == null, onTap: () => _setTipe(null)),
                        for (final t in TipeTransaksi.values) _Chip(label: t.label, on: _tipe == t, onTap: () => _setTipe(t)),
                        _Chip(label: _akun?.nama ?? 'Akun', on: _akun != null, trailing: Icons.expand_more_rounded, onTap: _pilihAkun),
                        if (_labels.isNotEmpty || _filter.label != null)
                          _Chip(label: _filter.label ?? 'Label', icon: Icons.sell_outlined, on: _filter.label != null, trailing: Icons.expand_more_rounded, onTap: _pilihLabel),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_filter.label != null && ringkasan != null && ringkasan.jumlah > 0) ...[
                    _RingkasanLabelCard(r: ringkasan),
                    const SizedBox(height: 16),
                  ],
                  if (_loading && _items.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
                  else if (_error != null)
                    ErrorState(message: errorMessage(_error!), onRetry: _load)
                  else if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(adaFilter ? 'Tidak ada transaksi yang cocok.' : 'Tidak ada transaksi.',
                          textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                    ),
                  for (final e in days.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Text(labelHari(e.key).toUpperCase(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.5)),
                    ),
                    SakuCard(
                      padding: EdgeInsets.zero,
                      child: DividedColumn(children: [
                        for (final t in e.value)
                          Dismissible(
                            key: ValueKey(t.id),
                            direction: _memilih || t.milikTabungan ? DismissDirection.none : DismissDirection.endToStart,
                            confirmDismiss: (_) => _konfirmasiHapus(t),
                            onDismissed: (_) => setState(() {
                              _items.removeWhere((x) => x.id == t.id);
                              _total--;
                            }),
                            background: Container(
                              color: AppColors.danger,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.delete_outline_rounded, color: Colors.white),
                                SizedBox(width: 6),
                                Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              ]),
                            ),
                            child: ColoredBox(
                              color: AppColors.surface,
                              child: TransaksiRow(
                                tx: t,
                                horizontalPadding: 16,
                                memilih: _memilih,
                                dipilih: _dipilih.contains(t.id),
                                onTap: _memilih ? () => _toggle(t) : null,
                                onLongPress: _memilih ? null : () => _mulaiPilih(t),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_items.length < _total)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Center(
                        child: _loadingMore
                            ? CircularProgressIndicator(color: AppColors.primary)
                            : OutlineBtn('Muat lebih banyak', onPressed: () => _load(more: true)),
                      ),
                    ),
                  if (_items.isNotEmpty)
                    Text('Menampilkan ${_items.length} dari $_total transaksi', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
          ),
          if (_memilih)
            _PilihBar(
              jumlah: _dipilih.length,
              semuaDipilih: semuaDipilih,
              onPilihSemua: () => setState(() => semuaDipilih ? _dipilih.clear() : _dipilih.addAll(_items.map((t) => t.id))),
              onBeriLabel: _dipilih.isEmpty ? null : _beriLabel,
            ),
        ]),
      ),
    );
  }
}

/// Bottom bar of the multi-select mode, above the bottom navigation.
class _PilihBar extends StatelessWidget {
  const _PilihBar({required this.jumlah, required this.semuaDipilih, required this.onPilihSemua, required this.onBeriLabel});

  final int jumlah;
  final bool semuaDipilih;
  final VoidCallback onPilihSemua;
  final VoidCallback? onBeriLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('$jumlah dipilih', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            GestureDetector(
              onTap: onPilihSemua,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(semuaDipilih ? 'Batal pilih semua' : 'Pilih semua',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accent)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 150,
          child: BusyButton(label: 'Beri label', busy: false, height: 46, onPressed: onBeriLabel),
        ),
      ]),
    );
  }
}

class _RingkasanLabelCard extends StatelessWidget {
  const _RingkasanLabelCard({required this.r});

  final RingkasanLabel r;

  @override
  Widget build(BuildContext context) {
    final rentang = r.dari == null
        ? null
        : r.dari == r.sampai || r.sampai == null
            ? tglSedang(r.dari!)
            : '${tglSedang(r.dari!)} – ${tglSedang(r.sampai!)}';
    final terbesar = r.perKategori.fold<int>(0, (m, k) => k.nominal > m ? k.nominal : m);
    return SakuCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconTile(icon: Icons.sell_outlined, bg: AppColors.transferBg, fg: AppColors.accent, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.num(fontSize: 16, fontWeight: FontWeight.w600)),
              Text(['${r.jumlah} transaksi', ?rentang].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Angka(judul: 'Keluar', nilai: r.keluar, warna: AppColors.out, bg: AppColors.outBg)),
          const SizedBox(width: 10),
          Expanded(child: _Angka(judul: 'Masuk', nilai: r.masuk, warna: AppColors.primary, bg: AppColors.inBg)),
        ]),
        if (r.perKategori.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final k in r.perKategori)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(k.kategoriNama, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Text(rupiah(k.nominal), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: terbesar == 0 ? 0 : k.nominal / terbesar,
                    minHeight: 4,
                    backgroundColor: AppColors.track,
                    color: AppColors.out,
                  ),
                ),
              ]),
            ),
        ],
        const SizedBox(height: 2),
        Text('Transfer tidak dihitung.', style: TextStyle(fontSize: 11, color: AppColors.muted)),
      ]),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({required this.judul, required this.nilai, required this.warna, required this.bg});

  final String judul;
  final int nilai;
  final Color warna;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(judul, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warna)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(rupiah(nilai), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: warna)),
        ),
      ]),
    );
  }
}

/// "Beri label" for the selected transactions; pops the server result.
class BeriLabelSheet extends StatefulWidget {
  const BeriLabelSheet({super.key, required this.dipilih, required this.labels});

  final List<Transaksi> dipilih;
  final List<LabelDipakai> labels;

  @override
  State<BeriLabelSheet> createState() => _BeriLabelSheetState();
}

class _BeriLabelSheetState extends State<BeriLabelSheet> {
  late final _label = TextEditingController(text: labelAwal(widget.dipilih));
  bool _busy = false;
  String? _errLabel;
  String? _pesan;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _kirim(String? label) async {
    setState(() {
      _busy = true;
      _errLabel = null;
      _pesan = null;
    });
    final nav = Navigator.of(context);
    try {
      final r = await context.api.beriLabel([for (final t in widget.dipilih) t.id], label);
      nav.pop(r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errLabel = e.errors['label']?.firstOrNull;
        _pesan = _errLabel == null ? e.message : null;
      });
    } catch (e) {
      if (mounted) setState(() => _pesan = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teks = _label.text.trim();
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Beri label', style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text('${widget.dipilih.length} transaksi dipilih.', style: TextStyle(fontSize: 14, color: AppColors.inkSoft)),
      const SizedBox(height: 14),
      LabeledField(
        label: 'Label',
        child: TextField(
          controller: _label,
          autofocus: true,
          maxLength: maxLabel,
          enabled: !_busy,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() => _errLabel = null),
          onSubmitted: (_) => teks.isEmpty ? null : _kirim(teks),
          decoration: InputDecoration(
            hintText: 'mis. Liburan Jogja',
            prefixIcon: Icon(Icons.sell_outlined, size: 18, color: AppColors.muted),
            counterText: '',
            errorText: _errLabel,
          ),
        ),
      ),
      const SizedBox(height: 10),
      SaranLabelChips(
        saran: saranLabel(widget.labels, _label.text),
        onPilih: (l) => setState(() {
          _label.text = l;
          _label.selection = TextSelection.collapsed(offset: l.length);
          _errLabel = null;
        }),
      ),
      if (_pesan != null) ...[
        const SizedBox(height: 12),
        InfoNote(icon: Icons.error_outline_rounded, bg: AppColors.outBg, fg: AppColors.outText, child: Text(_pesan!)),
      ],
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
          child: OutlineBtn('Hapus label', height: 54, fontSize: 15, color: AppColors.out, onPressed: _busy ? () {} : () => _kirim(null)),
        ),
        const SizedBox(width: 10),
        Expanded(child: BusyButton(label: 'Simpan', busy: _busy, onPressed: teks.isEmpty ? null : () => _kirim(teks))),
      ]),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap, this.trailing, this.icon});

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = on ? AppColors.onPrimary : AppColors.inkSoft;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? AppColors.primary : AppColors.surface,
        shape: StadiumBorder(side: BorderSide(color: on ? AppColors.primary : AppColors.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 5)],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
                ),
                if (trailing != null) ...[const SizedBox(width: 4), Icon(trailing, size: 16, color: fg)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
