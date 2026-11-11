import '../api/models.dart';
import 'format.dart';

/// Pure rules for the "Setor ke tabungan" sheet.

/// Accounts the user picked that still have a positive balance this period.
List<Akun> akunBisaSetor(List<Akun> akun) => akun.where((a) => a.dipilih && a.aktif && (a.saldo ?? 0) > 0).toList();

/// Keeps [current] while it is still a valid choice, otherwise the first
/// account. Called on every build, so it also applies when the account list
/// arrives after the sheet opened.
String? akunDefaultSetor(List<Akun> pilihan, String? current) => pilihan.any((a) => a.id == current) ? current : pilihan.firstOrNull?.id;

/// The submit button is enabled only for 0 < nominal ≤ saldo.
bool bisaSetor(int? nominal, int saldo) => nominal != null && nominal > 0 && nominal <= saldo;

/// Allowed dates: from the active period's start up to today + 31 days.
({DateTime first, DateTime last}) rentangTanggalSetor(Periode periode, {DateTime? today}) {
  final t = today ?? todayWib();
  final last = t.add(const Duration(days: 31));
  final mulai = parseYmd(periode.tanggalMulai) ?? t;
  return (first: mulai.isAfter(last) ? last : mulai, last: last);
}
