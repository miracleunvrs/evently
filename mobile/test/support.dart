import 'package:evently_mobile/data/event_repository.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:evently_mobile/presentation/app.dart';
import 'package:evently_mobile/presentation/providers.dart';
import 'package:evently_mobile/presentation/settings.dart';
import 'package:evently_mobile/presentation/event_map.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

class MemoryFavorites implements FavoriteRepository {
  final ids = <int>{};
  bool fail = false;
  @override
  Future<Set<int>> load() async => {...ids};
  @override
  Future<void> set(int id, bool selected) async {
    if (fail) throw const AppFailure('Storage full');
    selected ? ids.add(id) : ids.remove(id);
  }
}

Future<Widget> testApp({
  EventRepository? repository,
  MemoryFavorites? favorites,
  TileProvider? tiles,
}) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      osmTileProvider.overrideWithValue(tiles ?? TestTileProvider()),
      eventRepositoryProvider.overrideWithValue(
        repository ?? DemoEventRepository(),
      ),
      favoriteRepositoryProvider.overrideWithValue(
        favorites ?? MemoryFavorites(),
      ),
    ],
    child: p.ChangeNotifierProvider(
      create: (_) => Settings(preferences),
      child: const EventlyApp(),
    ),
  );
}
