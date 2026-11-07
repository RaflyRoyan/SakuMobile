import 'package:flutter_test/flutter_test.dart';
import 'package:saku_mobile/api/models.dart';
import 'package:saku_mobile/split/tagihan_qris.dart';

TagihanQris t(String id, int nominal, {bool lunas = false}) => TagihanQris.fromJson({
      'id': id,
      'tanggal': '2026-11-06',
      'nominal': nominal,
      'keterangan': '',
      'akunId': 'AK-gp',
      'akunNama': 'GoPay',
      'kategoriId': 'KT-jualan',
      'kategoriNama': 'Jualan',
      'lunas': lunas,
      'transaksiId': lunas ? 'TR-$id' : null,
    });

Akun akun(String id, String nama, {bool aktif = true, bool dipilih = true}) => Akun(id: id, nama: nama, jenis: 'ewallet', urutan: 0, aktif: aktif, dipilih: dipilih);

Kategori kat(String id, String tipe, {String? kode, bool aktif = true}) => Kategori(id: id, nama: id, tipe: tipe, kodeSistem: kode, aktif: aktif);

void main() {
  test('parses TagihanQris with null transaksiId and empty keterangan', () {
    final x = TagihanQris.fromJson({
      'id': 'TQ-2hjkyjue',
      'tanggal': '2026-11-06',
      'nominal': 25000,
      'keterangan': '',
      'akunId': 'AK-1',
      'akunNama': 'GoPay',
      'kategoriId': 'KT-1',
      'kategoriNama': 'Jualan',
      'lunas': false,
      'transaksiId': null,
    });
    expect(x.id, 'TQ-2hjkyjue');
    expect(x.nominal, 25000);
    expect(x.keterangan, '');
    expect(x.lunas, isFalse);
    expect(x.transaksiId, isNull);
    expect(x.akunNama, 'GoPay');
    expect(x.kategoriNama, 'Jualan');

    final paid = TagihanQris.fromJson({'id': 'TQ-1', 'nominal': 1000, 'keterangan': 'Kaos L', 'lunas': true, 'transaksiId': 'TR-9'});
    expect(paid.lunas, isTrue);
    expect(paid.transaksiId, 'TR-9');
    expect(paid.keterangan, 'Kaos L');
  });

  test('splits waiting bills from the 5 latest paid ones, keeping server order', () {
    final list = [
      t('a', 1000),
      for (var i = 0; i < 7; i++) t('p$i', 500, lunas: true),
      t('b', 2500),
    ];
    final (:menunggu, :lunas) = pisahTagihan(list);
    expect(menunggu.map((x) => x.id), ['a', 'b']);
    expect(lunas.map((x) => x.id), ['p0', 'p1', 'p2', 'p3', 'p4']);
    expect(totalMenunggu(list), 3500);
    expect(totalMenunggu(const []), 0);
  });

  test('default akun is the GoPay one among active, picked accounts', () {
    final list = akunPenerima([
      akun('AK-bca', 'BCA'),
      akun('AK-gp-off', 'GoPay lama', aktif: false),
      akun('AK-gp', 'Saldo gopay'),
      akun('AK-ovo', 'OVO', dipilih: false),
    ]);
    expect(list.map((a) => a.id), ['AK-bca', 'AK-gp']);
    expect(akunDefault(list), 'AK-gp');
    expect(akunDefault([akun('AK-bca', 'BCA')]), isNull);
  });

  test('default kategori is the last used one if it still exists', () {
    final list = kategoriPemasukan([
      kat('KT-jualan', 'masuk'),
      kat('KT-makan', 'keluar'),
      kat('KT-sys', 'masuk', kode: 'TARIK_TABUNGAN'),
      kat('KT-off', 'masuk', aktif: false),
    ]);
    expect(list.map((k) => k.id), ['KT-jualan']);
    expect(kategoriDefault(list, 'KT-jualan'), 'KT-jualan');
    expect(kategoriDefault(list, 'KT-off'), isNull);
    expect(kategoriDefault(list, null), isNull);
  });
}
