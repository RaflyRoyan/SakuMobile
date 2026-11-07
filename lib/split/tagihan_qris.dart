import '../api/models.dart';

/// Number of paid bills shown under "Terakhir dibayar".
const jumlahLunasTampil = 5;

/// Splits the server list (newest first) into unpaid bills and the latest paid ones.
({List<TagihanQris> menunggu, List<TagihanQris> lunas}) pisahTagihan(List<TagihanQris> list) => (
      menunggu: list.where((t) => !t.lunas).toList(),
      lunas: list.where((t) => t.lunas).take(jumlahLunasTampil).toList(),
    );

/// Total nominal of unpaid bills.
int totalMenunggu(Iterable<TagihanQris> list) => list.where((t) => !t.lunas).fold(0, (n, t) => n + t.nominal);

/// Accounts offered for receiving QRIS money: active and picked in Pengaturan.
List<Akun> akunPenerima(List<Akun> akun) => akun.where((a) => a.aktif && a.dipilih).toList();

/// Income categories the user may pick (no system ones).
List<Kategori> kategoriPemasukan(List<Kategori> kategori) => kategori.where((k) => k.tipe == 'masuk' && k.aktif && k.kodeSistem == null).toList();

/// Default receiving account: the GoPay one, if any.
String? akunDefault(List<Akun> akun) => akun.where((a) => RegExp('gopay', caseSensitive: false).hasMatch(a.nama)).firstOrNull?.id;

/// Default category: the last one used on this screen, if it still exists.
String? kategoriDefault(List<Kategori> kategori, String? terakhir) => kategori.any((k) => k.id == terakhir) ? terakhir : null;
