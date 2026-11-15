import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/kategori_picker.dart';

class _TripFormData {
  _TripFormData(this.akun, this.kategori, this.kelompok, this.namaDipakai, this.edit);

  final List<Akun> akun;
  final List<Kategori> kategori;
  final List<KelompokKategori> kelompok;
  final List<String> namaDipakai;
  final Trip? edit;
}

/// Trip baru, atau ubah trip ([editId]). Buat → buka Detail Trip; ubah mengembalikan [Trip].
class TripFormScreen extends StatefulWidget {
  const TripFormScreen({super.key, this.editId});

  final String? editId;

  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  _TripFormData? _data;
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
      final r = await Future.wait([
        api.akun(),
        api.kategori(termasukNonaktif: true),
        api.kelompokKategori(),
        api.namaPesertaSplit().catchError((_) => <String>[]),
        if (widget.editId != null) api.detailTrip(widget.editId!),
      ]);
      if (!mounted) return;
      setState(
        () => _data = _TripFormData(
          r[0] as List<Akun>,
          r[1] as List<Kategori>,
          r[2] as List<KelompokKategori>,
          r[3] as List<String>,
          widget.editId != null ? r[4] as Trip : null,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d != null) return _TripForm(data: d);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubPageHeader(title: widget.editId == null ? 'Trip baru' : 'Ubah trip'),
            Expanded(
              child: _error != null ? ErrorState(message: errorMessage(_error!), onRetry: _load) : const Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      ),
    );
  }
}

class _PesertaDraft {
  _PesertaDraft({this.id, required this.nama, this.saya = false, this.terpakai = false});

  final String? id;
  final String nama;
  bool saya;

  /// Sudah dipakai di nota / pelunasan: tidak bisa dihapus.
  final bool terpakai;
}

class _TripForm extends StatefulWidget {
  const _TripForm({required this.data});

  final _TripFormData data;

  @override
  State<_TripForm> createState() => _TripFormState();
}

class _TripFormState extends State<_TripForm> {
  late final Trip? _edit = widget.data.edit;
  final _nama = TextEditingController();
  late DateTime _tanggal = todayWib();
  final _peserta = <_PesertaDraft>[];
  String? _akunId;
  String? _kategoriId;

  bool _saving = false;
  String? _pesan;
  Map<String, List<String>> _errors = {};

  List<Akun> get _akun => widget.data.akun;

