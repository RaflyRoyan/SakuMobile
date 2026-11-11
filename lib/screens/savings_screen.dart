import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/setor_tabungan.dart';
import '../widgets/async_view.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/kategori_picker.dart';

class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key});

  Future<void> _hapus(BuildContext context, RiwayatTabungan r) async {
    final simpan = r.jenisTabungan == JenisTabungan.simpan;
    final ok = await showSakuSheet<bool>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(simpan ? 'Hapus setor tabungan?' : 'Batalkan tarik tabungan?', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Text(
              simpan
                  ? 'Setor ${rupiah(r.nominal)} dari ${r.akunNama} dan transaksi keluarnya akan dihapus. Saldo akun kembali bertambah.'
                  : '${rupiah(r.nominal)} dari ${r.akunNama}. Transaksi pemasukan Tarik Tabungan ikut dihapus.',
              style: const TextStyle(fontSize: 14, color: AppColors.inkSoft, height: 1.5)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: OutlineBtn('Batal', height: 50, radius: 14, fontSize: 15, onPressed: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton('Hapus', height: 50, color: AppColors.out, onPressed: () => Navigator.pop(ctx, true))),
          ]),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await runAction(context, () => context.api.hapusTabungan(r.id), success: simpan ? 'Setor tabungan dihapus' : 'Tarik tabungan dibatalkan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<(Tabungan, Periode?)>(
      load: () async {
        final api = context.api;
        final r = await (api.tabungan(), api.periodeAktif()).wait;
        return r;
      },
      builder: (context, data, _) {
        final (t, periode) = data;
        final riwayat = t.riwayat.where((r) => r.nominal != 0).toList();
        return DefaultTextStyle.merge(
          style: const TextStyle(fontFeatures: AppTheme.tabular),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              const Text('Tabungan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.deep, borderRadius: BorderRadius.circular(22)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Total tabungan', style: TextStyle(fontSize: 13, color: AppColors.mintText)),
                    const SizedBox(height: 4),
                    Text(rupiah(t.total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: Colors.white)),
                    const SizedBox(height: 6),
                    const Text('Setor kapan saja dari saldo akun, sisanya masuk otomatis saat tutup buku.', style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.mintText)),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: FilledButton(
                            onPressed: periode == null ? null : () => showSakuSheet<void>(context, builder: (_) => SetorSheet(periode: periode)),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.mint,
                              foregroundColor: AppColors.deep,
                              disabledBackgroundColor: Colors.white.withValues(alpha: 0.12),
                              disabledForegroundColor: AppColors.mintText,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            child: const Text('Setor sekarang'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: t.perAkun.any((a) => a.saldo > 0)
                            ? () => showSakuSheet<void>(context, builder: (_) => _TarikSheet(perAkun: t.perAkun.where((a) => a.saldo > 0).toList()))
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          disabledForegroundColor: AppColors.mintText,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Tarik tabungan'),
                      ),
                    ),
                      ),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader('Per akun'),
              if (t.perAkun.isEmpty)
                const SakuCard(child: Text('Belum ada tabungan. Setor sekarang, atau sisa saldo setiap akun masuk ke sini saat periode ditutup.', style: TextStyle(color: AppColors.muted)))
              else
                SakuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: DividedColumn(children: [
                    for (final a in t.perAkun)
                      _Line(
                        title: a.nama,
                        subtitle: 'Setor ${thousands(a.setor)} · Tarik ${thousands(a.tarik)}',
                        trailing: Text(rupiah(a.saldo), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: a.saldo < 0 ? AppColors.out : AppColors.ink)),
                      ),
                  ]),
                ),
              if (riwayat.isNotEmpty) ...[
                const SizedBox(height: 20),
                const SectionHeader('Riwayat'),
                SakuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: DividedColumn(children: [
                    for (final r in riwayat)
                      _Line(
                        leading: r.masuk
                            ? const IconTile(text: 'IN', bg: AppColors.inBg, fg: AppColors.primary, size: 36, radius: 10)
                            : const IconTile(text: 'OUT', bg: AppColors.outBg, fg: AppColors.out, size: 36, radius: 10),
                        title: _judul(r),
                        subtitle: r.jenisTabungan == JenisTabungan.simpan
                            ? '${r.akunNama} · ${tglPendek(r.tanggal)}'
                            : '${r.akunNama} · ${r.masuk ? 'Setor' : 'Tarik'} · ${tglPendek(r.tanggal)}',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              r.masuk ? signed(r.nominal) : signed(-r.nominal),
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: r.masuk && r.nominal >= 0 ? AppColors.primary : AppColors.out),
                            ),
                            if (r.bisaHapus)
                              IconButton(
                                tooltip: r.jenisTabungan == JenisTabungan.simpan ? 'Hapus setor' : 'Batalkan tarik',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _hapus(context, r),
                                icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.muted),
                              ),
                          ],
                        ),
                      ),
                  ]),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _TarikSheet extends StatefulWidget {
  const _TarikSheet({required this.perAkun});

  final List<TabunganAkun> perAkun;

  @override
  State<_TarikSheet> createState() => _TarikSheetState();
}

