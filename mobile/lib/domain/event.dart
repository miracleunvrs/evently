class Event {
  const Event({
    required this.id,
    required this.title,
    required this.city,
    required this.place,
    required this.description,
    required this.startsAt,
    required this.capacity,
    required this.occupied,
    required this.price,
    required this.coverUrl,
    required this.category,
    this.latitude,
    this.longitude,
  });

  final int id;
  final String title, city, place, description, coverUrl, category;
  final DateTime startsAt;
  final int capacity, occupied;
  final double price;
  final double? latitude, longitude;
  bool get soldOut => occupied >= capacity;
  int get available => (capacity - occupied).clamp(0, capacity);
  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180;
  bool matches(String query) => '$title $city $place $category'
      .toLowerCase()
      .contains(query.trim().toLowerCase());
}

class EventPage {
  const EventPage(this.items, {this.nextPage, this.offline = false});
  final List<Event> items;
  final int? nextPage;
  final bool offline;
}

abstract interface class EventRepository {
  Future<EventPage> discover({String query = '', int page = 1});
  Future<Event?> find(int id);
}

abstract interface class FavoriteRepository {
  Future<Set<int>> load();
  Future<void> set(int id, bool selected);
}

class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract interface class EventCache {
  Future<void> writeEvent(Event event);
  Future<void> writePage(String query, int page, EventPage result);
  Future<EventPage?> readPage(String query, int page);
  Future<Event?> find(int id);
}

abstract interface class CachedEventRepository implements EventRepository {
  Future<EventPage?> cached({String query = '', int page = 1});
}
