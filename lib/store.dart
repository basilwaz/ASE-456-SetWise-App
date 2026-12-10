import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'coaching.dart';

class WorkoutStore {
  final SharedPreferences preferences;
  WorkoutStore(this.preferences, {this.account});
  final String? account;
  String get storageKey =>
      account == null || account == 'guest' ? key : 'setwise.workouts.$account';
  bool publicProfile = false;
  String? profileToken;
  String? publicLink;
  TrainingGoal goal = TrainingGoal.muscle;
  Map<String, Map<String, String>> media = {};
  Iterable<Workout> get realHistory => history.where((w) => !w.sample);
  Future<void> _pending = Future.value();
  List<Routine> routines = [
    Routine('Push Day', ['Bench Press', 'Incline Press', 'Triceps Pushdown']),
    Routine('Pull Day', ['Lat Pulldown', 'Cable Row']),
  ];
  List<Workout> history = [];
  List<LiftSet> draft = [];
  String? activeName;
  DateTime? started;
  bool kg = false;
  int restSeconds = 90;
  bool sampleData = false;
  String? loadError;
  static const key = 'setwise.v1';

  void load() {
    final raw = preferences.getString(storageKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      // Parse first so a damaged file never leaves a half-loaded state.
      final r = (j['routines'] as List)
          .map((v) => Routine.fromJson(v))
          .toList();
      final h = (j['history'] as List).map((v) => Workout.fromJson(v)).toList();
      final d = (j['draft'] as List).map((v) => LiftSet.fromJson(v)).toList();
      final start = j['started'] == null ? null : DateTime.parse(j['started']);
      final profile = j['publicProfile'] as bool? ?? false;
      final token = j['profileToken'] as String?;
      final link = j['publicLink'] as String?;
      final selected = TrainingGoal.values
          .where((value) => value.name == j['goal'])
          .firstOrNull;
      final savedMedia = (j['media'] as Map<String, dynamic>? ?? {}).map(
        (key, value) => MapEntry(key, Map<String, String>.from(value as Map)),
      );
      final savedName = j['activeName'] as String?;
      final savedKg = j['kg'] as bool? ?? false;
      final rest = j['restSeconds'] as int? ?? 90;
      final samples = j['sampleData'] as bool? ?? false;
      routines = r;
      history = h;
      draft = d;
      started = start;
      activeName = start == null ? null : savedName;
      kg = savedKg;
      restSeconds = [5, 30, 60, 90, 120, 180].contains(rest) ? rest : 90;
      sampleData = samples;
      publicProfile = profile;
      profileToken = token;
      publicLink = link;
      goal = selected ?? TrainingGoal.muscle;
      media = savedMedia;
    } catch (_) {
      loadError =
          'Saved data could not be read. The original save has been kept.';
    }
  }

  Future<void> save() async {
    if (loadError != null) throw StateError(loadError!);
    final snapshot = jsonEncode({
      'routines': routines.map((v) => v.toJson()).toList(),
      'history': history.map((v) => v.toJson()).toList(),
      'draft': draft.map((v) => v.toJson()).toList(),
      'activeName': activeName,
      'started': started?.toIso8601String(),
      'kg': kg,
      'restSeconds': restSeconds,
      'sampleData': sampleData,
      'publicProfile': publicProfile,
      'profileToken': profileToken,
      'publicLink': publicLink,
      'goal': goal.name,
      'media': media,
    });
    final write = _pending.then((_) async {
      final ok = await preferences.setString(storageKey, snapshot);
      if (!ok) throw StateError('The device did not save the change.');
    });
    _pending = write.catchError((Object _) {});
    await write;
  }

  Iterable<LiftSet> get savedSets => history.expand((w) => w.sets);
  void start(Routine r) {
    activeName = r.name;
    started = DateTime.now();
    draft = [];
  }

  void finish() {
    history.insert(
      0,
      Workout(
        activeName!,
        started!,
        DateTime.now().difference(started!).inSeconds,
        List.of(draft),
      ),
    );
    discard();
  }

  void discard() {
    activeName = null;
    started = null;
    draft = [];
  }

  void loadSamples() {
    // Sample workouts are separate from the user's real workouts.
    if (sampleData) return;
    sampleData = true;
    for (var days = 2; days >= 0; days--) {
      history.insert(
        0,
        Workout(
          'Sample Push Day',
          DateTime.now().subtract(Duration(days: days * 7 + 1)),
          1800,
          [
            LiftSet('Bench Press', 175 + (2 - days) * 5, 3),
            LiftSet('Bench Press', 195 + (2 - days) * 5, 1),
            LiftSet('Incline Press', 135, 8),
          ],
          sample: true,
        ),
      );
    }
  }
}
