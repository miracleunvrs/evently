import 'dart:io';

import 'package:evently_mobile/data/event_repository.dart';
import 'package:evently_mobile/data/firebase_services.dart';
import 'package:evently_mobile/data/local_store.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  final event = DemoEventRepository().events.first;
  Future<void> verifyStore(LocalStore store) async {
    expect(await store.readPage('', 1), isNull);
    expect(await store.find(999), isNull);
    await store.writePage(' TECH ', 1, EventPage([event], nextPage: 2));
    final saved = await store.readPage('tech', 1);
    expect(saved!.offline, isTrue);
    expect(saved.nextPage, 2);
    expect(saved.items.single.title, event.title);
    expect((await store.find(event.id))?.id, event.id);
    expect(await store.readPage('tech', 2), isNull);
    await store.writePage('tech', 1, const EventPage([]));
    expect((await store.readPage('tech', 1))?.items, isEmpty);
    final guest = StoredFavoriteRepository(store, 'guest');
    final account = StoredFavoriteRepository(store, 'user-1');
    await guest.set(event.id, true);
    await guest.set(event.id, true);
    expect(await guest.load(), {event.id});
    expect(await account.load(), isEmpty);
    expect(await guest.sync(), {event.id});
    await account.set(2, true);
    await guest.set(event.id, false);
    expect(await guest.load(), isEmpty);
    expect(await account.load(), {2});
    await store.setFavorite('user-1', 7, true, pendingSync: true);
    final old = (await store.pendingFavorites('user-1'))[7]!;
    await store.setFavorite('user-1', 7, false, pendingSync: true);
    await store.acknowledgeFavorite('user-1', 7, old.revision);
    expect((await store.pendingFavorites('user-1'))[7]!.selected, isFalse);
    await store.setFavorite('user-1', 9, true, pendingSync: true);
    await store.replaceRemoteFavorites('user-1', {
      7,
    }, store.favoriteRevision('user-1'));
    expect(await account.load(), {9});
    expect(await store.pendingFavorites('guest'), isEmpty);
    final staleRevision = store.favoriteRevision('user-1');
    await store.setFavorite('user-1', 11, true, pendingSync: true);
    await store.replaceRemoteFavorites('user-1', {}, staleRevision);
    expect(await account.load(), {9, 11});
    await store.close();
  }

  test(
    'SQLite cache and favorites persist and isolate account identities',
    () async {
      final store = await LocalStore.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );
      await verifyStore(store);
    },
  );
  test(
    'browser preview persists cache and favorites in browser preferences',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = LocalStore.forBrowserTest(
        await SharedPreferences.getInstance(),
      );
      await verifyStore(store);
    },
  );
  test('disabled Firebase initializes without credentials', () async {
    expect((await FirebaseEnvironment.initialize()).ready, isFalse);
  });
  test('v1 migration and a restart preserve the durable favorites outbox', () async {
    final directory = await Directory.systemTemp.createTemp('evently-store-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/evently.db';
    final legacy = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE pages (key TEXT PRIMARY KEY, payload TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE events (id INTEGER PRIMARY KEY, payload TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE favorites (scope TEXT NOT NULL, id INTEGER NOT NULL, PRIMARY KEY(scope,id))',
          );
          await db.insert('favorites', {'scope': 'user', 'id': 1});
        },
      ),
    );
    await legacy.close();
    var store = await LocalStore.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    expect(await store.favoriteIds('user'), {1});
    await store.setFavorite('user', 1, false, pendingSync: true);
    await store.setFavorite('user', 2, true, pendingSync: true);
    await store.close();
    store = await LocalStore.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    expect(await store.favoriteIds('user'), {2});
    final pending = await store.pendingFavorites('user');
    expect(pending[1]!.selected, isFalse);
    expect(pending[2]!.selected, isTrue);
    await store.close();
  });
}
