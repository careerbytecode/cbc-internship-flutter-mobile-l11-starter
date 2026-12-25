// Portfolio audit (Level 9 Pro): checks every page in docs/ like a reviewer, a search engine and a screen reader would.
// 8 rules: lang on <html>, one <title>, a meta description, a viewport, exactly one <h1>, alt text on every image, every
// internal link works, and the page stays under the 30 KB budget with no scripts.
// Usage: dart run tools/audit.dart [folder] [--json]   (--json prints every page's rules and links for the day scripts)
import 'dart:convert';
import 'dart:io';

const budget = 30 * 1024;
const rules = ['lang', 'title', 'description', 'viewport', 'one h1', 'img alt', 'links work', 'budget, no scripts'];
final tagRe = RegExp(r'<([a-zA-Z][a-zA-Z0-9]*)((?:\s[^>]*)?)/?>');
final attrRe = RegExp(r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+)))?''');

String unescape(String s) =>
    s.replaceAll('&quot;', '"').replaceAll('&#x27;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

Map<String, String> attrs(String s) {
  final a = <String, String>{};
  for (final m in attrRe.allMatches(s)) {
    a.putIfAbsent(m.group(1)!.toLowerCase(), () => unescape(m.group(2) ?? m.group(3) ?? m.group(4) ?? ''));
  }
  return a;
}

/// What one page holds: the counts the 8 rules need and every link.
class Page {
  bool lang = false, desc = false, vp = false;
  int titles = 0, h1 = 0, noalt = 0, scripts = 0;
  final links = <String>[];
  Page(String src) {
    for (final m in tagRe.allMatches(src)) {
      final a = attrs(m.group(2)!);
      switch (m.group(1)!.toLowerCase()) {
        case 'html':
          lang = lang || (a['lang'] ?? '').isNotEmpty;
        case 'title':
          titles++;
        case 'meta':
          if (a['name'] == 'description' && (a['content'] ?? '').isNotEmpty) {
            desc = true;
          } else if (a['name'] == 'viewport') {
            vp = true;
          }
        case 'h1':
          h1++;
        case 'img':
          if ((a['alt'] ?? '').isEmpty) noalt++;
        case 'a':
          if ((a['href'] ?? '').isNotEmpty) links.add(a['href']!);
        case 'script':
          scripts++;
      }
    }
  }
}

bool internal(String h) => !(h.startsWith('http://') || h.startsWith('https://') || h.startsWith('mailto:') || h.startsWith('#'));

/// The 8 rules for one page (path relative to folder), in rules order.
List<bool> check(String folder, String rel, Page p) {
  final full = File('$folder/$rel');
  final here = full.parent.path;
  final linksOk = p.links.where(internal).every((h) {
    final t = Uri.file('$here/').resolve(h.split('#').first).toFilePath();
    return FileSystemEntity.typeSync(t) != FileSystemEntityType.notFound;
  });
  return [p.lang, p.titles == 1, p.desc, p.vp, p.h1 == 1, p.noalt == 0, linksOk, full.lengthSync() <= budget && p.scripts == 0];
}

void main(List<String> args) {
  final json = args.contains('--json');
  final rest = args.where((x) => x != '--json').toList();
  final folder = Directory(rest.isNotEmpty ? rest.first : 'docs').absolute.path;
  final rels = Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.html'))
      .map((f) => f.path.substring(folder.length + 1).replaceAll(r'\', '/')).toList()..sort();
  final res = <String, List<bool>>{}, pages = <String, Page>{};
  for (final rel in rels) {
    final p = Page(File('$folder/$rel').readAsStringSync());
    pages[rel] = p;
    res[rel] = check(folder, rel, p);
  }
  if (json) {
    print(jsonEncode({for (final rel in rels) rel: {'rules': [for (var i = 0; i < rules.length; i++) [rules[i], res[rel]![i]]], 'links': pages[rel]!.links}}));
    return;
  }
  var good = 0;
  for (final rel in rels) {
    final bad = [for (var i = 0; i < rules.length; i++) if (!res[rel]![i]) rules[i]];
    if (bad.isEmpty) good++;
    print((bad.isEmpty ? 'OK   ' : 'FIX  ') + rel + (bad.isEmpty ? '' : ': ${bad.join(', ')}'));
  }
  print('audit: $good of ${rels.length} pages pass all ${rules.length} rules');
  exitCode = good == rels.length ? 0 : 1;
}
