import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';
import 'widgets.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});
  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(feedProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(feedProvider);
    final controller = ref.read(feedProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: PageWidth(
          child: RefreshIndicator(
            onRefresh: controller.refresh,
            child: NotificationListener<ScrollNotification>(
              onNotification: (scroll) {
                if (scroll.metrics.extentAfter < 500) controller.more();
                return false;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.bubble_chart,
                                color: Color(0xFF5638EF),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'evently',
                                style: TextStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Настройки',
                                onPressed: () => context.pushNamed('settings'),
                                icon: const Icon(Icons.tune),
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),
                          Text(
                            'Выходи\nза привычное.',
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  height: 1.02,
                                  letterSpacing: -1.5,
                                ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Люди, места и события, ради которых стоит выйти.',
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            onChanged: controller.search,
                            decoration: const InputDecoration(
                              hintText: 'Событие, город или место',
                              prefixIcon: Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(18),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (demoMode)
                            const Chip(
                              avatar: Icon(Icons.science_outlined, size: 18),
                              label: Text('Деморежим · пример данных'),
                            ),
                          if (feed.offline)
                            Chip(
                              avatar: const Icon(Icons.wifi_off, size: 18),
                              label: Text(
                                feed.refreshing
                                    ? 'Сохранённые события · обновляем'
                                    : 'Офлайн · сохранённые события',
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            feed.query.isEmpty
                                ? 'Ближайшие события'
                                : 'Результаты поиска',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  if (feed.loading)
                    const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (feed.items.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: StatusView(
                        title: feed.error == null
                            ? 'Пока ничего нет'
                            : 'Не удалось загрузить',
                        message:
                            feed.error ??
                            'Попробуйте другой запрос или обновите каталог.',
                        retry: feed.error == null
                            ? null
                            : () => controller.refresh(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: SliverList.builder(
                        itemCount:
                            (feed.items.length /
                                    (MediaQuery.sizeOf(context).width >= 850
                                        ? 2
                                        : 1))
                                .ceil(),
                        itemBuilder: (context, row) {
                          final columns =
                              MediaQuery.sizeOf(context).width >= 850 ? 2 : 1;
                          final index = row * columns;
                          if (columns == 1) {
                            return EventCard(event: feed.items[index]);
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: EventCard(event: feed.items[index]),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: index + 1 < feed.items.length
                                    ? EventCard(event: feed.items[index + 1])
                                    : const SizedBox(),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          if (feed.refreshing) const LinearProgressIndicator(),
                          if (feed.error != null && feed.items.isNotEmpty)
                            Text(feed.error!),
                          if (feed.loadingMore)
                            const CircularProgressIndicator()
                          else if (feed.nextPage != null)
                            TextButton(
                              onPressed: controller.more,
                              child: const Text('Загрузить ещё'),
                            ),
                        ],
                      ),
                    ),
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

class EventScreen extends ConsumerWidget {
  const EventScreen({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Событие'),
      actions: [
        FavoriteButton(id: id),
        const SizedBox(width: 12),
      ],
    ),
    body: ref
        .watch(eventProvider(id))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StatusView(
            title: 'Событие недоступно',
            message: '$error',
            retry: () => ref.invalidate(eventProvider(id)),
          ),
          data: (event) => event == null
              ? const StatusView(
                  title: 'Событие не найдено',
                  message: 'Возможно, оно больше не опубликовано.',
                )
              : PageWidth(
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: EventCover(event: event, height: 270),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 18),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_month),
                        title: Text(eventDate(event.startsAt)),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.place_outlined),
                        title: Text(event.place),
                        subtitle: Text(event.city),
                        trailing: event.hasLocation
                            ? IconButton(
                                tooltip: 'На карте',
                                onPressed: () =>
                                    context.go('/map?event=${event.id}'),
                                icon: const Icon(Icons.arrow_outward),
                              )
                            : null,
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.people_outline),
                        title: Text(
                          event.soldOut
                              ? 'Все места заняты'
                              : 'Свободно ${event.available} из ${event.capacity} мест',
                        ),
                      ),
                      const Divider(height: 36),
                      Text(
                        'О событии',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        event.description.isEmpty
                            ? 'Организатор ещё не добавил описание.'
                            : event.description,
                      ),
                      const SizedBox(height: 28),
                      Text(
                        event.price == 0
                            ? 'Вход бесплатный'
                            : 'Стоимость: ${event.price.toStringAsFixed(0)} ₸',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Билеты Evently требуют подключения Phantom и подтверждения Solana. Регистрация и выпуск билетов доступны в существующей веб-версии.',
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () => context.pushNamed('camera'),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Сделать фото на событии'),
                      ),
                    ],
                  ),
                ),
        ),
  );
}

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Избранное')),
    body: PageWidth(
      child: ref
          .watch(savedEventsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => StatusView(
              title: 'Не удалось открыть избранное',
              message: '$error',
              retry: () => ref.invalidate(savedEventsProvider),
            ),
            data: (saved) => saved.items.isEmpty
                ? saved.unavailable > 0
                      ? StatusView(
                          title: 'Сохранённые события недоступны',
                          message: 'Проверьте сеть. События также могли быть сняты с публикации.',
                          retry: () => ref.invalidate(savedEventsProvider),
                        )
                      : const StatusView(
                          title: 'Сохрани свои планы',
                          message: 'Нажмите на сердечко у события — оно появится здесь.',
                          icon: Icons.favorite_border,
                        )
                : RefreshIndicator(
                    onRefresh: () async {
                      try {
                        await ref.read(favoritesProvider.notifier).sync();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Синхронизация недоступна. Избранное сохранено на устройстве.',
                              ),
                            ),
                          );
                        }
                      }
                      ref.invalidate(savedEventsProvider);
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      itemCount:
                          saved.items.length + (saved.unavailable > 0 ? 1 : 0),
                      itemBuilder: (_, index) {
                        if (saved.unavailable > 0 && index == 0) {
                          return ListTile(
                            title: Text(
                              'Недоступно событий: ${saved.unavailable}',
                            ),
                            subtitle: const Text(
                              'Остальное избранное показано ниже.',
                            ),
                            trailing: IconButton(
                              tooltip: 'Повторить загрузку',
                              icon: const Icon(Icons.refresh),
                              onPressed: () =>
                                  ref.invalidate(savedEventsProvider),
                            ),
                          );
                        }
                        return EventCard(
                          event: saved
                              .items[index - (saved.unavailable > 0 ? 1 : 0)],
                        );
                      },
                    ),
                  ),
          ),
    ),
  );
}
