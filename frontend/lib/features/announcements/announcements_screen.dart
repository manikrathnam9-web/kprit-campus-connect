import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class AnnouncementsScreen extends ConsumerStatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  ConsumerState<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends ConsumerState<AnnouncementsScreen> {
  String _selectedTopic = 'All';
  String _searchQuery = '';
  final Set<String> _expandedIds = {};

  static const _topics = ['All', 'Exams', 'Placement', 'Academic', 'Holidays', 'Saved'];

  Future<void> _toggleSave(AnnouncementModel ann) async {
    final res = await ref.read(apiClientProvider).post('/announcements/${ann.id}/save') as Map<String, dynamic>;
    ref.invalidate(announcementsProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] as String? ?? 'Updated saved notices')),
      );
    }
  }

  Future<void> _moderate(AnnouncementModel ann, String status) async {
    await ref.read(apiClientProvider).post(
      '/announcements/${ann.id}/moderate',
      body: {'moderation_status': status},
    );
    ref.invalidate(announcementsProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Announcement marked as $status')),
      );
    }
  }

  Future<void> _showPublishNoticeSheet() async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final issuerCtrl = TextEditingController(text: 'Academic Dean');
    String topic = 'Academic';
    String priority = 'important';
    bool busy = false;
    String? err;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KpritColors.surfaceCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Publish Official Announcement', style: KpritTypography.heading(19)),
                const SizedBox(height: 12),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Notice Title')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: topic,
                        decoration: const InputDecoration(labelText: 'Topic'),
                        items: const ['Exams', 'Placement', 'Academic', 'Holidays', 'General']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) => setModalState(() => topic = v ?? 'Academic'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: priority,
                        decoration: const InputDecoration(labelText: 'Priority'),
                        items: const ['urgent', 'important', 'general']
                            .map((p) => DropdownMenuItem(value: p, child: Text(p.toUpperCase())))
                            .toList(),
                        onChanged: (v) => setModalState(() => priority = v ?? 'important'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: issuerCtrl, decoration: const InputDecoration(labelText: 'Issuing Authority')),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Announcement Content'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: KpritTypography.body(12, color: KpritColors.error)),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().length < 3 || contentCtrl.text.trim().length < 10) {
                            setModalState(() => err = 'Title and content (min 10 chars) are required.');
                            return;
                          }
                          setModalState(() {
                            busy = true;
                            err = null;
                          });
                          try {
                            await ref.read(apiClientProvider).post('/announcements', body: {
                              'title': titleCtrl.text.trim(),
                              'content': contentCtrl.text.trim(),
                              'topic': topic,
                              'priority': priority,
                              'issuer_name': issuerCtrl.text.trim(),
                            });
                            ref.invalidate(announcementsProvider);
                            ref.invalidate(notificationsProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setModalState(() {
                              busy = false;
                              err = e.toString();
                            });
                          }
                        },
                  child: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Publish Announcement'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final annAsync = ref.watch(announcementsProvider);
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: KpritColors.background,
      floatingActionButton: (user?.canManageEvents ?? false)
          ? FloatingActionButton.extended(
              onPressed: _showPublishNoticeSheet,
              backgroundColor: KpritColors.navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('Publish'),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: KpritColors.surfaceCard,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Announcements', style: KpritTypography.heading(24)),
                      IconButton(
                        onPressed: () => context.push('/notifications'),
                        icon: const Icon(Icons.notifications_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search exam notices, placements, circulars...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: KpritColors.surfaceLow,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _topics
                          .map(
                            (t) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: KpritCategoryChip(
                                label: t,
                                selected: _selectedTopic == t,
                                onTap: () => setState(() => _selectedTopic = t),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(announcementsProvider),
                child: annAsync.when(
                  loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 4)),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: KpritStateCard(
                      icon: Icons.error_outline,
                      title: 'Could not load announcements',
                      subtitle: err.toString(),
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(announcementsProvider),
                      isError: true,
                    ),
                  ),
                  data: (items) {
                    final q = _searchQuery.trim().toLowerCase();
                    final filtered = items.where((a) {
                      final topicOk = _selectedTopic == 'All' ||
                          (_selectedTopic == 'Saved' ? a.isSaved : a.topic == _selectedTopic);
                      final qOk = q.isEmpty ||
                          a.title.toLowerCase().contains(q) ||
                          a.content.toLowerCase().contains(q) ||
                          a.issuerName.toLowerCase().contains(q);
                      return topicOk && qOk;
                    }).toList();

                    if (filtered.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          KpritStateCard(
                            icon: Icons.campaign_outlined,
                            title: 'No notices match this filter',
                            subtitle: 'Reset topic filters or clear your search.',
                            actionLabel: 'Show All Notices',
                            onAction: () => setState(() {
                              _selectedTopic = 'All';
                              _searchQuery = '';
                            }),
                          ),
                        ],
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final ann = filtered[idx];
                        final expanded = _expandedIds.contains(ann.id);
                        final isUrgent = ann.priority == 'urgent';
                        final isImportant = ann.priority == 'important';
                        final badgeBg = isUrgent
                            ? KpritColors.errorContainer
                            : (isImportant ? KpritColors.royalBlueContainer : KpritColors.surfaceContainer);
                        final badgeFg = isUrgent
                            ? KpritColors.onErrorContainer
                            : (isImportant ? KpritColors.onRoyalBlueContainer : KpritColors.onSurfaceVariant);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: StaggeredFadeSlide(
                            index: idx,
                            child: KpritPressable(
                              onTap: () => setState(() {
                                if (expanded) {
                                  _expandedIds.remove(ann.id);
                                } else {
                                  _expandedIds.add(ann.id);
                                }
                              }),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: AnimatedSize(
                                    duration: reduce ? Duration.zero : KpritMotion.surfaceEnter,
                                    curve: KpritMotion.decelerate,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                              decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(999)),
                                              child: Text(
                                                '${ann.priority[0].toUpperCase()}${ann.priority.substring(1)}',
                                                style: KpritTypography.body(11, weight: FontWeight.w700, color: badgeFg),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                ann.issuerName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: KpritTypography.body(12, weight: FontWeight.w600, color: KpritColors.onSurfaceVariant),
                                              ),
                                            ),
                                            Text(
                                              formatKpritDate(ann.publishedAt),
                                              style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
                                            ),
                                            IconButton(
                                              visualDensity: VisualDensity.compact,
                                              icon: Icon(
                                                ann.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                                color: ann.isSaved ? KpritColors.campusOrange : KpritColors.onSurfaceVariant,
                                                size: 20,
                                              ),
                                              onPressed: () => _toggleSave(ann),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(ann.title, style: KpritTypography.heading(15)),
                                        const SizedBox(height: 6),
                                        Text(
                                          ann.content,
                                          maxLines: expanded ? 20 : 2,
                                          overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                                          style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
                                        ),
                                        if (user?.isAdmin == true) ...[
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Text(
                                                'Status: ${ann.moderationStatus}',
                                                style: KpritTypography.body(11, weight: FontWeight.w600, color: KpritColors.navy),
                                              ),
                                              const Spacer(),
                                              if (ann.moderationStatus != 'approved')
                                                TextButton(
                                                  onPressed: () => _moderate(ann, 'approved'),
                                                  child: const Text('Approve'),
                                                ),
                                              if (ann.moderationStatus != 'rejected')
                                                TextButton(
                                                  onPressed: () => _moderate(ann, 'rejected'),
                                                  child: const Text('Reject', style: TextStyle(color: KpritColors.error)),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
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
            ),
          ],
        ),
      ),
    );
  }
}
