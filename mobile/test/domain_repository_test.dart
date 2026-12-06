import 'dart:convert';

import 'package:evently_mobile/data/event_dto.dart';
import 'package:evently_mobile/data/event_repository.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:evently_mobile/presentation/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryCache implements EventCache {
  final pages = <String, EventPage>{};
  final events = <int, Event>{};
  @override
  Future<void> writeEvent(Event event) async => events[event.id] = event;
  @override
  Future<Event?> find(int id) async => events[id];
  @override
  Future<EventPage?> readPage(String query, int page) async =>
      pages['$query/$page'];
  @override
  Future<void> writePage(String query, int page, EventPage result) async {
    pages['$query/$page'] = EventPage(
      result.items,
      nextPage: result.nextPage,
      offline: true,
    );
    for (final event in result.items) {
      events[event.id] = event;
    }
  }
}

class BrokenCache extends MemoryCache {
  @override
  Future<void> writeEvent(Event event) async =>
      throw StateError('storage full');
  @override
  Future<EventPage?> readPage(String query, int page) async =>
      throw const FormatException('broken page');
  @override
  Future<Event?> find(int id) async => throw StateError('storage failure');
  @override
  Future<void> writePage(String query, int page, EventPage result) async =>
      throw StateError('storage full');
}

void main() {
  final event = DemoEventRepository().events.first;
  test(
    'JSON round trip supports Rails numeric strings and optional coordinates',
    () {
      final json = EventDto.toJson(event)..['price'] = '1500.50';
      final copy = EventDto.fromJson(json);
      expect(copy.price, 1500.5);
      expect(copy.title, event.title);
      expect(copy.hasLocation, isTrue);
      expect(EventDto.fromJson({...json, 'latitude': 91}).hasLocation, isFalse);
      expect(
        EventDto.fromJson({...json, 'latitude': null}).hasLocation,
        isFalse,
      );
      expect(
        () => EventDto.fromJson({...json, 'capacity': -1}),
        throwsFormatException,
      );
      expect(
        () => EventDto.fromJson({...json, 'starts_at': 'bad'}),
        throwsFormatException,
      );
      for (final price in ['NaN', 'Infinity', 'broken', -1]) {
        expect(
          () => EventDto.fromJson({...json, 'price': price}),
          throwsFormatException,
        );
      }
      expect(
        () => EventDto.fromJson({...json, 'id': 0}),
        throwsFormatException,
      );
    },
  );
  test('sold out, remaining places and normalized search', () {
    final full = DemoEventRepository().events[1];
    expect(full.soldOut, isTrue);
    expect(full.available, 0);
    expect(event.available, 80);
    expect(event.matches('  DESIGN  '), isTrue);
    expect(event.matches('астана'), isTrue);
    expect(event.matches('нет-такого'), isFalse);
    expect(const AppFailure('offline').toString(), 'offline');
  });
  test('REST sends search and pagination, stores successful pages', () async {
    final cache = MemoryCache();
    final repo = RestEventRepository(
      MockClient((request) async {
        expect(request.url.path, '/events');
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['q'], 'Design');
        return http.Response(
          jsonEncode({
            'items': [EventDto.toJson(event)],
            'next_page': 3,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
      cache,
      'https://example.test/',
    );
    final page = await repo.discover(query: 'Design', page: 2);
    expect(page.nextPage, 3);
    expect(page.items.single.id, event.id);
    expect(cache.pages.length, 1);
    expect(() => repo.discover(page: 0), throwsArgumentError);
  });
  test('network error falls back only to matching cached query/page', () async {
    final cache = MemoryCache();
    await cache.writePage('', 1, EventPage([event]));
    final repo = RestEventRepository(
      MockClient((_) async => throw http.ClientException('offline')),
      cache,
      'https://example.test',
    );
    expect((await repo.discover()).offline, isTrue);
    await expectLater(
      repo.discover(query: 'different'),
      throwsA(isA<AppFailure>()),
    );
    expect((await repo.find(event.id))?.id, event.id);
    await expectLater(repo.find(999), throwsA(isA<AppFailure>()));
    expect(await repo.find(-1), isNull);
  });
  test(
    'legacy array, empty result, malformed JSON and server errors',
    () async {
      final cache = MemoryCache();
      var body = '[]';
      var status = 200;
      final repo = RestEventRepository(
        MockClient(
          (_) async => http.Response(
            body,
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
        cache,
        'https://example.test',
      );
      expect((await repo.discover()).items, isEmpty);
      body = '{bad';
      expect((await repo.discover()).offline, isTrue);
      status = 503;
      await expectLater(
        repo.discover(query: 'missing'),
        throwsA(isA<AppFailure>()),
      );
      status = 404;
      expect(await repo.find(1), isNull);
      status = 200;
      body = jsonEncode(EventDto.toJson(event));
      expect((await repo.find(1))?.title, event.title);
    },
  );
  test(
    'demo repository has deterministic pages and filtered results',
    () async {
      final repo = DemoEventRepository();
      final first = await repo.discover();
      final second = await repo.discover(page: first.nextPage!);
      expect(first.items.length, 20);
      expect(second.items.length, 16);
      expect(second.nextPage, isNull);
      expect((await repo.discover(query: 'not-found')).items, isEmpty);
      expect(await repo.find(1000), isNull);
      expect((await repo.find(1))?.id, 1);
    },
  );
  test('pagination cannot loop over the same or an earlier page', () async {
    final client = MockClient(
      (_) async =>
          http.Response(jsonEncode({'items': [], 'next_page': 1}), 200),
    );
    addTearDown(client.close);
    final repo = RestEventRepository(
      client,
      MemoryCache(),
      'https://example.test',
    );
    await expectLater(repo.discover(), throwsA(isA<AppFailure>()));
  });
  test(
    'details opened directly are cached for the next offline visit',
    () async {
      var online = true;
      final client = MockClient((_) async {
        if (!online) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(EventDto.toJson(event)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final repo = RestEventRepository(
        client,
        MemoryCache(),
        'https://example.test',
      );
      expect((await repo.find(event.id))?.id, event.id);
      online = false;
      expect((await repo.find(event.id))?.id, event.id);
    },
  );
  test(
    'cache errors never block online details or leak raw storage errors',
    () async {
      var online = true;
      final client = MockClient((request) async {
        if (!online) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(
            request.url.path == '/events'
                ? {
                    'items': [EventDto.toJson(event)],
                    'next_page': null,
                  }
                : EventDto.toJson(event),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final repo = RestEventRepository(
        client,
        BrokenCache(),
        'https://example.test',
      );
      expect(await repo.cached(), isNull);
      expect((await repo.discover()).items.single.id, event.id);
      expect((await repo.find(event.id))?.id, event.id);
      online = false;
      await expectLater(repo.discover(), throwsA(isA<AppFailure>()));
      await expectLater(repo.find(event.id), throwsA(isA<AppFailure>()));
    },
  );
  test('return URLs reject external and login redirect loops', () {
    for (final path in [
      'https://evil.test',
      '//evil.test',
      '/login',
      'profile',
    ]) {
      expect(safeReturnPath(path), isNull);
    }
    expect(safeReturnPath('/profile'), '/profile');
    expect(safeReturnPath('/events/1?source=push'), '/events/1?source=push');
  });
}
