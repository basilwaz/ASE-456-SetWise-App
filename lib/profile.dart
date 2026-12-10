import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile_service.dart';

import 'accounts.dart';
import 'coaching.dart';
import 'store.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.store,
    required this.accounts,
    required this.email,
    required this.onSignOut,
    required this.onSettings,
  });
  final WorkoutStore store;
  final AccountStore accounts;
  final String email;
  final Future<void> Function() onSignOut;
  final VoidCallback onSettings;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool saving = false;
  bool get guest => widget.email == AccountStore.guest;

  void message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> changePassword() => showDialog<void>(
    context: context,
    builder: (_) =>
        _ChangePassword(accounts: widget.accounts, email: widget.email),
  );

  static const service = ProfileService();

  Future<void> publish(String name) async {
    if (saving || !widget.store.publicProfile) return;
    final data = widget.store;
    setState(() => saving = true);
    try {
      final token = data.profileToken ??= ProfileService.newToken();
      await data.save();
      final link = await service.publish(data, name, token);
      data.publicLink = link.toString();
      await data.save();
      if (mounted) message('Published current profile totals.');
    } catch (_) {
      if (mounted) {
        message('Could not publish. Check the profile service and try again.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> visibility(bool value) async {
    if (saving) return;
    final data = widget.store;
    setState(() => saving = true);
    try {
      if (!value && data.publicLink != null) {
        final link = data.publicLink!;
        await service.unpublish(Uri.parse(link), data.profileToken!);
        data.publicLink = null;
      }
      data.publicProfile = value;
      await data.save();
    } catch (_) {
      if (mounted) {
        message('Could not save your visibility setting. Try again.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget stats(WorkoutStore data) {
    final workouts = data.realHistory.toList();
    final streak = workoutStreak(workouts, DateTime.now());
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        Chip(
          avatar: const Icon(Icons.local_fire_department_outlined),
          label: Text('${streak.current} day streak'),
        ),
        Chip(label: Text('${streak.longest} day best')),
        Chip(label: Text('${workouts.length} workouts')),
        Chip(
          label: Text(
            '${workouts.fold<int>(0, (sum, w) => sum + w.sets.length)} sets',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.accounts.all
        .where((account) => account.email == widget.email)
        .firstOrNull;
    final others = <({String name, WorkoutStore data})>[];
    for (final account in widget.accounts.all.where(
      (a) => a.email != widget.email,
    )) {
      final store = WorkoutStore(
        widget.accounts.preferences,
        account: account.email,
      )..load();
      if (store.publicProfile) others.add((name: account.name, data: store));
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Profile',
          style: Theme.of(
            context,
          ).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(current?.name ?? 'Guest'),
                  subtitle: Text(current?.email ?? 'Saved on this device'),
                ),
                const SizedBox(height: 8),
                stats(widget.store),
                const SizedBox(height: 8),
                const Text(
                  'One workout day counts once. Sample workouts are left out.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (!guest)
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(
              widget.store.publicProfile ? 'Public profile' : 'Private profile',
            ),
            subtitle: const Text(
              'Show your display name and totals to other users in this installation.',
            ),
            value: widget.store.publicProfile,
            onChanged: saving ? null : visibility,
          ),
        if (!guest &&
            widget.store.publicProfile &&
            (service.endpoint != null || widget.store.publicLink != null)) ...[
          ListTile(
            leading: const Icon(Icons.public),
            title: const Text('Public profile link'),
            subtitle: const Text(
              'Publish a snapshot of your totals. Publish again to update it.',
            ),
            trailing: service.endpoint == null
                ? null
                : IconButton(
                    tooltip: 'Publish profile totals',
                    onPressed: saving ? null : () => publish(current!.name),
                    icon: const Icon(Icons.cloud_upload_outlined),
                  ),
          ),
          if (widget.store.publicLink case final link?)
            ListTile(
              title: const Text('Copy public link'),
              subtitle: Text(link, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.copy),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (mounted) message('Profile link copied.');
              },
            ),
        ],
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Workout settings'),
          trailing: const Icon(Icons.chevron_right),
          onTap: widget.onSettings,
        ),
        if (!guest)
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: const Text('Change password'),
            onTap: changePassword,
          ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: Text(guest ? 'Leave guest mode' : 'Sign out'),
          onTap: () async {
            try {
              await widget.onSignOut();
            } catch (_) {
              if (mounted) message('Could not sign out. Try again.');
            }
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Public profiles',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (others.isEmpty)
          const Text('Public profiles from this installation appear here.'),
        ...others.map(
          (entry) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  stats(entry.data),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChangePassword extends StatefulWidget {
  const _ChangePassword({required this.accounts, required this.email});
  final AccountStore accounts;
  final String email;
  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final current = TextEditingController();
  final next = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (next.text.length < 8) {
      setState(() => error = 'Use at least 8 characters for the new password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.accounts.change(widget.email, current.text, next.text);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Password changed.')));
      Navigator.pop(context);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not save the password.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change password'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: current,
            enabled: !busy,
            obscureText: true,
            maxLength: 128,
            decoration: const InputDecoration(
              labelText: 'Current password',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: next,
            enabled: !busy,
            obscureText: true,
            maxLength: 128,
            decoration: const InputDecoration(
              labelText: 'New password',
              counterText: '',
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(error!),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(busy ? 'Saving…' : 'Save password'),
      ),
    ],
  );
}
