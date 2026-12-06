import 'dart:async';

class Participant {
  const Participant(this.name, {this.city});
  final String name;
  final String? city;
  String get label => '$name · ${city ?? 'город не указан'}';
}

Future<List<Participant>> loadParticipants() async {
  await Future<void>.delayed(Duration.zero);
  return const [Participant('Руслан', city: 'Астана'), Participant('Алия')];
}

Future<void> main() async {
  final participants = await loadParticipants();
  final names = participants
      .where((p) => p.city != null)
      .map((p) => p.name)
      .toSet();
  assert(names.length == 1 && names.contains('Руслан'));
  assert(participants.last.label.contains('город не указан'));
}
