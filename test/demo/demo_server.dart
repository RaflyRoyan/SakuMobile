// In-memory Saku API with the demo data from docs/video-promosi.md.
// Used only by test/demo/main_demo.dart to record the promo video; it never
// touches the real API. Shapes follow test/fake_server.dart.

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saku_mobile/api/api_client.dart';
import 'package:saku_mobile/api/saku_api.dart';
import 'package:saku_mobile/split/qris.dart';

const _periode = {
  'id': 'PR-nov',
  'nama': 'November 2026',
  'tanggalMulai': '2026-10-25',
  'tanggalSelesai': null,
  'keterangan': '',
  'aktif': true,
};
const _pengguna = {'id': 'US-1', 'username': 'dinda', 'nama': 'Dinda', 'peran': 'admin', 'aktif': true, 'lastLogin': null};

Map<String, dynamic> _akun(String id, String nama, String jenis, int saldo, int urutan) =>
    {'id': id, 'nama': nama, 'jenis': jenis, 'urutan': urutan, 'aktif': true, 'saldo': saldo, 'dipilih': true, 'urutanSaya': urutan};

final _akunList = [
  _akun('AK-bca', 'BCA', 'bank', 4250000, 1),
  _akun('AK-mdr', 'Mandiri', 'bank', 2180000, 2),
  _akun('AK-jgo', 'Jago', 'bank', 1240000, 3),
  _akun('AK-gp', 'GoPay', 'ewallet', 450000, 4),
];
String _akunNama(String id) => _akunList.firstWhere((a) => a['id'] == id)['nama'] as String;

const _kategori = [
  ('KT-kopi', 'Kopi', 'keluar', 'KK-mm', 'Makan & Minum'),
  ('KT-makan', 'Makan', 'keluar', 'KK-mm', 'Makan & Minum'),
  ('KT-bensin', 'Bensin', 'keluar', 'KK-tr', 'Transportasi'),
  ('KT-parkir', 'Parkir', 'keluar', 'KK-tr', 'Transportasi'),
  ('KT-film', 'Nonton', 'keluar', 'KK-hb', 'Hiburan'),
  ('KT-langganan', 'Langganan', 'keluar', 'KK-hb', 'Hiburan'),
  ('KT-belanja', 'Belanja bulanan', 'keluar', 'KK-kb', 'Kebutuhan'),
  ('KT-gaji', 'Gaji', 'masuk', null, null),
  ('KT-freelance', 'Freelance', 'masuk', null, null),
  ('KT-jualan', 'Jualan', 'masuk', null, null),
];
String? _katNama(String? id) => id == null ? null : _kategori.where((k) => k.$1 == id).firstOrNull?.$2;

int _seq = 100;

Map<String, dynamic> _tx(String tanggal, String tipe, int nominal, String desk,
        {String? kategoriId, String akunId = 'AK-gp', String? tujuanId, int admin = 0, String? id}) =>
    {
      'id': id ?? 'TR-${_seq++}',
      'periodeId': 'PR-nov',
      'tanggal': tanggal,
      'tipe': tipe,
      'akunId': akunId,
      'akunNama': _akunNama(akunId),
      'akunTujuanId': tujuanId,
      'akunTujuanNama': tujuanId == null ? null : _akunNama(tujuanId),
      'kategoriId': kategoriId,
      'kategoriNama': _katNama(kategoriId),
      'kodeSistem': null,
      'nominal': nominal,
      'biayaAdmin': admin,
      'deskripsi': desk,
      'berulangId': null,
      'createdAt': null,
    };

