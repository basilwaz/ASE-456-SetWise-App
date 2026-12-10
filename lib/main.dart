import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'accounts.dart';
import 'coaching.dart';
import 'models.dart';
import 'profile.dart';
import 'sign_in.dart';
import 'training_widgets.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SetWise(accounts: AccountStore(await SharedPreferences.getInstance())),
  );
}

class SetWise extends StatefulWidget {
  final AccountStore accounts;
  const SetWise({super.key, required this.accounts});

  @override
  State<SetWise> createState() => _SetWiseState();
}

class _SetWiseState extends State<SetWise> {
  String? email;
  WorkoutStore? workouts;

  @override
  void initState() {
    super.initState();
    final previous = widget.accounts.session;
    if (previous != null) open(previous);
  }

  void open(String account) {
    final store = WorkoutStore(widget.accounts.preferences, account: account)
      ..load();
    setState(() {
      email = account;
      workouts = store;
    });
  }

  Future<void> signOut() async {
    await widget.accounts.clearSession();
    if (mounted) {
      setState(() {
        email = null;
        workouts = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(seedColor: const Color(0xFF185641))
        .copyWith(
          primary: const Color(0xFF16523E),
          secondaryContainer: const Color(0xFFE1EEE4),
          onSecondaryContainer: const Color(0xFF152E23),
          surface: const Color(0xFFFBFCF8),
        );
    return MaterialApp(
      title: 'SetWise',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colors,
        scaffoldBackgroundColor: const Color(0xFFF3F5EF),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF3F5EF),
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: Colors.white,
          margin: EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          height: 70,
          backgroundColor: Color(0xFFE9EEE6),
        ),
      ),
      home: email == null
          ? SignInScreen(accounts: widget.accounts, onEnter: open)
          : Home(
              key: ValueKey(email),
              store: workouts!,
              accounts: widget.accounts,
              email: email!,
              onSignOut: signOut,
            ),
    );
  }
}

class Home extends StatefulWidget {
  final WorkoutStore store;
  final AccountStore accounts;
  final String email;
  final Future<void> Function() onSignOut;
  const Home({
    super.key,
    required this.store,
    required this.accounts,
    required this.email,
    required this.onSignOut,
  });
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  WorkoutStore get data => widget.store;
  int tab = 0;
  bool busy = false;
  String? selectedExercise;
  DateTime? historyDate;
  String? historyRoutine;
  int selectedReps = 3;
  double selectedWeight = 185;
  String get unit => data.kg ? 'kg' : 'lb';
  String weight(double lb) => '${number(fromPounds(lb, data.kg))} $unit';
  String date(DateTime d) => '${d.month}/${d.day}/${d.year}';

