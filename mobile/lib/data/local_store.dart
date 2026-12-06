import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/event.dart';
import 'event_dto.dart';

class FavoriteChange {
  const FavoriteChange(this.selected, this.revision);
  final bool selected;
  final String revision;
}

class LocalStore implements EventCache {
  LocalStore._(this._database, this._web);
  @visibleForTesting
  LocalStore.forBrowserTest(SharedPreferences preferences)
    : this._(null, preferences);
  Future<void> close() async {
    await _database?.close();
  }

  final Database? _database;
  final SharedPreferences? _web;
  static int _sequence = 0;
  final _favoriteRevisions = <String, int>{};
  int favoriteRevision(String scope) => _favoriteRevisions[scope] ?? 0;

  static Future<void> _createOutbox(DatabaseExecutor db) => db.execute(
    'CREATE TABLE favorite_changes (scope TEXT NOT NULL, id INTEGER NOT NULL, selected INTEGER NOT NULL, revision TEXT NOT NULL, PRIMARY KEY(scope,id))',
  );

  static Future<LocalStore> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    // Native builds use SQLite; browser preview uses persistent browser storage.
    if (kIsWeb) {
      return LocalStore._(null, await SharedPreferences.getInstance());
    }
    final database = await (factory ?? databaseFactory).openDatabase(
      path ?? p.join(await getDatabasesPath(), 'evently.db'),
      options: OpenDatabaseOptions(
        version: 2,
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) await _createOutbox(db);
        },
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
          await _createOutbox(db);
        },
      ),
    );
    return LocalStore._(database, null);
  }

  String _key(String query, int page) =>
      jsonEncode([query.trim().toLowerCase(), page]);

  @override
  Future<void> writeEvent(Event event) async {
    final payload = jsonEncode(EventDto.toJson(event));
    if (_database case final db?) {
      await db.insert('events', {
        'id': event.id,
        'payload': payload,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await _web!.setString('event:${event.id}', payload);
    }
  }

  @override
  Future<void> writePage(String query, int page, EventPage result) async {
    final payload = jsonEncode({
      'items': result.items.map(EventDto.toJson).toList(),
      'next_page': result.nextPage,
    });
    if (_database case final db?) {
      await db.transaction((tx) async {
        await tx.insert('pages', {
          'key': _key(query, page),
          'payload': payload,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        for (final event in result.items) {
          await tx.insert('events', {
            'id': event.id,
            'payload': jsonEncode(EventDto.toJson(event)),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
    } else {
      await _web!.setString('page:${_key(query, page)}', payload);
      for (final event in result.items) {
        await _web.setString(
          'event:${event.id}',
          jsonEncode(EventDto.toJson(event)),
        );
      }
    }
  }

  @override
  Future<EventPage?> readPage(String query, int page) async {
    String? payload;
    if (_database case final db?) {
      final rows = await db.query(
        'pages',
        where: 'key = ?',
        whereArgs: [_key(query, page)],
      );
      if (rows.isNotEmpty) payload = rows.first['payload'] as String;
    } else {
      payload = _web!.getString('page:${_key(query, page)}');
    }
    if (payload == null) return null;
    final json = jsonDecode(payload) as Map<String, dynamic>;
    return EventPage(
      (json['items'] as List)
          .map((e) => EventDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      nextPage: json['next_page'] as int?,
      offline: true,
    );
  }

  @override
  Future<Event?> find(int id) async {
    String? payload;
    if (_database case final db?) {
      final rows = await db.query('events', where: 'id = ?', whereArgs: [id]);
      if (rows.isNotEmpty) payload = rows.first['payload'] as String;
    } else {
      payload = _web!.getString('event:$id');
    }
    return payload == null
        ? null
        : EventDto.fromJson(jsonDecode(payload) as Map<String, dynamic>);
  }

  Future<Set<int>> favoriteIds(String scope) async {
    if (_database case final db?) {
      final rows = await db.query(
        'favorites',
        where: 'scope = ?',
        whereArgs: [scope],
      );
      return rows.map((e) => e['id'] as int).toSet();
    }
    return (_web!.getStringList('favorites:$scope') ?? [])
        .map(int.parse)
        .toSet();
  }

  Future<void> setFavorite(
    String scope,
    int id,
    bool selected, {
    bool pendingSync = false,
  }) async {
    _favoriteRevisions[scope] = favoriteRevision(scope) + 1;
    final revision = '${DateTime.now().microsecondsSinceEpoch}:${_sequence++}';
    if (_database case final db?) {
      await db.transaction((tx) async {
        if (selected) {
          await tx.insert('favorites', {
            'scope': scope,
            'id': id,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        } else {
          await tx.delete(
            'favorites',
            where: 'scope = ? AND id = ?',
            whereArgs: [scope, id],
          );
        }
        if (pendingSync) {
          await tx.insert('favorite_changes', {
            'scope': scope,
            'id': id,
            'selected': selected ? 1 : 0,
            'revision': revision,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
    } else {
      final ids = await favoriteIds(scope);
      selected ? ids.add(id) : ids.remove(id);
      await _web!.setStringList(
        'favorites:$scope',
        ids.map((e) => '$e').toList(),
      );
      if (pendingSync) {
        final changes = await pendingFavorites(scope);
        changes[id] = FavoriteChange(selected, revision);
        await _writeWebChanges(scope, changes);
      }
    }
  }

  Future<Map<int, FavoriteChange>> pendingFavorites(String scope) async {
    if (_database case final db?) {
      final rows = await db.query(
        'favorite_changes',
        where: 'scope = ?',
        whereArgs: [scope],
      );
      return {
        for (final row in rows)
          row['id'] as int: FavoriteChange(
            row['selected'] == 1,
            row['revision'] as String,
          ),
      };
    }
    final json = jsonDecode(
      _web!.getString('favorite_changes:$scope') ?? '{}',
    ) as Map<String, dynamic>;
    return {
      for (final entry in json.entries)
        int.parse(entry.key): FavoriteChange(
          entry.value['selected'] as bool,
          entry.value['revision'] as String,
        ),
    };
  }

  Future<void> _writeWebChanges(
    String scope,
    Map<int, FavoriteChange> changes,
  ) => _web!.setString(
    'favorite_changes:$scope',
    jsonEncode({
      for (final entry in changes.entries)
        '${entry.key}': {
          'selected': entry.value.selected,
          'revision': entry.value.revision,
        },
    }),
  );

  Future<void> acknowledgeFavorite(
    String scope,
    int id,
    String revision,
  ) async {
    if (_database case final db?) {
      await db.delete(
        'favorite_changes',
        where: 'scope = ? AND id = ? AND revision = ?',
        whereArgs: [scope, id, revision],
      );
    } else {
      final changes = await pendingFavorites(scope);
      if (changes[id]?.revision == revision) {
        changes.remove(id);
        await _writeWebChanges(scope, changes);
      }
    }
  }

  Future<void> replaceRemoteFavorites(
    String scope,
    Set<int> remote,
    int expectedRevision,
  ) async {
    // Never replace a local edit made while the remote snapshot was loading.
    if (_database case final db?) {
      await db.transaction((tx) async {
        if (favoriteRevision(scope) != expectedRevision) return;
        final pending = await tx.query(
          'favorite_changes',
          where: 'scope = ?',
          whereArgs: [scope],
        );
        final merged = {...remote};
        for (final change in pending) {
          change['selected'] == 1
              ? merged.add(change['id'] as int)
              : merged.remove(change['id'] as int);
        }
        await tx.delete('favorites', where: 'scope = ?', whereArgs: [scope]);
        for (final id in merged) {
          await tx.insert('favorites', {'scope': scope, 'id': id});
        }
      });
    } else {
      final pending = await pendingFavorites(scope);
      if (favoriteRevision(scope) != expectedRevision) return;
      final merged = {...remote};
      for (final entry in pending.entries) {
        entry.value.selected ? merged.add(entry.key) : merged.remove(entry.key);
      }
      await _web!.setStringList(
        'favorites:$scope',
        merged.map((id) => '$id').toList(),
      );
    }
  }
}
