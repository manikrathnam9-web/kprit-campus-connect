import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../providers/app_providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Future<void> _markRead(String id) async {
    await ref.read(apiClientProvider).post('/notifications/$id/read');
    ref.invalidate(notificationsProvider);
  }

  Future<void> _markAllRead() async {
    await ref.read(apiClientProvider).post('/notifications/read-all');
    ref.invalidate(notificationsProvider);
  }

  Future<void> _showBroadcastSheet() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String priority = 'important';
    String? targetRole;
    bool busy = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KpritColors.surfaceCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Broadcast Campus Notification', style: KpritTypography.heading(18)),
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: priority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: const ['urgent', 'important', 'normal']
                          .map((p) => DropdownMenuItem(value: p, child: Text(p.toUpperCase())))
                          .toList(),
                      onChanged: (v) => setModalState(() => priority = v ?? 'important'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      value: targetRole,
                      decoration: const InputDecoration(labelText: 'Audience'),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All Users')),
                        DropdownMenuItem(value: 'student', child: Text('Students')),
                        DropdownMenuItem(value: 'faculty', child: Text('Faculty')),
                      ],
                      onChanged: (v) => setModalState(() => targetRole = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: bodyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Message Body')),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().length < 3 || bodyCtrl.text.trim().length < 5) return;
                        setModalState(() => busy = true);
                        final res = await ref.read(apiClientProvider).post('/notifications/broadcast', body: {
                          'title': titleCtrl.text.trim(),
                          'body': bodyCtrl.text.trim(),
                          'priority': priority,
                          'target_role': targetRole,
                          'send_push': true,
                        }) as Map<String, dynamic>;
                        ref.invalidate(notificationsProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res['message'] as String? ?? 'Notification sent')),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                child: const Text('Send Notification'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'announcement':
        return Icons.campaign_rounded;
      case 'event_reminder':
        return Icons.alarm_rounded;
      case 'registration':
        return Icons.check_circle_outline_rounded;
      case 'submission':
        return Icons.assignment_turned_in_rounded;
      default:
        return Icons.school_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final notifAsync = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: KpritColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: Text('Mark all read', style: KpritTypography.body(13, weight: FontWeight.w600, color: KpritColors.royalBlue)),
          ),
        ],
      ),
      floatingActionButton: (user?.canManageEvents ?? false)
          ? FloatingActionButton.extended(
              onPressed: _showBroadcastSheet,
              backgroundColor: KpritColors.navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Broadcast'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(notificationsProvider),
        child: notifAsync.when(
          loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 4)),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: KpritStateCard(
              icon: Icons.error_outline,
              title: 'Could not load notifications',
              subtitle: err.toString(),
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(notificationsProvider),
              isError: true,
            ),
          ),
          data: (state) {
            if (state.items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  KpritStateCard(
                    icon: Icons.notifications_none_rounded,
                    title: 'You are all caught up',
                    subtitle: 'New campus announcements, event reminders, and registration updates will appear here.',
                  ),
                ],
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: state.items.length,
              itemBuilder: (ctx, idx) {
                final item = state.items[idx];
                final unread = !item.isRead;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggeredFadeSlide(
                    index: idx,
                    child: KpritPressable(
                      onTap: unread ? () => _markRead(item.id) : null,
                      child: AnimatedContainer(
                        duration: KpritMotion.surfaceEnter,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: unread ? KpritColors.surfaceCard : KpritColors.surfaceLow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: unread
                                ? KpritColors.royalBlue.withValues(alpha: 0.4)
                                : KpritColors.outlineVariant.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: unread ? KpritColors.accentContainer : KpritColors.navyContainer,
                              foregroundColor: unread ? KpritColors.campusOrange : KpritColors.navy,
                              child: Icon(_categoryIcon(item.category), size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(item.title, style: KpritTypography.heading(14)),
                                      ),
                                      if (unread)
                                        Container(
                                          width: 9,
                                          height: 9,
                                          decoration: const BoxDecoration(
                                            color: KpritColors.orangeBright,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(item.body, style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant)),
                                  const SizedBox(height: 6),
                                  Text(
                                    formatKpritDateTime(item.createdAt),
                                    style: KpritTypography.body(11, color: KpritColors.outline),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
