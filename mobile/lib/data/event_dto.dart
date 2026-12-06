import '../domain/event.dart';

abstract final class EventDto {
  static Event fromJson(Map<String, dynamic> json) {
    num number(String key, [num fallback = 0]) {
      if (json[key] == null) return fallback;
      final value = num.tryParse('${json[key]}');
      if (value == null || !value.isFinite) {
        throw FormatException('Invalid event $key');
      }
      return value;
    }

    final capacity = number('capacity').toInt();
    final id = number('id').toInt();
    final price = number('price').toDouble();
    if (capacity < 0) throw const FormatException('Negative event capacity');
    if (id <= 0 || price < 0) {
      throw const FormatException('Invalid event id or price');
    }
    return Event(
      id: id,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      city: json['city'] as String? ?? '',
      place: json['place'] as String? ?? '',
      startsAt: DateTime.parse(json['starts_at'] as String),
      capacity: capacity,
      occupied: number('occupied').toInt().clamp(0, 1 << 31),
      price: price,
      coverUrl: json['cover_url'] as String? ?? '',
      category: json['category'] as String? ?? 'Событие',
      latitude: num.tryParse('${json['latitude']}')?.toDouble(),
      longitude: num.tryParse('${json['longitude']}')?.toDouble(),
    );
  }

  static Map<String, dynamic> toJson(Event event) => {
    'id': event.id,
    'title': event.title,
    'description': event.description,
    'city': event.city,
    'place': event.place,
    'starts_at': event.startsAt.toIso8601String(),
    'capacity': event.capacity,
    'occupied': event.occupied,
    'price': event.price,
    'cover_url': event.coverUrl,
    'category': event.category,
    'latitude': event.latitude,
    'longitude': event.longitude,
  };
}
