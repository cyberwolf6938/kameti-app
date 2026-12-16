/// Formats an amount with Pakistani/Indian digit grouping, e.g. 120000 -> "Rs. 1,20,000".
String formatRs(int amount) {
  final s = amount.abs().toString();
  final sign = amount < 0 ? '-' : '';
  if (s.length <= 3) return 'Rs. $sign$s';

  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return 'Rs. $sign${parts.join(',')},$last3';
}

/// True when the text contains Arabic-script characters (Urdu).
bool isUrdu(String text) => RegExp(r'[؀-ۿ]').hasMatch(text);
