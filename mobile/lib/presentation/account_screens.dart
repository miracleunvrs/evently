import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart' as p;

import '../domain/event.dart';
import 'providers.dart';
import 'settings.dart';
import 'widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.returnTo = '/profile'});
  final String returnTo;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false, _busy = false;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool google = false}) async {
    if (_busy || (!google && !_form.currentState!.validate())) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = ref.read(accountsProvider);
      if (google) {
        await account.signInGoogle();
      } else {
        await account.email(_email.text, _password.text, register: _register);
      }
      if (mounted && FirebaseAuth.instance.currentUser != null) {
        context.go(widget.returnTo);
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error.code) {
            'email-already-in-use' => 'Этот email уже зарегистрирован.',
            'weak-password' => 'Выберите более надёжный пароль.',
            'network-request-failed' => 'Проверьте подключение к интернету.',
            'too-many-requests' => 'Слишком много попыток. Попробуйте позже.',
            'operation-not-allowed' => 'Этот способ входа пока не включён.',
            _ => 'Не удалось войти. Проверьте email и пароль.',
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Вход недоступен. Проверьте настройки Firebase и Google.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = ref.watch(environmentProvider).ready;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ваш Evently'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/discover'),
        ),
      ),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            const SizedBox(height: 32),
            const Icon(Icons.bubble_chart, size: 64, color: Color(0xFF5638EF)),
            const SizedBox(height: 24),
            Text(
              _register ? 'Начнём знакомство.' : 'С возвращением.',
              style: Theme.of(context).textTheme.headlineLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            const Text(
              'Сохраняйте события и синхронизируйте планы между устройствами.',
            ),
            const SizedBox(height: 28),
            if (!configured)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Вход пока не настроен. Каталог и локальное избранное доступны без регистрации.',
                  ),
                ),
              ),
            Form(
              key: _form,
              child: Column(
                children: [
                  TextFormField(
                    controller: _email,
                    enabled: configured && !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (value) =>
                        value != null &&
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(value.trim())
                        ? null
                        : 'Введите корректный email',
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _password,
                    enabled: configured && !_busy,
                    obscureText: true,
                    autofillHints: [
                      _register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: const InputDecoration(labelText: 'Пароль'),
                    validator: (value) => value != null && value.length >= 6
                        ? null
                        : 'Минимум 6 символов',
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: configured && !_busy ? _submit : null,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_register ? 'Создать аккаунт' : 'Войти'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: configured && !_busy
                  ? () => _submit(google: true)
                  : null,
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('Продолжить с Google'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _register = !_register),
              child: Text(
                _register
                    ? 'Уже есть аккаунт? Войти'
                    : 'Нет аккаунта? Зарегистрироваться',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).valueOrNull;
    final push = ref.watch(pushProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Мой Evently')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const CircleAvatar(
              radius: 42,
              child: Icon(Icons.person_outline, size: 42),
            ),
            const SizedBox(height: 20),
            Text(
              user?.displayName?.isNotEmpty == true
                  ? user!.displayName!
                  : user?.email ?? 'Ваш профиль',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.favorite_outline),
                    title: const Text('Мои избранные события'),
                    onTap: () => context.go('/favorites'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_outlined),
                    title: const Text('Включить push-уведомления'),
                    onTap: () async {
                      String message;
                      try {
                        message = await push?.enable(user!.uid) == true
                            ? 'Уведомления включены'
                            : 'Разрешение не получено или push не настроен';
                      } on AppFailure catch (error) {
                        message = error.message;
                      } catch (_) {
                        message = 'Не удалось подключить уведомления. Попробуйте позже.';
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(message)));
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('Настройки'),
                    onTap: () => context.pushNamed('settings'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () async {
                try {
                  await ref.read(accountsProvider).signOut();
                  if (context.mounted) context.go('/discover');
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Не удалось завершить выход'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Выйти'),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _battery;
  @override
  Widget build(BuildContext context) {
    final settings = p.Provider.of<Settings>(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Как выглядит ваш Evently',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Светлая'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Тёмная'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.settings_brightness),
                  label: Text('Авто'),
                ),
              ],
              selected: {settings.theme},
              onSelectionChanged: (value) => settings.setTheme(value.first),
            ),
            const SizedBox(height: 28),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.battery_charging_full),
              title: const Text('Заряд устройства'),
              subtitle: Text(_battery ?? 'Проверить через нативный канал'),
              onTap: () async {
                try {
                  final level = await const MethodChannel('kz.evently/device')
                      .invokeMethod<int>('batteryLevel');
                  if (mounted) {
                    setState(
                      () => _battery = level == null || level < 0
                          ? 'Данные недоступны'
                          : '$level%',
                    );
                  }
                } on MissingPluginException {
                  if (mounted) {
                    setState(() => _battery = 'Доступно в Android и iOS');
                  }
                } on PlatformException {
                  if (mounted) {
                    setState(() => _battery = 'Не удалось прочитать заряд');
                  }
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Камера события'),
              onTap: () => context.pushNamed('camera'),
            ),
            if (const bool.fromEnvironment('ENABLE_CRASH_TEST') &&
                ref.watch(environmentProvider).ready &&
                !kIsWeb)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Отправить тестовую ошибку Crashlytics'),
                onTap: () async {
                  await FirebaseCrashlytics.instance.recordError(
                    StateError('Evently release verification'),
                    StackTrace.current,
                    reason: 'Manual non-fatal verification',
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Отчёт поставлен в очередь. Проверьте Firebase Console.',
                        ),
                      ),
                    );
                  }
                },
              ),
            const Divider(height: 36),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description_outlined),
              title: const Text('Лицензии и авторские права'),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Evently',
                applicationVersion: '1.0.0',
              ),
            ),
            const Text(
              'Evently 1.0.0\nОткрывай события. Находи своих.',
              style: TextStyle(height: 1.8),
            ),
          ],
        ),
      ),
    );
  }
}
