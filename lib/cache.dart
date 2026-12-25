// Answer cache (lib/cache.dart, Level 10 Optimizer): the same input always gets the same answer, so the app keeps the
// last 256 answers in memory and skips the model for a repeat. Every caller gets its own copy, so nobody can change the
// cached answer. Check it: dart run lib/cache.dart <set> (1000 calls).
import 'dart:collection';
import 'dart:convert';
import 'check.dart';
import 'core.dart';

const cacheSize = 256;
final _data = LinkedHashMap<String, String>();   // oldest first: a hit moves to the end
var cacheHits = 0, cacheMisses = 0;

String _key(Map<String, Object> x) => jsonEncode({for (final k in (x.keys.toList()..sort())) k: x[k]});

/// predict() with a memory: a copy of the saved answer for a repeat.
Map<String, Object> cachedPredict(Map<String, Object> x) {
  final k = _key(x);
  var saved = _data.remove(k);
  if (saved != null) {
    cacheHits++;
  } else {
    cacheMisses++;
    saved = jsonEncode(predict(x));
  }
  _data[k] = saved;
  if (_data.length > cacheSize) _data.remove(_data.keys.first);   // the least recently used answer goes first
  return Map<String, Object>.from(jsonDecode(saved) as Map);       // a fresh copy every time
}

int cacheLength() => _data.length;

void cacheClear() { _data.clear(); cacheHits = 0; cacheMisses = 0; }

void main(List<String> a) {
  final set = int.parse(a.isNotEmpty ? a[0] : '1');
  final xs = <Map<String, Object>>[];
  for (var k = 0; xs.length < 50 && k < 600; k++) {
    final (clean, errs) = validate(sample(set, k), fields);
    if (errs.isEmpty) xs.add(clean);
  }
  cacheClear();
  var same = true;
  for (var i = 0; i < 1000; i++) {
    same &= jsonEncode(cachedPredict(xs[i % xs.length])) == jsonEncode(predict(xs[i % xs.length]));
  }
  final h = cacheHits, m = cacheMisses;
  final mine = cachedPredict(xs[0]); mine['label'] = 'changed by a caller';
  final safe = jsonEncode(cachedPredict(xs[0])) == jsonEncode(predict(xs[0]));
  print('hits=$h'); print('misses=$m'); print('size=${cacheLength()}'); print('same=${same && safe}');
}
