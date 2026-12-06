import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../data/event_repository.dart';
import '../data/api_config.dart';
import '../data/firebase_services.dart';
import '../data/local_store.dart';
import '../domain/event.dart';
import '../firebase_options.dart';

const demoMode = bool.fromEnvironment('DEMO_MODE');
final environmentProvider = Provider<FirebaseEnvironment>(
  (ref) => const FirebaseEnvironment(ready: false),
);
final storeProvider = Provider<LocalStore>(
  (ref) => throw StateError('LocalStore must be injected at startup'),
);
final eventRepositoryProvider = Provider<EventRepository>((ref) {
  if (demoMode) return DemoEventRepository();
  final client = http.Client();
  ref.onDispose(client.close);
  return RestEventRepository(client, ref.watch(storeProvider), apiBaseUrl);
});
final authProvider = StreamProvider<User?>(
  (ref) => ref.watch(environmentProvider).ready
      ? FirebaseAuth.instance.authStateChanges()
      : Stream.value(null),
);
final accountsProvider = Provider<FirebaseAccountRepository>(
  (ref) => FirebaseAccountRepository(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
    GoogleSignIn(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? EventlyFirebaseOptions.googleIosClientId
          : null,
      serverClientId: EventlyFirebaseOptions.googleWebClientId,
    ),
  ),
);
final pushProvider = Provider.autoDispose<PushService?>((ref) {
  if (!ref.watch(environmentProvider).ready ||
      ref.watch(authProvider).valueOrNull == null) {
    return null;
  }
  final service = PushService(
    FirebaseMessaging.instance,
    FirebaseFirestore.instance,
  );
  ref.onDispose(service.dispose);
  return service;
});
final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  final uid = ref.watch(authProvider).valueOrNull?.uid;
  return StoredFavoriteRepository(
    ref.watch(storeProvider),
    demoMode ? 'demo:${uid ?? 'guest'}' : uid ?? 'guest',
    firestore: uid == null || demoMode ? null : FirebaseFirestore.instance,
  );
});
final favoritesProvider = AsyncNotifierProvider<Favorites, Set<int>>(
  Favorites.new,
);

class Favorites extends AsyncNotifier<Set<int>> {
  bool _busy = false;
  int _generation = 0;
  @override
  Future<Set<int>> build() async {
    _generation++;
    _busy = false;
    ref.onDispose(() => _generation++);
    final repo = ref.watch(favoriteRepositoryProvider);
    return repo.load();
  }

  Future<void> sync() async {
    if (_busy) return;
    final generation = _generation;
    final repo = ref.read(favoriteRepositoryProvider);
    if (repo is StoredFavoriteRepository) {
      _busy = true;
      try {
        final result = await repo.sync();
        if (generation == _generation) state = AsyncData(result);
      } finally {
        if (generation == _generation) _busy = false;
      }
    }
  }

  Future<void> toggle(int id) async {
    if (_busy || !state.hasValue) return;
    _busy = true;
    final generation = _generation;
    final repo = ref.read(favoriteRepositoryProvider);
    final before = state.requireValue;
    final after = {...before};
    final selected = !after.contains(id);
    selected ? after.add(id) : after.remove(id);
    state = AsyncData(after);
    try {
      await repo.set(id, selected);
    } catch (_) {
      if (generation == _generation) state = AsyncData(before);
      rethrow;
    } finally {
      if (generation == _generation) _busy = false;
    }
  }
}

class FeedState {
  const FeedState({
    this.items = const [],
    this.query = '',
    this.loading = false,
    this.loadingMore = false,
    this.refreshing = false,
    this.nextPage,
    this.offline = false,
    this.error,
  });
  final List<Event> items;
  final String query;
  final bool loading, loadingMore, offline, refreshing;
  final int? nextPage;
  final String? error;
}

final feedProvider = NotifierProvider<Feed, FeedState>(Feed.new);

class Feed extends Notifier<FeedState> {
  int _generation = 0;
  Timer? _debounce;
  @override
  FeedState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _generation++;
    });
    return const FeedState();
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(refresh(query: query));
    });
  }

  Future<void> refresh({String? query}) async {
    _debounce?.cancel();
    final current = ++_generation;
    final q = query ?? state.query;
    final before = state;
    final keepRows = q == before.query && before.items.isNotEmpty;
    state = FeedState(
      items: keepRows ? before.items : const [],
      query: q,
      loading: !keepRows,
      refreshing: keepRows,
      nextPage: keepRows ? before.nextPage : null,
      offline: keepRows && before.offline,
    );
    try {
      final repository = ref.read(eventRepositoryProvider);
      if (repository is CachedEventRepository) {
        try {
          final saved = await repository.cached(query: q);
          if (current != _generation) return;
          if (saved != null) {
            state = FeedState(
              items: saved.items,
              query: q,
              nextPage: saved.nextPage,
              offline: true,
              refreshing: true,
            );
          }
        } catch (_) {
          /* A damaged cache must not prevent a network request. */
        }
      }
      final result = await repository.discover(query: q);
      if (current != _generation) return;
      state = FeedState(
        items: result.items,
        query: q,
        nextPage: result.nextPage,
        offline: result.offline,
      );
    } catch (error) {
      if (current == _generation) {
        state = FeedState(
          items: state.items,
          query: q,
          nextPage: state.nextPage,
          offline: state.offline,
          error: '$error',
        );
      }
    }
  }

  Future<void> more() async {
    if (state.loading ||
        state.refreshing ||
        state.loadingMore ||
        state.nextPage == null) {
      return;
    }
    final before = state;
    final current = _generation;
    state = FeedState(
      items: before.items,
      query: before.query,
      nextPage: before.nextPage,
      offline: before.offline,
      loadingMore: true,
    );
    try {
      final result = await ref
          .read(eventRepositoryProvider)
          .discover(query: before.query, page: before.nextPage!);
      if (current != _generation) return;
      final all = {
        for (final e in before.items) e.id: e,
        for (final e in result.items) e.id: e,
      };
      state = FeedState(
        items: all.values.toList(),
        query: before.query,
        nextPage: result.nextPage,
        offline: before.offline || result.offline,
      );
    } catch (error) {
      if (current == _generation) {
        state = FeedState(
          items: before.items,
          query: before.query,
          nextPage: before.nextPage,
          offline: before.offline,
          error: '$error',
        );
      }
    }
  }
}

final eventProvider = FutureProvider.family<Event?, int>(
  (ref, id) => ref.watch(eventRepositoryProvider).find(id),
);

class SavedEvents {
  const SavedEvents(this.items, {this.unavailable = 0});
  final List<Event> items;
  final int unavailable;
}

final savedEventsProvider = FutureProvider<SavedEvents>((ref) async {
  final repo = ref.watch(eventRepositoryProvider);
  final ids = await ref.watch(favoritesProvider.future);
  final results = await Future.wait(
    ids.map((id) async {
      try {
        return await repo.find(id);
      } catch (_) {
        return null;
      }
    }),
  );
  final events = results.whereType<Event>().toList();
  return SavedEvents(events, unavailable: ids.length - events.length);
});
