class Routine {
  String name;
  List<String> exercises;
  Routine(this.name, this.exercises);
  Map<String, dynamic> toJson() => {'name': name, 'exercises': exercises};
  factory Routine.fromJson(Map<String, dynamic> j) =>
      Routine(j['name'], List<String>.from(j['exercises']));
}

class LiftSet {
  String exercise;
  double pounds;
  int reps;
  String note;
  LiftSet(this.exercise, this.pounds, this.reps, [this.note = '']);
  Map<String, dynamic> toJson() => {
    'exercise': exercise,
    'pounds': pounds,
    'reps': reps,
    'note': note,
  };
  factory LiftSet.fromJson(Map<String, dynamic> j) => LiftSet(
    j['exercise'],
    (j['pounds'] as num).toDouble(),
    j['reps'],
    j['note'] ?? '',
  );
}

class Workout {
  String name;
  DateTime date;
  int seconds;
  List<LiftSet> sets;
  final bool sample;
  Workout(this.name, this.date, this.seconds, this.sets, {this.sample = false});
  Map<String, dynamic> toJson() => {
    'name': name,
    'date': date.toIso8601String(),
    'seconds': seconds,
    'sample': sample,
    'sets': sets.map((s) => s.toJson()).toList(),
  };
  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
    j['name'],
    DateTime.parse(j['date']),
    j['seconds'],
    (j['sets'] as List).map((s) => LiftSet.fromJson(s)).toList(),
    sample: j['sample'] as bool? ?? j['name'] == 'Sample Push Day',
  );
}

// Records compare the same exercise and exact rep count.
double? bestWeight(Iterable<LiftSet> sets, String exercise, int reps) {
  final matches = sets.where((s) => s.exercise == exercise && s.reps == reps);
  if (matches.isEmpty) return null;
  return matches.map((s) => s.pounds).reduce((a, b) => a > b ? a : b);
}

int? bestReps(Iterable<LiftSet> sets, String exercise, double pounds) {
  final matches = sets.where(
    (s) => s.exercise == exercise && (s.pounds - pounds).abs() < .01,
  );
  if (matches.isEmpty) return null;
  return matches.map((s) => s.reps).reduce((a, b) => a > b ? a : b);
}

double fromPounds(double pounds, bool kg) =>
    kg ? pounds / 2.2046226218 : pounds;
double toPounds(double value, bool kg) => kg ? value * 2.2046226218 : value;
String number(num n) =>
    n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);
