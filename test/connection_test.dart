import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/models.dart';
import 'package:iptv_player/sources/net.dart';
import 'package:iptv_player/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('fetchText on a flaky server', () {
    late HttpServer server;
    var requests = 0;
    var failFirst = 0;

    setUp(() async {
      requests = 0;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        requests++;
        if (requests <= failFirst) {
          req.response.statusCode = 503;
        } else {
          req.response.write('#EXTM3U');
        }
        req.response.close();
      });
    });
    tearDown(() => server.close(force: true));

    test('retries server errors and succeeds', () async {
      failFirst = 2;
      final text = await fetchText('http://127.0.0.1:${server.port}/list.m3u');
      expect(text, '#EXTM3U');
      expect(requests, 3);
    });

    test('gives up after three tries', () async {
      failFirst = 99;
      await expectLater(
        fetchText('http://127.0.0.1:${server.port}/list.m3u'),
        throwsA(isA<SourceException>().having((e) => e.message, 'message', contains('503'))),
      );
      expect(requests, 3);
    });

    test('does not retry a refused login', () async {
      server.close(force: true);
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        requests++;
        req.response.statusCode = 403;
        req.response.close();
      });
      await expectLater(fetchText('http://127.0.0.1:${server.port}/x'), throwsA(isA<SourceException>()));
      expect(requests, 1);
    });
  });

  test('editing an account keeps its favorites', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await Storage.open();
    final old = Profile.xtream(server: 'http://old.tv:8080', username: 'bob', password: 'x');
    await storage.saveProfile(old);
    await storage.setFavorites(old, {'live:101', 'movie:7'});

    final updated = Profile.xtream(server: 'http://new.tv', username: 'bob', password: 'y', name: 'Home');
    await storage.replaceProfile(old, updated);

    expect(storage.profiles.map((p) => p.id), [updated.id]);
    expect(storage.profiles.single.name, 'Home');
    expect(storage.lastProfile!.id, updated.id);
    expect(storage.favorites(updated), {'live:101', 'movie:7'});
    expect(storage.favorites(old), isEmpty);
  });
}
