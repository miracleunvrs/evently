import 'dart:io';

void main(List<String> arguments) {
  final file = File(arguments.isEmpty ? 'coverage/lcov.info' : arguments.first);
  if (!file.existsSync()) {
    stderr.writeln(
      'Coverage report missing; run flutter test --coverage first.',
    );
    exitCode = 1;
    return;
  }
  var found = 0, hit = 0;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('LF:')) found += int.parse(line.substring(3));
    if (line.startsWith('LH:')) hit += int.parse(line.substring(3));
  }
  final percent = found == 0 ? 0 : hit * 100 / found;
  stdout.writeln('Line coverage: ${percent.toStringAsFixed(2)}% ($hit/$found)');
  if (found == 0 || percent <= 40) {
    stderr.writeln('Coverage must be strictly greater than 40%.');
    exitCode = 1;
  }
}
