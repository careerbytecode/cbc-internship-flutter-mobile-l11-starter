// Portfolio site generator (Level 9 Pro): builds your portfolio website in docs/ (GitHub Pages serves that folder) from
// site/portfolio.json and your CHANGELOG.md. Plain Dart, no packages, no JavaScript on the site: fast, private and easy to read.
// Pages: index, about, resume, 404 and one case study per release (projects/v1-0.html ...), plus style.css, sitemap.xml,
// robots.txt and a share image. Every text is escaped. Usage: dart run tools/site.dart [repo folder] [out folder]
import 'dart:convert';
import 'dart:io';

/// One release from CHANGELOG.md: version, level title, its "- " lines.
class Release {
  final String ver, title;
  final List<String> lines;
  Release(this.ver, this.title, this.lines);
  String get first => lines.isEmpty ? '' : lines.first;
}

String esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#x27;');

/// Releases from CHANGELOG.md, oldest first.
List<Release> releases(String root) {
  final text = File('$root/CHANGELOG.md').readAsStringSync();
  final re = RegExp(r'^## v([0-9.]+)(?: \(([^)]*)\))?\n(.*?)(?=^## |(?![\s\S]))', multiLine: true, dotAll: true);
  final out = <Release>[];
  for (final m in re.allMatches(text)) {
    final lines = m.group(3)!.split('\n').where((l) => l.startsWith('- ')).map((l) => l.substring(2).trim()).toList();
    out.add(Release(m.group(1)!, m.group(2) ?? 'Level 3 Maker', lines));
  }
  return out.reversed.toList();
}

Map<String, dynamic> profile(String root) => jsonDecode(File('$root/site/portfolio.json').readAsStringSync()) as Map<String, dynamic>;

String slug(String ver) => 'v${ver.replaceAll('.', '-')}';

String trimSlash(String s) => s.replaceAll(RegExp(r'/+$'), '');

String page(Map<String, dynamic> p, String path, String title, String desc, String body) {
  final up = '../' * ('/'.allMatches(path).length);
  final base = trimSlash('${p['base_url']}');
  final url = '$base/${path == 'index.html' ? '' : path}';
  final nav = [['index.html', 'Home'], ['about.html', 'About'], ['resume.html', 'Resume']].map((l) => '<a href="$up${l[0]}">${esc(l[1])}</a>').join();
  return '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      '<title>${esc(title)}</title>\n<meta name="description" content="${esc(desc)}">\n<link rel="canonical" href="${esc(url)}">\n'
      '<meta property="og:title" content="${esc(title)}">\n<meta property="og:description" content="${esc(desc)}">\n'
      '<meta property="og:image" content="${esc('$base/og.svg')}">\n<link rel="stylesheet" href="${up}style.css">\n</head>\n'
      '<body>\n<header><nav>$nav</nav></header>\n<main>\n$body\n</main>\n'
      '<footer><p>${esc('${p['name']}')} · ${esc('${p['headline']}')} · <a href="mailto:${esc('${p['email']}')}">Email me</a> · No tracking, no cookies.</p></footer>\n</body>\n</html>\n';
}

String css(String c) => 'body{margin:0;font-family:system-ui,sans-serif;line-height:1.6;color:#1f2937;background:#fff}header,main,footer{max-width:760px;margin:auto;padding:16px}'
    'nav a{margin-right:16px;color:$c;font-weight:600}h1{color:$c}a{color:$c}.card{border:1px solid #e5e7eb;border-radius:12px;padding:16px;margin:12px 0}'
    'footer{color:#6b7280;font-size:14px}@media(max-width:480px){h1{font-size:26px}}\n';

