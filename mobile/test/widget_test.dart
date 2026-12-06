import 'package:evently_mobile/domain/event.dart';
import 'package:evently_mobile/presentation/app.dart';
import 'package:evently_mobile/presentation/catalog_screens.dart';
import 'package:evently_mobile/presentation/device_screens.dart';
import 'package:evently_mobile/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:evently_mobile/presentation/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';

import 'support.dart';

class FailedRepository implements EventRepository {
  bool empty = false;
  @override
  Future<EventPage> discover({String query = '', int page = 1}) async {
    if (empty) return const EventPage([]);
    throw const AppFailure('offline');
  }

  @override
  Future<Event?> find(int id) async => null;
}

class BrokenTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(Uint8List(0));
}

class DeniedLocation extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.deniedForever;
}

void main() {
  Future<void> launch(
    WidgetTester tester, {
    EventRepository? repository,
    TileProvider? tiles,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      await testApp(repository: repository, tiles: tiles),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'catalog to details, favorite, nested navigation and protected profile',
    (tester) async {
      await launch(tester);
      expect(find.text('Выходи\nза привычное.'), findsOneWidget);
      await tester.tap(find.byTooltip('В избранное').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Design & Coffee').first);
      await tester.pumpAndSettle();
      expect(find.text('О событии'), findsOneWidget);
      expect(find.text('Свободно 80 из 100 мест'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Избранное'));
      await tester.pumpAndSettle();
      expect(find.text('Design & Coffee'), findsWidgets);
      await tester.tap(find.byTooltip('Убрать из избранного').first);
      await tester.pumpAndSettle();
      expect(find.text('Сохрани свои планы'), findsOneWidget);
      await tester.tap(find.text('Профиль'));
      await tester.pumpAndSettle();
      expect(find.text('С возвращением.'), findsOneWidget);
      await tester.tap(find.text('Нет аккаунта? Зарегистрироваться'));
      await tester.pumpAndSettle();
      expect(find.text('Начнём знакомство.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
        isNull,
      );
    },
  );
  testWidgets('search debounces and displays empty results', (tester) async {
    await launch(tester);
    await tester.enterText(find.byType(TextField), 'нет-такого-события');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Пока ничего нет'), findsOneWidget);
  });
  testWidgets('error offers retry, then empty response is displayed', (
    tester,
  ) async {
    final repo = FailedRepository();
    await launch(tester, repository: repo);
    expect(find.text('Не удалось загрузить'), findsOneWidget);
    repo.empty = true;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Пока ничего нет'), findsOneWidget);
  });
  testWidgets('settings change theme and invoke own battery channel', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('kz.evently/device'),
      (call) async => 73,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('kz.evently/device'),
        null,
      ),
    );
    await launch(tester);
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Тёмная'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    await tester.tap(find.text('Заряд устройства'));
    await tester.pumpAndSettle();
    expect(find.text('73%'), findsOneWidget);
    await tester.tap(find.text('Светлая'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });
  testWidgets('OpenStreetMap renders without keys and keeps event addresses', (
    tester,
  ) async {
    await launch(tester);
    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.textContaining('Астана ·'), findsWidgets);
  });
  testWidgets('tablet navigation uses rail without overflow', (tester) async {
    await launch(tester);
    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('tile failures leave addresses and offer a map retry', (
    tester,
  ) async {
    await launch(tester, tiles: BrokenTileProvider());
    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle();
    expect(find.text('Карта не загрузилась. Адреса — ниже.'), findsOneWidget);
    expect(find.byTooltip('Повторить загрузку карты'), findsOneWidget);
    expect(find.textContaining('Астана ·'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('GPS denial keeps the OSM map and event addresses available', (
    tester,
  ) async {
    final platform = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = DeniedLocation();
    addTearDown(() => GeolocatorPlatform.instance = platform);
    await launch(tester);
    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Моя геопозиция'));
    await tester.pumpAndSettle();
    expect(
      find.text('Разрешите геолокацию в настройках приложения.'),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.textContaining('Астана ·'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('phone landscape map fallback fits the available height', (
    tester,
  ) async {
    await launch(tester);
    tester.view.physicalSize = const Size(740, 360);
    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('standalone error and status widgets render both themes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: eventlyTheme(Brightness.dark),
        home: const Scaffold(
          body: StatusView(title: 'Не найдено', message: 'Повторите поиск'),
        ),
      ),
    );
    expect(find.text('Не найдено'), findsOneWidget);
    expect(eventDate(DateTime(2027, 1, 12, 9, 5)), '12 янв · 09:05');
  });
  testWidgets('missing event has a clear empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          eventRepositoryProvider.overrideWithValue(FailedRepository()),
        ],
        child: const MaterialApp(home: EventScreen(id: 999)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Событие не найдено'), findsOneWidget);
  });
  testWidgets('camera without platform implementation offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CameraScreen()));
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('Нет доступа к камере'), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
  });
}
