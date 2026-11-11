import 'package:flutter_test/flutter_test.dart';
import 'package:saku_mobile/api/models.dart';
import 'package:saku_mobile/utils/setor_tabungan.dart';

Akun akun(String id, {int? saldo, bool dipilih = true, bool aktif = true}) =>
    Akun(id: id, nama: id, jenis: 'bank', urutan: 0, aktif: aktif, saldo: saldo, dipilih: dipilih);

Map<String, dynamic> riwayatJson(Object? jenis) => {
  'id': 'TB-1',
  'tanggal': '2026-11-09',
  'jenis': jenis,
  'periodeNama': 'Gajian Okt 2026',
  'akunId': 'AK-bca',
  'akunNama': 'BCA',
  'nominal': 500000,
  'keterangan': 'Dana darurat',
  'transaksiId': 'TR-1',
  'bisaHapus': true,
};

Map<String, dynamic> txJson(Object? kode) => {
  'id': 'TR-1',
  'periodeId': 'PR-aktif',
  'tanggal': '2026-11-09',
  'tipe': 'keluar',
  'akunId': 'AK-bca',
  'akunNama': 'BCA',
  'kategoriId': 'KT-st',
  'kategoriNama': 'Setor Tabungan',
  'kodeSistem': kode,
  'nominal': 500000,
  'biayaAdmin': 0,
  'deskripsi': 'Dana darurat',
  'label': null,
};

void main() {
  group('parsing', () {
    test('RiwayatTabungan.jenis: setor, simpan, tarik, unknown', () {
      final setor = RiwayatTabungan.fromJson(riwayatJson('setor'));
      final simpan = RiwayatTabungan.fromJson(riwayatJson('simpan'));
      final tarik = RiwayatTabungan.fromJson(riwayatJson('tarik'));
      expect(setor.jenisTabungan, JenisTabungan.setor);
      expect(simpan.jenisTabungan, JenisTabungan.simpan);
      expect(tarik.jenisTabungan, JenisTabungan.tarik);
      expect(setor.masuk && simpan.masuk, isTrue);
      expect(tarik.masuk, isFalse);
      expect(simpan.bisaHapus, isTrue);

      final aneh = RiwayatTabungan.fromJson(riwayatJson('bunga'));
      expect(aneh.jenisTabungan, JenisTabungan.lainnya);
      expect(aneh.jenis, 'bunga');
      expect(RiwayatTabungan.fromJson(riwayatJson(null)).jenisTabungan, JenisTabungan.lainnya);
    });

    test('kodeSistem SETOR_TABUNGAN on Kategori and Transaksi', () {
      final k = Kategori.fromJson({'id': 'KT-st', 'nama': 'Setor Tabungan', 'tipe': 'keluar', 'kodeSistem': 'SETOR_TABUNGAN', 'aktif': true});
      expect(k.kodeSistem, KodeSistem.setorTabungan);
      expect(k.milikTabungan, isTrue);

      final t = Transaksi.fromJson(txJson('SETOR_TABUNGAN'));
      expect(t.isSetorTabungan, isTrue);
      expect(t.isTarikTabungan, isFalse);
      expect(t.milikTabungan, isTrue);

      final unknown = Transaksi.fromJson(txJson('KODE_BARU'));
      expect(unknown.kodeSistem, 'KODE_BARU');
      expect(unknown.milikTabungan, isFalse);
    });

    test('RingkasanAkun.ditabung present or missing (→ 0)', () {
      final base = {'akunId': 'AK-bca', 'nama': 'BCA', 'jenis': 'bank', 'saldoAwal': 1000000, 'masuk': 0, 'keluar': 0, 'biayaAdmin': 0, 'saldoAkhir': 500000};
      expect(RingkasanAkun.fromJson({...base, 'ditabung': 500000}).ditabung, 500000);
      expect(RingkasanAkun.fromJson(base).ditabung, 0);
    });
  });

  test('milik menu Tabungan: TARIK_TABUNGAN or SETOR_TABUNGAN only', () {
    expect(KodeSistem.milikTabungan('TARIK_TABUNGAN'), isTrue);
    expect(KodeSistem.milikTabungan('SETOR_TABUNGAN'), isTrue);
    expect(KodeSistem.milikTabungan(null), isFalse);
    expect(KodeSistem.milikTabungan('LAINNYA'), isFalse);
    expect(Transaksi.fromJson(txJson('TARIK_TABUNGAN')).milikTabungan, isTrue);
    expect(Transaksi.fromJson(txJson(null)).milikTabungan, isFalse);
  });

  group('form setor', () {
    test('only picked accounts with a positive balance', () {
      final list = akunBisaSetor([
        akun('A', saldo: 100),
        akun('B', saldo: 0),
        akun('C', saldo: -5),
        akun('D', saldo: 100, dipilih: false),
        akun('E'),
        akun('F', saldo: 300),
      ]);
      expect(list.map((a) => a.id), ['A', 'F']);
    });

    test('default account also applies when the list arrives late', () {
      // Sheet opened before /akun answered: nothing to pick yet.
      expect(akunDefaultSetor(akunBisaSetor(const []), null), isNull);
      // Data arrives: the first eligible account becomes the default.
      final pilihan = akunBisaSetor([akun('B', saldo: 0), akun('A', saldo: 100), akun('F', saldo: 300)]);
      expect(akunDefaultSetor(pilihan, null), 'A');
      // A valid user choice is kept; a stale one falls back to the first.
      expect(akunDefaultSetor(pilihan, 'F'), 'F');
      expect(akunDefaultSetor(pilihan, 'B'), 'A');
    });

    test('button: enabled only for 0 < nominal ≤ saldo ("Semua saldo" = saldo is allowed)', () {
      expect(bisaSetor(null, 1000), isFalse);
      expect(bisaSetor(0, 1000), isFalse);
      expect(bisaSetor(1, 1000), isTrue);
      expect(bisaSetor(1000, 1000), isTrue);
      expect(bisaSetor(1001, 1000), isFalse);
    });

    test('date range: period start .. today + 31', () {
      final p = Periode(id: 'PR', nama: 'P', tanggalMulai: '2026-10-25', keterangan: '', aktif: true);
      final r = rentangTanggalSetor(p, today: DateTime(2026, 11, 9));
      expect(r.first, DateTime(2026, 10, 25));
      expect(r.last, DateTime(2026, 12, 10));
    });
  });
}
