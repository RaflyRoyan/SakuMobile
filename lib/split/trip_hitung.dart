// Pratinjau & teks bagikan Trip. Rumus bagian sama dengan server
// (server/services/trip.ts `bagianNota`); server tetap sumber kebenaran.

import '../api/models.dart';
import '../utils/format.dart';
import 'split_hitung.dart';

/// Satu baris nota untuk dihitung: harga total baris + ID peserta pemakai.
typedef ItemNota = ({int harga, List<String> peserta});

/// Bagian tiap peserta di satu nota. Porsi item dibagi rata antar pemakai,
/// pajak/servis/diskon sebanding; sisa pembulatan masuk ke [pembayarId].
({int subtotal, int total, Map<String, int> bagian}) hitungBagianNota(
  List<ItemNota> items, {
  required List<String> pesertaIds,
  required String pembayarId,
  int pajak = 0,
  int servis = 0,
  int diskon = 0,
}) {
  final indeks = {for (final (i, id) in pesertaIds.indexed) id: i};
  final pembayar = indeks[pembayarId] ?? 0;
  final h = hitungBagian(
    [
      for (final it in items) (harga: it.harga, peserta: [for (final p in it.peserta) indeks[p] ?? -1]),
    ],
    pajak: pajak,
    servis: servis,
    diskon: diskon,
    jumlahPeserta: pesertaIds.length,
    indeksSaya: pembayar,
  );
  return (subtotal: h.subtotal, total: h.total, bagian: {for (final (i, id) in pesertaIds.indexed) id: h.nominal[i]});
}

/// Ringkasan trip untuk dibagikan ke grup WhatsApp.
String teksRingkasanTrip(Trip t) {
  final b = StringBuffer()
    ..writeln('*${t.nama}*')
    ..writeln('Total ${rupiah(t.total)} · ${t.peserta.length} orang')
    ..writeln()
    ..writeln('Bagian tiap orang:');
  for (final p in t.peserta) {
    b.writeln('• ${p.nama}: ${rupiah(p.bagian)} (bayar duluan ${rupiah(p.dibayar)})');
  }
  b.writeln();
  if (t.saran.isEmpty) {
    b.write('Semua sudah impas.');
  } else {
    b.writeln('Transfer:');
    b.write([for (final s in t.saran) '• ${t.namaPeserta(s.dariId)} → ${t.namaPeserta(s.keId)}: ${rupiah(s.nominal)}'].join('\n'));
  }
  return b.toString();
}
