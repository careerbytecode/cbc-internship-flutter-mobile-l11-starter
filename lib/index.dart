// Label index (lib/index.dart, Level 10 Optimizer): every stored line is kept in memory once, with the list of lines of
// each label and running totals, so the newest answers of one label are found without parsing every row. In a database
// the same idea is one line: CREATE INDEX idx_answers_label ON answers (label, id).
class Index {
  final _lines = <String>[];
  final _byLabel = <String, List<int>>{};
  final _labels = <String, int>{};
  num _sum = 0;
  var _scored = 0;

  /// Remember one stored line (row = the same line, already parsed).
  void add(String line, Map<String, dynamic> row) {
    final label = '${row['label']}';
    (_byLabel[label] ??= <int>[]).add(_lines.length);
    _lines.add(line);
    _labels[label] = (_labels[label] ?? 0) + 1;
    final s = (row['output'] as Map)['score'];
    if (s is num) { _sum += s; _scored++; }
  }

  /// The newest n stored lines (label null = any label), newest first. Nothing is parsed here.
  List<String> newest(String? label, int n) {
    if (label == null) return _lines.reversed.take(n).toList();
    return [for (final i in (_byLabel[label] ?? const <int>[]).reversed.take(n)) _lines[i]];
  }

  int get length => _lines.length;

  /// The /api/stats answer from the running totals: 0 rows parsed. Same rounding as before.
  Map<String, Object?> stats() {
    final keys = _labels.keys.toList()..sort();
    return {'total': _lines.length, 'labels': {for (final k in keys) k: _labels[k]}, 'avg_score': _scored == 0 ? null : (_sum / _scored * 10).round() / 10};
  }
}
