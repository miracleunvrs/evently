import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'data/firebase_services.dart';
import 'data/local_store.dart';
import 'licenses.dart';
import 'presentation/app.dart';
import 'presentation/providers.dart';
import 'presentation/settings.dart';

@pragma('vm:entry-point')
Future<void> backgroundMessage(RemoteMessage message) async {
  await FirebaseEnvironment.initialize();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerEventlyLicenses();
  final environment = await FirebaseEnvironment.initialize();
  if (environment.ready) {
    FirebaseMessaging.onBackgroundMessage(backgroundMessage);
    if (!kIsWeb) {
      try {
        await FirebaseCrashlytics.instance
            .setCrashlyticsCollectionEnabled(kReleaseMode)
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        /* Telemetry must not prevent the catalog from starting. */
      }
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
  }
  try {
    final preferences = await SharedPreferences.getInstance();
    final store = await LocalStore.open();
    runApp(
      ProviderScope(
        overrides: [
          environmentProvider.overrideWithValue(environment),
          storeProvider.overrideWithValue(store),
        ],
        child: p.ChangeNotifierProvider(
          create: (_) => Settings(preferences),
          child: const EventlyApp(),
        ),
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        theme: eventlyTheme(Brightness.light),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Не удалось открыть локальное хранилище. Освободите место и повторите запуск.',
                  ),
                  SizedBox(height: 16),
                  FilledButton(
                    onPressed: main,
                    child: Text('Повторить запуск'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
