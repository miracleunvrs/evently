import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart' as p;

import 'account_screens.dart';
import 'catalog_screens.dart';
import 'device_screens.dart';
import 'providers.dart';
import 'settings.dart';
import 'widgets.dart';

String? safeReturnPath(String? value) {
  final uri = Uri.tryParse(value ?? '');
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//') ||
      uri.path == '/login') {
    return null;
  }
  return uri.toString();
}

final routerProvider = Provider<GoRouter>((ref) {
  final authRefresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, __) => authRefresh.value++);
  final router = GoRouter(
    initialLocation: '/discover',
    refreshListenable: authRefresh,
    redirect: (_, state) {
      final user = ref.read(authProvider).valueOrNull;
      if (state.uri.path == '/login' && user != null) {
        return safeReturnPath(state.uri.queryParameters['from']) ?? '/profile';
      }
      if (state.uri.path == '/profile' && user == null) {
        return Uri(
          path: '/login',
          queryParameters: {'from': state.uri.toString()},
        ).toString();
      }
      return null;
    },
    errorBuilder: (_, __) => const Scaffold(
      body: StatusView(
        title: 'Страница не найдена',
        message: 'Вернитесь в каталог событий.',
      ),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => '/discover'),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                name: 'discover',
                builder: (_, __) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/favorites',
                name: 'favorites',
                builder: (_, __) => const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                name: 'map',
                builder: (_, state) => MapScreen(
                  key: ValueKey(state.uri.queryParameters['event']),
                  eventId: int.tryParse(
                    state.uri.queryParameters['event'] ?? '',
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: 'profile',
                builder: (_, __) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/events/:id',
        name: 'event',
        builder: (_, state) => EventScreen(
          id: int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
        ),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (_, state) => LoginScreen(
          returnTo:
              safeReturnPath(state.uri.queryParameters['from']) ?? '/profile',
        ),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (_, __) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/camera',
        name: 'camera',
        builder: (_, __) => const CameraScreen(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    authRefresh.dispose();
  });
  return router;
});

class EventlyApp extends ConsumerStatefulWidget {
  const EventlyApp({super.key});
  @override
  ConsumerState<EventlyApp> createState() => _EventlyAppState();
}

class _EventlyAppState extends ConsumerState<EventlyApp> {
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<RemoteMessage>? _foreground;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  void _navigate(RemoteMessage message) {
    final id = int.tryParse('${message.data['event_id']}');
    if (id != null && id > 0) ref.read(routerProvider).go('/events/$id');
  }

  @override
  void initState() {
    super.initState();
    if (ref.read(environmentProvider).ready) {
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(_navigate);
      FirebaseMessaging.instance
          .getInitialMessage()
          .then((message) {
            if (mounted && message != null) _navigate(message);
          })
          .catchError((Object _) {});
      _foreground = FirebaseMessaging.onMessage.listen((message) {
        _messenger.currentState?.showSnackBar(
          SnackBar(
            content: Text(message.notification?.title ?? 'Новость Evently'),
            action: SnackBarAction(
              label: 'Открыть',
              onPressed: () => _navigate(message),
            ),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _opened?.cancel();
    _foreground?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = p.Provider.of<Settings>(context);
    // Rebuild favorites on account changes and synchronize remote data explicitly.
    ref.listen(authProvider, (before, after) {
      if (after.valueOrNull != null &&
          before?.valueOrNull?.uid != after.valueOrNull?.uid) {
        Future.microtask(() async {
          try {
            await ref.read(favoritesProvider.future);
            if (!mounted) return;
            await ref.read(favoritesProvider.notifier).sync();
          } catch (_) {
            _messenger.currentState?.showSnackBar(
              const SnackBar(
                content: Text(
                  'Облачная синхронизация недоступна. Используется локальное избранное.',
                ),
              ),
            );
          }
        });
      }
    });
    return MaterialApp.router(
      title: 'Evently',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      themeMode: settings.theme,
      theme: eventlyTheme(Brightness.light),
      darkTheme: eventlyTheme(Brightness.dark),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child ?? const SizedBox.shrink(),
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

ThemeData eventlyTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF5638EF),
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: brightness == Brightness.light
        ? const Color(0xFFF4F2EC)
        : const Color(0xFF15141B),
    appBarTheme: AppBarThemeData(
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 17),
      ),
    ),
  );
}

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) {
    const destinations = [
      NavigationDestination(
        icon: Icon(Icons.explore_outlined),
        selectedIcon: Icon(Icons.explore),
        label: 'Афиша',
      ),
      NavigationDestination(
        icon: Icon(Icons.favorite_outline),
        selectedIcon: Icon(Icons.favorite),
        label: 'Избранное',
      ),
      NavigationDestination(
        icon: Icon(Icons.map_outlined),
        selectedIcon: Icon(Icons.map),
        label: 'Карта',
      ),
      NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Профиль',
      ),
    ];
    void select(int index) =>
        shell.goBranch(index, initialLocation: index == shell.currentIndex);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Icon(Icons.bubble_chart, size: 36),
              ),
              destinations: destinations
                  .map(
                    (e) => NavigationRailDestination(
                      icon: e.icon,
                      selectedIcon: e.selectedIcon,
                      label: Text(e.label),
                    ),
                  )
                  .toList(),
            ),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: select,
              destinations: destinations,
            ),
    );
  }
}
