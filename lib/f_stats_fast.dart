// F3 Stats, fast (lib/f_stats_fast.dart, Level 10 Optimizer): the same answer as f_stats.dart, from the index's running
// totals, so no stored row is read or parsed. tools/optimize.py puts it in the features list in place of stats.
import 'feature.dart';
import 'store.dart';

final statsFast = Feature('GET', '/api/stats', false, 'How many answers, how many of each label, the average score', _handle);

Future<Reply> _handle(Store store, Map<String, String> query, List<int> body) async => reply(200, store.index.stats());
