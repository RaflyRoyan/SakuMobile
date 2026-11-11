import '../api/models.dart';

/// Max label length (server rule, after trimming).
const maxLabel = 50;

/// Max suggestion chips under a label input.
const maxSaranLabel = 8;

/// Initial text of the "Beri label" sheet: the shared label when every
/// selected transaction has the same one, otherwise empty.
String labelAwal(Iterable<Transaksi> dipilih) {
  final labels = dipilih.map((t) => t.label).toSet();
  return labels.length == 1 ? labels.first ?? '' : '';
}

/// Suggestions whose name contains [ketik] (case-insensitive), at most [maks].
List<LabelDipakai> saranLabel(List<LabelDipakai> semua, String ketik, {int maks = maxSaranLabel}) {
  final q = ketik.trim().toLowerCase();
  return semua.where((l) => q.isEmpty || l.label.toLowerCase().contains(q)).take(maks).toList();
}

/// Period + label filter of Riwayat. A label spans periods, so picking one
/// switches to "Semua periode"; clearing it goes back to the active period.
class FilterRiwayat {
  const FilterRiwayat({this.periode, this.semuaPeriode = false, this.label});

  /// Specific period; null (with [semuaPeriode] false) = the active one.
  final Periode? periode;
  final bool semuaPeriode;
  final String? label;

  /// Value for `GET /transaksi?periodeId=`.
  String? get periodeId => semuaPeriode ? 'semua' : periode?.id;

  String get namaPeriode => semuaPeriode ? 'Semua periode' : periode?.nama ?? 'Periode aktif';

  FilterRiwayat pilihLabel(String label) => FilterRiwayat(label: label, semuaPeriode: true);
  FilterRiwayat hapusLabel() => const FilterRiwayat();
  FilterRiwayat pilihPeriode(Periode? p) => FilterRiwayat(periode: p, label: label);
  FilterRiwayat pilihSemuaPeriode() => FilterRiwayat(semuaPeriode: true, label: label);
}
