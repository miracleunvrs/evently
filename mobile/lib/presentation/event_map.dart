import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/osm_tiles.dart';
import '../domain/event.dart';

final osmTileProvider = Provider<TileProvider>((ref) => OsmTileProvider());

class EventMap extends ConsumerStatefulWidget {
  const EventMap({
    super.key,
    required this.events,
    this.eventId,
    this.position,
  });
  final List<Event> events;
  final int? eventId;
  final LatLng? position;
  @override
  ConsumerState<EventMap> createState() => _EventMapState();
}

class _EventMapState extends ConsumerState<EventMap> {
  final _controller = MapController();
  bool _ready = false;
  bool _tileFailure = false;
  int _attempt = 0;

  @override
  void didUpdateWidget(covariant EventMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready &&
        widget.position != null &&
        widget.position != oldWidget.position) {
      _controller.move(widget.position!, 13);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _failed() {
    if (_tileFailure) return;
    // Tile listeners can report an error during a frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tileFailure) setState(() => _tileFailure = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final located = widget.events.where((event) => event.hasLocation).toList();
    final focused =
        located.where((event) => event.id == widget.eventId).firstOrNull ??
        located.firstOrNull;
    final center =
        widget.position ??
        (focused == null
            ? const LatLng(51.1282, 71.4304)
            : LatLng(focused.latitude!, focused.longitude!));
    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 12,
            minZoom: 2,
            maxZoom: 19,
            onMapReady: () {
              _ready = true;
              if (widget.position != null) {
                _controller.move(widget.position!, 13);
              }
            },
          ),
          children: [
            TileLayer(
              key: ValueKey(_attempt),
              urlTemplate: osmTileUrl,
              tileProvider: ref.watch(osmTileProvider),
              userAgentPackageName: 'kz.evently.evently_mobile',
              maxNativeZoom: 19,
              panBuffer: 0,
              errorTileCallback: (_, __, ___) => _failed(),
            ),
            MarkerLayer(
              markers: [
                for (final event in located)
                  Marker(
                    point: LatLng(event.latitude!, event.longitude!),
                    width: 48,
                    height: 48,
                    child: IconButton.filled(
                      tooltip: '${event.title} · ${event.place}',
                      onPressed: () => context.pushNamed(
                        'event',
                        pathParameters: {'id': '${event.id}'},
                      ),
                      icon: const Icon(Icons.location_on),
                    ),
                  ),
                if (widget.position != null)
                  Marker(
                    point: widget.position!,
                    width: 28,
                    height: 28,
                    child: const Tooltip(
                      message: 'Ваша геопозиция',
                      child: Icon(
                        Icons.my_location,
                        color: Colors.blue,
                        size: 28,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (_tileFailure)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                dense: true,
                title: const Text('Карта не загрузилась. Адреса — ниже.'),
                trailing: IconButton(
                  tooltip: 'Повторить загрузку карты',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => setState(() {
                    _tileFailure = false;
                    _attempt++;
                  }),
                ),
              ),
            ),
          ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Material(
            color: Colors.white,
            child: InkWell(
              onTap: () async {
                try {
                  if (await launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                  )) {
                    return;
                  }
                } catch (_) {
                  /* Show the address if a browser is unavailable. */
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Лицензия: https://www.openstreetmap.org/copyright',
                      ),
                    ),
                  );
                }
              },
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(color: Colors.black, fontSize: 11),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
