import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class ClubsScreen extends ConsumerStatefulWidget {
  const ClubsScreen({super.key});

  @override
  ConsumerState<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends ConsumerState<ClubsScreen> {
  String _search = '';

  Future<void> _toggleMembership(ClubModel club) async {
    final res = await ref.read(apiClientProvider).post('/clubs/${club.id}/membership') as Map<String, dynamic>;
    ref.invalidate(clubsProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] as String? ?? 'Updated membership')),
      );
    }
  }

  Future<void> _showCreateClubDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final deptCtrl = TextEditingController(text: 'CSE');
    final coordCtrl = TextEditingController();
    final schedCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = 'Technical';
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Create Campus Club', style: KpritTypography.heading(18)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Club Name')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Code (e.g. AI)'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department'))),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const ['Technical', 'Workshops', 'Cultural', 'Sports']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => category = v ?? 'Technical'),
                ),
                const SizedBox(height: 8),
                TextField(controller: coordCtrl, decoration: const InputDecoration(labelText: 'Coordinator Name')),
                const SizedBox(height: 8),
                TextField(controller: schedCtrl, decoration: const InputDecoration(labelText: 'Meeting Schedule')),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().length < 2 || descCtrl.text.trim().length < 10) return;
                      setDialogState(() => busy = true);
                      await ref.read(apiClientProvider).post('/clubs', body: {
                        'name': nameCtrl.text.trim(),
                        'short_code': codeCtrl.text.trim().isEmpty ? 'KPR' : codeCtrl.text.trim().toUpperCase(),
                        'description': descCtrl.text.trim(),
                        'category': category,
                        'department': deptCtrl.text.trim(),
                        'coordinator_name': coordCtrl.text.trim().isEmpty ? 'Faculty Advisor' : coordCtrl.text.trim(),
                        'meeting_schedule': schedCtrl.text.trim().isEmpty ? null : schedCtrl.text.trim(),
                      });
                      ref.invalidate(clubsProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final clubsAsync = ref.watch(clubsProvider);

    return Scaffold(
      backgroundColor: KpritColors.background,
      appBar: AppBar(title: const Text('Clubs & Activities')),
      floatingActionButton: (user?.canManageEvents ?? false)
          ? FloatingActionButton.extended(
              onPressed: _showCreateClubDialog,
              backgroundColor: KpritColors.navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add Club'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search student clubs & societies...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: clubsAsync.when(
              loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 3)),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: KpritStateCard(
                  icon: Icons.error_outline,
                  title: 'Failed to load clubs',
                  subtitle: err.toString(),
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(clubsProvider),
                  isError: true,
                ),
              ),
              data: (clubs) {
                final q = _search.trim().toLowerCase();
                final list = clubs
                    .where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || c.description.toLowerCase().contains(q))
                    .toList();
                if (list.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: KpritStateCard(
                      icon: Icons.groups_outlined,
                      title: 'No matching clubs',
                      subtitle: 'Try another keyword.',
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  itemCount: list.length,
                  itemBuilder: (ctx, idx) {
                    final club = list[idx];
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
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: KpritColors.navy,
                                      foregroundColor: Colors.white,
                                      child: Text(club.shortCode, style: KpritTypography.mono(11, color: Colors.white)),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(club.name, style: KpritTypography.heading(15)),
                                          Text(
                                            '${club.department} • ${club.memberCount} members',
                                            style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                                          ),
                                        ],
                                      ),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => _toggleMembership(club),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: club.isMember ? KpritColors.successContainer : KpritColors.royalBlue,
                                        foregroundColor: club.isMember ? KpritColors.onSuccessContainer : Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      ),
                                      child: Text(club.isMember ? 'Joined' : 'Join'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(club.description, style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant)),
                                if (club.meetingSchedule != null) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(Icons.schedule_rounded, size: 14, color: KpritColors.campusOrange),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          club.meetingSchedule!,
                                          style: KpritTypography.body(12, weight: FontWeight.w500, color: KpritColors.campusOrange),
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
        ],
      ),
    );
  }
}
