import 'dart:convert';
import 'dart:io';

enum Kind {
  reading('阅读', '页'),
  project('项目', '步'),
  daily('日常', '次');

  const Kind(this.label, this.unit);
  final String label, unit;
}

void check(bool valid) {
  if (!valid) throw const FormatException('无效的记录');
}

class Spark {
  Spark(this.when, this.amount, this.note) {
    check(amount > 0 && amount <= 999999 && note.length <= 240);
  }
  final DateTime when;
  final int amount;
  final String note;
  Map<String, Object> toJson() => {
    'at': when.toUtc().toIso8601String(),
    'amount': amount,
    'note': note,
  };
  factory Spark.read(Map<String, dynamic> m) =>
      Spark(DateTime.parse(m['at']).toLocal(), m['amount'], m['note']);
}

class Orbit {
  Orbit(
    this.name,
    this.kind,
    this.goal, {
    this.archived = false,
    List<Spark> log = const [],
  }) : log = List.unmodifiable(log) {
    check(
      name.trim().isNotEmpty &&
          name.length <= 60 &&
          goal > 0 &&
          goal <= 999999 &&
          done <= goal,
    );
  }
  final String name;
  final Kind kind;
  final int goal;
  final bool archived;
  final List<Spark> log;
  late final int done = log.fold<int>(0, (sum, e) => sum + e.amount);
  bool get open => !archived && done < goal;
  Orbit change({String? name, int? goal, bool? archived, List<Spark>? log}) =>
      Orbit(
        name ?? this.name,
        kind,
        goal ?? this.goal,
        archived: archived ?? this.archived,
        log: log ?? this.log,
      );
  Orbit advance(int amount, String note, DateTime now) {
    check(open);
    return change(log: [...log, Spark(now, amount, note.trim())]);
  }

  Orbit undo() {
    check(log.isNotEmpty);
    return change(log: log.sublist(0, log.length - 1));
  }

  Map<String, Object> toJson() => {
    'name': name,
    'kind': kind.name,
    'goal': goal,
    'archived': archived,
    'log': log,
  };
  factory Orbit.read(Map<String, dynamic> m) {
    check(m['archived'] is bool);
    return Orbit(
      m['name'],
      Kind.values.byName(m['kind']),
      m['goal'],
      archived: m['archived'],
      log: [for (final e in m['log'] as List) Spark.read(e)],
    );
  }
}

// Recreate local fields from the instant after device time-zone changes.
DateTime localInstant(DateTime d) => d.toUtc().toLocal();

DateTime nextLocalMidnight(DateTime local) =>
    DateTime(local.year, local.month, local.day + 1);

bool sameDay(DateTime instant, DateTime now) {
  final a = localInstant(instant);
  final b = now.toLocal();
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

List<Orbit> suggestions(List<Orbit> all, DateTime now) {
  final active = all.where((o) => o.open).toList();
  final result = <Orbit>[];
  for (final used in [false, true]) {
    for (final o in active) {
      if ((o.log.isNotEmpty && sameDay(o.log.last.when, now)) == used) {
        result.add(o);
      }
      if (result.length == 3) return result;
    }
  }
  return result;
}

String journalJson(List<Orbit> list) =>
    jsonEncode({'version': 1, 'orbits': list});

class Journal {
  Journal(this.file);
  final File file;
  Future<List<Orbit>> read() async {
    if (!await file.exists()) return [];
    final data = jsonDecode(await file.readAsString());
    check(data['version'] == 1);
    return [for (final o in data['orbits'] as List) Orbit.read(o)];
  }

  // Recheck the exact empty journal after confirmation. A failed read is
  // never evidence of an empty journal.
  Future<void> restoreEmpty(List<Orbit> list) async {
    check(list.isNotEmpty);
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.file) {
      check(await file.readAsString() == journalJson([]));
    } else {
      check(type == FileSystemEntityType.notFound);
      // Distinguish missing files from access errors hidden by type().
      try {
        await file.readAsString();
        throw const FormatException();
      } on PathNotFoundException {
        // Fresh install.
      }
    }
    await save(list);
  }

  Future<void> save(List<Orbit> list) async {
    final data = journalJson(list);
    await file.parent.create(recursive: true);
    final pending = File('${file.path}.pending');
    await pending.writeAsString(data, flush: true);
    await pending.rename(file.path);
  }
}

final _spaces = RegExp(r'\s+', unicode: true);
String searchKey(String value) =>
    value.trim().toLowerCase().replaceAll(_spaces, ' ');