  @override
  void initState() {
    super.initState();
    final t = _edit;
    if (t != null) {
      _nama.text = t.nama;
      _tanggal = parseYmd(t.tanggal) ?? todayWib();
      _akunId = t.akunId;
      _kategoriId = t.kategoriId;
      _peserta.addAll([for (final p in t.peserta) _PesertaDraft(id: p.id, nama: p.nama, saya: p.saya, terpakai: p.terpakai)]);
    } else {
      _peserta.add(_PesertaDraft(nama: 'Saya', saya: true));
      _akunId = _akun.where((a) => a.aktif).firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _nama.dispose();
    super.dispose();
  }

  String? _err(String key) => _errors[key]?.first;

  void _ubah(VoidCallback f) => setState(() {
    f();
    _pesan = null;
  });

  void _tambahPeserta(String nama) {
    final n = nama.trim();
    if (n.isEmpty) return;
    if (n.length > 40) {
      setState(() => _pesan = 'Nama maksimal 40 karakter.');
      return;
    }
    if (_peserta.any((p) => p.nama.toLowerCase() == n.toLowerCase())) {
      setState(() => _pesan = 'Nama "$n" sudah ada.');
      return;
    }
    _ubah(() => _peserta.add(_PesertaDraft(nama: n)));
  }

  String? _validasi() {
    if (_nama.text.trim().isEmpty) return 'Isi nama trip.';
    if (_peserta.length < 2) return 'Tambahkan minimal 1 teman.';
    if (_akunId == null || _kategoriId == null) return 'Lengkapi akun dan kategori.';
    return null;
  }

  Future<void> _simpan() async {
    final pesan = _validasi();
    if (pesan != null) {
      setState(() => _pesan = pesan);
      return;
    }
    final input = TripInput(
      nama: _nama.text.trim(),
      tanggal: ymd(_tanggal),
      akunId: _akunId!,
      kategoriId: _kategoriId!,
      peserta: [for (final p in _peserta) (id: p.id, nama: p.nama, saya: p.saya)],
    );
    setState(() {
      _saving = true;
      _errors = {};
      _pesan = null;
    });
    final nav = Navigator.of(context);
    final api = context.api;
    try {
      final t = _edit != null ? await api.ubahTrip(_edit.id, input) : await api.buatTrip(input);
      if (!mounted) return;
      context.session.dataChanged();
      showToast(context, _edit != null ? 'Trip disimpan.' : 'Trip dibuat. Tambahkan nota pertama.');
      if (_edit != null) {
        nav.pop(t);
      } else {
        nav.pushReplacementNamed(Routes.tripDetail, arguments: t.id);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = e.errors;
        _pesan = e.errors.isEmpty ? e.title : (e.errors['peserta']?.first ?? 'Periksa isian yang ditandai.');
      });
    } catch (e) {
      if (mounted) setState(() => _pesan = errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editKat = _edit?.kategoriId;
    final kategori = widget.data.kategori.where((k) => k.tipe == 'keluar' && k.kodeSistem == null && (k.aktif || k.id == editKat)).toList();
    final akunPilihan = _akun.where((a) => a.aktif || a.id == _akunId).toList();
    final namaAkun = _akun.where((a) => a.id == _akunId).firstOrNull?.nama;
    final saran = widget.data.namaDipakai;
    final adaNota = (_edit?.nota.isNotEmpty ?? false);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubPageHeader(title: _edit != null ? 'Ubah trip' : 'Trip baru'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  LabeledField(
                    label: 'Nama trip',
                    child: TextField(
                      controller: _nama,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => _ubah(() {}),
                      decoration: InputDecoration(hintText: 'Mis. Liburan ke Malang', errorText: _err('nama'), counterText: ''),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SakuCard(
                    padding: EdgeInsets.zero,
                    child: DividedColumn(
                      children: [
                        SelectRow(
                          label: 'Tanggal',
                          value: tglPanjang(_tanggal),
                          error: _err('tanggal'),
                          onTap: () async {
                            final d = await pickDate(context, _tanggal);
                            if (d != null) _ubah(() => _tanggal = d);
                          },
                        ),
                        SelectRow(
                          label: 'Akun',
                          value: namaAkun,
                          error: _err('akunId'),
                          onTap: () async {
                            final v = await pickOne<String>(
                              context,
                              title: 'Akun untuk terima & kirim pelunasan',
                              selected: _akunId,
                              options: [for (final a in akunPilihan) PickOption(a.id, a.nama)],
                            );
                            if (v != null) _ubah(() => _akunId = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                    child: Text('Akun untuk terima & kirim pelunasan.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  ),
                  const SizedBox(height: 20),
                  const OverlineLabel('Siapa saja yang ikut?'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, p) in _peserta.indexed)
                        InputChip(
                          label: Text(p.saya ? '${p.nama} (kamu)' : p.nama),
                          avatar: p.saya ? const Icon(Icons.person_rounded, size: 18) : (p.terpakai ? const Icon(Icons.lock_outline_rounded, size: 16) : null),
                          backgroundColor: p.saya ? AppColors.inBg : AppColors.surface,
                          side: const BorderSide(color: AppColors.borderStrong),
                          onPressed: p.saya || adaNota || _saving
                              ? null
                              : () => _ubah(() {
                                  for (final q in _peserta) {
                                    q.saya = identical(q, p);
                                  }
                                }),
                          tooltip: p.saya || adaNota ? null : 'Jadikan "kamu"',
                          onDeleted: p.saya || p.terpakai ? null : () => _ubah(() => _peserta.removeAt(i)),
                          deleteButtonTooltipMessage: 'Hapus ${p.nama}',
                        ),
                    ],
                  ),
                  for (final (i, _) in _peserta.indexed)
                    if (_err('peserta.$i.nama') != null) _ErrText(_err('peserta.$i.nama')!),
                  if (_err('peserta') != null) _ErrText(_err('peserta')!),
                  if (_peserta.any((p) => p.terpakai))
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Peserta bergembok sudah dipakai di nota atau pelunasan, jadi tidak bisa dihapus.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _TambahPeserta(
                    saran: [
                      for (final n in saran)
                        if (!_peserta.any((p) => p.nama.toLowerCase() == n.toLowerCase())) n,
                    ],
                    onTambah: _tambahPeserta,
                  ),
                  const SizedBox(height: 20),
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
                    'Dipakai saat kamu mentransfer bagianmu ke teman yang sudah membayar duluan.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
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
                  BusyButton(label: _edit != null ? 'Simpan' : 'Buat trip', busy: _saving, onPressed: _simpan),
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
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.out)),
  );
}

/// Text field + autocomplete from `/split/nama` + "Tambah".
class _TambahPeserta extends StatefulWidget {
  const _TambahPeserta({required this.saran, required this.onTambah});

  final List<String> saran;
  final ValueChanged<String> onTambah;

  @override
  State<_TambahPeserta> createState() => _TambahPesertaState();
}

class _TambahPesertaState extends State<_TambahPeserta> {
  TextEditingController? _ctrl;
  FocusNode? _focus;

  void _submit() {
    final c = _ctrl;
    if (c == null || c.text.trim().isEmpty) return;
    widget.onTambah(c.text);
    c.clear();
    _focus?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Autocomplete<String>(
            optionsBuilder: (v) {
              final q = v.text.trim().toLowerCase();
              if (q.isEmpty) return const [];
              return widget.saran.where((n) => n.toLowerCase().contains(q)).take(6);
            },
            onSelected: (n) {
              widget.onTambah(n);
              _ctrl?.clear();
            },
            fieldViewBuilder: (context, controller, focus, onSubmit) {
              _ctrl = controller;
              _focus = focus;
              return TextField(
                controller: controller,
                focusNode: focus,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: 'Nama teman'),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(height: 48, child: OutlineBtn('Tambah', height: 48, onPressed: _submit)),
      ],
    );
  }
}