/// Newest first, like the API.
List<Map<String, dynamic>> _seedTransaksi() => [
      _tx('2026-11-06', 'keluar', 35000, 'Makan siang', kategoriId: 'KT-makan'),
      _tx('2026-11-06', 'keluar', 30000, 'Bensin', kategoriId: 'KT-bensin', akunId: 'AK-mdr'),
      _tx('2026-11-05', 'masuk', 1500000, 'Freelance desain logo', kategoriId: 'KT-freelance', akunId: 'AK-jgo'),
      _tx('2026-11-05', 'transfer', 200000, 'Isi GoPay', akunId: 'AK-bca', tujuanId: 'AK-gp'),
      _tx('2026-11-04', 'keluar', 85000, 'Nonton bioskop', kategoriId: 'KT-film', akunId: 'AK-bca'),
      _tx('2026-11-03', 'keluar', 412000, 'Belanja bulanan', kategoriId: 'KT-belanja', akunId: 'AK-bca'),
      _tx('2026-11-02', 'keluar', 27000, 'Kopi', kategoriId: 'KT-kopi'),
      _tx('2026-11-01', 'keluar', 45000, 'Makan malam', kategoriId: 'KT-makan'),
      _tx('2026-10-31', 'keluar', 60000, 'Bensin', kategoriId: 'KT-bensin', akunId: 'AK-mdr'),
      _tx('2026-10-30', 'keluar', 150000, 'Karaoke', kategoriId: 'KT-film', akunId: 'AK-bca'),
      _tx('2026-10-29', 'keluar', 38000, 'Makan siang', kategoriId: 'KT-makan'),
      _tx('2026-10-28', 'keluar', 520000, 'Belanja dapur', kategoriId: 'KT-belanja', akunId: 'AK-bca'),
      _tx('2026-10-27', 'keluar', 25000, 'Parkir', kategoriId: 'KT-parkir', akunId: 'AK-gp'),
      _tx('2026-10-26', 'keluar', 240000, 'Makan keluarga', kategoriId: 'KT-makan', akunId: 'AK-bca'),
      _tx('2026-10-25', 'keluar', 110000, 'Bensin + servis ringan', kategoriId: 'KT-bensin', akunId: 'AK-mdr'),
    ];

// Totals shown on Beranda: 42% of (12.500.000 + 1.500.000) spent.
const _saldoAwal = 12500000;
const _masuk = 1500000;
const _pengeluaran = 5880000;
const _saldoAkhir = 8120000;

final _berulang = {
  'id': 'RB-spotify',
  'nama': 'Spotify Premium',
  'akunId': 'AK-bca',
  'akunNama': 'BCA',
  'kategoriId': 'KT-langganan',
  'kategoriNama': 'Langganan',
  'nominal': 54990,
  'tglJatuhTempo': 8,
  'ingatkanHMin': 3,
  'mulai': '2026-01',
  'selesai': null,
  'aktif': true,
  'bulan': '2026-11',
  'jatuhTempo': '2026-11-08',
  'status': 'belum',
  'transaksiId': null,
  'berlaku': true,
};
final _pengingat = [
  {'berulangId': 'RB-spotify', 'bulan': '2026-11', 'jatuhTempo': '2026-11-08', 'status': 'akan_datang', 'sisaHari': 2, 'berulang': _berulang},
];

Map<String, dynamic> _kelompok(String id, String nama, int anggaran, int terpakai, String status, List<(String, String, int)> sub) => {
      'kelompokId': id,
      'nama': nama,
      'anggaranSendiri': anggaran,
      'anggaran': anggaran,
      'terpakai': terpakai,
      'sisa': anggaran - terpakai,
      'persen': (terpakai * 100 / anggaran).round(),
      'status': status,
      'sub': [
        for (final s in sub) {'kategoriId': s.$1, 'nama': s.$2, 'anggaran': null, 'terpakai': s.$3, 'sisa': null, 'persen': null, 'status': null},
      ],
    };

final _anggaran = {
  'periodeId': 'PR-nov',
  'ada': true,
  'total': {'anggaran': 2500000, 'terpakai': 1590000, 'sisa': 910000, 'persen': 64, 'status': 'aman'},
  'kelompok': [
    _kelompok('KK-mm', 'Makan & Minum', 1700000, 765000, 'aman', [('KT-makan', 'Makan', 680000), ('KT-kopi', 'Kopi', 85000)]),
    _kelompok('KK-tr', 'Transportasi', 500000, 440000, 'hampir', [('KT-bensin', 'Bensin', 400000), ('KT-parkir', 'Parkir', 40000)]),
    _kelompok('KK-hb', 'Hiburan', 300000, 385000, 'lewat', [('KT-film', 'Nonton', 385000)]),
  ],
};

