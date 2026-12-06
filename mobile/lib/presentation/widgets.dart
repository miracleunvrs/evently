import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/event.dart';
import 'providers.dart';

String eventDate(DateTime date) {
  const months = [
    'янв',
    'фев',
    'мар',
    'апр',
    'май',
    'июн',
    'июл',
    'авг',
    'сен',
    'окт',
    'ноя',
    'дек',
  ];
  final local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

class EventCover extends StatelessWidget {
  const EventCover({super.key, required this.event, this.height = 180});
  final Event event;
  final double height;
  @override
  Widget build(BuildContext context) {
    final colors = [
      const Color(0xFF5638EF),
      const Color(0xFFEE654C),
      const Color(0xFF193E38),
      const Color(0xFF4042AA),
    ];
    final cover = Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors[event.id % colors.length],
            colors[event.id % colors.length].withValues(alpha: .65),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -35,
            child: Icon(
              [
                Icons.auto_awesome,
                Icons.graphic_eq,
                Icons.bolt,
                Icons.movie_outlined,
              ][event.id % 4],
              size: height * 1.05,
              color: Colors.white.withValues(alpha: .18),
            ),
          ),
          Positioned(
            left: 22,
            top: 22,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                event.category.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
          Positioned(
            left: 22,
            bottom: 20,
            right: 35,
            child: Text(
              event.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 29,
                fontWeight: FontWeight.w800,
                height: 1.05,
              ),
            ),
          ),
        ],
      ),
    );
    if (event.coverUrl.startsWith('/covers/') &&
        !event.coverUrl.contains('..')) {
      return Image.asset(
        'assets${event.coverUrl}',
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => cover,
      );
    }
    if (!event.coverUrl.startsWith('https://') &&
        !event.coverUrl.startsWith('http://')) {
      return cover;
    }
    return CachedNetworkImage(
      imageUrl: event.coverUrl,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      memCacheWidth: 1000,
      placeholder: (_, __) => cover,
      errorWidget: (_, __, ___) => cover,
    );
  }
}

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved =
        ref.watch(favoritesProvider).valueOrNull?.contains(id) ?? false;
    return IconButton.filledTonal(
      tooltip: saved ? 'Убрать из избранного' : 'В избранное',
      onPressed: () async {
        try {
          await ref.read(favoritesProvider.notifier).toggle(id);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Не удалось сохранить избранное')),
            );
          }
        }
      },
      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
    );
  }
}

class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});
  final Event event;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: const EdgeInsets.only(bottom: 20),
    child: InkWell(
      onTap: () =>
          context.pushNamed('event', pathParameters: {'id': '${event.id}'}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              EventCover(event: event),
              Positioned(
                right: 12,
                top: 12,
                child: FavoriteButton(id: event.id),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventDate(event.startsAt),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  event.title,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  '${event.city} · ${event.place}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.soldOut ? 'Мест нет' : '${event.available} мест',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Text(
                      event.price == 0
                          ? 'Бесплатно'
                          : '${event.price.toStringAsFixed(0)} ₸',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class StatusView extends StatelessWidget {
  const StatusView({
    super.key,
    required this.title,
    required this.message,
    this.retry,
    this.icon = Icons.explore_outlined,
  });
  final String title, message;
  final VoidCallback? retry;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 50, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (retry != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FilledButton(
                onPressed: retry,
                child: const Text('Повторить'),
              ),
            ),
        ],
      ),
    ),
  );
}

class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: child,
    ),
  );
}
