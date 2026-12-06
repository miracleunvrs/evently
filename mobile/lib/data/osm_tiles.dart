import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_map/flutter_map.dart';

const osmTileUrl = String.fromEnvironment(
  'OSM_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

/// Caches only tiles the user views. Honors HTTP expiry/ETag through the cache
/// manager (seven-day default when the server supplies no expiry).
class OsmTileProvider extends TileProvider {
  OsmTileProvider()
    : super(
        headers: kIsWeb
            ? {}
            : {'User-Agent': 'Evently/1.0 (kz.evently.evently_mobile)'},
      );

  static final _cache = CacheManager(
    Config(
      'evently-osm-tiles-v1',
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 1000,
    ),
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      CachedNetworkImageProvider(
        getTileUrl(coordinates, options),
        headers: headers,
        cacheManager: _cache,
      );
}
