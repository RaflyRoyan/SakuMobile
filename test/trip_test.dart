import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saku_mobile/api/models.dart';
import 'package:saku_mobile/split/trip_hitung.dart';

/// Contoh respons `GET /api/trip/{id}` dari docs/prompt-mobile-trip.md (repo web).
const _fixture = '''
{
  "id": "TP-ac2fmoob", "nama": "Liburan ke X", "tanggal": "2026-11-15",
  "akunId": "AK-umuvmrtr", "akunNama": "GoPay", "kategoriId": "KT-qyossm75", "kategoriNama": "Liburan",
  "total": 260000,
  "peserta": [
    { "id": "TE-1", "nama": "Saya", "saya": true, "dibayar": 150000, "bagian": 40000, "dikirim": 0, "diterima": 0, "sisa": 110000 },
    { "id": "TE-2", "nama": "Najib", "saya": false, "dibayar": 40000, "bagian": 52500, "dikirim": 0, "diterima": 0, "sisa": -12500 }
  ],
  "nota": [
    { "id": "TN-1", "nama": "Bensin", "tanggal": "2026-11-15", "pembayarId": "TE-2",
      "akunId": null, "akunNama": null, "kategoriId": null, "kategoriNama": null,
      "subtotal": 40000, "pajak": 0, "servis": 0, "diskon": 0, "total": 40000, "transaksiId": null,
      "items": [ { "id": "TI-1", "nama": "Bensin", "qty": 1, "harga": 40000, "peserta": ["TE-1", "TE-2"] } ],
      "bagian": { "TE-1": 20000, "TE-2": 20000 } }
  ],
  "bayar": [ { "id": "TY-1", "dariId": "TE-4", "keId": "TE-1", "nominal": 67500, "tanggal": "2026-11-15", "transaksiId": "TR-abc" } ],
  "saran": [ { "dariId": "TE-2", "keId": "TE-1", "nominal": 10000 } ],
  "belumLunas": { "jumlah": 1, "nominal": 10000 }
}
''';

void main() {
  group('hitungBagianNota', () {
    test('3 orang, 100.000 dibagi rata, sisa pembulatan ke pembayar (orang ke-2)', () {
      final h = hitungBagianNota(
        [
          (harga: 100000, peserta: ['A', 'B', 'C']),
        ],
        pesertaIds: ['A', 'B', 'C'],
        pembayarId: 'B',
      );
      expect([h.bagian['A'], h.bagian['B'], h.bagian['C']], [33333, 33334, 33333]);
      expect(h.total, 100000);
    });

    test('item 30.000 milik A dan 30.000 milik B, pajak 6.000', () {
      final h = hitungBagianNota(
        [
          (harga: 30000, peserta: ['A']),
          (harga: 30000, peserta: ['B']),
        ],
        pesertaIds: ['A', 'B'],
        pembayarId: 'A',
        pajak: 6000,
      );
      expect(h.bagian, {'A': 33000, 'B': 33000});
      expect(h.subtotal, 60000);
      expect(h.total, 66000);
    });

    test('skenario manual: nota Villa+Makan dibayar Saya', () {
      final h = hitungBagianNota(
        [
          (harga: 100000, peserta: ['S', 'N', 'R', 'A', 'B']),
          (harga: 50000, peserta: ['N', 'R', 'A', 'B']),
        ],
        pesertaIds: ['S', 'N', 'R', 'A', 'B'],
        pembayarId: 'S',
      );
      expect(h.bagian, {'S': 20000, 'N': 32500, 'R': 32500, 'A': 32500, 'B': 32500});
    });

    test('diskon dibagi sebanding', () {
      final h = hitungBagianNota(
        [
          (harga: 60000, peserta: ['A']),
          (harga: 40000, peserta: ['B']),
        ],
        pesertaIds: ['A', 'B'],
        pembayarId: 'B',
        diskon: 10000,
      );
      expect(h.bagian, {'A': 54000, 'B': 36000});
      expect(h.total, 90000);
    });
  });

  test('Trip.fromJson parses the API example', () {
    final t = Trip.fromJson(jsonDecode(_fixture) as Map<String, dynamic>);
    expect(t.id, 'TP-ac2fmoob');
    expect(t.akunNama, 'GoPay');
    expect(t.kategoriNama, 'Liburan');
    expect(t.total, 260000);
    expect(t.peserta, hasLength(2));
    expect(t.saya?.id, 'TE-1');
    expect(t.peserta[1].sisa, -12500);
    expect(t.peserta[1].terpakai, isTrue);
    final n = t.nota.single;
    expect(n.pembayarId, 'TE-2');
    expect(n.akunId, isNull);
    expect(n.transaksiId, isNull);
    expect(n.items.single.peserta, ['TE-1', 'TE-2']);
    expect(n.bagian, {'TE-1': 20000, 'TE-2': 20000});
    expect(t.bayar.single.transaksiId, 'TR-abc');
    expect(t.saran.single.nominal, 10000);
    expect(t.belumLunas.jumlah, 1);
    expect(t.peringatan, isEmpty);
  });

  test('Trip.fromJson accepts double numbers', () {
    final t = Trip.fromJson({
      'id': 'TP-1',
      'total': 1000.0,
      'peserta': [
        {'id': 'TE-1', 'nama': 'Saya', 'saya': true, 'sisa': -500.0},
      ],
    });
    expect(t.total, 1000);
    expect(t.peserta.single.sisa, -500);
  });

  test('NotaInput omits null akunId/kategoriId', () {
    final j = const NotaInput(
      nama: 'Bensin',
      tanggal: '2026-11-15',
      pembayarId: 'TE-2',
      items: [
        (nama: 'Bensin', qty: 1, harga: 40000, peserta: ['TE-1', 'TE-2']),
      ],
    ).toJson();
    expect(j.containsKey('akunId'), isFalse);
    expect(j.containsKey('kategoriId'), isFalse);
    expect(j['pajak'], 0);
    expect(j['items'], [
      {
        'nama': 'Bensin',
        'qty': 1,
        'harga': 40000,
        'peserta': ['TE-1', 'TE-2'],
      },
    ]);
  });

  test('TripInput sends id only for existing peserta', () {
    final j = const TripInput(
      nama: 'X',
      akunId: 'AK',
      kategoriId: 'KT',
      peserta: [(id: 'TE-1', nama: 'Saya', saya: true), (id: null, nama: 'Najib', saya: false)],
    ).toJson();
    expect(j['peserta'], [
      {'id': 'TE-1', 'nama': 'Saya', 'saya': true},
      {'nama': 'Najib', 'saya': false},
    ]);
    expect(j.containsKey('tanggal'), isFalse);
  });

  test('teksRingkasanTrip follows the WhatsApp format', () {
    final t = Trip.fromJson(jsonDecode(_fixture) as Map<String, dynamic>);
    expect(
      teksRingkasanTrip(t),
      '*Liburan ke X*\n'
      'Total Rp 260.000 · 2 orang\n'
      '\n'
      'Bagian tiap orang:\n'
      '• Saya: Rp 40.000 (bayar duluan Rp 150.000)\n'
      '• Najib: Rp 52.500 (bayar duluan Rp 40.000)\n'
      '\n'
      'Transfer:\n'
      '• Najib → Saya: Rp 10.000',
    );
    final impas = Trip.fromJson({...jsonDecode(_fixture) as Map<String, dynamic>, 'saran': <Object>[]});
    expect(teksRingkasanTrip(impas), endsWith('\n\nSemua sudah impas.'));
  });
}