final _ringkasanKategori = {
  'pengeluaranPerKategori': [
    {'kategoriId': 'KT-belanja', 'nama': 'Belanja bulanan', 'total': 3180000, 'jumlah': 4},
    {'kategoriId': 'KT-makan', 'nama': 'Makan', 'total': 1180000, 'jumlah': 12},
    {'kategoriId': 'KT-bensin', 'nama': 'Bensin', 'total': 600000, 'jumlah': 6},
    {'kategoriId': 'KT-film', 'nama': 'Nonton', 'total': 385000, 'jumlah': 3},
    {'kategoriId': 'KT-kopi', 'nama': 'Kopi', 'total': 85000, 'jumlah': 4},
  ],
  'pengeluaranPerKelompok': [
    {'kelompokId': 'KK-kb', 'nama': 'Kebutuhan', 'total': 3180000, 'jumlah': 4, 'sub': [{'kategoriId': 'KT-belanja', 'nama': 'Belanja bulanan', 'total': 3180000, 'jumlah': 4}]},
    {
      'kelompokId': 'KK-mm',
      'nama': 'Makan & Minum',
      'total': 1265000,
      'jumlah': 16,
      'sub': [
        {'kategoriId': 'KT-makan', 'nama': 'Makan', 'total': 1180000, 'jumlah': 12},
        {'kategoriId': 'KT-kopi', 'nama': 'Kopi', 'total': 85000, 'jumlah': 4},
      ],
    },
    {'kelompokId': 'KK-tr', 'nama': 'Transportasi', 'total': 640000, 'jumlah': 7, 'sub': [{'kategoriId': 'KT-bensin', 'nama': 'Bensin', 'total': 600000, 'jumlah': 6}]},
    {'kelompokId': 'KK-hb', 'nama': 'Hiburan', 'total': 385000, 'jumlah': 3, 'sub': [{'kategoriId': 'KT-film', 'nama': 'Nonton', 'total': 385000, 'jumlah': 3}]},
    {'kelompokId': 'LAINNYA', 'nama': 'Lainnya', 'total': 410000, 'jumlah': 5, 'sub': <Object>[]},
  ],
  'pemasukanPerKategori': [
    {'kategoriId': 'KT-freelance', 'nama': 'Freelance', 'total': 1500000, 'jumlah': 1},
  ],
};

String _tlv(String id, String v) => '$id${v.length.toString().padLeft(2, '0')}$v';

/// Static QRIS for a sample merchant (not a real one, not payable).
final qrisContohDemo = () {
  final info = _tlv('00', 'ID.CO.QRIS.WWW') + _tlv('01', 'ID1023000000001');
  final body =
      '${_tlv('00', '01')}${_tlv('01', '11')}${_tlv('26', info)}${_tlv('52', '5812')}${_tlv('53', '360')}${_tlv('58', 'ID')}${_tlv('59', 'TOKO DINDA')}${_tlv('60', 'SURABAYA')}6304';
  return body + crc16(body);
}();

/// What the fake OCR "reads" from the receipt photo.
const strukBakmiGm = '''BAKMI GM
Cab. Contoh
06/11/2026 20:05
2 Bakmi Ayam Spesial      76.000
1 Bakmi Yamin             40.000
1 Pangsit Goreng          30.000
Es Teh Manis x3           24.000
Sub Total                170.000
PB1 10%                   17.000
Diskon                   -20.000
Total                    167.000
Terima kasih''';

class DemoServer {
  DemoServer() : transaksi = _seedTransaksi();

  final List<Map<String, dynamic>> transaksi;
  String? qrisPayload = qrisContohDemo;
  final tagihanQris = <Map<String, dynamic>>[];
  final splits = <Map<String, dynamic>>[];

  Map<String, dynamic> _tagihan(String id, Map b) => {
        'id': id,
        'tanggal': '2026-11-06',
        'nominal': b['nominal'],
        'keterangan': b['keterangan'] ?? '',
        'akunId': b['akunId'],
        'akunNama': _akunNama(b['akunId'] as String),
        'kategoriId': b['kategoriId'],
        'kategoriNama': _katNama(b['kategoriId'] as String?) ?? 'Jualan',
        'lunas': false,
        'transaksiId': null,
      };

  /// Turns a POST /split body (peserta by index) into the response shape (ids).
  Map<String, dynamic> _split(String id, Map b) {
    final peserta = (b['peserta'] as List).cast<Map>();
    final items = (b['items'] as List).cast<Map>();
    final subtotal = items.fold<int>(0, (s, i) => s + (i['harga'] as int));
    final pajak = (b['pajak'] as int?) ?? 0;
    final servis = (b['servis'] as int?) ?? 0;
    final diskon = (b['diskon'] as int?) ?? 0;
    final total = subtotal + pajak + servis - diskon;
    final dasar = List<double>.filled(peserta.length, 0);
    for (final it in items) {
      final ps = (it['peserta'] as List).cast<int>();
      for (final p in ps) {
        dasar[p] += (it['harga'] as int) / ps.length;
      }
    }
    final nominal = [for (final d in dasar) subtotal == 0 ? 0 : (d * total / subtotal).round()];
    final belum = [for (var i = 0; i < peserta.length; i++) if (peserta[i]['saya'] != true) i];
    return {
      'id': id,
      'nama': b['nama'],
      'tanggal': b['tanggal'] ?? '2026-11-06',
      'akunId': b['akunId'],
      'akunNama': b['akunId'] == null ? null : _akunNama(b['akunId'] as String),
      'kategoriId': b['kategoriId'],
      'kategoriNama': _katNama(b['kategoriId'] as String?),
      'akunTerimaId': b['akunTerimaId'],
      'akunTerimaNama': b['akunTerimaId'] == null ? null : _akunNama(b['akunTerimaId'] as String),
      'subtotal': subtotal,
      'pajak': pajak,
      'servis': servis,
      'diskon': diskon,
      'total': total,
      'transaksiId': 'TR-$id',
      'items': [
        for (var i = 0; i < items.length; i++)
          {
            'id': 'IT-$i',
            'nama': items[i]['nama'],
            'qty': items[i]['qty'],
            'harga': items[i]['harga'],
            'peserta': [for (final p in (items[i]['peserta'] as List).cast<int>()) 'PS-$p'],
          },
      ],
      'peserta': [
        for (var i = 0; i < peserta.length; i++)
          {'id': 'PS-$i', 'nama': peserta[i]['nama'], 'saya': peserta[i]['saya'] == true, 'nominal': nominal[i], 'lunas': peserta[i]['saya'] == true, 'transaksiId': null},
      ],
      'belumLunas': {'jumlah': belum.length, 'nominal': belum.fold<int>(0, (s, i) => s + nominal[i])},
    };
  }

