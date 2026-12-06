import 'dart:async';

import 'package:evently_mobile/data/event_repository.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:evently_mobile/presentation/providers.dart';
import 'package:evently_mobile/presentation/device_screens.dart';
import 'package:evently_mobile/presentation/settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class ControlledRepository implements EventRepository {
  final requests = <Completer<EventPage>>[];
  @override
  Future<EventPage> discover({String query = '', int page = 1}) {
    final request = Completer<EventPage>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<Event?> find(int id) async => null;
}

class ControlledFavorites implements FavoriteRepository {
  final pending = Completer<void>();
  @override
  Future<Set<int>> load() async => {};
  @override
  Future<void> set(int id, bool selected) => pending.future;
}

class PartialRepository extends DemoEventRepository {
  @override
  Future<Event?> find(int id) async {
    if (id == 2) throw const AppFailure('offline');
    return super.find(id);
  }
}

class PartialMapRepository extends DemoEventRepository {
  @override
  Future<EventPage> discover({String query = '', int page = 1}) async {
    if (page > 1) throw const AppFailure('offline page');
    return EventPage([events.first], nextPage: 2);
  }
}

void main() {
  test(
    'map retains loaded locations when a later page is unavailable',
    () async {
      final container = ProviderContainer(
        overrides: [
          eventRepositoryProvider.overrideWithValue(PartialMapRepository()),
        ],
      );
      addTearDown(container.dispose);
      final map = await container.read(mapEventsProvider(null).future);
      expect(map.items.single.id, 1);
      expect(map.incomplete, isTrue);
    },
  );
  test(
    'map includes a directly selected event outside the loaded page',
    () async {
      final container = ProviderContainer(
        overrides: [
          eventRepositoryProvider.overrideWithValue(PartialMapRepository()),
        ],
      );
      addTearDown(container.dispose);
      final map = await container.read(mapEventsProvider(36).future);
      expect(map.items.map((event) => event.id), [36, 1]);
    },
  );
  test('theme defaults to system, persists and notifies', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = Settings(prefs);
    var notifications = 0;
    settings.addListener(() => notifications++);
    expect(settings.theme, ThemeMode.system);
    await settings.setTheme(ThemeMode.dark);
    expect(Settings(prefs).theme, ThemeMode.dark);
    expect(notifications, 1);
    await settings.setTheme(ThemeMode.light);
    expect(settings.theme, ThemeMode.light);
    settings.dispose();
  });
  test(
    'favorites toggle persists, rollback restores state on failure',
    () async {
      final repo = MemoryFavorites();
      final container = ProviderContainer(
        overrides: [favoriteRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      await container.read(favoritesProvider.future);
      final notifier = container.read(favoritesProvider.notifier);
      await notifier.toggle(1);
      expect(container.read(favoritesProvider).requireValue, {1});
      expect(repo.ids, {1});
      await notifier.toggle(1);
      expect(repo.ids, isEmpty);
      repo.fail = true;
      await expectLater(notifier.toggle(2), throwsA(isA<AppFailure>()));
      expect(container.read(favoritesProvider).requireValue, isEmpty);
    },
  );
  test(
    'feed pagination deduplicates, refresh, search and empty results',
    () async {
      final container = ProviderContainer(
        overrides: [
          eventRepositoryProvider.overrideWithValue(DemoEventRepository()),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(feedProvider.notifier);
      await notifier.refresh();
      expect(container.read(feedProvider).items.length, 20);
      await notifier.more();
      expect(container.read(feedProvider).items.length, 36);
      await notifier.more();
      expect(container.read(feedProvider).items.length, 36);
      notifier.search('old');
      notifier.search('нет-событий');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(container.read(feedProvider).query, 'нет-событий');
      expect(container.read(feedProvider).items, isEmpty);
      await notifier.refresh(query: 'Tech');
      expect(container.read(feedProvider).items.length, 9);
    },
  );
  test('stale responses cannot replace a newer search', () async {
    final repo = ControlledRepository();
    final container = ProviderContainer(
      overrides: [eventRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(feedProvider.notifier);
    final first = notifier.refresh(query: 'old');
    final second = notifier.refresh(query: 'new');
    repo.requests[1].complete(const EventPage([]));
    await second;
    repo.requests[0].complete(EventPage(DemoEventRepository().events));
    await first;
    expect(container.read(feedProvider).query, 'new');
    expect(container.read(feedProvider).items, isEmpty);
  });
  test(
    'failed refresh retains rows but a different failed search does not',
    () async {
      final repo = ControlledRepository();
      final container = ProviderContainer(
        overrides: [eventRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final feed = container.read(feedProvider.notifier);
      final initial = feed.refresh();
      repo.requests[0].complete(
        EventPage([DemoEventRepository().events.first], nextPage: 2),
      );
      await initial;
      final refresh = feed.refresh();
      expect(container.read(feedProvider).items, hasLength(1));
      repo.requests[1].completeError(const AppFailure('network error'));
      await refresh;
      expect(container.read(feedProvider).items, hasLength(1));
      expect(container.read(feedProvider).nextPage, 2);
      expect(container.read(feedProvider).error, 'network error');
      final search = feed.refresh(query: 'different');
      repo.requests[2].completeError(const AppFailure('network error'));
      await search;
      expect(container.read(feedProvider).items, isEmpty);
    },
  );
  test(
    'favorites loading failure remains an error instead of empty results',
    () async {
      final container = ProviderContainer(
        overrides: [
          eventRepositoryProvider.overrideWithValue(DemoEventRepository()),
          favoritesProvider.overrideWith(BrokenFavorites.new),
        ],
      );
      addTearDown(container.dispose);
      await expectLater(
        container.read(savedEventsProvider.future),
        throwsA(isA<AppFailure>()),
      );
    },
  );
  test(
    'a previous account write cannot roll back the new account state',
    () async {
      final old = ControlledFavorites();
      final container = ProviderContainer(
        overrides: [favoriteRepositoryProvider.overrideWithValue(old)],
      );
      addTearDown(container.dispose);
      await container.read(favoritesProvider.future);
      final write = container.read(favoritesProvider.notifier).toggle(1);
      final failure = expectLater(write, throwsA(isA<AppFailure>()));
      container.updateOverrides([
        favoriteRepositoryProvider.overrideWithValue(
          MemoryFavorites()..ids.add(2),
        ),
      ]);
      await container.read(favoritesProvider.future);
      old.pending.completeError(const AppFailure('old account write failed'));
      await failure;
      expect(container.read(favoritesProvider).requireValue, {2});
    },
  );
  test(
    'one unavailable favorite does not hide the other saved events',
    () async {
      final container = ProviderContainer(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(
            MemoryFavorites()..ids.addAll([1, 2]),
          ),
          eventRepositoryProvider.overrideWithValue(PartialRepository()),
        ],
      );
      addTearDown(container.dispose);
      final saved = await container.read(savedEventsProvider.future);
      expect(saved.items.single.id, 1);
      expect(saved.unavailable, 1);
    },
  );
  test('feed reports network errors, prevents concurrent pagination and keeps old rows', () async {
    final repo = ControlledRepository();
    final container = ProviderContainer(
      overrides: [eventRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(feedProvider.notifier);
    final failed = notifier.refresh();
    repo.requests[0].completeError(const AppFailure('offline'));
    await failed;
    expect(container.read(feedProvider).error, 'offline');
    final loaded = notifier.refresh();
    repo.requests[1].complete(
      EventPage(
        [DemoEventRepository().events.first],
        nextPage: 2,
        offline: true,
      ),
    );
    await loaded;
    final more = notifier.more();
    await notifier.more();
    expect(repo.requests.length, 3);
    repo.requests[2].completeError(const AppFailure('no page'));
    await more;
    expect(container.read(feedProvider).items.length, 1);
    expect(container.read(feedProvider).error, 'no page');
    expect(container.read(feedProvider).offline, isTrue);
  });
}

class BrokenFavorites extends Favorites {
  @override
  Future<Set<int>> build() async => throw const AppFailure('storage failed');
}