class _TarikSheetState extends State<_TarikSheet> {
  late TabunganAkun _akun = widget.perAkun.first;
  final _nominal = TextEditingController();
  final _ket = TextEditingController();
  bool _busy = false;
  Map<String, List<String>> _errors = {};
  String? _error;

  @override
  void dispose() {
    _nominal.dispose();
    _ket.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final n = parseNominal(_nominal.text);
    if (n == null || n <= 0) {
      setState(() => _errors = {'nominal': ['Nominal harus lebih dari 0.']});
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      await context.api.tarikTabungan(akunId: _akun.akunId, nominal: n, keterangan: _ket.text.trim());
      if (!mounted) return;
      context.session.dataChanged();
      showToast(context, 'Tabungan ditarik ke ${_akun.nama}.');
      Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _errors = e.errors;
        _error = e.errors.isEmpty ? e.title : null;
      });
    } catch (e) {
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = parseNominal(_nominal.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Expanded(child: Text('Tarik tabungan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: AppColors.ink)),
        ]),
        const SizedBox(height: 8),
        LabeledField(
          label: 'Dari tabungan akun',
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final id = await pickOne<String>(
                context,
                title: 'Dari tabungan akun',
                selected: _akun.akunId,
                options: [for (final a in widget.perAkun) PickOption(a.akunId, a.nama, subtitle: 'Tersedia ${rupiah(a.saldo)}')],
              );
              if (id != null) setState(() => _akun = widget.perAkun.firstWhere((a) => a.akunId == id));
            },
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.borderStrong)),
              child: Row(children: [
                Text(_akun.nama, style: const TextStyle(fontSize: 15)),
                const Spacer(),
                Text('tersedia ${rupiah(_akun.saldo)}', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                const Icon(Icons.expand_more_rounded, color: AppColors.muted),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(label: 'Nominal', child: NominalField(controller: _nominal, errorText: _errors['nominal']?.first, onChanged: (_) => setState(() {}))),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Keterangan',
          child: TextField(
            controller: _ket,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: 'Mis. Servis motor', errorText: _errors['keterangan']?.first),
          ),
        ),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Uang akan masuk ke saldo ${_akun.nama} periode aktif sebagai pemasukan '),
            const TextSpan(text: 'Tarik Tabungan', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const TextSpan(text: '.'),
          ]),
          style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          InfoNote(icon: Icons.error_outline_rounded, bg: AppColors.outBg, fg: AppColors.outText, child: Text(_error!)),
        ],
        const SizedBox(height: 16),
        BusyButton(label: n == null ? 'Tarik' : 'Tarik ${rupiah(n)}', busy: _busy, height: 52, onPressed: _submit),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.title, required this.subtitle, required this.trailing, this.leading});

  final String title;
  final String subtitle;
  final Widget trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

String _judul(RiwayatTabungan r) => switch (r.jenisTabungan) {
      JenisTabungan.simpan => r.keterangan.isNotEmpty ? 'Setor · ${r.keterangan}' : 'Setor',
      JenisTabungan.setor => r.keterangan.isNotEmpty ? r.keterangan : 'Sisa ${r.periodeNama}',
      _ => r.keterangan.isNotEmpty ? r.keterangan : 'Tarik tabungan',
    };

/// "Setor ke tabungan": moves part of an account's balance in the active period into savings.
class SetorSheet extends StatefulWidget {
  const SetorSheet({super.key, required this.periode});

  final Periode periode;

  @override
  State<SetorSheet> createState() => _SetorSheetState();
}

class _SetorSheetState extends State<SetorSheet> {
  List<Akun>? _akun;
  Object? _loadError;