  Map<String, dynamic> get _ringkasan => {
        'periode': _periode,
        'totalSaldoAwal': _saldoAwal,
        'totalMasuk': _masuk,
        'totalPengeluaran': _pengeluaran,
        'totalSaldoAkhir': _saldoAkhir,
        'perAkun': [
          for (final a in _akunList)
            {
              'akunId': a['id'],
              'nama': a['nama'],
              'jenis': a['jenis'],
              'aktif': true,
              'saldoAwal': 0,
              'masuk': 0,
              'keluar': 0,
              'biayaAdmin': 0,
              'transferMasuk': 0,
              'transferKeluar': 0,
              'saldoAkhir': a['saldo'],
              'jumlahTransaksi': 0,
            },
        ],
        ..._ringkasanKategori,
      };

  late final client = MockClient((req) async {
    // Feels like a real network, but quick enough for the recording.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final path = req.url.path.replaceFirst('/api', '');
    final m = req.method;
    http.Response json(Object? body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});
    Map body() => jsonDecode(req.body) as Map;

    if (path.startsWith('/tagihan-qris/')) {
      final seg = path.split('/');
      final t = tagihanQris.where((t) => t['id'] == seg[2]).firstOrNull;
      if (t == null) return json({'title': 'Tagihan tidak ditemukan.', 'status': 404}, 404);
      if (m == 'GET') return json(t);
      if (m == 'DELETE') {
        tagihanQris.remove(t);
        return http.Response('', 204);
      }
      if (m == 'PUT' && seg.length == 4 && seg[3] == 'lunas') {
        final lunas = body()['lunas'] == true;
        t['lunas'] = lunas;
        t['transaksiId'] = lunas ? 'TR-qris-${t['id']}' : null;
        return json(t);
      }
    }
    if (path.startsWith('/split/') && m == 'GET' && path != '/split/nama') {
      final s = splits.where((s) => s['id'] == path.split('/')[2]).firstOrNull;
      return s == null ? json({'title': 'Tidak ditemukan', 'status': 404}, 404) : json(s);
    }
    if (path.startsWith('/transaksi/') && m == 'GET') {
      final t = transaksi.where((t) => t['id'] == path.split('/').last).firstOrNull;
      return t == null ? json({'title': 'Tidak ditemukan', 'status': 404}, 404) : json(t);
    }

    switch ((m, path)) {
      case ('GET', '/auth/status'):
        return json({'perluSetup': false});
      case ('GET', '/auth/me'):
        return json(_pengguna);
      case ('GET', '/tagihan-qris'):
        return json(tagihanQris);
      case ('POST', '/tagihan-qris'):
        final t = _tagihan('TQ-${_seq++}', body());
        tagihanQris.insert(0, t);
        return json(t, 201);
      case ('GET', '/split'):
        return json([
          for (final s in splits)
            {'id': s['id'], 'nama': s['nama'], 'tanggal': s['tanggal'], 'total': s['total'], 'jumlahPeserta': (s['peserta'] as List).length, 'belumLunas': s['belumLunas']},
        ]);
      case ('GET', '/split/nama'):
        return json(['Raka', 'Nadia']);
      case ('POST', '/split'):
        final s = _split('SP-${_seq++}', body());
        splits.insert(0, s);
        return json({...s, 'peringatan': <String>[]}, 201);
      case ('GET', '/pengaturan/qris'):
        return json(qrisPayload == null ? null : {'payload': qrisPayload, 'merchant': 'TOKO DINDA', 'kota': 'SURABAYA'});
      case ('GET', '/dashboard'):
        return json({
          'ringkasan': _ringkasan,
          'anggaran': _anggaran,
          'totalTabungan': 3450000,
          'pengingat': _pengingat,
          'transaksiTerakhir': transaksi.take(3).toList(),
        });
      case ('GET', '/transaksi'):
        final tipe = req.url.queryParameters['tipe'];
        final data = transaksi.where((t) => tipe == null || t['tipe'] == tipe).toList();
        return json({'data': data, 'total': data.length, 'halaman': 1, 'ukuran': 50});
      case ('POST', '/transaksi'):
        final b = body();
        final t = _tx('2026-11-06', b['tipe'] as String, b['nominal'] as int, (b['deskripsi'] as String?) ?? '',
            kategoriId: b['kategoriId'] as String?, akunId: b['akunId'] as String, tujuanId: b['akunTujuanId'] as String?);
        transaksi.insert(0, t);
        return json({...t, 'peringatan': <String>[]}, 201);
      case ('GET', '/akun'):
        return json(_akunList);
      case ('GET', '/akun/pilihan'):
        return json({'eksplisit': true, 'akun': _akunList});
      case ('GET', '/kategori'):
        return json([
          for (final k in _kategori)
            {'id': k.$1, 'nama': k.$2, 'tipe': k.$3, 'kodeSistem': null, 'aktif': true, 'kelompokId': k.$4, 'kelompokNama': k.$5},
        ]);
      case ('GET', '/kelompok-kategori'):
        return json([
          {'id': 'KK-mm', 'nama': 'Makan & Minum', 'urutan': 1, 'aktif': true, 'sistem': false},
          {'id': 'KK-tr', 'nama': 'Transportasi', 'urutan': 2, 'aktif': true, 'sistem': false},
          {'id': 'KK-hb', 'nama': 'Hiburan', 'urutan': 3, 'aktif': true, 'sistem': false},
          {'id': 'KK-kb', 'nama': 'Kebutuhan', 'urutan': 4, 'aktif': true, 'sistem': false},
          {'id': 'LAINNYA', 'nama': 'Lainnya', 'urutan': 99, 'aktif': true, 'sistem': true},
        ]);
      case ('GET', '/periode'):
        return json([_periode]);
      case ('GET', '/periode/aktif'):
        return json({..._periode, 'saldoAwal': []});
      case ('GET', '/periode/PR-nov/ringkasan'):
        return json(_ringkasan);
      case ('GET', '/periode/PR-nov/anggaran'):
        return json(_anggaran);
      case ('GET', '/tabungan'):
        return json({
          'total': 3450000,
          'perAkun': [
            {'akunId': 'AK-bca', 'nama': 'BCA', 'setor': 1450000, 'tarik': 0, 'saldo': 1450000},
            {'akunId': 'AK-mdr', 'nama': 'Mandiri', 'setor': 980000, 'tarik': 0, 'saldo': 980000},
            {'akunId': 'AK-jgo', 'nama': 'Jago', 'setor': 720000, 'tarik': 0, 'saldo': 720000},
            {'akunId': 'AK-gp', 'nama': 'GoPay', 'setor': 300000, 'tarik': 0, 'saldo': 300000},
          ],
          'riwayat': [
            {'id': 'TB-1', 'tanggal': '2026-10-24', 'jenis': 'setor', 'periodeId': 'PR-okt', 'periodeNama': 'Oktober 2026', 'akunId': 'AK-bca', 'akunNama': 'BCA', 'nominal': 1450000, 'keterangan': 'Sisa Oktober 2026', 'transaksiId': null, 'bisaHapus': false},
            {'id': 'TB-2', 'tanggal': '2026-10-24', 'jenis': 'setor', 'periodeId': 'PR-okt', 'periodeNama': 'Oktober 2026', 'akunId': 'AK-mdr', 'akunNama': 'Mandiri', 'nominal': 980000, 'keterangan': 'Sisa Oktober 2026', 'transaksiId': null, 'bisaHapus': false},
          ],
        });
      case ('GET', '/berulang'):
        return json([_berulang]);
      case ('GET', '/berulang/pengingat'):
        return json(_pengingat);
      case ('GET', '/pengguna'):
        return json([_pengguna]);
    }
    return json({'title': 'Tidak ditemukan: $m $path', 'status': 404}, 404);
  });

  SakuApi api() => SakuApi(ApiClient(httpClient: client, tokenStore: MemoryTokenStore('demo-token'), baseUrl: 'https://demo/api'));
}
