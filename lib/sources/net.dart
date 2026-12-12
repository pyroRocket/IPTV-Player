import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Many providers reject requests that don't look like a media player.
const userAgent = 'VLC/3.0.20 LibVLC/3.0.20';

class SourceException implements Exception {
  SourceException(this.message);
  final String message;
  @override
  String toString() => message;
}

final _client = http.Client();

/// Fetches text, retrying network hiccups and server overload (5xx/429)
/// a couple of times before giving up, so a flaky connection doesn't fail
/// a whole channel list on the first dropped packet.
Future<String> fetchText(String url, {Duration timeout = const Duration(seconds: 45)}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      return await _fetchTextOnce(url, timeout);
    } on _Transient catch (e) {
      // Up to 3 tries for dropped connections; timeouts are slow, so only 2.
      final max = e.timeout ? 2 : 3;
      if (attempt >= max) throw SourceException(e.message);
      await Future.delayed(Duration(seconds: attempt * 2));
    }
  }
}

/// A failure worth retrying.
class _Transient implements Exception {
  _Transient(this.message, {this.timeout = false});
  final String message;
  final bool timeout;
}

Future<String> _fetchTextOnce(String url, Duration timeout) async {
  final Uri uri;
  try {
    uri = Uri.parse(url);
  } catch (_) {
    throw SourceException('That address doesn\'t look right: $url');
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    throw SourceException('Address must start with http:// or https://');
  }
  http.Response res;
  try {
    res = await _client.get(uri, headers: {'User-Agent': userAgent}).timeout(timeout);
  } on TimeoutException {
    throw _Transient('The provider took too long to respond.', timeout: true);
  } on SocketException catch (e) {
    throw _Transient('Couldn\'t reach the provider (${e.osError?.message ?? e.message}).');
  } on HandshakeException {
    throw SourceException('Secure connection to the provider failed (certificate problem).');
  } on http.ClientException catch (e) {
    throw _Transient('Couldn\'t reach the provider (${e.message}).');
  }
  if (res.statusCode >= 500 || res.statusCode == 429) {
    throw _Transient('The provider returned an error (HTTP ${res.statusCode}).');
  }
  if (res.statusCode != 200) {
    throw SourceException(switch (res.statusCode) {
      401 || 403 => 'The provider refused the login (HTTP ${res.statusCode}). Check your details.',
      404 => 'Nothing found at that address (HTTP 404).',
      _ => 'The provider returned an error (HTTP ${res.statusCode}).',
    });
  }
  // Decode as UTF-8 regardless of headers; IPTV servers often mislabel it.
  return utf8.decode(res.bodyBytes, allowMalformed: true);
}

/// Streams a (possibly huge) file such as an XMLTV guide straight to disk.
Future<void> downloadToFile(String url, File dest, {Duration timeout = const Duration(minutes: 5)}) async {
  final req = http.Request('GET', Uri.parse(url))..headers['User-Agent'] = userAgent;
  final http.StreamedResponse res;
  try {
    res = await _client.send(req).timeout(const Duration(seconds: 60));
  } on TimeoutException {
    throw SourceException('The guide server took too long to respond.');
  } on SocketException catch (e) {
    throw SourceException('Couldn\'t reach the guide server (${e.osError?.message ?? e.message}).');
  } on http.ClientException catch (e) {
    throw SourceException('Couldn\'t reach the guide server (${e.message}).');
  }
  if (res.statusCode != 200) {
    throw SourceException('The guide server returned an error (HTTP ${res.statusCode}).');
  }
  final tmp = File('${dest.path}.part');
  await tmp.parent.create(recursive: true);
  final sink = tmp.openWrite();
  try {
    await res.stream.pipe(sink).timeout(timeout);
  } on TimeoutException {
    await sink.close();
    throw SourceException('Downloading the guide took too long.');
  }
  await tmp.rename(dest.path);
}
