import 'models.dart';

enum TrainingGoal {
  strength('Strength', 4, 6),
  muscle('Muscle', 8, 12),
  endurance('Endurance', 12, 15);

  const TrainingGoal(this.label, this.low, this.high);
  final String label;
  final int low;
  final int high;
}

typedef CoachingPlan = ({
  int target,
  double? pounds,
  String action,
  String detail,
  List<int> lastReps,
});

CoachingPlan buildPlan(
  Iterable<Workout> workouts,
  String exercise,
  TrainingGoal goal, {
  bool kg = false,
}) {
  final recent =
      workouts
          .where((w) => w.sets.any((s) => _same(s.exercise, exercise)))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  if (recent.isEmpty) {
    return (
      target: goal.low,
      pounds: null,
      action: 'Find a starting weight',
      detail:
          'Pick a weight you can control through the full range. Leave about two reps in reserve.',
      lastReps: <int>[],
    );
  }
  final sets = recent.first.sets
      .where((s) => _same(s.exercise, exercise))
      .toList();
  // Use the most recent working set in the range. Ignore isolated heavy singles
  // when there were working sets in the chosen range during the same session.
  final reference = sets.lastWhere(
    (s) => s.reps >= goal.low,
    orElse: () => sets.last,
  );
  final matching = sets
      .where((s) => (s.pounds - reference.pounds).abs() < .01)
      .map((s) => s.reps)
      .toList();
  final minimum = matching.reduce((a, b) => a < b ? a : b);
  final previous = recent
      .skip(1)
      .firstOrNull
      ?.sets
      .where(
        (s) =>
            _same(s.exercise, exercise) &&
            (s.pounds - reference.pounds).abs() < .01,
      )
      .toList();
  final repeated =
      previous != null &&
      previous.length >= 2 &&
      previous.every((s) => s.reps >= goal.high);
  if (reference.pounds > 0 &&
      matching.length >= 2 &&
      minimum >= goal.high &&
      repeated) {
    final increment = toPounds(kg ? 2.5 : 5, kg);
    return (
      target: goal.low,
      pounds: reference.pounds + increment,
      action: 'Try a small weight increase',
      detail:
          'You hit the top of the range on at least two matching sets in each of the last two sessions. Try the smallest increase available if your form stayed steady.',
      lastReps: matching,
    );
  }
  if (minimum < goal.low) {
    return (
      target: goal.low,
      pounds: reference.pounds,
      action: 'Build back into the range',
      detail:
          'Repeat the weight or use a lighter load if you cannot reach the bottom of the range with steady form.',
      lastReps: matching,
    );
  }
  return (
    target: (minimum + 1).clamp(goal.low, goal.high),
    pounds: reference.pounds,
    action: minimum >= goal.high
        ? 'Repeat the top of the range'
        : 'Try one more rep',
    detail: minimum >= goal.high
        ? 'Aim to reach the top again before adding weight. Use at least two working sets at the same load.'
        : 'Keep the same load and add a rep if your technique stays steady. Stop a set if your form breaks down.',
    lastReps: matching,
  );
}

bool _same(String first, String second) =>
    first.trim().toLowerCase() == second.trim().toLowerCase();

DateTime dayKey(DateTime date) => DateTime.utc(date.year, date.month, date.day);

({int current, int longest}) workoutStreak(
  Iterable<Workout> workouts,
  DateTime now,
) {
  final days = workouts.map((w) => dayKey(w.date)).toSet().toList()..sort();
  var longest = 0;
  var run = 0;
  DateTime? previous;
  for (final day in days) {
    run = previous != null && day.difference(previous).inDays == 1
        ? run + 1
        : 1;
    if (run > longest) longest = run;
    previous = day;
  }
  final gap = previous == null ? null : dayKey(now).difference(previous).inDays;
  return (current: gap == 0 || gap == 1 ? run : 0, longest: longest);
}
