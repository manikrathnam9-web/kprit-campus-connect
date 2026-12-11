import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String _searchQuery = '';

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning,';
    if (h < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  Future<void> _refresh() async {
    ref.invalidate(eventsProvider);
    ref.invalidate(announcementsProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(clubsProvider);
    ref.invalidate(facultyDashboardProvider);
    ref.invalidate(adminDashboardProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final eventsAsync = ref.watch(eventsProvider);
    final announcementsAsync = ref.watch(announcementsProvider);
    final notifAsync = ref.watch(notificationsProvider);
    final clubsAsync = ref.watch(clubsProvider);
    final facultyDash = ref.watch(facultyDashboardProvider);
    final adminDash = ref.watch(adminDashboardProvider);

    final unreadCount = notifAsync.valueOrNull?.unreadCount ?? 0;
    final q = _searchQuery.trim().toLowerCase();

    return RefreshIndicator(
      onRefresh: _refresh,
      color: KpritColors.royalBlue,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
              decoration: const BoxDecoration(
                color: KpritColors.navy,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Row(
                      children: [
                        KpritPressable(
                          onTap: () => context.go('/profile'),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: KpritColors.royalBlue,
                              border: Border.all(color: KpritColors.orangeBright, width: 2),
                            ),
                            child: Center(
                              child: Text(
                                (user?.fullName.isNotEmpty == true ? user!.fullName[0] : 'K').toUpperCase(),
                                style: KpritTypography.heading(18, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    _greeting(),
                                    style: KpritTypography.body(12, color: KpritColors.navyContainer),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      (user?.role ?? 'student').toUpperCase(),
                                      style: KpritTypography.body(9, weight: FontWeight.w700, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                user?.fullName ?? 'KPRIT Member',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KpritTypography.heading(18, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        AnimatedNotificationBadge(
                          count: unreadCount,
                          onTap: () => context.push('/notifications'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: KpritTypography.body(14),
                      decoration: InputDecoration(
                        hintText: 'Search events, notices, hackathons...',
                        prefixIcon: const Icon(Icons.search_rounded, color: KpritColors.onSurfaceVariant),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => setState(() => _searchQuery = ''),
                              )
                            : null,
                        fillColor: Colors.white,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Quick Navigation 4-Tile Grid
                StaggeredFadeSlide(
                  index: 0,
                  child: Row(
                    children: [
                      _QuickTile(
                        label: 'Events',
                        icon: Icons.event_rounded,
                        bg: KpritColors.royalBlueContainer,
                        fg: KpritColors.onRoyalBlueContainer,
                        onTap: () => context.go('/events'),
                      ),
                      const SizedBox(width: 8),
                      _QuickTile(
                        label: 'Notices',
                        icon: Icons.campaign_rounded,
                        bg: KpritColors.accentContainer,
                        fg: KpritColors.onAccentContainer,
                        onTap: () => context.go('/announcements'),
                      ),
                      const SizedBox(width: 8),
                      _QuickTile(
                        label: 'Clubs',
                        icon: Icons.groups_rounded,
                        bg: KpritColors.navyContainer,
                        fg: KpritColors.onNavyContainer,
                        onTap: () => context.push('/clubs'),
                      ),
                      const SizedBox(width: 8),
                      _QuickTile(
                        label: user?.isAdmin == true
                            ? 'Admin'
                            : (user?.isFaculty == true ? 'Reviews' : 'Submit'),
                        icon: user?.isAdmin == true
                            ? Icons.admin_panel_settings_rounded
                            : Icons.assignment_turned_in_rounded,
                        bg: KpritColors.successContainer,
                        fg: KpritColors.onSuccessContainer,
                        onTap: () => context.push(user?.isAdmin == true ? '/admin' : '/submissions'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Role-Aware Animated KPI Summary Cards
                StaggeredFadeSlide(
                  index: 1,
                  child: _buildRoleStatsSection(
                    context,
                    user,
                    eventsAsync.valueOrNull ?? [],
                    clubsAsync.valueOrNull ?? [],
                    unreadCount,
                    facultyDash.valueOrNull ?? {},
                    adminDash.valueOrNull ?? {},
                  ),
                ),

                const SizedBox(height: 22),

                // Featured Campus Activity
                if (eventsAsync.isLoading)
                  const ShimmerCardList(count: 2)
                else if (eventsAsync.hasError)
                  KpritStateCard(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load campus updates',
                    subtitle: eventsAsync.error.toString(),
                    actionLabel: 'Retry',
                    onAction: _refresh,
                    isError: true,
                  )
                else ...[
                  _buildFeedContent(
                    context,
                    eventsAsync.valueOrNull ?? [],
                    announcementsAsync.valueOrNull ?? [],
                    q,
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleStatsSection(
    BuildContext context,
    UserModel? user,
    List<EventModel> events,
    List<ClubModel> clubs,
    int unreadCount,
    Map<String, dynamic> facultyStats,
    Map<String, dynamic> adminStats,
  ) {
    if (user?.isAdmin == true) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Admin Control Overview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.heading(16),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/admin'),
                child: const Text('Open Console'),
              ),
            ],
          ),
          Row(
            children: [
              _StatCard(
                label: 'Total Users',
                value: adminStats['total_users'] as int? ?? 0,
                icon: Icons.people_outline,
                color: KpritColors.navy,
              ),
              const SizedBox(width: 8),
              _StatCard(
                label: 'Events',
                value: adminStats['total_events'] as int? ?? events.length,
                icon: Icons.event_available_outlined,
                color: KpritColors.royalBlue,
              ),
              const SizedBox(width: 8),
              _StatCard(
                label: 'Pending Items',
                value: (adminStats['pending_submissions'] as int? ?? 0) +
                    (adminStats['pending_announcements'] as int? ?? 0),
                icon: Icons.pending_actions_outlined,
                color: KpritColors.campusOrange,
              ),
            ],
          ),
        ],
      );
    }

    if (user?.isFaculty == true) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Faculty Engagement Studio',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.heading(16),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/submissions'),
                child: const Text('Review Queue'),
              ),
            ],
          ),
          Row(
            children: [
              _StatCard(
                label: 'My Events',
                value: facultyStats['my_events_count'] as int? ?? 0,
                icon: Icons.event_note_outlined,
                color: KpritColors.navy,
              ),
              const SizedBox(width: 8),
              _StatCard(
                label: 'Registrations',
                value: facultyStats['total_event_registrations'] as int? ?? 0,
                icon: Icons.how_to_reg_outlined,
                color: KpritColors.success,
              ),
              const SizedBox(width: 8),
              _StatCard(
                label: 'Pending Review',
                value: facultyStats['pending_submissions_count'] as int? ?? 0,
                icon: Icons.rate_review_outlined,
                color: KpritColors.campusOrange,
              ),
            ],
          ),
        ],
      );
    }

    final registeredCount = events.where((e) => e.isRegistered).length;
    final savedCount = events.where((e) => e.isSaved).length;
    final joinedClubs = clubs.where((c) => c.isMember).length;

    return Row(
      children: [
        _StatCard(label: 'Registered', value: registeredCount, icon: Icons.confirmation_num_outlined, color: KpritColors.success),
        const SizedBox(width: 8),
        _StatCard(label: 'Saved', value: savedCount, icon: Icons.bookmark_outline, color: KpritColors.campusOrange),
        const SizedBox(width: 8),
        _StatCard(label: 'My Clubs', value: joinedClubs, icon: Icons.groups_outlined, color: KpritColors.royalBlue),
      ],
    );
  }

  Widget _buildFeedContent(
    BuildContext context,
    List<EventModel> events,
    List<AnnouncementModel> announcements,
    String q,
  ) {
    final filteredEvents = events.where((e) {
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.venue.toLowerCase().contains(q) ||
          e.organizerName.toLowerCase().contains(q);
    }).toList();

    final filteredNotices = announcements.where((a) {
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.content.toLowerCase().contains(q) ||
          a.topic.toLowerCase().contains(q) ||
          a.issuerName.toLowerCase().contains(q);
    }).toList();

    if (q.isNotEmpty && filteredEvents.isEmpty && filteredNotices.isEmpty) {
      return KpritStateCard(
        icon: Icons.search_off_rounded,
        title: 'No campus updates found',
        subtitle: 'No events or notices matched "$q". Try another keyword.',
        actionLabel: 'Clear Search',
        onAction: () => setState(() => _searchQuery = ''),
      );
    }

    final featured = filteredEvents.where((e) => e.isFeatured).firstOrNull ?? filteredEvents.firstOrNull;
    final upcoming = filteredEvents.where((e) => e.id != featured?.id).take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (featured != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Featured Activity',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.heading(17),
                ),
              ),
              TextButton(onPressed: () => context.go('/events'), child: const Text('See all')),
            ],
          ),
          const SizedBox(height: 6),
          StaggeredFadeSlide(
            index: 2,
            child: KpritPressable(
              onTap: () => context.push('/events/${featured.id}', extra: featured),
              child: Hero(
                tag: 'event_banner_${featured.id}',
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    height: 176,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF0A1B35), KpritColors.navy, Color(0xFF1E40AF)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: KpritColors.navy.withValues(alpha: 0.16),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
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
                                featured.category,
                                style: KpritTypography.body(11, weight: FontWeight.w600, color: Colors.white),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                formatKpritDate(featured.startAt),
                                style: KpritTypography.body(11, weight: FontWeight.w600, color: KpritColors.navy),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              featured.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: KpritTypography.heading(19, color: Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${featured.venue} • ${featured.registeredCount}/${featured.maxSeats} registered',
                              style: KpritTypography.body(12, color: KpritColors.navyContainer),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],

        if (upcoming.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Upcoming Events',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.heading(17),
                ),
              ),
              TextButton(onPressed: () => context.go('/events'), child: const Text('View all')),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < upcoming.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StaggeredFadeSlide(
                index: i + 3,
                child: KpritPressable(
                  onTap: () => context.push('/events/${upcoming[i].id}', extra: upcoming[i]),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: KpritColors.royalBlueContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${upcoming[i].startAt.day}',
                                  style: KpritTypography.heading(18, color: KpritColors.navy),
                                ),
                                Text(
                                  formatKpritDate(upcoming[i].startAt).split(' ')[1].toUpperCase(),
                                  style: KpritTypography.body(10, weight: FontWeight.w700, color: KpritColors.royalBlue),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: KpritColors.surfaceLow,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        upcoming[i].category,
                                        style: KpritTypography.body(11, weight: FontWeight.w600, color: KpritColors.navy),
                                      ),
                                    ),
                                    Text(
                                      upcoming[i].isRegistered ? 'Registered' : 'Open',
                                      style: KpritTypography.body(
                                        11,
                                        weight: FontWeight.w700,
                                        color: upcoming[i].isRegistered ? KpritColors.success : KpritColors.royalBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  upcoming[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KpritTypography.heading(15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatKpritDateTime(upcoming[i].startAt)} • ${upcoming[i].venue}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
        ],

        if (filteredNotices.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Latest Announcements',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.heading(17),
                ),
              ),
              TextButton(onPressed: () => context.go('/announcements'), child: const Text('All notices')),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < filteredNotices.take(3).length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StaggeredFadeSlide(
                index: i + 5,
                child: _CompactNoticeCard(notice: filteredNotices[i]),
              ),
            ),
        ],
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _QuickTile({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: KpritPressable(
        onTap: onTap,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: fg, size: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KpritTypography.body(12, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 6),
              AnimatedStatCounter(
                value: value,
                style: KpritTypography.heading(20, weight: FontWeight.w700, color: color),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactNoticeCard extends StatelessWidget {
  final AnnouncementModel notice;
  const _CompactNoticeCard({required this.notice});

  @override
  Widget build(BuildContext context) {
    final isUrgent = notice.priority == 'urgent';
    final isImportant = notice.priority == 'important';
    final badgeBg = isUrgent
        ? KpritColors.errorContainer
        : (isImportant ? KpritColors.royalBlueContainer : KpritColors.surfaceContainer);
    final badgeFg = isUrgent
        ? KpritColors.onErrorContainer
        : (isImportant ? KpritColors.onRoyalBlueContainer : KpritColors.onSurfaceVariant);

    return KpritPressable(
      onTap: () => context.go('/announcements'),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        '${notice.priority[0].toUpperCase()}${notice.priority.substring(1)} • ${notice.topic}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KpritTypography.body(11, weight: FontWeight.w600, color: badgeFg),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatKpritDate(notice.publishedAt),
                    style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(notice.title, style: KpritTypography.heading(15)),
              const SizedBox(height: 4),
              Text(
                notice.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
