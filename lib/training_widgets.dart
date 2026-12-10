import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'coaching.dart';
import 'models.dart';
import 'store.dart';

class NextSetCard extends StatelessWidget {
  const NextSetCard({
    super.key,
    required this.exercise,
    required this.store,
    required this.onGoal,
    this.onUse,
  });
  final String exercise;
  final WorkoutStore store;
  final ValueChanged<TrainingGoal> onGoal;
  final ValueChanged<CoachingPlan>? onUse;

  @override
  Widget build(BuildContext context) {
    final plan = buildPlan(
      store.realHistory,
      exercise,
      store.goal,
      kg: store.kg,
    );
    final goal = store.goal;
    final colors = Theme.of(context).colorScheme;
    final unit = store.kg ? 'kg' : 'lb';
    final load = plan.pounds == null
        ? ''
        : ' at ${number(fromPounds(plan.pounds!, store.kg))} $unit';
    return Card(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.add_chart_rounded),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Next set target',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: TrainingGoal.values
                  .map(
                    (value) => ChoiceChip(
                      label: Text(value.label),
                      selected: goal == value,
                      onSelected: (picked) {
                        if (picked) onGoal(value);
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              child: Align(
                key: ValueKey((plan.target, load)),
                alignment: Alignment.centerLeft,
                child: Text(
                  '${plan.target} reps$load',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (plan.lastReps.isNotEmpty) ...[
              Text('Last matching sets: ${plan.lastReps.join(' · ')} reps'),
              const SizedBox(height: 8),
            ],
            TweenAnimationBuilder<double>(
              tween: Tween(end: plan.target / goal.high),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 9,
                borderRadius: BorderRadius.circular(10),
                semanticsLabel:
                    'Target ${plan.target} reps in a range of ${goal.low} to ${goal.high}',
              ),
            ),
            const SizedBox(height: 5),
            Text('Working range: ${goal.low}–${goal.high} reps'),
            const SizedBox(height: 12),
            Text(
              plan.action,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(plan.detail),
            if (onUse != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => onUse!(plan),
                icon: const Icon(Icons.playlist_add),
                label: const Text('Use this target'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ExerciseGuide extends StatefulWidget {
  const ExerciseGuide({super.key, required this.exercise, required this.store});
  final String exercise;
  final WorkoutStore store;

  @override
  State<ExerciseGuide> createState() => _ExerciseGuideState();
}

class _ExerciseGuideState extends State<ExerciseGuide> {
  late final Future<Map<String, dynamic>> catalog = rootBundle
      .loadString('assets/exercises/catalog.json')
      .then((raw) => jsonDecode(raw) as Map<String, dynamic>);
  bool saving = false;
  String get key => widget.exercise.trim().toLowerCase();

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> save(String field, String? value) async {
    final previous = widget.store.media[key];
    final next = <String, String>{...?previous};
    if (value == null) {
      next.remove(field);
    } else {
      next[field] = value;
    }
    setState(() {
      saving = true;
      if (next.isEmpty) {
        widget.store.media.remove(key);
      } else {
        widget.store.media[key] = next;
      }
    });
    try {
      await widget.store.save();
    } catch (_) {
      if (previous == null) {
        widget.store.media.remove(key);
      } else {
        widget.store.media[key] = previous;
      }
      if (mounted) message('Could not save this example.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> addPhoto() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 75,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final encoded = base64Encode(bytes);
      final used = widget.store.media.entries
          .where((entry) => entry.key != key)
          .fold<int>(
            0,
            (sum, entry) => sum + (entry.value['photo']?.length ?? 0),
          );
      if (bytes.length > 768000 || used + encoded.length > 1800000) {
        message('Use a smaller image or remove an older photo.');
        return;
      }
      await save('photo', encoded);
    } catch (_) {
      if (mounted) message('Could not open the photo. Try a JPEG or PNG.');
    }
  }

  Future<void> videoForm() async {
    final form = GlobalKey<FormState>();
    final input = TextEditingController(
      text: widget.store.media[key]?['video'],
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exercise video link'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: input,
            keyboardType: TextInputType.url,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'HTTPS video URL',
              counterText: '',
            ),
            validator: (value) {
              final url = Uri.tryParse(value!.trim());
              return url?.scheme == 'https' &&
                      url!.host.isNotEmpty &&
                      url.userInfo.isEmpty
                  ? null
                  : 'Enter an HTTPS video link';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, input.text.trim());
              }
            },
            child: const Text('Save link'),
          ),
        ],
      ),
    );
    // Keep the controller alive until the dialog's reverse transition finishes.
    Future<void>.delayed(const Duration(milliseconds: 350), input.dispose);
    if (mounted && result != null) await save('video', result);
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.store.media[key];
    final photo = media?['photo'];
    final video = media?['video'];
    return Scaffold(
      appBar: AppBar(title: const Text('Exercise guide')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.exercise,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              FutureBuilder<Map<String, dynamic>>(
                future: catalog,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final entry =
                      snapshot.data?[widget.exercise] as Map<String, dynamic>?;
                  if (entry == null) {
                    return const Text(
                      'Add an example for this exercise below.',
                    );
                  }
                  final images = List<String>.from(entry['images']);
                  final steps = List<String>.from(entry['steps']);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < images.length; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: AspectRatio(
                                        aspectRatio: 1.12,
                                        child: ColoredBox(
                                          color: Colors.white,
                                          child: Image.asset(
                                            images[i],
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(i == 0 ? 'Start' : 'Finish'),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...steps.indexed.map(
                        (step) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('${step.$1 + 1}. ${step.$2}'),
                        ),
                      ),
                      const Text('Photos and cues from Free Exercise DB.'),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(
                'My examples',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (photo != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    base64Decode(photo),
                    height: 220,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Text('Could not display this photo.'),
                  ),
                ),
                TextButton(
                  onPressed: saving ? null : () => save('photo', null),
                  child: const Text('Remove photo'),
                ),
              ],
              if (video != null)
                ListTile(
                  leading: const Icon(Icons.ondemand_video),
                  title: const Text('Open saved video'),
                  onTap: () async {
                    try {
                      if (!await launchUrl(
                            Uri.parse(video),
                            mode: LaunchMode.externalApplication,
                          ) &&
                          mounted) {
                        message('Could not open the link.');
                      }
                    } catch (_) {
                      if (mounted) message('Could not open the link.');
                    }
                  },
                  trailing: IconButton(
                    tooltip: 'Remove video link',
                    onPressed: saving ? null : () => save('video', null),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: saving ? null : addPhoto,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      photo == null ? 'Add a photo' : 'Replace photo',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: saving ? null : videoForm,
                    icon: const Icon(Icons.link),
                    label: Text(
                      video == null ? 'Add a video link' : 'Edit video link',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.points,
    required this.unit,
    required this.reps,
  });
  final List<MapEntry<DateTime, double>> points;
  final String unit;
  final int reps;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? picked;
  String shortDate(DateTime date) => '${date.month}/${date.day}';

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final visible = points.length > 12
        ? points.sublist(points.length - 12)
        : points;
    final selected = (picked ?? visible.length - 1).clamp(
      0,
      visible.length - 1,
    );
    final active = visible[selected];
    final color = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weight over time',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text('${widget.reps} reps · ${widget.unit} · up to 12 workouts'),
            const SizedBox(height: 12),
            Text(
              '${number(active.value)} ${widget.unit} on ${shortDate(active.key)}',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const Text('Tap a point or use the arrow buttons.'),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final portion =
                      (details.localPosition.dx - 48) /
                      (constraints.maxWidth - 62);
                  setState(
                    () => picked = (portion * (visible.length - 1))
                        .round()
                        .clamp(0, visible.length - 1),
                  );
                },
                child: SizedBox(
                  height: 160,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _TrendPainter(
                      visible,
                      selected,
                      color,
                      Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(shortDate(visible.first.key)),
                if (visible.length > 2)
                  Text(shortDate(visible[visible.length ~/ 2].key)),
                if (visible.length > 1) Text(shortDate(visible.last.key)),
              ],
            ),
            if (visible.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Previous chart point',
                    onPressed: selected == 0
                        ? null
                        : () => setState(() => picked = selected - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('${selected + 1} / ${visible.length}'),
                  IconButton(
                    tooltip: 'Next chart point',
                    onPressed: selected == visible.length - 1
                        ? null
                        : () => setState(() => picked = selected + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.entries, this.selected, this.color, this.ink);
  final List<MapEntry<DateTime, double>> entries;
  final int selected;
  final Color color;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final values = entries.map((entry) => entry.value);
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final padding = ((max - min) / 8).clamp(2.0, 999.0);
    final low = (min - padding).clamp(0.0, double.infinity);
    final high = max + padding;
    final plot = Rect.fromLTRB(48, 9, size.width - 14, size.height - 9);
    final grid = Paint()..color = ink.withValues(alpha: .26);
    for (var i = 0; i < 4; i++) {
      final y = plot.top + plot.height * i / 3;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final label = TextPainter(
        text: TextSpan(
          text: number(high - (high - low) * i / 3),
          style: TextStyle(fontSize: 11, color: ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 43);
      label.paint(canvas, Offset(0, y - label.height / 2));
    }
    final points = values.indexed
        .map(
          (entry) => Offset(
            entries.length == 1
                ? plot.center.dx
                : plot.left + plot.width * entry.$1 / (entries.length - 1),
            plot.bottom - plot.height * (entry.$2 - low) / (high - low),
          ),
        )
        .toList();
    final line = Paint()
      ..color = color
      ..strokeWidth = 2.8;
    for (var i = 1; i < points.length; i++) {
      canvas.drawLine(points[i - 1], points[i], line);
    }
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], i == selected ? 7 : 4, line);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      entries != oldDelegate.entries ||
      selected != oldDelegate.selected ||
      color != oldDelegate.color ||
      ink != oldDelegate.ink;
}
