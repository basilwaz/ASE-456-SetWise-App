import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalAccount {
  final String email;
  final String name;
  final String salt;
  final String passwordHash;
  final String recoveryHash;

  const LocalAccount(
    this.email,
    this.name,
    this.salt,
    this.passwordHash,
    this.recoveryHash,
  );

  LocalAccount withPassword(String hash) =>
      LocalAccount(email, name, salt, hash, recoveryHash);

  factory LocalAccount.fromJson(Map<String, dynamic> data) => LocalAccount(
    data['email'],
    data['name'],
    data['salt'],
    data['password'],
    data['recovery'],
  );

  Map<String, String> toJson() => {
    'email': email,
    'name': name,
    'salt': salt,
    'password': passwordHash,
    'recovery': recoveryHash,
  };
}

class AccountStore {
  AccountStore(this.preferences, {int iterations = 600000})
    : _passwordKdf = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
  final SharedPreferences preferences;
  final Pbkdf2 _passwordKdf;
  static const guest = 'guest';
  static const _accountsKey = 'setwise.accounts';
  static const _sessionKey = 'setwise.session';
  static const _emailKey = 'setwise.lastEmail';

  List<LocalAccount> get all {
    final raw = preferences.getString(_accountsKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((entry) => LocalAccount.fromJson(Map<String, dynamic>.from(entry)))
        .toList();
  }

  String? get session {
    final value = preferences.getString(_sessionKey);
    return value == guest || all.any((account) => account.email == value)
        ? value
        : null;
  }

  String get lastEmail => preferences.getString(_emailKey) ?? '';
  static String normalize(String email) => email.trim().toLowerCase();

  Future<void> _check(bool result) async {
    if (!result) throw StateError('The device could not save the account.');
  }

  Future<void> setSession(String email, {bool remember = true}) async {
    if (email != guest) {
      await _check(await preferences.setString(_emailKey, email));
    }
    if (remember) {
      await _check(await preferences.setString(_sessionKey, email));
    } else {
      await clearSession();
    }
  }

  Future<void> clearSession() => preferences.remove(_sessionKey).then(_check);

  String _random(int count) {
    final random = Random.secure();
    return base64UrlEncode(List.generate(count, (_) => random.nextInt(256)));
  }

  Future<String> _digest(String value, String salt) async {
    final result = await _passwordKdf.deriveKey(
      secretKey: SecretKey(utf8.encode(value)),
      nonce: base64Url.decode(salt),
    );
    return base64UrlEncode(await result.extractBytes());
  }

  Future<String> _recoveryDigest(String value) async =>
      base64UrlEncode((await Sha256().hash(utf8.encode(value))).bytes);

  bool _matches(String first, String second) {
    if (first.length != second.length) return false;
    var difference = 0;
    for (var i = 0; i < first.length; i++) {
      difference |= first.codeUnitAt(i) ^ second.codeUnitAt(i);
    }
    return difference == 0;
  }

  Future<void> _save(List<LocalAccount> users) async => _check(
    await preferences.setString(
      _accountsKey,
      jsonEncode(users.map((account) => account.toJson()).toList()),
    ),
  );

  Future<String> register(String email, String name, String password) async {
    final normalized = normalize(email);
    final users = all;
    if (users.any((user) => user.email == normalized)) {
      throw const FormatException(
        'There is already an account with this email.',
      );
    }
    final salt = _random(18);
    final recovery = _random(18);
    users.add(
      LocalAccount(
        normalized,
        name.trim(),
        salt,
        await _digest(password, salt),
        await _recoveryDigest(recovery),
      ),
    );
    await _save(users);
    return recovery;
  }

  Future<bool> verify(String email, String password) async {
    final user = all
        .where((account) => account.email == normalize(email))
        .firstOrNull;
    if (user == null) return false;
    return _matches(user.passwordHash, await _digest(password, user.salt));
  }

  Future<void> reset(String email, String code, String password) async {
    final users = all;
    final index = users.indexWhere((user) => user.email == normalize(email));
    if (index == -1 ||
        !_matches(
          users[index].recoveryHash,
          await _recoveryDigest(code.trim()),
        )) {
      throw const FormatException('The email or recovery code did not match.');
    }
    final user = users[index];
    users[index] = user.withPassword(await _digest(password, user.salt));
    await _save(users);
  }

  Future<void> change(String email, String previous, String next) async {
    final users = all;
    final index = users.indexWhere((user) => user.email == email);
    if (index == -1 ||
        !_matches(
          users[index].passwordHash,
          await _digest(previous, users[index].salt),
        )) {
      throw const FormatException('The current password is incorrect.');
    }
    users[index] = users[index].withPassword(
      await _digest(next, users[index].salt),
    );
    await _save(users);
  }
}
