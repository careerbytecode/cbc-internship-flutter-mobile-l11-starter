// Remember every answer (lib/store.dart): one JSON line per answer in a file. At work the same 3 methods talk to a
// database (for example Firestore or PostgreSQL) and the rest of the app does not change.
import 'dart:convert';
import 'dart:io';
import 'index.dart';   // v2.4: the label index (Level 10)

var _rowsParsed = 0;

/// How many stored rows were read and parsed since the start (GET /metrics shows it as rows_parsed).
int rowsParsed() => _rowsParsed;

Map<String, dynamic> _parse(String line) {
  _rowsParsed++;
  return jsonDecode(line) as Map<String, dynamic>;
}

class Store {
  final File file;
  late int _next;
  final index = Index();   // v2.4: the label index

  Store(String path) : file = File(path) {
    file.parent.createSync(recursive: true);
    if (!file.existsSync()) file.createSync();
    final all = file.readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();   // v2.4: read once into the index
    for (final l in all) { index.add(l, _parse(l)); }
    _next = all.length + 1;
  }

  /// Save one answer: the checked input, the output and the time. Returns its id.
  int add(Map<String, Object?> input, Map<String, Object?> output) {
    final row = {'id': _next, 'at': DateTime.now().millisecondsSinceEpoch, 'input': input, 'output': output, 'label': '${output['label']}'};
    final line = jsonEncode(row);
    file.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    index.add(line, row);   // v2.4
    return _next++;
  }

  /// The newest n answers, newest first.
  /// v2.4: one label only if you ask (null = any), from the index: only the rows returned are parsed.
  List<Map<String, dynamic>> recent(int n, [String? label]) => [for (final l in index.newest(label, n)) _parse(l)];

  /// How many answers were saved (label null = all).
  int count([String? label]) => label == null ? recent(1 << 30).length : recent(1 << 30).where((r) => r['label'] == label).length;   // plain text: a label is never a pattern
}
