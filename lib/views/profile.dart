import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/notifications/services/notification_preferences_service.dart';
import '../features/notifications/services/notification_service.dart';

import 'theme.dart';
import 'data.dart';
import 'widgets.dart';
import 'Welcome.dart';
import 'allowance_setup.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Widget cell(String t, String v, String s) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t, style: ts(11, c: C.bodyText)),
        Text(v, style: ts(20, w: FontWeight.w700)),
        Text(
          s,
          style: ts(11, w: FontWeight.w600, c: C.royalPurple),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlide(
          child: deepCard(
            Row(
              children: [
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: C.softLavender,
                  child: Icon(Icons.person, size: 36, color: C.royalPurple),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              data.name,
                              overflow: TextOverflow.ellipsis,
                              style: ts(
                                18,
                                w: FontWeight.w700,
                                c: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Pressable(
                            onTap: () =>
                                showPopup(context, const EditProfileDialog()),
                            child: const Tag(
                              '✎ Edit',
                              bg: C.royalPurple,
                              fg: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Tag(data.email, bg: Colors.black26, fg: C.lightLavender),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlide(
          delayMs: 80,
          child: Box(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet,
                          color: C.royalPurple,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Allowance & Baon Setup',
                          style: ts(14, w: FontWeight.w700),
                        ),
                      ],
                    ),
                    const Tag('Active Plan'),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.chipBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      cell(
                        'Total Allowance',
                        '₱${data.allowance.toStringAsFixed(0)}',
                        'Weekly pool',
                      ),
                      cell(
                        'Next Allowance Date',
                        fmtDate(data.next),
                        '${weekdays[data.next.weekday - 1]} refill',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Pressable(
                  scale: .98,
                  onTap: () => go(context, const AllowanceScreen()),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: C.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.edit, color: C.royalPurple, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Edit Allowance',
                            style: ts(12, w: FontWeight.w600),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward,
                          color: C.royalPurple,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        FadeSlide(delayMs: 160, child: sectionLabel('Notifications')),
        const FadeSlide(delayMs: 200, child: NotifToggles()),
        const SizedBox(height: 24),
        FadeSlide(
          delayMs: 320,
          child: Pressable(
            onTap: () async {
              await FirebaseAuth.instance.signOut();
              data.clearUserProfile();
              if (!context.mounted) return;
              goHome(context, const WelcomeScreen());
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: C.errorBg.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: C.errorBg),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout, size: 20, color: C.error),
                  const SizedBox(width: 8),
                  Text(
                    'Log Out from Device',
                    style: ts(14, w: FontWeight.w700, c: C.error),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class NotifToggles extends StatefulWidget {
  const NotifToggles({super.key});

  @override
  State<NotifToggles> createState() => _NotifTogglesState();
}

class _NotifTogglesState extends State<NotifToggles> {
  final NotificationPreferencesService _service =
      NotificationPreferencesService();

  final Map<String, bool> _preferences = {
    ...NotificationPreferencesService.defaults,
  };

  final Set<String> _saving = {};
  bool _loading = true;
  bool _requestingPermission = false;

  static const items = [
    [
      Icons.warning,
      'Overspending warnings',
      'Triggers at 80% daily baon threshold',
      'overspendingWarnings',
    ],
    [
      Icons.savings,
      'Savings goal alerts',
      'Milestone updates & auto-save prompts',
      'savingsGoalAlerts',
    ],
    [
      Icons.volunteer_activism,
      'Utang reminders',
      'Due date & collection notifications',
      'utangReminders',
    ],
    [
      Icons.event,
      'Subscription reminders',
      'Notice before debit renewal',
      'subscriptionReminders',
    ],
  ];

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _requestNotificationPermission() async {
    setState(() => _requestingPermission = true);

    try {
      final granted = await NotificationService.instance.requestPermission();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Phone notifications enabled!'
                : 'Notification permission was not granted. You can enable it in your device settings.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not request notification permission.'),
        ),
      );

      debugPrint('Notification permission request failed: $e');
    } finally {
      if (mounted) {
        setState(() => _requestingPermission = false);
      }
    }
  }

  Future<void> _loadPreferences() async {
    try {
      final saved = await _service.getPreferences();

      if (!mounted) return;

      setState(() {
        _preferences.addAll(saved);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not load notification preferences.'),
        ),
      );

      debugPrint('Load notification preferences failed: $e');
    }
  }

  Future<void> _updatePreference(String key, bool value) async {
    final previousValue = _preferences[key] ?? true;

    setState(() {
      _preferences[key] = value;
      _saving.add(key);
    });

    try {
      await _service.savePreference(key, value);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _preferences[key] = previousValue;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save setting. Please try again.'),
        ),
      );

      debugPrint('Save notification preference failed: $e');
    } finally {
      if (mounted) {
        setState(() => _saving.remove(key));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Box(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _requestingPermission
                  ? null
                  : _requestNotificationPermission,
              icon: _requestingPermission
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.notifications_active),
              label: Text(
                _requestingPermission
                    ? 'Requesting Permission...'
                    : 'Enable Phone Notifications',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: C.royalPurple,
                side: const BorderSide(color: C.royalPurple),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: C.surfaceLow),
        for (int i = 0; i < items.length; i++) ...[
          SwitchListTile(
            value: _preferences[items[i][3] as String] ?? true,
            onChanged: _loading || _saving.contains(items[i][3])
                ? null
                : (value) => _updatePreference(items[i][3] as String, value),
            secondary: Dot(
              items[i][0] as IconData,
              size: 36,
              bg: C.lightLavender,
              fg: C.royalPurple,
            ),
            title: Text(
              items[i][1] as String,
              style: ts(14, w: FontWeight.w600),
            ),
            subtitle: Text(items[i][2] as String, style: ts(12, c: C.bodyText)),
          ),
          if (i < items.length - 1)
            const Divider(height: 1, color: C.surfaceLow),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(12),
            child: CircularProgressIndicator(),
          ),
      ],
    ),
  );
}

class EditProfileDialog extends StatefulWidget {
  const EditProfileDialog({super.key});

  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<EditProfileDialog> {
  final name = TextEditingController(text: data.name);
  bool error = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: C.background,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Edit Profile',
                style: ts(18, w: FontWeight.w700, c: C.deepPurple),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: C.deepPurple),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          Field(
            'Full Name',
            name,
            icon: Icons.badge,
            error: error ? 'This field is required' : null,
          ),
          const SizedBox(height: 16),
          PButton('Save', Icons.check_circle, () {
            if (name.text.trim().isEmpty) {
              setState(() => error = true);
              return;
            }

            // TODO(BACKEND): update the user's profile on the server.
            data.name = name.text.trim();
            data.update();
            Navigator.pop(context);
          }),
        ],
      ),
    ),
  );
}
