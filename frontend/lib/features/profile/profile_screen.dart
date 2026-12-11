import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _updatePreference(NotificationPreferencesModel updated) async {
    await ref.read(apiClientProvider).put('/users/me/preferences', body: updated.toJson());
    await ref.read(authStateProvider.notifier).refreshProfile();
  }

  Future<void> _showEditProfileDialog(UserModel user) async {
    final nameCtrl = TextEditingController(text: user.fullName);
    final deptCtrl = TextEditingController(text: user.department);
    final semCtrl = TextEditingController(text: user.yearSemester ?? '');
    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final bioCtrl = TextEditingController(text: user.bio ?? '');
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Edit Profile', style: KpritTypography.heading(18)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                const SizedBox(height: 10),
                TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department')),
                const SizedBox(height: 10),
                TextField(controller: semCtrl, decoration: const InputDecoration(labelText: 'Year / Title')),
                const SizedBox(height: 10),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 10),
                TextField(controller: bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() => busy = true);
                      await ref.read(apiClientProvider).patch('/users/me', body: {
                        'full_name': nameCtrl.text.trim(),
                        'department': deptCtrl.text.trim(),
                        'year_semester': semCtrl.text.trim(),
                        'phone': phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                        'bio': bioCtrl.text.trim().isEmpty ? null : bioCtrl.text.trim(),
                      });
                      await ref.read(authStateProvider.notifier).refreshProfile();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile updated')),
                        );
                      }
                    },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSessionsModal() async {
    final raw = await ref.read(apiClientProvider).get('/auth/sessions') as List<dynamic>;
    final sessions = raw.map((e) => SessionModel.fromJson(e as Map<String, dynamic>)).toList();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: KpritColors.surfaceCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Active Sessions (${sessions.length})', style: KpritTypography.heading(18)),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await ref.read(apiClientProvider).post('/auth/logout-all');
                    ref.read(authStateProvider.notifier).forceSignedOut();
                    if (mounted) context.go('/auth');
                  },
                  child: const Text('Revoke All', style: TextStyle(color: KpritColors.error)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: sessions.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) {
                  final s = sessions[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      s.isCurrent ? Icons.verified_user_rounded : Icons.devices_rounded,
                      color: s.isCurrent ? KpritColors.success : KpritColors.navy,
                    ),
                    title: Text(s.deviceInfo),
                    subtitle: Text(
                      '${s.isCurrent ? 'Current session' : 'Active'} • ${formatKpritDateTime(s.lastUsedAt)}',
                      style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                    ),
                    trailing: s.isCurrent
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, color: KpritColors.error),
                            onPressed: () async {
                              await ref.read(apiClientProvider).delete('/auth/sessions/${s.id}');
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSessionsModal();
                            },
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Log out of KPRIT Connect?', style: KpritTypography.heading(18)),
        content: Text(
          'You can sign back in anytime using your Student ID or registered email.',
          style: KpritTypography.body(14, color: KpritColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: KpritColors.error),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await ref.read(authStateProvider.notifier).logout();
      if (mounted) context.go('/auth');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final events = ref.watch(eventsProvider).valueOrNull ?? [];
    final notices = ref.watch(announcementsProvider).valueOrNull ?? [];
    final savedEvents = events.where((e) => e.isSaved || e.isRegistered).toList();
    final savedNotices = notices.where((n) => n.isSaved).toList();

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final prefs = user.preferences;

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          decoration: const BoxDecoration(
            color: KpritColors.navy,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: KpritColors.royalBlue,
                    border: Border.all(color: KpritColors.orangeBright, width: 2.5),
                  ),
                  child: Center(
                    child: Text(
                      user.fullName[0].toUpperCase(),
                      style: KpritTypography.heading(24, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName, style: KpritTypography.heading(20, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${user.displayId}',
                        style: KpritTypography.mono(12, color: KpritColors.navyContainer),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${user.department}${user.yearSemester != null ? ' • ${user.yearSemester}' : ''}',
                        style: KpritTypography.body(12, color: KpritColors.navyContainer),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showEditProfileDialog(user),
                  icon: const Icon(Icons.edit_outlined, color: Colors.white),
                  tooltip: 'Edit Profile',
                ),
              ],
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Saved Events & Registrations
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Saved & Registered Events', style: KpritTypography.heading(17)),
                  TextButton(onPressed: () => context.go('/events'), child: const Text('Browse more')),
                ],
              ),
              if (savedEvents.isEmpty)
                const KpritStateCard(
                  icon: Icons.bookmark_border_rounded,
                  title: 'No saved or registered events',
                  subtitle: 'Bookmark or register for campus events to see your passes here.',
                )
              else
                for (final ev in savedEvents.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: KpritPressable(
                      onTap: () => context.push('/events/${ev.id}', extra: ev),
                      child: Card(
                        child: ListTile(
                          title: Text(ev.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: KpritTypography.heading(14)),
                          subtitle: Text(
                            '${formatKpritDate(ev.startAt)} • ${ev.isRegistered ? 'Pass #${ev.myPassCode ?? 'Confirmed'}' : ev.venue}',
                            style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: KpritColors.royalBlue),
                        ),
                      ),
                    ),
                  ),

              if (savedNotices.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Saved Announcements (${savedNotices.length})', style: KpritTypography.heading(17)),
                const SizedBox(height: 8),
                for (final n in savedNotices.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        onTap: () => context.go('/announcements'),
                        title: Text(n.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: KpritTypography.heading(14)),
                        subtitle: Text('${n.issuerName} • ${formatKpritDate(n.publishedAt)}', style: KpritTypography.body(12)),
                        trailing: const Icon(Icons.bookmark_rounded, color: KpritColors.campusOrange, size: 20),
                      ),
                    ),
                  ),
              ],

              const SizedBox(height: 18),

              // Notification Preferences
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Notification Preferences', style: KpritTypography.heading(16)),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Exam & Academic Alerts', style: KpritTypography.body(14, weight: FontWeight.w600)),
                        subtitle: Text('Timetables, hall tickets, and circulars', style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                        value: prefs.examAlerts,
                        activeColor: KpritColors.royalBlue,
                        onChanged: (v) => _updatePreference(prefs.copyWith(examAlerts: v)),
                      ),
                      const Divider(height: 1),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Event Reminders', style: KpritTypography.body(14, weight: FontWeight.w600)),
                        subtitle: Text('1-day and 1-hour alerts for saved events', style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                        value: prefs.eventReminders,
                        activeColor: KpritColors.royalBlue,
                        onChanged: (v) => _updatePreference(prefs.copyWith(eventReminders: v)),
                      ),
                      const Divider(height: 1),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Placement Drive Updates', style: KpritTypography.body(14, weight: FontWeight.w600)),
                        subtitle: Text('Eligibility and registration deadlines', style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                        value: prefs.placementUpdates,
                        activeColor: KpritColors.royalBlue,
                        onChanged: (v) => _updatePreference(prefs.copyWith(placementUpdates: v)),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Portal Modules & Security Settings
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.groups_outlined, color: KpritColors.navy),
                      title: const Text('Campus Clubs & Societies'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/clubs'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.assignment_outlined, color: KpritColors.navy),
                      title: Text(user.canManageEvents ? 'Review Student Submissions' : 'My Proposals & Submissions'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/submissions'),
                    ),
                    if (user.isAdmin) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings_outlined, color: KpritColors.campusOrange),
                        title: const Text('Admin Management Console'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/admin'),
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.notifications_active_outlined, color: KpritColors.navy),
                      title: const Text('Notification History'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/notifications'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.security_rounded, color: KpritColors.royalBlue),
                      title: const Text('Active Sessions & Security'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _showSessionsModal,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded, color: KpritColors.error),
                      title: const Text('Log Out', style: TextStyle(color: KpritColors.error, fontWeight: FontWeight.w600)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: KpritColors.error),
                      onTap: _confirmLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
