import 'dart:convert';
import 'dart:io';

import 'package:evently_mobile/data/event_repository.dart';
import 'package:evently_mobile/data/firebase_services.dart';
import 'package:evently_mobile/data/local_store.dart';
import 'package:evently_mobile/main.dart' as app;
import 'package:evently_mobile/presentation/app.dart';
import 'package:evently_mobile/presentation/catalog_screens.dart';
import 'package:evently_mobile/presentation/providers.dart';
import 'package:evently_mobile/presentation/settings.dart';
import 'package:evently_mobile/presentation/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Finder eventCard(int id) => find.byWidgetPredicate(
  (widget) => widget is EventCard && widget.event.id == id,
);

Finder verticalScrollIn(Type screen) => find.descendant(
  of: find.byType(screen),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const captureScreenshots = bool.fromEnvironment('CAPTURE_SCREENSHOTS');
  Future<void> screenshot(String name) async {
    debugPrint('Evently native checkpoint: $name');
    if (captureScreenshots) await binding.takeScreenshot(name);
    debugPrint('Evently native checkpoint completed: $name');
  }

  testWidgets('discover, save event, see favorites, open details', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    if (captureScreenshots && Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    expect(find.text('Выходи\nза привычное.'), findsOneWidget);
    await screenshot('01-catalog-demo');
    final designEvent = eventCard(1);
    await tester.scrollUntilVisible(
      designEvent,
      200,
      scrollable: verticalScrollIn(DiscoverScreen),
    );
    final favoriteButton = find.descendant(
      of: designEvent,
      matching: find.byType(FavoriteButton),
    );
    if (find
        .descendant(
          of: favoriteButton,
          matching: find.byTooltip('Убрать из избранного'),
        )
        .evaluate()
        .isNotEmpty) {
      await tester.ensureVisible(favoriteButton);
      await tester.tap(favoriteButton);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(favoriteButton);
    await tester.tap(favoriteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Избранное'));
    await tester.pumpAndSettle();
    expect(designEvent, findsOneWidget);
    await screenshot('02-favorites-demo');
    await tester.ensureVisible(designEvent);
    await tester.tap(designEvent);
    await tester.pumpAndSettle();
    expect(find.byType(EventScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('О событии'),
      200,
      scrollable: verticalScrollIn(EventScreen),
    );
    expect(find.text('О событии'), findsOneWidget);
    await screenshot('03-details-demo');
    expect(
      find.byType(FilledButton),
      findsNothing,
    ); // No fake ticket purchase flow.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Афиша'));
    await tester.pumpAndSettle();
    final settings = find.byTooltip('Настройки');
    await tester.scrollUntilVisible(
      settings,
      -200,
      scrollable: verticalScrollIn(DiscoverScreen),
    );
    await tester.tap(settings);
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      final level = await const MethodChannel('kz.evently/device')
          .invokeMethod<int>('batteryLevel');
      expect(level, inInclusiveRange(0, 100));
      binding.reportData ??= {};
      binding.reportData!['android_battery_level'] = level;
      await tester.tap(find.text('Заряд устройства'));
      await tester.pumpAndSettle();
      expect(find.text('$level%'), findsOneWidget);
    }
    await tester.tap(find.text('Тёмная'));
    await tester.pumpAndSettle();
    await screenshot('04-dark-theme-demo');
    await tester.tap(find.text('Светлая'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Лицензии и авторские права'));
    await tester.tap(find.text('Лицензии и авторские права'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    await screenshot('05-licenses');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('native SQLite restores catalog and favorites after REST stops', (
    tester,
  ) async {
    final directory = await Directory.systemTemp.createTemp('evently-offline-');
    final databasePath = '${directory.path}/offline.db';
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final baseUrl = 'http://127.0.0.1:${server.port}';
    var serverClosed = false;
    final fixture = {
      'id': 701,
      'title': 'Offline persistence check',
      'city': 'Астана',
      'place': 'Test venue',
      'starts_at': '2027-01-12T18:00:00Z',
      'capacity': 10,
      'occupied': 2,
    };
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(
          request.uri.path == '/events'
              ? {
                  'items': [fixture],
                  'next_page': null,
                }
              : fixture,
        ),
      );
      await request.response.close();
    });
    final preferences = await SharedPreferences.getInstance();
    var store = await LocalStore.open(path: databasePath);
    var client = http.Client();

    Future<void> openApp() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            environmentProvider.overrideWithValue(
              const FirebaseEnvironment(ready: false),
            ),
            storeProvider.overrideWithValue(store),
            eventRepositoryProvider.overrideWithValue(
              RestEventRepository(client, store, baseUrl),
            ),
          ],
          child: p.ChangeNotifierProvider(
            create: (_) => Settings(preferences),
            child: const EventlyApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final fixtureCard = eventCard(701);
    try {
      await openApp();
      await tester.scrollUntilVisible(
        fixtureCard,
        200,
        scrollable: verticalScrollIn(DiscoverScreen),
      );
      final favoriteButton = find.descendant(
        of: fixtureCard,
        matching: find.byTooltip('В избранное'),
      );
      await tester.ensureVisible(favoriteButton);
      await tester.tap(favoriteButton);
      await tester.pumpAndSettle();

      // Dispose the full app, close SQLite and stop the real HTTP fixture.
      // The next launch gets a new repository/client and the same on-disk DB.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      client.close();
      await store.close();
      await server.close(force: true);
      serverClosed = true;
      store = await LocalStore.open(path: databasePath);
      client = http.Client();

      await openApp();
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (find.text('Офлайн · сохранённые события').evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Офлайн · сохранённые события'), findsOneWidget);
      await tester.scrollUntilVisible(
        fixtureCard,
        200,
        scrollable: verticalScrollIn(DiscoverScreen),
      );
      expect(fixtureCard, findsOneWidget);
      await screenshot('06-offline-fixture');
      await tester.tap(find.text('Избранное'));
      await tester.pumpAndSettle();
      expect(fixtureCard, findsOneWidget);
      await tester.ensureVisible(fixtureCard);
      await tester.tap(fixtureCard);
      await tester.pumpAndSettle();
      expect(find.byType(EventScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Свободно 8 из 10 мест'),
        200,
        scrollable: verticalScrollIn(EventScreen),
      );
      expect(find.text('Свободно 8 из 10 мест'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      client.close();
      await store.close();
      if (!serverClosed) await server.close(force: true);
      await directory.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
