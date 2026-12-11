import 'package:intl/intl.dart';

/// Display helpers shared by every screen (same rules as the web app).
class Fmt {
  static String _tag(String locale) => locale == 'fr' ? 'fr_FR' : 'en_GB';

  static String amountOnly(num value, String locale) {
    final s = NumberFormat.decimalPattern(_tag(locale)).format(value.round());
    // French grouping uses narrow no-break spaces; keep a regular no-break space.
    return s.replaceAll(' ', ' ');
  }

  static String money(num value, String locale, [String currency = 'XAF']) => '${amountOnly(value, locale)} $currency';

  /// Dates come as ISO strings; the app shows them in Douala time (UTC+1, no DST).
  static DateTime? _parse(String? v) {
    if (v == null || v.isEmpty) return null;
    final d = DateTime.tryParse(v);
    if (d == null) return null;
    // Date-only strings (2026-12-10) are calendar dates: keep them as is.
    if (v.length <= 10) return d;
    return d.toUtc().add(const Duration(hours: 1));
  }

  static String date(String? v, String locale) {
    final d = _parse(v);
    if (d == null) return '';
    return DateFormat('d MMM y', _tag(locale)).format(d);
  }

  static String monthYear(String? v, String locale) {
    final d = _parse(v);
    if (d == null) return '';
    return DateFormat('MMMM y', _tag(locale)).format(d);
  }

  static String dateTime(String? v, String locale) {
    final d = _parse(v);
    if (d == null) return '';
    return DateFormat('d MMM y, HH:mm', _tag(locale)).format(d);
  }

  /// Douala time of a moment: "14:05" today, "10/12 14:05" another day.
  static String clock(DateTime t) {
    final d = t.toUtc().add(const Duration(hours: 1));
    final now = DateTime.now().toUtc().add(const Duration(hours: 1));
    final hm = DateFormat('HH:mm').format(d);
    return (d.year == now.year && d.month == now.month && d.day == now.day) ? hm : '${DateFormat('dd/MM').format(d)} $hm';
  }

  static String shortDateTime(String? v, String locale) {
    final d = _parse(v);
    if (d == null) return '';
    return DateFormat('d MMM, HH:mm', _tag(locale)).format(d);
  }

  /// 237677123456 -> +237 6 77 12 34 56
  static String phone(String? msisdn) {
    if (msisdn == null || msisdn.isEmpty) return '';
    final d = msisdn.replaceAll(RegExp(r'\D'), '');
    final local = d.startsWith('237') ? d.substring(3) : d;
    if (local.length != 9) return msisdn;
    return '+237 ${local[0]} ${local.substring(1, 3)} ${local.substring(3, 5)} ${local.substring(5, 7)} ${local.substring(7)}';
  }

  /// 9 local digits -> 237XXXXXXXXX for the API.
  static String toMsisdn(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('237') && d.length > 9) d = d.substring(3);
    return '237$d';
  }

  /// 677123456 -> 6 77 12 34 56 (while typing)
  static String localPhone(String input) {
    final d = input.replaceAll(RegExp(r'\D'), '');
    final parts = <String>[];
    final cuts = [1, 3, 5, 7, 9];
    var start = 0;
    for (final c in cuts) {
      if (d.length <= start) break;
      parts.add(d.substring(start, d.length < c ? d.length : c));
      start = c;
    }
    return parts.join(' ');
  }

  /// Keeps the 9 local digits of a Cameroon number, whatever the contact's format (+237, 00237, spaces).
  /// MTN Cameroon mobile prefixes: 67x, 650-654, 680-684. Only MTN MoMo is supported for now.
  static bool isMtn(String? raw) {
    if (raw == null) return false;
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('00237')) d = d.substring(5);
    if (d.startsWith('237') && d.length == 12) d = d.substring(3);
    return RegExp(r'^6(7\d|5[0-4]|8[0-4])\d{6}$').hasMatch(d);
  }

  static String localDigits(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('00237')) {
      d = d.substring(5);
    } else if (d.startsWith('237') && d.length == 12) {
      d = d.substring(3);
    }
    return d.length == 9 ? d : '';
  }

  static String initials(String? first, [String? last]) {
    final a = (first ?? '').isNotEmpty ? first![0] : '';
    final b = (last ?? '').isNotEmpty ? last![0] : '';
    final s = (a + b).toUpperCase();
    return s.isEmpty ? 'MW' : s;
  }

  static String initialsOf(String? name) {
    if (name == null) return '';
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    return words.map((w) => w[0]).join().toUpperCase();
  }

  static String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static String todayIso([int offsetDays = 0]) => isoDate(DateTime.now().add(Duration(days: offsetDays)));
}
