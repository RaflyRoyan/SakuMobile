import 'package:flutter_test/flutter_test.dart';
import 'package:saku_mobile/api/models.dart';
import 'package:saku_mobile/utils/label.dart';

Transaksi tx(String id, String? label) => Transaksi.fromJson({'id': id, 'tipe': 'keluar', 'nominal': 1000, 'label': label});

void main() {
  test('parses Transaksi.label as null or string', () {
    expect(tx('a', null).label, isNull);
    expect(Transaksi.fromJson({'id': 'b'}).label, isNull, reason: 'missing field');
    expect(tx('c', 'Liburan Jogja').label, 'Liburan Jogja');
  });

  test('parses LabelDipakai and RingkasanLabel', () {
    final l = LabelDipakai.fromJson({'label': 'Liburan Jogja', 'jumlah': 12});
    expect((l.label, l.jumlah), ('Liburan Jogja', 12));

    final r = RingkasanLabel.fromJson({
      'label': 'Liburan Jogja',
      'jumlah': 4,
      'masuk': 40000,
      'keluar': 650000,
      'dari': '2026-11-08',
      'sampai': '2026-11-10',
      'perKategori': [
        {'kategoriId': 'KT-1', 'kategoriNama': 'Hotel', 'nominal': 600000},
        {'kategoriId': 'KT-2', 'kategoriNama': 'Makan', 'nominal': 50000},
      ],
    });
    expect(r.jumlah, 4);
    expect(r.masuk, 40000);
    expect(r.keluar, 650000);
    expect((r.dari, r.sampai), ('2026-11-08', '2026-11-10'));
    expect(r.perKategori.map((k) => (k.kategoriNama, k.nominal)), [('Hotel', 600000), ('Makan', 50000)]);

    final kosong = RingkasanLabel.fromJson({'label': 'X', 'jumlah': 0, 'masuk': 0, 'keluar': 0, 'dari': null, 'sampai': null, 'perKategori': []});
    expect(kosong.dari, isNull);
    expect(kosong.sampai, isNull);
    expect(kosong.perKategori, isEmpty);
  });

  test('TransaksiInput sends label only when asked', () {
    TransaksiInput input({String? label, bool sertakan = false}) =>
        TransaksiInput(tipe: TipeTransaksi.keluar, tanggal: '2026-11-09', akunId: 'AK-1', kategoriId: 'KT-1', nominal: 1000, label: label, sertakanLabel: sertakan);
    expect(input().toJson().containsKey('label'), isFalse, reason: 'missing = keep old label');
    expect(input(sertakan: true).toJson(), containsPair('label', null));
    expect(input(label: 'Renovasi', sertakan: true).toJson(), containsPair('label', 'Renovasi'));
  });

  test('sheet starts with the shared label, else empty', () {
    expect(labelAwal([tx('a', 'Liburan Jogja'), tx('b', 'Liburan Jogja')]), 'Liburan Jogja');
    expect(labelAwal([tx('a', 'Liburan Jogja'), tx('b', 'Renovasi')]), '');
    expect(labelAwal([tx('a', 'Liburan Jogja'), tx('b', null)]), '');
    expect(labelAwal([tx('a', null), tx('b', null)]), '');
    expect(labelAwal(const []), '');
  });

  test('suggestions: contains, case-insensitive, max 8', () {
    final semua = [for (var i = 0; i < 10; i++) LabelDipakai(label: 'Liburan $i', jumlah: 10 - i)] + const [LabelDipakai(label: 'Renovasi', jumlah: 1)];
    expect(saranLabel(semua, ''), hasLength(8));
    expect(saranLabel(semua, 'LIBURAN').map((l) => l.label), [for (var i = 0; i < 8; i++) 'Liburan $i']);
    expect(saranLabel(semua, 'novas').map((l) => l.label), ['Renovasi']);
    expect(saranLabel(semua, ' reno ').single.label, 'Renovasi');
    expect(saranLabel(semua, 'xyz'), isEmpty);
  });

  test('picking a label switches to all periods; clearing it goes back to the active one', () {
    final lama = Periode.fromJson({'id': 'PR-lama', 'nama': 'Oktober'});
    var f = const FilterRiwayat().pilihPeriode(lama);
    expect(f.periodeId, 'PR-lama');

    f = f.pilihLabel('Liburan Jogja');
    expect(f.label, 'Liburan Jogja');
    expect(f.semuaPeriode, isTrue);
    expect(f.periodeId, 'semua');
    expect(f.namaPeriode, 'Semua periode');

    f = f.hapusLabel();
    expect(f.label, isNull);
    expect(f.semuaPeriode, isFalse);
    expect(f.periodeId, isNull, reason: 'active period');
    expect(f.namaPeriode, 'Periode aktif');
  });
}
