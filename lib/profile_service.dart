import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'coaching.dart';
import 'store.dart';

class ProfileService {
  const ProfileService();
  static const _definition = String.fromEnvironment('SETWISE_PROFILE_SERVER');
  Uri? get endpoint {
    final value = Uri.tryParse(_definition);
    if (value == null || !value.hasAuthority || value.userInfo.isNotEmpty) {
      return null;
    }
    if (value.scheme == 'https') return value;
    if (value.scheme == 'http' &&
        ['127.0.0.1', 'localhost', '10.0.2.2'].contains(value.host)) {
      return value;
    }
    return null;
  }

  static String newToken() {
    final random = Random.secure();
    return base64UrlEncode(
      List.generate(32, (_) => random.nextInt(256)),
    ).replaceAll('=', '');
  }

  Future<Uri> publish(WorkoutStore data, String name, String token) async {
    final base = endpoint!;
    final history = data.realHistory.toList();
    final streak = workoutStreak(history, DateTime.now());
    final response = await http
        .put(
          base.resolve('/api/profile'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'name': name,
            'workouts': history.length,
            'sets': history.fold<int>(
              0,
              (sum, workout) => sum + workout.sets.length,
            ),
            'streak': streak.current,
            'longest': streak.longest,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw StateError('Could not publish profile.');
    }
    final path = (jsonDecode(response.body) as Map<String, dynamic>)['path'];
    if (path is! String || !RegExp(r'^/p/[a-f0-9]{32}$').hasMatch(path)) {
      throw const FormatException('The service did not return a profile link.');
    }
    return base.resolve(path);
  }

  Future<void> unpublish(Uri link, String token) async {
    final response = await http
        .delete(
          link.resolve('/api/profile'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw StateError('Could not unpublish profile.');
    }
  }
}
