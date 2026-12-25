"""Your speed changes as small, repeatable edits (Level 10 Optimizer). Each one checks first, so running it twice changes
nothing, and a fresh copy of your repo gets every change again. Usage: python tools/optimize.py (applies all 4)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _edit(rel, test, old, new):
    p = os.path.join(ROOT, rel); s = open(p, encoding="utf-8").read()
    if test in s:
        return False
    assert old in s, f"{rel}: the line to change was not found"
    open(p, "w", encoding="utf-8").write(s.replace(old, new, 1))
    return True


def index():
    """Day 4: the label index (lib/index.dart): Store keeps every line once, search by label reads only its rows."""
    a = _edit("lib/store.dart", "import 'index.dart';", "import 'dart:io';\n", "import 'dart:io';\nimport 'index.dart';   // v2.4: the label index (Level 10)\n")
    b = _edit("lib/store.dart", "final index = Index();", "  late int _next;\n", "  late int _next;\n  final index = Index();   // v2.4: the label index\n")
    c = _edit("lib/store.dart", "index.add(l, _parse(l))", "    _next = file.readAsLinesSync().where((l) => l.trim().isNotEmpty).length + 1;\n",
              "    final all = file.readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();   // v2.4: read once into the index\n"
              "    for (final l in all) { index.add(l, _parse(l)); }\n    _next = all.length + 1;\n")
    d = _edit("lib/store.dart", "index.add(line, row)", "    file.writeAsStringSync('${jsonEncode(row)}\\n', mode: FileMode.append, flush: true);\n",
              "    final line = jsonEncode(row);\n    file.writeAsStringSync('$line\\n', mode: FileMode.append, flush: true);\n    index.add(line, row);   // v2.4\n")
    e = _edit("lib/store.dart", "index.newest(label, n)", OLD_RECENT, NEW_RECENT)
    f = _edit("lib/f_search.dart", "store.recent(limit, label)", OLD_SEARCH, NEW_SEARCH)
    return any((a, b, c, d, e, f))


OLD_RECENT = '''  List<Map<String, dynamic>> recent(int n) {
    final lines = file.readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
    return [for (final l in lines.reversed.take(n)) _parse(l)];
  }
'''
NEW_RECENT = '''  /// v2.4: one label only if you ask (null = any), from the index: only the rows returned are parsed.
  List<Map<String, dynamic>> recent(int n, [String? label]) => [for (final l in index.newest(label, n)) _parse(l)];
'''
OLD_SEARCH = '''  final res = [
    for (final r in store.recent(1 << 30)) if (label == null || r['label'] == label) {'id': r['id'], 'input': r['input'], 'output': r['output']}
  ].take(limit).toList();                                            // recent() = newest first
'''
NEW_SEARCH = '''  final res = [for (final r in store.recent(limit, label)) {'id': r['id'], 'input': r['input'], 'output': r['output']}];   // v2.4: newest first, from the index
'''


def stats():
    """Day 5: /api/stats from the index's running totals (lib/f_stats_fast.dart in place of f_stats.dart)."""
    index()
    a = _edit("lib/v2.dart", "import 'f_stats_fast.dart';", "import 'f_stats.dart';\n", "import 'f_stats_fast.dart';   // v2.4: stats from the index\n")
    b = _edit("lib/v2.dart", "search, statsFast,", "search, stats,", "search, statsFast,")
    return a or b


def cache():
    """Day 6: the app answers repeats from lib/cache.dart."""
    a = _edit("lib/web.dart", "import 'cache.dart';", "import 'check.dart';\n", "import 'cache.dart';   // v2.4\nimport 'check.dart';\n")
    b = _edit("lib/web.dart", "predictor = cachedPredict;", "predictor = predict;", "predictor = cachedPredict;   // v2.4: repeats come from the cache")
    return a or b


def gzip():
    """Day 7: the real server sends big answers gzip-compressed (lib/compress.dart)."""
    a = _edit("lib/web.dart", "import 'compress.dart';", "import 'check.dart';\n", "import 'check.dart';\nimport 'compress.dart';   // v2.4\n")
    b = _edit("lib/web.dart", "maybeGzip(req, body)", "..headers.set('X-Content-Type-Options', 'nosniff')..write(body);",
              "..headers.set('X-Content-Type-Options', 'nosniff');\n      req.response.add(maybeGzip(req, body));   // v2.4: big answers gzip-compressed")
    return a or b


STEPS = {"index": index, "stats": stats, "cache": cache, "gzip": gzip}


def apply(*names):
    """Applies the named changes (all if none). Returns the names that changed a file now."""
    return [n for n in (names or STEPS) if STEPS[n]()]


if __name__ == "__main__":
    done = apply()
    print("changed now:", ", ".join(done) or "nothing (all 4 were already in)")
    print(f"optimize: {len(STEPS)} of {len(STEPS)} speed changes in")
