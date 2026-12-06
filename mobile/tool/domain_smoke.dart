// A socket-free smoke check; does not replace flutter test or its coverage report.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:evently_mobile/data/event_dto.dart';
import 'package:evently_mobile/data/event_repository.dart';

class MemoryCache implements EventCache {
  EventPage? value;
  @override
  Future<void> writeEvent(Event event) async {
    value = EventPage([event], offline: true);
  }

  @override
  Future<void> writePage(String query, int page, EventPage result) async {
    value = EventPage(result.items, nextPage: result.nextPage, offline: true);
  }

  @override
  Future<EventPage?> readPage(String query, int page) async =>
      query.isEmpty ? value : null;
  @override
  Future<Event?> find(int id) async =>
      value?.items.where((e) => e.id == id).firstOrNull;
}

class BrokenCache implements EventCache {
  @override
  Future<void> writeEvent(Event event) async =>
      throw StateError('storage full');
  @override
  Future<EventPage?> readPage(String query, int page) async =>
      throw const FormatException('damaged cache');
  @override
  Future<Event?> find(int id) async => throw StateError('storage unavailable');
  @override
  Future<void> writePage(String query, int page, EventPage result) async =>
      throw StateError('storage full');
}

Future<void> main() async {
  var checks = 0;
  void check(bool condition, String name) {
    if (!condition) throw StateError(name);
    checks++;
  }

  final demo = DemoEventRepository();
  final event = demo.events.first;
  check(event.available == 80, 'capacity remaining');
  check(
    demo.events[1].soldOut && demo.events[1].available == 0,
    'sold out boundary',
  );
  check(event.matches(' DESIGN '), 'normalized search');
  check(!event.matches('missing'), 'empty search match');
  check(event.hasLocation, 'valid coordinates');
  check(
    !EventDto.fromJson({...EventDto.toJson(event), 'latitude': 91}).hasLocation,
    'latitude range',
  );
  check(
    !EventDto.fromJson({...EventDto.toJson(event), 'longitude': null})
        .hasLocation,
    'coordinate pair',
  );
  check(
    EventDto.fromJson(EventDto.toJson(event)).title == event.title,
    'JSON roundtrip',
  );
  check((await demo.discover()).nextPage == 2, 'first page cursor');
  check((await demo.discover(page: 2)).items.length == 16, 'last page');
  check((await demo.discover(query: 'missing')).items.isEmpty, 'empty results');
  final cache = MemoryCache();
  var online = true;
  final client = MockClient((request) async {
    if (!online) throw http.ClientException('offline');
    return http.Response(
      jsonEncode({
        'items': [EventDto.toJson(event)],
        'next_page': null,
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  final repo = RestEventRepository(client, cache, 'https://example.test');
  check(
    (await repo.discover()).items.single.id == event.id,
    'REST serialization',
  );
  online = false;
  check((await repo.discover()).offline, 'offline cache fallback');
  check((await repo.find(event.id))?.id == event.id, 'offline details');
  var failed = false;
  try {
    await repo.discover(query: 'uncached');
  } on AppFailure {
    failed = true;
  }
  check(failed, 'uncached query fails honestly');
  final healthyClient = MockClient(
    (request) async => http.Response(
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
    ),
  );
  final brokenCacheRepo = RestEventRepository(
    healthyClient,
    BrokenCache(),
    'https://example.test',
  );
  check(
    (await brokenCacheRepo.discover()).items.single.id == event.id,
    'online catalog survives broken cache',
  );
  check(
    (await brokenCacheRepo.find(event.id))?.id == event.id,
    'online details survive broken cache',
  );
  final unavailableRepo = RestEventRepository(
    client,
    BrokenCache(),
    'https://example.test',
  );
  failed = false;
  try {
    await unavailableRepo.discover();
  } on AppFailure {
    failed = true;
  }
  check(failed, 'network and cache failure produces actionable AppFailure');
  healthyClient.close();
  client.close();
  stdout.writeln('$checks domain/REST smoke checks passed.');
}
