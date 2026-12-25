// Level 10 Optimizer: 4 tests for the speed work (index, stats, cache, gzip). Run: python tools/run_tests.py
import 'dart:convert';
import 'dart:io';
import '../lib/auth.dart';
import '../lib/cache.dart';
import '../lib/check.dart';
import '../lib/core.dart';
import '../lib/web.dart' as web;

final key = ['perf', 'test', 'only'].join('-');   // a practice key, only for this run
var mySet = 1;
late String base;

void check(bool ok, String what) {
  if (!ok) throw StateError(what);
}

Future<(int, List<int>, HttpHeaders)> send(String method, String path, {Object? body, bool gzipOk = false}) async {
  final c = HttpClient()..autoUncompress = false;
  try {
    final rq = await c.openUrl(method, Uri.parse('$base$path'));
    rq.headers.set('X-API-Key', key);
    rq.headers.set('Accept-Encoding', gzipOk ? 'gzip' : 'identity');
    if (body != null) rq.write(jsonEncode(body));
    final rs = await rq.close();
    final bytes = <int>[];
    await for (final chunk in rs) { bytes.addAll(chunk); }
    return (rs.statusCode, bytes, rs.headers);
  } finally {
    c.close();
  }
}

Future<Map<String, dynamic>> get(String path) async => jsonDecode(utf8.decode((await send('GET', path)).$2)) as Map<String, dynamic>;

Future<int> parsed() async => ((await get('/metrics'))['rows_parsed'] as num).toInt();

/// One app with 60 answers for all 4 tests (they only read).
Future<void> start() async {
  final d = Directory('data/perftest');
  if (d.existsSync()) d.deleteSync(recursive: true);
  final s = await web.start(0, sha256Hex(key), 100000, d.path);
  base = 'http://127.0.0.1:${s.port}';
  for (var k = 0, saved = 0; saved < 60 && k < 900; k++) {
    if ((await send('POST', '/api/predict', body: sample(mySet, k))).$1 == 200) saved++;
  }
}

Future<void> searchUsesTheIndex() async {
  final first = ((await get('/api/search?limit=1'))['results'] as List).first as Map;
  final label = '${(first['output'] as Map)['label']}';
  final a = await parsed();
  final r = await get('/api/search?limit=5&label=${Uri.encodeQueryComponent(label)}');
  final used = await parsed() - a;
  check((r['count'] as int) >= 1 && used == r['count'], 'search by label reads only the rows it returns (read $used)');
}

Future<void> statsMatchACount() async {
  final a = await parsed(); final s = await get('/api/stats'); final used = await parsed() - a;
  final lines = File('data/perftest/answers.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
  final scores = [for (final l in lines) if ((jsonDecode(l)['output'] as Map)['score'] is num) (jsonDecode(l)['output'] as Map)['score'] as num];
  final avg = scores.isEmpty ? null : (scores.reduce((x, y) => x + y) / scores.length * 10).round() / 10;
  check(used == 0 && s['total'] == lines.length && '$avg' == '${s['avg_score']}', 'stats: same total and average, 0 rows parsed');
}

Future<void> cacheGivesCopies() async {
  cacheClear();
  var clean = <String, Object>{};
  for (var k = 0; k < 600; k++) {
    final (c, errs) = validate(sample(mySet, k), fields);
    if (errs.isEmpty) { clean = c; break; }
  }
  final a = cachedPredict(clean); a['label'] = 'changed';
  final b = cachedPredict(clean);
  check(jsonEncode(b) == jsonEncode(predict(clean)) && cacheHits == 1 && cacheMisses == 1, 'a repeat comes from the cache, as a copy');
}

Future<void> gzipOnlyWhenAskedAndBig() async {
  final z = await send('GET', '/api/search?limit=100', gzipOk: true), p = await send('GET', '/api/search?limit=100');
  final small = await send('GET', '/api/stats', gzipOk: true);
  final back = gzip.decode(z.$2);
  check(z.$3.value('Content-Encoding') == 'gzip' && utf8.decode(back) == utf8.decode(p.$2) && z.$2.length < p.$2.length
      && small.$3.value('Content-Encoding') == null && p.$3.value('Content-Encoding') == null, 'gzip only for big answers when asked');
}

Future<void> main(List<String> a) async {
  mySet = int.parse(a[0]);
  await start();
  final tests = <(String, Future<void> Function())>[
    ('search by label uses the index', searchUsesTheIndex), ('stats match a count', statsMatchACount),
    ('cache gives copies', cacheGivesCopies), ('gzip only when asked and big', gzipOnlyWhenAskedAndBig),
  ];
  var passed = 0;
  for (final (name, t) in tests) {
    var ok = true; var why = '';
    try { await t(); } catch (e) { ok = false; why = ': $e'; }
    if (ok) passed++;
    print('${ok ? 'PASS' : 'FAIL'} $name$why');
  }
  print('passed=$passed');
  print('total=${tests.length}');
  exit(0);
}