  Future<void> persist() async {
    setState(() => busy = true);
    try {
      await data.save();
    } catch (_) {
      if (mounted) message('Save failed. Keep the app open and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<bool> confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> routineForm([Routine? routine]) async {
    final name = TextEditingController(text: routine?.name ?? '');
    final exercises = TextEditingController(
      text: routine?.exercises.join('\n') ?? '',
    );
    final form = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(routine == null ? 'New routine' : 'Edit routine'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Routine name',
                    ),
                    validator: (v) =>
                        v!.trim().isEmpty ? 'Enter a routine name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: exercises,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Exercises',
                      helperText: 'One per line. Change line order to reorder.',
                    ),
                    validator: (v) =>
                        v!.trim().isEmpty ? 'Add an exercise' : null,
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Save routine'),
          ),
        ],
      ),
    );
    if (mounted && result == true) {
      final list = exercises.text
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      if (routine == null) {
        data.routines.add(Routine(name.text.trim(), list));
      } else {
        routine.name = name.text.trim();
        routine.exercises = list;
      }
      await persist();
    }
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      name.dispose();
      exercises.dispose();
    });
  }

  Future<LiftSet?> setForm({
    LiftSet? entry,
    String? exercise,
    CoachingPlan? plan,
  }) async {
    final previous =
        entry ??
        data.draft.reversed.where((s) => s.exercise == exercise).firstOrNull ??
        data.savedSets.where((s) => s.exercise == exercise).firstOrNull;
    final initialWeight = plan == null ? previous?.pounds : plan.pounds;
    final initialReps = plan?.target ?? previous?.reps ?? data.goal.low;
    final ex = TextEditingController(
      text: entry?.exercise ?? exercise ?? 'Bench Press',
    );
    final wt = TextEditingController(
      text: initialWeight == null
          ? ''
          : number(fromPounds(initialWeight, data.kg)),
    );
    final reps = TextEditingController(text: '$initialReps');
    final note = TextEditingController(text: entry?.note ?? '');
    final form = GlobalKey<FormState>();
    final result = await showDialog<LiftSet>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(entry == null ? 'Log a set' : 'Edit set'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: ex,
                    decoration: const InputDecoration(labelText: 'Exercise'),
                    validator: (v) =>
                        v!.trim().isEmpty ? 'Enter an exercise' : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: wt,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Weight ($unit)',
                          ),
                          validator: (v) {
                            final n = double.tryParse(v ?? '');
                            return n == null || !n.isFinite || n < 0 || n > 5000
                                ? 'Use 0 to 5000'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: reps,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Reps'),
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            return n == null || n < 1 || n > 1000
                                ? 'Use 1 to 1000'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: note,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  c,
                  LiftSet(
                    ex.text.trim(),
                    toPounds(double.parse(wt.text), data.kg),
                    int.parse(reps.text),
                    note.text.trim(),
                  ),
                );
              }
            },
            child: const Text('Save set'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      ex.dispose();
      wt.dispose();
      reps.dispose();
      note.dispose();
    });
    return result;
  }

  Future<void> openWorkout(Routine? routine) async {
    if (routine != null && data.activeName == null) {
      data.start(routine);
      await persist();
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutScreen(
          store: data,
          routine:
              routine ??
              data.routines.where((r) => r.name == data.activeName).firstOrNull,
          editSet: setForm,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 16, color: Color(0xFF53655C)),
        ),
      ],
    ),
  );
  Widget empty(String text) => Padding(
    padding: const EdgeInsets.all(32),
    child: Text(text, style: const TextStyle(fontSize: 18)),
  );

  Widget routines() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      heading('Your routines', 'Choose a routine and start logging.'),
      _StreakBanner(
        streak: workoutStreak(data.realHistory, DateTime.now()).current,
      ),
      const SizedBox(height: 16),
      if (data.activeName != null)
        Card(
          child: ListTile(
            leading: const Icon(Icons.play_circle),
            title: Text('Resume ${data.activeName}'),
            subtitle: Text('${data.draft.length} sets saved in progress'),
            onTap: () => openWorkout(null),
          ),
        ),
      ...data.routines.asMap().entries.map((item) {
        final r = item.value;
        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Move up',
                      onPressed: item.key == 0
                          ? null
                          : () async {
                              data.routines.removeAt(item.key);
                              data.routines.insert(item.key - 1, r);
                              await persist();
                            },
                      icon: const Icon(Icons.arrow_upward),
                    ),
                    IconButton(
                      tooltip: 'Edit routine',
                      onPressed: () => routineForm(r),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete routine',
                      onPressed: () async {
                        if (await confirm('Delete ${r.name}?')) {
                          data.routines.remove(r);
                          await persist();
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  r.exercises.join('  ·  '),
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: data.activeName == null
                      ? () => openWorkout(r)
                      : null,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start workout'),
                ),
              ],
            ),
          ),
        );
      }),
      OutlinedButton.icon(
        onPressed: () => routineForm(),
        icon: const Icon(Icons.add),
        label: const Text('New routine'),
      ),
    ],
  );

  Widget history() {
    final names = data.history.map((w) => w.name).toSet().toList()..sort();
    final routine = names.contains(historyRoutine) ? historyRoutine : null;
    final shown =
        data.history
            .where(
              (w) =>
                  (routine == null || w.name == routine) &&
                  (historyDate == null ||
                      dayKey(w.date) == dayKey(historyDate!)),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        heading(
          'Workout history',
          'Find a finished session by routine or date.',
        ),
        DropdownButtonFormField<String>(
          key: ValueKey(routine),
          initialValue: routine ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Routine filter'),
          items: [
            const DropdownMenuItem(value: '', child: Text('All routines')),
            ...names.map(
              (name) => DropdownMenuItem(
                value: name,
                child: Text(name, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) =>
              setState(() => historyRoutine = value == '' ? null : value),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final oldest = data.history.fold(
                  now,
                  (oldest, workout) =>
                      workout.date.isBefore(oldest) ? workout.date : oldest,
                );
                final newest = data.history.fold(
                  now,
                  (newest, workout) =>
                      workout.date.isAfter(newest) ? workout.date : newest,
                );
                final selected = await showDatePicker(
                  context: context,
                  initialDate: historyDate ?? now,
                  firstDate: DateTime(oldest.year - 1),
                  lastDate: DateTime(newest.year + 1),
                  helpText: 'Filter by workout date',
                );
                if (mounted && selected != null) {
                  setState(() => historyDate = selected);
                }
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                historyDate == null ? 'Choose a date' : date(historyDate!),
              ),
            ),
            if (historyDate != null || routine != null)
              TextButton(
                onPressed: () => setState(() {
                  historyDate = null;
                  historyRoutine = null;
                }),
                child: const Text('Clear filters'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text('${shown.length} ${shown.length == 1 ? 'workout' : 'workouts'}'),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          empty(
            data.history.isEmpty
                ? 'Finish a workout to see it here.'
                : 'No workouts match these filters.',
          ),
        ...shown.map(
          (w) => Card(
            child: ExpansionTile(
              title: Text(w.name),
              key: ObjectKey(w),
              subtitle: Text(
                '${date(w.date)}  ·  ${w.sets.length} sets  ·  ${w.seconds ~/ 60} min',
              ),
              children: [
                ...w.sets.asMap().entries.map(
                  (item) => ListTile(
                    title: Text(
                      '${item.value.exercise}: ${weight(item.value.pounds)} × ${item.value.reps}',
                    ),
                    subtitle: item.value.note.isEmpty
                        ? null
                        : Text(item.value.note),
                    trailing: IconButton(
                      tooltip: 'Edit saved set',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final s = await setForm(entry: item.value);
                        if (s != null) {
                          w.sets[item.key] = s;
                          await persist();
                        }
                      },
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    if (await confirm('Delete this workout?')) {
                      data.history.remove(w);
                      await persist();
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete workout'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget progress() {
    final exercises = data.savedSets.map((s) => s.exercise).toSet().toList()
      ..sort();
    if (exercises.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          heading('Your progress', 'Records for each exercise and rep count.'),
          empty(
            'Save a workout first, or load the sample workouts in Settings.',
          ),
          if (data.routines.expand((r) => r.exercises).firstOrNull
              case final exercise?)
            NextSetCard(exercise: exercise, store: data, onGoal: updateGoal),
        ],
      );
    }
    final exercise = exercises.contains(selectedExercise)
        ? selectedExercise!
        : exercises.first;
    final sets = data.savedSets.where((s) => s.exercise == exercise).toList();
    final counts = sets.map((s) => s.reps).toSet().toList()..sort();
    if (!counts.contains(selectedReps)) selectedReps = counts.first;
    final weights = sets.map((s) => s.pounds).toSet().toList()..sort();
    if (!weights.contains(selectedWeight)) selectedWeight = weights.first;
    final best = bestWeight(sets, exercise, selectedReps);
    final most = bestReps(sets, exercise, selectedWeight);
    final points = <MapEntry<DateTime, double>>[];
    for (final w in data.history.reversed) {
      final b = bestWeight(w.sets, exercise, selectedReps);
      if (b != null) points.add(MapEntry(w.date, fromPounds(b, data.kg)));
    }
    points.sort((a, b) => a.key.compareTo(b.key));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        heading('Your progress', 'Track more than your heaviest single.'),
        DropdownButtonFormField<String>(
          initialValue: exercise,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Exercise'),
          items: exercises
              .map(
                (s) => DropdownMenuItem(
                  value: s,
                  child: Text(s, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => selectedExercise = v),
        ),
        const SizedBox(height: 16),
        NextSetCard(exercise: exercise, store: data, onGoal: updateGoal),
        TrendChart(
          key: ValueKey((exercise, selectedReps)),
          points: points,
          unit: unit,
          reps: selectedReps,
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Best weight at a rep count',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  key: ValueKey((exercise, selectedReps)),
                  initialValue: selectedReps,
                  decoration: const InputDecoration(labelText: 'Exact reps'),
                  items: counts
                      .map(
                        (r) =>
                            DropdownMenuItem(value: r, child: Text('$r reps')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => selectedReps = v!),
                ),
                const SizedBox(height: 16),
                Text(
                  '${weight(best!)} × $selectedReps',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF237554),
                  ),
                ),
                const Text('Only completed sets with this exact rep count.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Most reps at a weight',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<double>(
                  key: ValueKey((exercise, selectedWeight)),
                  initialValue: selectedWeight,
                  decoration: const InputDecoration(labelText: 'Weight'),
                  items: weights
                      .map(
                        (w) =>
                            DropdownMenuItem(value: w, child: Text(weight(w))),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => selectedWeight = v!),
                ),
                const SizedBox(height: 16),
                Text(
                  '$most reps at ${weight(selectedWeight)}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        ExpansionTile(
          title: const Text('Chart data'),
          children: points.reversed
              .map(
                (p) => ListTile(
                  dense: true,
                  title: Text(date(p.key)),
                  trailing: Text('${number(p.value)} $unit × $selectedReps'),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'All rep records',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        ...counts.map(
          (r) => ListTile(
            title: Text('$r reps'),
            trailing: Text(weight(bestWeight(sets, exercise, r)!)),
          ),
        ),
      ],
    );
  }

  void updateGoal(TrainingGoal goal) {
    data.goal = goal;
    persist();
  }

  Widget settings(StateSetter refresh) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      heading('Settings', 'Keep the app the way you train.'),
      SwitchListTile(
        title: const Text('Display kilograms'),
        subtitle: const Text('Existing weights convert automatically.'),
        value: data.kg,
        onChanged: (v) async {
          data.kg = v;
          await persist();
          if (mounted) refresh(() {});
        },
      ),
      const SizedBox(height: 20),
      DropdownButtonFormField<int>(
        initialValue: data.restSeconds,
        decoration: const InputDecoration(labelText: 'Default rest timer'),
        items: [5, 30, 60, 90, 120, 180]
            .map((n) => DropdownMenuItem(value: n, child: Text('$n seconds')))
            .toList(),
        onChanged: (n) async {
          data.restSeconds = n!;
          await persist();
          if (mounted) refresh(() {});
        },
      ),
      const SizedBox(height: 28),
      const Text(
        'Sample workouts',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      const Text(
        'Add example history for a quick demo. These entries are labeled Sample Push Day.',
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: data.sampleData
            ? null
            : () async {
                data.loadSamples();
                await persist();
                if (mounted) refresh(() {});
              },
        child: Text(
          data.sampleData ? 'Sample workouts loaded' : 'Load sample workouts',
        ),
      ),
      if (data.sampleData)
        TextButton(
          onPressed: () async {
            if (await confirm('Remove sample workouts?')) {
              data.history.removeWhere((w) => w.sample);
              data.sampleData = false;
              await persist();
              if (mounted) refresh(() {});
            }
          },
          child: const Text('Remove sample workouts'),
        ),
      const SizedBox(height: 28),
      const Text(
        'Storage',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      const Text(
        'Each account has its own workout history in this installation. Clearing app or browser storage removes saved workouts and accounts.',
      ),
      const SizedBox(height: 24),
      const Text('SetWise · ASE 456 · Final build'),
    ],
  );

  Widget profile() => ProfileScreen(
    store: data,
    accounts: widget.accounts,
    email: widget.email,
    onSignOut: widget.onSignOut,
    onSettings: openSettings,
  );

  Future<void> openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, refresh) => Scaffold(
            appBar: AppBar(title: const Text('SetWise')),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: settings(refresh),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'SetWise',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: openSettings,
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(18),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
      ],
    ),
    body: Column(
      children: [
        if (data.loadError != null)
          MaterialBanner(
            content: Text(data.loadError!),
            actions: [
              TextButton(
                onPressed: () async {
                  if (await confirm('Reset unreadable local data?')) {
                    data.loadError = null;
                    await persist();
                  }
                },
                child: const Text('Reset save'),
              ),
            ],
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: KeyedSubtree(
                  key: ValueKey(tab),
                  child: switch (tab) {
                    0 => routines(),
                    1 => history(),
                    2 => progress(),
                    _ => profile(),
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.fitness_center),
          label: 'Routines',
        ),
        NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        NavigationDestination(icon: Icon(Icons.trending_up), label: 'Progress'),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    ),
  );
}

class WorkoutScreen extends StatefulWidget {
  final WorkoutStore store;
  final Routine? routine;
  final Future<LiftSet?> Function({
    LiftSet? entry,
    String? exercise,
    CoachingPlan? plan,
  })
  editSet;
  const WorkoutScreen({
    super.key,
    required this.store,
    this.routine,
    required this.editSet,
  });
  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  WorkoutStore get data => widget.store;
  late int remaining;
  Timer? timer;
  bool running = false;
  bool finishing = false;
  DateTime? deadline;
  String? exercise;
  @override
  void initState() {
    super.initState();
    remaining = data.restSeconds;
    exercise = widget.routine?.exercises.firstOrNull;
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> save() async {
    try {
      await data.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Save failed. Keep the app open and try again.'),
          ),
        );
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> discard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this workout?'),
        content: const Text('Sets in the unfinished workout will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep workout'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => finishing = true);
    data.discard();
    await save();
    if (mounted) Navigator.pop(context);
  }

  void toggleTimer() {
    if (running) {
      timer?.cancel();
      setState(() => running = false);
      return;
    }
    if (remaining == 0) remaining = data.restSeconds;
    deadline = DateTime.now().add(Duration(seconds: remaining));
    setState(() => running = true);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        remaining = (deadline!.difference(DateTime.now()).inMilliseconds / 1000)
            .ceil();
        if (remaining <= 0) {
          remaining = 0;
          timer?.cancel();
          running = false;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Rest finished.')));
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final exercises = {
      ...?widget.routine?.exercises,
      ...data.draft.map((s) => s.exercise),
    }.toList();
    if (exercises.isEmpty) exercises.add('Bench Press');
    exercise = exercises.contains(exercise) ? exercise : exercises.first;
    final last = data.realHistory
        .expand((w) => w.sets)
        .where((s) => s.exercise == exercise)
        .toList();
    final unit = data.kg ? 'kg' : 'lb';
    String label(LiftSet s) =>
        '${number(fromPounds(s.pounds, data.kg))} $unit × ${s.reps}';
    return Scaffold(
      appBar: AppBar(title: Text(data.activeName ?? 'Workout')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Active workout',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                key: ValueKey(exercise),
                initialValue: exercise,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Exercise'),
                items: exercises
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(e, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (e) => setState(() => exercise = e),
              ),
              const SizedBox(height: 10),
              Text(
                last.isEmpty
                    ? 'No previous set for this exercise.'
                    : 'Previous: ${label(last.first)}',
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ExerciseGuide(exercise: exercise!, store: data),
                    ),
                  ),
                  icon: const Icon(Icons.ondemand_video_outlined),
                  label: const Text('Exercise guide'),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () async {
                  final s = await widget.editSet(exercise: exercise);
                  if (s != null) {
                    data.draft.add(s);
                    exercise = s.exercise;
                    await save();
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Log a set'),
              ),
              const SizedBox(height: 14),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.trending_up_rounded),
                title: const Text('Progressive overload'),
                children: [
                  NextSetCard(
                    exercise: exercise!,
                    store: data,
                    onGoal: (goal) {
                      data.goal = goal;
                      save();
                    },
                    onUse: (plan) async {
                      final entry = await widget.editSet(
                        exercise: exercise,
                        plan: plan,
                      );
                      if (entry != null && mounted) {
                        data.draft.add(entry);
                        exercise = entry.exercise;
                        await save();
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ...data.draft.asMap().entries.map(
                (item) => Card(
                  child: ListTile(
                    title: Text('${item.value.exercise}  ${label(item.value)}'),
                    subtitle: item.value.note.isEmpty
                        ? null
                        : Text(item.value.note),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit set',
                          onPressed: () async {
                            final s = await widget.editSet(entry: item.value);
                            if (s != null) {
                              data.draft[item.key] = s;
                              await save();
                            }
                          },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete set',
                          onPressed: () async {
                            data.draft.removeAt(item.key);
                            await save();
                          },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Rest timer',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                child: Align(
                  alignment: Alignment.centerLeft,
                  key: ValueKey(remaining),
                  child: Text(
                    '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: toggleTimer,
                    child: Text(running ? 'Pause' : 'Start timer'),
                  ),
                  TextButton(
                    onPressed: () {
                      timer?.cancel();
                      setState(() {
                        remaining = data.restSeconds;
                        running = false;
                      });
                    },
                    child: const Text('Reset'),
                  ),
                  TextButton(
                    onPressed: () {
                      timer?.cancel();
                      setState(() {
                        remaining = 0;
                        running = false;
                      });
                    },
                    child: const Text('Skip'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: finishing || data.draft.isEmpty
                    ? null
                    : () async {
                        setState(() => finishing = true);
                        data.finish();
                        await save();
                        if (context.mounted) Navigator.pop(context);
                      },
                child: const Text('Finish workout'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Sets save as you go. Use Back to leave and resume later.',
              ),
              TextButton(
                onPressed: finishing ? null : discard,
                child: const Text('Discard workout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakBanner extends StatelessWidget {
  const _StreakBanner({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      color: const Color(0xFF183E31),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.local_fire_department_rounded,
          color: Color(0xFFDFFD92),
          size: 32,
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$streak-day streak',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                streak == 0
                    ? 'Finish a workout to start a streak.'
                    : 'Counts days with a finished workout.',
                style: const TextStyle(color: Color(0xFFD9E9DF)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
