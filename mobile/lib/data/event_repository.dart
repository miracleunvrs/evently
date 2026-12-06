import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/event.dart';
import 'event_dto.dart';

class RestEventRepository implements CachedEventRepository {
  RestEventRepository(this.client, this.cache, this.baseUrl);
  final http.Client client;
  final EventCache cache;
  final String baseUrl;
  Uri _uri(String path, [Map<String, String>? params]) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}$path')
          .replace(queryParameters: params);

  @override
  Future<EventPage?> cached({String query = '', int page = 1}) async {
    try {
      return await cache.readPage(query, page);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<EventPage> discover({String query = '', int page = 1}) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    try {
      final response = await client
          .get(
            _uri('/events', {
              'q': query.trim(),
              'page': '$page',
              'per_page': '20',
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw const AppFailure('Сервер недоступен. Попробуйте ещё раз.');
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      // Compatibility with the existing unpaginated Rails endpoint.
      final list = body is List
          ? body
          : (body as Map<String, dynamic>)['items'] as List;
      final nextPage = body is Map ? body['next_page'] as int? : null;
      if (nextPage != null && nextPage <= page) {
        throw const FormatException('Pagination cursor must move forward');
      }
      final result = EventPage(
        list
            .map((e) => EventDto.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        nextPage: nextPage,
      );
      try {
        await cache.writePage(query, page, result);
      } catch (_) {
        /* Online results remain usable if storage is full. */
      }
      return result;
    } catch (_) {
      final saved = await cached(query: query, page: page);
      if (saved != null) return saved;
      throw const AppFailure(
        'Не удалось загрузить события. Проверьте интернет и повторите.',
      );
    }
  }

  @override
  Future<Event?> find(int id) async {
    if (id <= 0) return null;
    Event? saved;
    try {
      saved = await cache.find(id);
    } catch (_) {
      /* A broken cache must not block online details. */
    }
    try {
      final response = await client
          .get(_uri('/events/$id'))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) throw const AppFailure('Ошибка сервера');
      final event = EventDto.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
      try {
        await cache.writeEvent(event);
      } catch (_) {
        /* Details remain usable if storage is full. */
      }
      return event;
    } catch (_) {
      if (saved != null) return saved;
      throw const AppFailure('Событие недоступно без интернета.');
    }
  }
}

class DemoEventRepository implements EventRepository {
  DemoEventRepository()
    : events = List.generate(
        36,
        (i) => Event(
          id: i + 1,
          title: [
            'Design & Coffee',
            'Ночь живой музыки',
            'Astana Tech Meetup',
            'Кино под открытым небом',
          ][i % 4],
          description: 'Встречаемся, знакомимся и находим новые идеи. Это демонстрационное событие для знакомства с Evently.',
          city: 'Астана',
          place: [
            'EXPO, павильон C3',
            'Ботанический сад',
            'Astana Hub',
            'Набережная Есиль',
          ][i % 4],
          startsAt: DateTime(2027, 1, 10 + i, 19),
          capacity: 100,
          occupied: i == 1 ? 100 : 20 + i,
          price: i % 3 == 0 ? 0 : 3000,
          coverUrl: '',
          category: ['Дизайн', 'Музыка', 'Технологии', 'Кино'][i % 4],
          latitude: [51.0898, 51.1038, 51.0901, 51.1678][i % 4],
          longitude: [71.4134, 71.4137, 71.4151, 71.4278][i % 4],
        ),
      );
  final List<Event> events;
  @override
  Future<EventPage> discover({String query = '', int page = 1}) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final matches = events.where((e) => e.matches(query)).toList();
    final start = (page - 1) * 20;
    return EventPage(
      matches.skip(start).take(20).toList(),
      nextPage: start + 20 < matches.length ? page + 1 : null,
    );
  }

  @override
  Future<Event?> find(int id) async =>
      events.where((e) => e.id == id).firstOrNull;
}
