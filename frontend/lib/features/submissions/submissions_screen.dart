import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class SubmissionsScreen extends ConsumerStatefulWidget {
  const SubmissionsScreen({super.key});

  @override
  ConsumerState<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends ConsumerState<SubmissionsScreen> {
  Future<void> _showCreateSubmissionModal() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    String type = 'event_proposal';
    String category = 'Technical';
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
                Text('New Campus Submission', style: KpritTypography.heading(19)),
                const SizedBox(height: 12),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Proposal / Achievement Title')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: type,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'event_proposal', child: Text('Event Proposal')),
                          DropdownMenuItem(value: 'club_activity', child: Text('Club Activity')),
                          DropdownMenuItem(value: 'achievement', child: Text('Achievement')),
                          DropdownMenuItem(value: 'notice_request', child: Text('Notice Request')),
                        ],
                        onChanged: (v) => setModalState(() => type = v ?? 'event_proposal'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: category,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: const ['Technical', 'Workshops', 'Cultural', 'Sports']
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) => setModalState(() => category = v ?? 'Technical'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: venueCtrl, decoration: const InputDecoration(labelText: 'Proposed Venue (optional)')),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Details & Justification')),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: KpritTypography.body(12, color: KpritColors.error)),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().length < 3 || descCtrl.text.trim().length < 10) {
                            setModalState(() => err = 'Title and details (min 10 chars) are required.');
                            return;
                          }
                          setModalState(() => busy = true);
                          try {
                            await ref.read(apiClientProvider).post('/submissions', body: {
                              'title': titleCtrl.text.trim(),
                              'submission_type': type,
                              'category': category,
                              'description': descCtrl.text.trim(),
                              'proposed_venue': venueCtrl.text.trim().isEmpty ? null : venueCtrl.text.trim(),
                            });
                            ref.invalidate(submissionsProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setModalState(() {
                              busy = false;
                              err = e.toString();
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                  child: const Text('Submit for Faculty Approval'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _reviewSubmission(SubmissionModel sub, String status) async {
    final commentCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${status == 'approved' ? 'Approve' : 'Reject'} Submission'),
        content: TextField(
          controller: commentCtrl,
          decoration: const InputDecoration(labelText: 'Review Comment (optional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: status == 'approved' ? KpritColors.success : KpritColors.error,
            ),
            child: Text(status == 'approved' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await ref.read(apiClientProvider).post(
      '/submissions/${sub.id}/review',
      body: {
        'status': status,
        'review_comment': commentCtrl.text.trim().isEmpty ? null : commentCtrl.text.trim(),
      },
    );
    ref.invalidate(submissionsProvider);
    ref.invalidate(facultyDashboardProvider);
    ref.invalidate(adminDashboardProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final subAsync = ref.watch(submissionsProvider);

    return Scaffold(
      backgroundColor: KpritColors.background,
      appBar: AppBar(
        title: Text((user?.canManageEvents ?? false) ? 'Submissions Review Queue' : 'My Submissions'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateSubmissionModal,
        backgroundColor: KpritColors.campusOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.upload_file_rounded),
        label: const Text('New Proposal'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(submissionsProvider),
        child: subAsync.when(
          loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 3)),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: KpritStateCard(
              icon: Icons.error_outline,
              title: 'Failed to load submissions',
              subtitle: err.toString(),
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(submissionsProvider),
              isError: true,
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  KpritStateCard(
                    icon: Icons.assignment_outlined,
                    title: 'No submissions yet',
                    subtitle: 'Submit an event proposal, club activity, or student achievement for review.',
                    actionLabel: 'Create Submission',
                    onAction: _showCreateSubmissionModal,
                  ),
                ],
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
              itemCount: list.length,
              itemBuilder: (ctx, idx) {
                final sub = list[idx];
                final badgeBg = sub.status == 'approved'
                    ? KpritColors.successContainer
                    : (sub.status == 'rejected' ? KpritColors.errorContainer : KpritColors.warningContainer);
                final badgeFg = sub.status == 'approved'
                    ? KpritColors.onSuccessContainer
                    : (sub.status == 'rejected' ? KpritColors.onErrorContainer : KpritColors.onWarningContainer);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StaggeredFadeSlide(
                    index: idx,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(999)),
                                  child: Text(
                                    sub.status.toUpperCase(),
                                    style: KpritTypography.body(11, weight: FontWeight.w700, color: badgeFg),
                                  ),
                                ),
                                Text(
                                  sub.submissionType.replaceAll('_', ' '),
                                  style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(sub.title, style: KpritTypography.heading(15)),
                            if (sub.studentName != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'By ${sub.studentName} (${sub.studentRollNo ?? ''})',
                                  style: KpritTypography.mono(11, color: KpritColors.royalBlue),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(sub.description, style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant)),
                            if (sub.reviewComment != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: KpritColors.surfaceLow,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Reviewer Note: ${sub.reviewComment}',
                                  style: KpritTypography.body(12, weight: FontWeight.w500),
                                ),
                              ),
                            ],
                            if ((user?.canManageEvents ?? false) && sub.status == 'pending') ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _reviewSubmission(sub, 'rejected'),
                                      child: const Text('Reject', style: TextStyle(color: KpritColors.error)),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => _reviewSubmission(sub, 'approved'),
                                      style: ElevatedButton.styleFrom(backgroundColor: KpritColors.success),
                                      child: const Text('Approve'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
