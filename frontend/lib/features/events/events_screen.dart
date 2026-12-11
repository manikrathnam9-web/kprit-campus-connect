import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  String _selectedCategory = 'All';
  String _searchQuery = '';

  static const _categories = ['All', 'Technical', 'Hackathons', 'Workshops', 'Cultural', 'Sports', 'Saved'];

  Future<void> _toggleBookmark(EventModel ev) async {
    try {
      final res = await ref.read(apiClientProvider).post('/events/${ev.id}/save') as Map<String, dynamic>;
      ref.invalidate(eventsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] as String? ?? 'Updated saved events')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showCreateEventSheet() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final orgCtrl = TextEditingController();
    final seatsCtrl = TextEditingController(text: '150');
    String category = 'Workshops';
    DateTime startAt = DateTime.now().add(const Duration(days: 5, hours: 10));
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
                Text('Create Campus Event', style: KpritTypography.heading(19)),
                const SizedBox(height: 14),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Event Title')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const ['Technical', 'Hackathons', 'Workshops', 'Cultural', 'Sports']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setModalState(() => category = v ?? 'Workshops'),
                ),
                const SizedBox(height: 10),
                TextField(controller: venueCtrl, decoration: const InputDecoration(labelText: 'Venue')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(controller: orgCtrl, decoration: const InputDecoration(labelText: 'Organizer / Club')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: seatsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Seats'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Start Date & Time'),
                  subtitle: Text(formatKpritDateTime(startAt)),
                  trailing: TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: startAt,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setModalState(() {
                          startAt = DateTime(picked.year, picked.month, picked.day, 10, 0);
                        });
                      }
                    },
                    child: const Text('Change'),
                  ),
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Event Description'),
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
                          if (titleCtrl.text.trim().length < 3 || descCtrl.text.trim().length < 10) {
                            setModalState(() => err = 'Enter a valid title and description (min 10 chars).');
                            return;
                          }
                          setModalState(() {
                            busy = true;
                            err = null;
                          });
                          try {
                            await ref.read(apiClientProvider).post('/events', body: {
                              'title': titleCtrl.text.trim(),
                              'description': descCtrl.text.trim(),
                              'category': category,
                              'venue': venueCtrl.text.trim().isEmpty ? 'Main Auditorium' : venueCtrl.text.trim(),
                              'organizer_name': orgCtrl.text.trim().isEmpty ? 'KPRIT Faculty' : orgCtrl.text.trim(),
                              'start_at': startAt.toUtc().toIso8601String(),
                              'end_at': startAt.add(const Duration(hours: 3)).toUtc().toIso8601String(),
                              'max_seats': int.tryParse(seatsCtrl.text) ?? 150,
                            });
                            ref.invalidate(eventsProvider);
                            ref.invalidate(calendarEntriesProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Event published and synced to calendar!')),
                              );
                            }
                          } catch (e) {
                            setModalState(() {
                              busy = false;
                              err = e.toString();
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                  child: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Publish Event'),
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
    final eventsAsync = ref.watch(eventsProvider);

    return Scaffold(
      backgroundColor: KpritColors.background,
      floatingActionButton: (user?.canManageEvents ?? false)
          ? FloatingActionButton.extended(
              onPressed: _showCreateEventSheet,
              backgroundColor: KpritColors.campusOrange,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Event'),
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
                      Text('Campus Events', style: KpritTypography.heading(24)),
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
                      hintText: 'Search workshops, hackathons, venues...',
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
                      children: _categories
                          .map(
                            (cat) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: KpritCategoryChip(
                                label: cat,
                                selected: _selectedCategory == cat,
                                onTap: () => setState(() => _selectedCategory = cat),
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
                onRefresh: () async => ref.invalidate(eventsProvider),
                child: eventsAsync.when(
                  loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 4)),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: KpritStateCard(
                      icon: Icons.error_outline,
                      title: 'Failed to load events',
                      subtitle: err.toString(),
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(eventsProvider),
                      isError: true,
                    ),
                  ),
                  data: (events) {
                    final q = _searchQuery.trim().toLowerCase();
                    final filtered = events.where((ev) {
                      final catOk = _selectedCategory == 'All' ||
                          (_selectedCategory == 'Saved' ? ev.isSaved : ev.category == _selectedCategory);
                      final searchOk = q.isEmpty ||
                          ev.title.toLowerCase().contains(q) ||
                          ev.venue.toLowerCase().contains(q) ||
                          ev.organizerName.toLowerCase().contains(q);
                      return catOk && searchOk;
                    }).toList();

                    if (filtered.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          KpritStateCard(
                            icon: Icons.event_busy_rounded,
                            title: 'No events match this filter',
                            subtitle: 'Try selecting All or searching a different keyword.',
                            actionLabel: 'Reset Filters',
                            onAction: () => setState(() {
                              _selectedCategory = 'All';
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
                        final ev = filtered[idx];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: StaggeredFadeSlide(
                            index: idx,
                            child: _EventFeedCard(
                              event: ev,
                              onTap: () => context.push('/events/${ev.id}', extra: ev),
                              onBookmark: () => _toggleBookmark(ev),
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

class _EventFeedCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;
  final VoidCallback onBookmark;

  const _EventFeedCard({
    required this.event,
    required this.onTap,
    required this.onBookmark,
  });

  @override
  Widget build(BuildContext context) {
    return KpritPressable(
      onTap: onTap,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'event_banner_${event.id}',
              child: Material(
                color: Colors.transparent,
                child: Container(
                  height: 118,
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: event.category == 'Hackathons'
                          ? [KpritColors.navy, const Color(0xFF1E3A8A)]
                          : (event.category == 'Cultural'
                              ? [const Color(0xFF7C2D12), KpritColors.campusOrange]
                              : [KpritColors.navy, KpritColors.royalBlue]),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: KpritColors.campusOrange,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              event.category,
                              style: KpritTypography.body(11, weight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                          InkWell(
                            onTap: onBookmark,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                event.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                size: 18,
                                color: event.isSaved ? KpritColors.campusOrange : KpritColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KpritTypography.heading(16, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        event.organizerName,
                        style: KpritTypography.body(12, weight: FontWeight.w600, color: KpritColors.onSurfaceVariant),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: event.isRegistered ? KpritColors.successContainer : KpritColors.royalBlueContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          event.isRegistered ? 'Registered' : event.status.replaceAll('_', ' ').toUpperCase(),
                          style: KpritTypography.body(
                            11,
                            weight: FontWeight.w600,
                            color: event.isRegistered ? KpritColors.onSuccessContainer : KpritColors.onRoyalBlueContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 15, color: KpritColors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Text(formatKpritDateTime(event.startAt), style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 15, color: KpritColors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          event.venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                        ),
                      ),
                      Text(
                        event.isRegistered ? 'View Pass' : 'View Details',
                        style: KpritTypography.body(12, weight: FontWeight.w700, color: KpritColors.royalBlue),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