  /// The user's choice; the effective account is [_terpilih] (falls back to the first one).
  String? _akunId;
  final _nominal = TextEditingController();
  final _ket = TextEditingController();
  DateTime _tanggal = todayWib();
  bool _busy = false;
  Map<String, List<String>> _errors = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _muatAkun();
  }

  Future<void> _muatAkun() async {
    if (_loadError != null) setState(() => _loadError = null);
    try {
      final list = await context.api.akun();
      if (mounted) setState(() => _akun = list);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    _nominal.dispose();
    _ket.dispose();
    super.dispose();
  }

  List<Akun> get _pilihan => akunBisaSetor(_akun ?? const []);

  Akun? get _terpilih {
    final id = akunDefaultSetor(_pilihan, _akunId);
    return _pilihan.where((a) => a.id == id).firstOrNull;
  }

  Future<void> _pickTanggal() async {
    final r = rentangTanggalSetor(widget.periode);
    final initial = _tanggal.isBefore(r.first) ? r.first : (_tanggal.isAfter(r.last) ? r.last : _tanggal);
    final d = await pickDate(context, initial, first: r.first, last: r.last);
    if (d != null) setState(() => _tanggal = d);
  }

  Future<void> _submit() async {
    final akun = _terpilih;
    final n = parseNominal(_nominal.text);
    if (akun == null || n == null || !bisaSetor(n, akun.saldo ?? 0)) return;
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    final ket = _ket.text.trim();
    try {
      await context.api.setorTabungan(akunId: akun.id, nominal: n, tanggal: ymd(_tanggal), keterangan: ket.isEmpty ? null : ket);
      if (!mounted) return;
      context.session.dataChanged();
      showToast(context, 'Disetor ke tabungan');
      Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _errors = e.errors;
        _error = e.errors.isEmpty ? e.title : null;
      });
    } catch (e) {
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final akun = _terpilih;
    final saldo = akun?.saldo ?? 0;
    final n = parseNominal(_nominal.text);
    final lebih = n != null && akun != null && n > saldo;
    final errTanggal = _errors['tanggal']?.first;
    // Flexible + scroll: the sheet may be taller than the screen (keyboard, large fonts).
    return Flexible(
      child: SingleChildScrollView(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Expanded(child: Text('Setor ke tabungan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: AppColors.ink)),
        ]),
        const SizedBox(height: 4),
        const InfoNote(
          icon: Icons.savings_outlined,
          bg: AppColors.inBg,
          fg: AppColors.primaryDark,
          child: Text('Saldo akun langsung berkurang dan masuk tabungan. Tidak dihitung sebagai pengeluaran.'),
        ),
        const SizedBox(height: 16),
        if (_akun == null && _loadError == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
        else if (_akun == null)
          ErrorState(message: errorMessage(_loadError!), onRetry: _muatAkun)
        else if (akun == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Belum ada akun dengan saldo yang bisa disetor.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          )
        else ...[
          ChipPilihan(
            label: 'Dari akun',
            options: [for (final a in _pilihan) (a.id, '${a.nama} · ${rupiah(a.saldo ?? 0)}')],
            value: akun.id,
            error: _errors['akunId']?.first,
            onChanged: (id) {
              if (id == akun.id) return;
              setState(() {
                _akunId = id;
                _nominal.clear();
              });
            },
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Nominal',
            child: NominalField(
              controller: _nominal,
              autofocus: true,
              hint: 'Saldo saat ini ${rupiah(saldo)}',
              errorText: _errors['nominal']?.first ?? (lebih ? 'Melebihi saldo ${akun.nama} (${rupiah(saldo)}).' : null),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlineBtn(
              'Semua saldo',
              onPressed: () => setState(() {
                _nominal.text = thousands(saldo);
                _nominal.selection = TextSelection.collapsed(offset: _nominal.text.length);
              }),
            ),
          ),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Tanggal',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickTanggal,
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: errTanggal != null ? AppColors.out : AppColors.borderStrong),
                ),
                child: Row(children: [
                  Expanded(child: Text(tglPanjang(_tanggal), style: const TextStyle(fontSize: 15))),
                  const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.muted),
                ]),
              ),
            ),
          ),
          if (errTanggal != null)
            Padding(padding: const EdgeInsets.only(top: 6, left: 4), child: Text(errTanggal, style: const TextStyle(fontSize: 12, color: AppColors.out))),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Keterangan (opsional)',
            child: TextField(
              controller: _ket,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: 'Mis. dana darurat', counterText: '', errorText: _errors['keterangan']?.first),
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          InfoNote(icon: Icons.error_outline_rounded, bg: AppColors.outBg, fg: AppColors.outText, child: Text(_error!)),
        ],
        const SizedBox(height: 16),
        BusyButton(label: 'Setor ke tabungan', busy: _busy, height: 52, onPressed: akun != null && bisaSetor(n, saldo) ? _submit : null),
      ],
        ),
      ),
    );
  }
}
