import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../split/trip_hitung.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/kategori_picker.dart';

/// Route arguments of `Routes.tripNota`. [notaId] null = nota baru.
class TripNotaArgs {
  const TripNotaArgs({required this.tripId, this.notaId});

  final String tripId;
  final String? notaId;
}

class _NotaFormData {
  _NotaFormData(this.trip, this.akun, this.kategori, this.kelompok);

  final Trip trip;
  final List<Akun> akun;
  final List<Kategori> kategori;
  final List<KelompokKategori> kelompok;
}

/// Tambah / ubah / hapus satu nota trip. Pop dengan [Trip] terbaru dari server.
class TripNotaScreen extends StatefulWidget {
  const TripNotaScreen({super.key, required this.args});

  final TripNotaArgs args;

  @override
  State<TripNotaScreen> createState() => _TripNotaScreenState();
}

class _TripNotaScreenState extends State<TripNotaScreen> {
  _NotaFormData? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final api = context.api;
    try {
      final r = await Future.wait([api.detailTrip(widget.args.tripId), api.akun(), api.kategori(termasukNonaktif: true), api.kelompokKategori()]);
      if (!mounted) return;
      final trip = r[0] as Trip;
      final id = widget.args.notaId;
      if (id != null && !trip.nota.any((n) => n.id == id)) throw ApiException(404, 'Nota tidak ditemukan.');
      setState(() => _data = _NotaFormData(trip, r[1] as List<Akun>, r[2] as List<Kategori>, r[3] as List<KelompokKategori>));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d != null) return _NotaForm(data: d, notaId: widget.args.notaId);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubPageHeader(title: widget.args.notaId == null ? 'Nota baru' : 'Ubah nota'),
            Expanded(
              child: _error != null ? ErrorState(message: errorMessage(_error!), onRetry: _load) : const Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemDraft {
  _ItemDraft({String nama = '', int harga = 0, this.qty = 1, required this.peserta})
    : nama = TextEditingController(text: nama),
      harga = TextEditingController(text: harga > 0 ? thousands(harga) : '');

  static int _seq = 0;
  final key = _seq++;
  final TextEditingController nama;
  final TextEditingController harga;
  int qty;

  /// ID peserta pemakai.
  final Set<String> peserta;

  int get nilai => parseNominal(harga.text) ?? 0;

  void dispose() {
    nama.dispose();
    harga.dispose();
  }
}

class _NotaForm extends StatefulWidget {
  const _NotaForm({required this.data, required this.notaId});

  final _NotaFormData data;
  final String? notaId;

  @override
  State<_NotaForm> createState() => _NotaFormState();
}

class _NotaFormState extends State<_NotaForm> {
  Trip get _trip => widget.data.trip;
  late final TripNota? _edit = _trip.nota.where((n) => n.id == widget.notaId).firstOrNull;
  late final List<String> _ids = [for (final p in _trip.peserta) p.id];

  final _nama = TextEditingController();
  late DateTime _tanggal = todayWib();
  late String _pembayarId;
  String? _akunId;
  String? _kategoriId;
  final _items = <_ItemDraft>[];
  final _pajak = TextEditingController();
  final _servis = TextEditingController();
  final _diskon = TextEditingController();

  bool _saving = false;
  bool _deleting = false;
  String? _pesan;
  Map<String, List<String>> _errors = {};

  @override
  void initState() {
    super.initState();
    final n = _edit;
    final sayaId = _trip.saya?.id ?? _ids.first;
    if (n != null) {
      _nama.text = n.nama;
      _tanggal = parseYmd(n.tanggal) ?? todayWib();
      _pembayarId = n.pembayarId;
      _akunId = n.akunId ?? _trip.akunId;
      _kategoriId = n.kategoriId ?? _trip.kategoriId;
      for (final it in n.items) {
        _items.add(_ItemDraft(nama: it.nama, harga: it.harga, qty: it.qty < 1 ? 1 : it.qty, peserta: {...it.peserta}));
      }
      _pajak.text = n.pajak > 0 ? thousands(n.pajak) : '';
      _servis.text = n.servis > 0 ? thousands(n.servis) : '';
      _diskon.text = n.diskon > 0 ? thousands(n.diskon) : '';
    } else {
      _tanggal = parseYmd(_trip.tanggal) ?? todayWib();
      _pembayarId = sayaId;
      _akunId = _trip.akunId;
      _kategoriId = _trip.kategoriId;
      _items.add(_ItemDraft(peserta: {..._ids}));
    }
  }

  @override
  void dispose() {
    for (final it in _items) {
      it.dispose();
    }
    _nama.dispose();
    _pajak.dispose();
    _servis.dispose();
    _diskon.dispose();
    super.dispose();
  }

  bool get _bayarSaya => _pembayarId == _trip.saya?.id;
  bool get _busy => _saving || _deleting;

  ({int subtotal, int total, Map<String, int> bagian}) get _hitung => hitungBagianNota(
    [for (final it in _items) (harga: it.nilai, peserta: it.peserta.toList())],
    pesertaIds: _ids,
    pembayarId: _pembayarId,
    pajak: parseNominal(_pajak.text) ?? 0,
    servis: parseNominal(_servis.text) ?? 0,
    diskon: parseNominal(_diskon.text) ?? 0,
  );

  String? _err(String key) => _errors[key]?.first;

  void _ubah(VoidCallback f) => setState(() {
    f();
    _pesan = null;
  });

  String? _validasi() {
    if (_nama.text.trim().isEmpty) return 'Isi nama nota.';
    if (_items.isEmpty) return 'Tambahkan minimal 1 item.';
    if (_items.any((it) => it.nama.text.trim().isEmpty || it.nilai <= 0)) return 'Lengkapi nama dan harga tiap item.';
    if (_items.any((it) => it.peserta.isEmpty)) return 'Pilih minimal 1 orang di tiap item.';
    if (_bayarSaya && (_akunId == null || _kategoriId == null)) return 'Lengkapi akun dan kategori.';
    final h = _hitung;
    if (h.total <= 0) return 'Diskon melebihi subtotal.';
    return null;
  }

  Future<void> _simpan() async {
    final pesan = _validasi();
    if (pesan != null) {
      setState(() => _pesan = pesan);
      return;
    }
    final input = NotaInput(
      nama: _nama.text.trim(),
      tanggal: ymd(_tanggal),
      pembayarId: _pembayarId,
      akunId: _bayarSaya ? _akunId : null,
      kategoriId: _bayarSaya ? _kategoriId : null,
      pajak: parseNominal(_pajak.text) ?? 0,
      servis: parseNominal(_servis.text) ?? 0,
      diskon: parseNominal(_diskon.text) ?? 0,
      items: [
        for (final it in _items)
          (
            nama: it.nama.text.trim(),
            qty: it.qty,
            harga: it.nilai,
            peserta: [
              for (final id in _ids)
                if (it.peserta.contains(id)) id,
            ],
          ),
      ],
    );
    setState(() {
      _saving = true;
      _errors = {};
      _pesan = null;
    });
    final nav = Navigator.of(context);
    final api = context.api;
    try {
      final t = _edit != null ? await api.ubahNota(_trip.id, _edit.id, input) : await api.tambahNota(_trip.id, input);
      if (!mounted) return;
      context.session.dataChanged();
      await showPeringatan(context, t.peringatan);
      if (!mounted) return;
      showToast(context, _edit != null ? 'Nota diperbarui.' : 'Nota tersimpan.');
      nav.pop(t);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = e.errors;
        _pesan = e.errors.isEmpty ? e.title : (e.errors['items']?.first ?? 'Periksa isian yang ditandai.');
      });
    } catch (e) {
      if (mounted) setState(() => _pesan = errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _hapus() async {
    final n = _edit!;
    final bayarSaya = n.pembayarId == _trip.saya?.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus nota ini?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Text(bayarSaya ? 'Transaksi pengeluaran ${rupiah(n.total)} ikut terhapus.' : 'Bagian tiap orang dan saran transfer dihitung ulang.'),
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
    setState(() => _deleting = true);
    final nav = Navigator.of(context);
    try {
      final t = await context.api.hapusNota(_trip.id, n.id);
      if (!mounted) return;
      context.session.dataChanged();
      showToast(context, 'Nota dihapus.');
      nav.pop(t);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _hitung;
    final editKat = _edit?.kategoriId ?? _trip.kategoriId;
    final kategori = widget.data.kategori.where((k) => k.tipe == 'keluar' && k.kodeSistem == null && (k.aktif || k.id == editKat)).toList();
    final akun = widget.data.akun;
    final akunPilihan = akun.where((a) => a.aktif || a.id == _akunId).toList();
    final namaAkun = akun.where((a) => a.id == _akunId).firstOrNull?.nama;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubPageHeader(
              title: _edit != null ? 'Ubah nota' : 'Nota baru',
              trailing: _edit == null
                  ? null
                  : _deleting
                  ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)))
                  : IconButton(
                      tooltip: 'Hapus nota',
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.out),
                      onPressed: _busy ? null : _hapus,
                    ),
            ),
            Expanded(
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontFeatures: AppTheme.tabular),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    LabeledField(
                      label: 'Nama nota',
                      child: TextField(
                        controller: _nama,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => _ubah(() {}),
                        decoration: InputDecoration(hintText: 'Mis. Villa, Makan malam', errorText: _err('nama'), counterText: ''),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SakuCard(
                      padding: EdgeInsets.zero,
                      child: SelectRow(
                        label: 'Tanggal',
                        value: tglPanjang(_tanggal),
                        error: _err('tanggal'),
                        onTap: () async {
                          final d = await pickDate(context, _tanggal);
                          if (d != null) _ubah(() => _tanggal = d);
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    const OverlineLabel('Siapa yang bayar?'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in _trip.peserta)
                          ChoiceChip(
                            label: Text(p.saya ? '${p.nama} (kamu)' : p.nama),
                            selected: _pembayarId == p.id,
                            showCheckmark: false,
                            selectedColor: AppColors.mint,
                            backgroundColor: AppColors.surface,
                            side: BorderSide(color: _pembayarId == p.id ? AppColors.primary : AppColors.borderStrong),
                            labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _pembayarId == p.id ? AppColors.deep : AppColors.inkSoft),
                            onSelected: (_) => _ubah(() => _pembayarId = p.id),
                          ),
                      ],
                    ),
                    if (_err('pembayarId') != null) _ErrText(_err('pembayarId')!),
                    if (_bayarSaya) ...[
                      const SizedBox(height: 14),
                      SakuCard(
                        padding: EdgeInsets.zero,
                        child: SelectRow(
                          label: 'Dibayar dari',
                          value: namaAkun,
                          error: _err('akunId'),
                          onTap: () async {
                            final v = await pickOne<String>(
                              context,
                              title: 'Dibayar dari akun',
                              selected: _akunId,
                              options: [for (final a in akunPilihan) PickOption(a.id, a.nama)],
                            );
                            if (v != null) _ubah(() => _akunId = v);
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      KategoriBertingkat(
                        kategori: kategori,
                        kelompok: widget.data.kelompok,
                        value: _kategoriId,
                        bertingkat: true,
                        error: _err('kategoriId'),
                        onChanged: (v) => _ubah(() => _kategoriId = v),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Kamu yang bayar: total nota tercatat sebagai pengeluaran dari akun ini.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      const Text('Dibayar teman: tidak ada transaksi di akunmu.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                    const SizedBox(height: 22),
                    const OverlineLabel('Item'),
                    for (final (i, it) in _items.indexed) ...[
                      _ItemCard(
                        key: ValueKey(it.key),
                        item: it,
                        nomor: i + 1,
                        peserta: _trip.peserta,
                        errNama: _err('items.$i.nama'),
                        errHarga: _err('items.$i.harga') ?? _err('items.$i.qty'),
                        errPeserta: _err('items.$i.peserta'),
                        onChanged: () => _ubah(() {}),
                        onSemua: () => _ubah(() => it.peserta.addAll(_ids)),
                        onKosongkan: () => _ubah(it.peserta.clear),
                        onHapus: _items.length > 1 ? () => _ubah(() => _items.removeAt(i).dispose()) : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_err('items') != null) _ErrText(_err('items')!),
                    OutlineBtn('+ Tambah item', height: 46, onPressed: () => _ubah(() => _items.add(_ItemDraft(peserta: {..._ids})))),
                    const SizedBox(height: 16),
                    SakuCard(
                      child: Column(
                        children: [
                          _NominalRow(label: 'Pajak', controller: _pajak, error: _err('pajak'), onChanged: () => _ubah(() {})),
                          const SizedBox(height: 10),
                          _NominalRow(label: 'Servis', controller: _servis, error: _err('servis'), onChanged: () => _ubah(() {})),
                          const SizedBox(height: 10),
                          _NominalRow(label: 'Diskon', controller: _diskon, error: _err('diskon'), onChanged: () => _ubah(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const OverlineLabel('Pratinjau'),
                    SakuCard(
                      child: Column(
                        children: [
                          _TotalRow('Subtotal', h.subtotal),
                          const SizedBox(height: 4),
                          for (final p in _trip.peserta)
                            if ((h.bagian[p.id] ?? 0) > 0)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Bagian ${p.saya ? '${p.nama} (kamu)' : p.nama}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                    Text(rupiah(h.bagian[p.id]!), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                          const Divider(height: 18, color: AppColors.divider),
                          _TotalRow('Total', h.total, besar: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('Pajak, servis & diskon dibagi sebanding dengan pesanan tiap orang.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_pesan != null) ...[
                    InfoNote(icon: Icons.error_outline_rounded, bg: AppColors.outBg, fg: AppColors.outText, child: Text(_pesan!)),
                    const SizedBox(height: 10),
                  ],
                  BusyButton(label: 'Simpan nota', busy: _saving, onPressed: _deleting ? null : _simpan),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrText extends StatelessWidget {
  const _ErrText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.out)),
  );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    super.key,
    required this.item,
    required this.nomor,
    required this.peserta,
    required this.onChanged,
    required this.onSemua,
    required this.onKosongkan,
    required this.onHapus,
    this.errNama,
    this.errHarga,
    this.errPeserta,
  });

  final _ItemDraft item;
  final int nomor;
  final List<TripPeserta> peserta;
  final VoidCallback onChanged;
  final VoidCallback onSemua;
  final VoidCallback onKosongkan;
  final VoidCallback? onHapus;
  final String? errNama;
  final String? errHarga;
  final String? errPeserta;

  @override
  Widget build(BuildContext context) {
    return SakuCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: item.nama,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onChanged(),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(hintText: 'Nama item $nomor', errorText: errNama, isDense: true, counterText: ''),
                ),
              ),
              IconButton(
                tooltip: 'Hapus item',
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.muted),
                onPressed: onHapus,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _QtyStepper(
                  qty: item.qty,
                  onChanged: (q) {
                    item.qty = q;
                    onChanged();
                  },
                ),
                const Spacer(),
                SizedBox(
                  width: 150,
                  child: NominalField(controller: item.harga, dense: true, hint: 'Harga total', errorText: errHarga, onChanged: (_) => onChanged()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Dipakai siapa?',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
                  ),
                ),
                TextLink('Semua', onTap: onSemua),
                const SizedBox(width: 14),
                TextLink('Kosongkan', onTap: onKosongkan),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in peserta)
                FilterChip(
                  label: Text(p.nama),
                  selected: item.peserta.contains(p.id),
                  showCheckmark: false,
                  selectedColor: AppColors.mint,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: item.peserta.contains(p.id) ? AppColors.primary : AppColors.borderStrong),
                  labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: item.peserta.contains(p.id) ? AppColors.deep : AppColors.inkSoft),
                  onSelected: (on) {
                    on ? item.peserta.add(p.id) : item.peserta.remove(p.id);
                    onChanged();
                  },
                ),
            ],
          ),
          if (errPeserta != null) _ErrText(errPeserta!),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.qty, required this.onChanged});

  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback? f) => SizedBox(
      width: 36,
      height: 36,
      child: IconButton(tooltip: tip, padding: EdgeInsets.zero, iconSize: 18, onPressed: f, icon: Icon(icon)),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.borderStrong),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, 'Kurangi jumlah', qty > 1 ? () => onChanged(qty - 1) : null),
          SizedBox(
            width: 28,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          btn(Icons.add_rounded, 'Tambah jumlah', () => onChanged(qty + 1)),
        ],
      ),
    );
  }
}

class _NominalRow extends StatelessWidget {
  const _NominalRow({required this.label, required this.controller, required this.onChanged, this.error});

  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
        SizedBox(
          width: 150,
          child: NominalField(controller: controller, dense: true, errorText: error, onChanged: (_) => onChanged()),
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.nominal, {this.besar = false});

  final String label;
  final int nominal;
  final bool besar;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: besar ? 17 : 13, fontWeight: besar ? FontWeight.w800 : FontWeight.w500, color: besar ? AppColors.ink : AppColors.muted);
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(rupiah(nominal), style: style),
      ],
    );
  }
}
