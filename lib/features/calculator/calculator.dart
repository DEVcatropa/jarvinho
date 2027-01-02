/// Safe arithmetic parser (no eval): + - * / % parentheses, percentages.
double calculate(String input) =>
    _Parser(input.replaceAll(',', '.').replaceAll('%', '/100').replaceAll('x', '*')).parse();

class _Parser {
  _Parser(this.s);
  final String s;
  int i = 0;
  double parse() {
    final v = expr();
    if (s.substring(i).trim().isNotEmpty) throw FormatException('Invalid: $s');
    return v;
  }
  double expr() {
    var v = term();
    while (i < s.length && (s[i] == '+' || s[i] == '-')) {
      final op = s[i++]; final r = term(); v = op == '+' ? v + r : v - r;
    }
    return v;
  }
  double term() {
    var v = factor();
    while (i < s.length && (s[i] == '*' || s[i] == '/')) {
      final op = s[i++]; final r = factor(); v = op == '*' ? v * r : v / r;
    }
    return v;
  }
  double factor() {
    while (i < s.length && s[i] == ' ') { i++; }
    if (i < s.length && s[i] == '(') { i++; final v = expr(); i++; return v; }
    if (i < s.length && s[i] == '-') { i++; return -factor(); }
    final start = i;
    while (i < s.length && RegExp(r'[0-9.]').hasMatch(s[i])) { i++; }
    return double.parse(s.substring(start, i));
  }
}
