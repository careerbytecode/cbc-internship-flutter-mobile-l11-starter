// gzip (lib/compress.dart, Level 10 Optimizer): big answers (1 KB or more) are sent compressed when the browser says it
// can read gzip. Small answers stay plain: compressing them costs more than it saves. lib/web.dart calls maybeGzip().
import 'dart:convert';
import 'dart:io';

const gzipMin = 1024;

List<int> maybeGzip(HttpRequest req, String body) {
  final bytes = utf8.encode(body);
  final accept = req.headers.value('Accept-Encoding') ?? '';
  if (!accept.contains('gzip') || bytes.length < gzipMin) return bytes;
  req.response.headers..set('Content-Encoding', 'gzip')..set('Vary', 'Accept-Encoding');
  return GZipCodec(level: 6).encode(bytes);
}