/// Writes the site. Returns the page paths (relative to the out folder), sorted.
List<String> build(String root, String out) {
  final p = profile(root);
  final rs = releases(root);
  final o = Directory(out);
  if (o.existsSync()) o.deleteSync(recursive: true);
  Directory('$out/projects').createSync(recursive: true);
  final name = '${p['name']}', head = '${p['headline']}', project = '${p['project']}';
  final skills = (p['skills'] as List).map((s) => '$s').toList();
  final pages = <String, List<String>>{};
  final cards = rs.map((r) => '<div class="card"><h2><a href="projects/${slug(r.ver)}.html">v${esc(r.ver)}: ${esc(r.title)}</a></h2><p>${esc(r.first)}</p></div>').join();
  pages['index.html'] = ['$name: $head', '$head. ${rs.length} releases of $project, each with proof.',
    '<h1>${esc(name)}</h1>\n<p>${esc(head)}</p>\n<p>${esc('${p['summary']}')}</p>\n<h2>${esc(project)}: ${rs.length} releases</h2>\n$cards'];
  pages['about.html'] = ['About $name', 'Who $name is and how they work.',
    '<h1>About me</h1>\n<p>${esc('${p['about']}')}</p>\n<p>Find me on <a href="${esc('${p['github']}')}">GitHub</a> and <a href="${esc('${p['bytespace']}')}">ByteSpace</a>.</p>'];
  final sk = skills.map((s) => '<li>${esc(s)}</li>').join();
  final proj = rs.map((r) => '<li>v${esc(r.ver)} (${esc(r.title)}): ${esc(r.first)}</li>').join();
  pages['resume.html'] = ['$name: resume', 'Skills and projects of $name.',
    '<h1>Resume</h1>\n<h2>Skills</h2>\n<ul>$sk</ul>\n<h2>Projects</h2>\n<ul>$proj</ul>\n<p><a href="resume.txt">Plain-text resume</a></p>'];
  pages['404.html'] = ['Page not found', 'This page does not exist.', '<h1>Page not found</h1>\n<p><a href="index.html">Go to the home page</a></p>'];
  for (final r in rs) {
    final items = r.lines.map((x) => '<li>${esc(x)}</li>').join();
    pages['projects/${slug(r.ver)}.html'] = ['v${r.ver}: ${r.title} - $project', 'Case study: what v${r.ver} of $project added and how it was proven.',
      '<h1>v${esc(r.ver)}: ${esc(r.title)}</h1>\n<h2>The problem</h2>\n<p>${esc('${p['problem']}')}</p>\n<h2>What I built</h2>\n<ul>$items</ul>\n'
          '<h2>Proof</h2>\n<p>Every release passed its own checks before it shipped (see the repo: tests, CHANGELOG and the day scripts).</p>\n'
          '<h2>What I learned</h2>\n<p>${esc(r.title)}: one level, one new way of working.</p>\n<p><a href="../index.html">All releases</a></p>'];
  }
  final names = pages.keys.toList()..sort();
  for (final path in names) {
    final v = pages[path]!;
    File('$out/$path').writeAsStringSync(page(p, path, v[0], v[1], v[2]));
  }
  final col = '${p['color']}';
  File('$out/style.css').writeAsStringSync(css(col));
  final base = trimSlash('${p['base_url']}');
  final urls = names.where((x) => x != '404.html').map((x) => '  <url><loc>${esc('$base/${x == 'index.html' ? '' : x}')}</loc></url>\n').join();
  File('$out/sitemap.xml').writeAsStringSync('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n$urls</urlset>\n');
  File('$out/robots.txt').writeAsStringSync('User-agent: *\nAllow: /\nSitemap: $base/sitemap.xml\n');
  File('$out/og.svg').writeAsStringSync('<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="630"><rect width="1200" height="630" fill="${esc(col)}"/>'
      '<text x="60" y="300" font-size="64" fill="#fff" font-family="sans-serif">${esc(name)}</text>'
      '<text x="60" y="380" font-size="36" fill="#fff" font-family="sans-serif">${esc(head)}</text></svg>\n');
  File('$out/resume.txt').writeAsStringSync('$name\n$head\n${p['email']}\n\nSKILLS\n${skills.map((s) => '- $s\n').join()}\nPROJECTS\n'
      '${rs.map((r) => '- v${r.ver} (${r.title}): ${r.first}\n').join()}');
  File('$out/.nojekyll').writeAsStringSync('');
  return names;
}

void main(List<String> args) {
  final root = Directory(args.isNotEmpty ? args[0] : '.').absolute.path;
  final out = args.length > 1 ? Directory(args[1]).absolute.path : '$root/docs';
  final ps = build(root, out);
  for (final x in ps) {
    print('page: $x');
  }
  print('site: ${ps.length} pages in docs/ (${ps.take(4).join(', ')} ...)');
}
