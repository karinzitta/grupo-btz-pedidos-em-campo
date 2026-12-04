/// Integer cents: the API sends prices as strings, and a double cannot sum them
/// exactly.
extension type const Money.fromCents(int cents) {
  factory Money.parse(String value) {
    final match = _pattern.firstMatch(value);
    if (match == null) {
      throw FormatException('Not a money amount', value);
    }
    final whole = int.parse(match.group(1)!);
    final fraction = (match.group(2) ?? '').padRight(2, '0');
    return Money.fromCents(whole * 100 + int.parse(fraction));
  }

  static const zero = Money.fromCents(0);

  static final _pattern = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

  Money operator +(Money other) => Money.fromCents(cents + other.cents);

  Money times(int quantity) => Money.fromCents(cents * quantity);

  String toDecimalString() =>
      '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
}
