import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';

import '../domain/event.dart';
import 'providers.dart';
import 'event_map.dart';
import 'widgets.dart';

class MapEvents {
  const MapEvents(this.items, {this.incomplete = false, this.offline = false});
  final List<Event> items;
  final bool incomplete, offline;
}

final mapEventsProvider = FutureProvider.family<MapEvents, int?>((
  ref,
  eventId,
) async {
  final repo = ref.watch(eventRepositoryProvider);
  final items = <Event>[];
  if (eventId != null && eventId > 0) {
    try {
      final focused = await repo.find(eventId);
      if (focused != null) items.add(focused);
    } catch (_) {
      /* The catalog can still provide other locations. */
    }
  }
  int? page = 1;
  var offline = false;
  // Bound work on map; catalog independently supports all pages.
  for (var count = 0; page != null && count < 5; count++) {
    try {
      final result = await repo.discover(page: page);
      final known = items.map((event) => event.id).toSet();
      items.addAll(result.items.where((event) => !known.contains(event.id)));
      offline = offline || result.offline;
      page = result.nextPage;
    } catch (_) {
      if (items.isEmpty) rethrow;
      return MapEvents(items, incomplete: true, offline: offline);
    }
  }
  return MapEvents(items, incomplete: page != null, offline: offline);
});

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, this.eventId});
  final int? eventId;
  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  LatLng? _position;
  String? _message;
  bool _locating = false;

  Future<void> _locate() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _message = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const AppFailure('Включите геолокацию в настройках устройства.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const AppFailure('Разрешите геолокацию в настройках приложения.');
      }
      if (permission == LocationPermission.denied) {
        throw const AppFailure(
          'Доступ к геопозиции отклонён. События доступны без него.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final point = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _position = point);
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error is AppFailure
              ? error.message
              : 'Не удалось определить местоположение.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('События рядом'),
      actions: [
        IconButton(
          tooltip: 'Моя геопозиция',
          onPressed: _locating ? null : _locate,
          icon: const Icon(Icons.my_location),
        ),
      ],
    ),
    body: ref
        .watch(mapEventsProvider(widget.eventId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StatusView(
            title: 'Карта событий недоступна',
            message: '$error',
            retry: () => ref.invalidate(mapEventsProvider),
          ),
          data: (data) {
            final events = data.items;
            final located = events.where((e) => e.hasLocation).toList();
            return Column(
              children: [
                if (data.incomplete || data.offline)
                  MaterialBanner(
                    content: Text(
                      data.incomplete
                          ? 'Показана часть событий. Полный список — в каталоге.'
                          : 'Сохранённые адреса. Координаты могли измениться.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => ref.invalidate(mapEventsProvider),
                        child: const Text('Обновить'),
                      ),
                    ],
                  ),
                if (_message != null)
                  MaterialBanner(
                    content: Text(_message!),
                    actions: [
                      TextButton(
                        onPressed: () => setState(() => _message = null),
                        child: const Text('Понятно'),
                      ),
                    ],
                  ),
                if (demoMode)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Демонстрационные события и координаты'),
                  ),
                Expanded(
                  child: EventMap(
                    key: ValueKey(widget.eventId),
                    events: events,
                    eventId: widget.eventId,
                    position: _position,
                  ),
                ),
                if (located.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'У событий пока нет координат. Адреса доступны в списке.',
                    ),
                  ),
                SizedBox(
                  height: MediaQuery.sizeOf(context).height < 500 ? 90 : 180,
                  child: ListView.builder(
                    itemCount: events.length,
                    itemBuilder: (_, index) => ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(events[index].title),
                      subtitle: Text(
                        '${events[index].city} · ${events[index].place}',
                      ),
                      onTap: () => context.pushNamed(
                        'event',
                        pathParameters: {'id': '${events[index].id}'},
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
  );
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  String? _error;
  bool _busy = false;
  XFile? _photo;
  int _cameraGeneration = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    _cameraGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _cameraGeneration++;
      _controller = null;
    }
    if (state == AppLifecycleState.resumed) _open();
  }

  Future<void> _open() async {
    final generation = ++_cameraGeneration;
    final previous = _controller;
    _controller = null;
    if (mounted) setState(() => _error = null);
    CameraController? camera;
    try {
      await previous?.dispose();
      final cameras = await availableCameras().timeout(
        const Duration(seconds: 10),
      );
      if (cameras.isEmpty) {
        throw const AppFailure(
          'Камера не найдена. Попробуйте реальное устройство.',
        );
      }
      if (!mounted || generation != _cameraGeneration) return;
      camera = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await camera.initialize().timeout(const Duration(seconds: 15));
      if (!mounted || generation != _cameraGeneration) {
        await camera.dispose();
        return;
      }
      setState(() {
        _controller = camera;
        _error = null;
      });
    } catch (error) {
      if (camera != null) {
        try {
          await camera.dispose();
        } catch (_) {
          /* Already detached. */
        }
      }
      if (mounted && generation == _cameraGeneration) {
        setState(
          () => _error = error is AppFailure
              ? error.message
              : 'Камера недоступна. Проверьте разрешение в настройках.',
        );
      }
    }
  }

  Future<void> _capture() async {
    final camera = _controller;
    if (_busy || camera == null || !camera.value.isInitialized) return;
    setState(() => _busy = true);
    try {
      final photo = await camera.takePicture();
      if (mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Не удалось сделать фото. Попробуйте ещё раз.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Момент с события')),
    body: _error != null
        ? StatusView(
            title: 'Нет доступа к камере',
            message: _error!,
            retry: _open,
          )
        : _photo != null
        ? FutureBuilder(
            future: _photo!.readAsBytes(),
            builder: (context, snapshot) => snapshot.hasError
                ? StatusView(
                    title: 'Фото недоступно',
                    message: 'Не удалось прочитать снимок. Сделайте новый.',
                    retry: () => setState(() => _photo = null),
                  )
                : snapshot.hasData
                ? Column(
                    children: [
                      Expanded(child: Image.memory(snapshot.data!)),
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Фото остаётся на устройстве и не отправляется на сервер.',
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _photo = null),
                        child: const Text('Снять ещё'),
                      ),
                    ],
                  )
                : const Center(child: CircularProgressIndicator()),
          )
        : _controller?.value.isInitialized == true
        ? Column(
            children: [
              Expanded(child: Center(child: CameraPreview(_controller!))),
              Padding(
                padding: const EdgeInsets.all(24),
                child: FilledButton.icon(
                  onPressed: _busy ? null : _capture,
                  icon: const Icon(Icons.camera),
                  label: const Text('Сделать фото'),
                ),
              ),
            ],
          )
        : const Center(child: CircularProgressIndicator()),
  );
}
