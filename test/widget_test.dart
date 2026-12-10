import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:setwise/accounts.dart';
import 'package:setwise/coaching.dart';
import 'package:setwise/main.dart';
import 'package:setwise/models.dart';
import 'package:setwise/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> preferences([
    Map<String, Object> values = const {},
  ]) {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  Workout session(int day, List<LiftSet> sets) =>
      Workout('Push Day', DateTime(2026, 11, day), 2700, sets);

  test('Exact-rep records are independent and weights convert', () {
    final sets = [
      LiftSet('Bench Press', 185, 3),
      LiftSet('Bench Press', 205, 1),
    ];
    expect(bestWeight(sets, 'Bench Press', 3), 185);
    expect(bestWeight(sets, 'Bench Press', 1), 205);
    expect(bestWeight(sets, 'Bench Press', 2), isNull);
    expect(bestReps(sets, 'Bench Press', 185), 3);
    expect(toPounds(fromPounds(185, true), true), closeTo(185, .001));
  });

  test(
    'Legacy guest data survives and a signed-in store stays separate',
    () async {
      final prefs = await preferences();
      final legacy = WorkoutStore(prefs);
      legacy.start(legacy.routines.first);
      legacy.draft.add(LiftSet('Bench Press', 185, 3));
      await legacy.save();
      final guest = WorkoutStore(prefs, account: AccountStore.guest)..load();
      expect(guest.draft.single.reps, 3);
      final member = WorkoutStore(prefs, account: 'member@example.com')..load();
      expect(member.draft, isEmpty);
      guest.finish();
      await guest.save();
      expect(
        (WorkoutStore(prefs)..load()).history.single.sets.single.pounds,
        185,
      );
    },
  );

  test('A malformed save leaves defaults and preserves the original', () async {
    final encoded = jsonEncode({
      'routines': [],
      'history': [],
      'draft': [],
      'kg': 42,
    });
    final prefs = await preferences({WorkoutStore.key: encoded});
    final store = WorkoutStore(prefs)..load();
    expect(store.loadError, isNotNull);
    expect(store.routines, isNotEmpty);
    await expectLater(store.save(), throwsStateError);
    expect(prefs.getString(WorkoutStore.key), encoded);
  });

  test('Profile, goal and media round trip for the account', () async {
    final prefs = await preferences();
    final store = WorkoutStore(prefs, account: 'member@example.com');
    store.publicProfile = true;
    store.goal = TrainingGoal.strength;
    store.media['bench press'] = {'video': 'https://example.com/video'};
    await store.save();
    final restored = WorkoutStore(prefs, account: 'member@example.com')..load();
    expect(restored.publicProfile, isTrue);
    expect(restored.goal, TrainingGoal.strength);
    expect(restored.media, store.media);
    expect((WorkoutStore(prefs)..load()).publicProfile, isFalse);
  });

  test(
    'Account handles sign-in, remembering, password change and recovery',
    () async {
      final prefs = await preferences();
      final accounts = AccountStore(prefs, iterations: 20);
      const email = 'lifter@example.com';
      final code = await accounts.register(email, 'Lifter', 'startpass');
      expect(
        await accounts.verify(' LIFTER@example.com ', 'startpass'),
        isTrue,
      );
      expect(await accounts.verify(email, 'wrongpass'), isFalse);
      await expectLater(
        accounts.register(email, 'Again', 'anotherpass'),
        throwsFormatException,
      );
      await accounts.setSession(email);
      expect(AccountStore(prefs).session, email);
      await accounts.setSession(email, remember: false);
      expect(accounts.session, isNull);
      expect(accounts.lastEmail, email);
      await accounts.change(email, 'startpass', 'changedpass');
      expect(await accounts.verify(email, 'startpass'), isFalse);
      await expectLater(
        accounts.reset(email, 'incorrect', 'resetpass'),
        throwsFormatException,
      );
      await accounts.reset(email, code, 'resetpass');
      expect(await accounts.verify(email, 'resetpass'), isTrue);
      expect(prefs.getString('setwise.accounts'), isNot(contains('resetpass')));
    },
  );

  test(
    'Streak counts dates once and tolerates today before the next workout',
    () {
      final history = [
        session(1, []),
        session(2, []),
        session(2, []),
        session(3, []),
      ];
      expect(workoutStreak(history, DateTime(2026, 11, 4)), (
        current: 3,
        longest: 3,
      ));
      expect(workoutStreak(history, DateTime(2026, 11, 5)), (
        current: 0,
        longest: 3,
      ));
    },
  );

  test('Coach adds a rep, waits for repeat sets and then raises load', () {
    CoachingPlan plan(List<Workout> sessions, {bool kg = false}) =>
        buildPlan(sessions, 'Bench Press', TrainingGoal.muscle, kg: kg);
    List<LiftSet> sets(int reps) => [
      LiftSet('Bench Press', 135, reps),
      LiftSet('Bench Press', 135, reps),
    ];
    expect(plan([]).target, 8);
    final started = plan([session(1, sets(8))]);
    expect(started.target, 9);
    expect(started.pounds, 135);
    expect(plan([session(1, sets(12))]).target, 12);
    expect(plan([session(2, sets(12)), session(1, sets(12))]).pounds, 140);
    expect(
      plan([session(2, sets(12)), session(1, sets(12))], kg: true).pounds,
      closeTo(135 + toPounds(2.5, true), .001),
    );
  });

  testWidgets('Guest enters, sees routines and signs out via Profile', (
    tester,
  ) async {
    final accounts = AccountStore(await preferences(), iterations: 20);
    await tester.pumpWidget(SetWise(accounts: accounts));
    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();
    expect(find.text('Your routines'), findsOneWidget);
    await tester.tap(find.text('Profile').hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave guest mode'));
    await tester.pumpAndSettle();
    expect(find.text('Continue as guest'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });
}
