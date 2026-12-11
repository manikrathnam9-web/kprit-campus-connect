import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class EventDetailsScreen extends ConsumerStatefulWidget {
  final String eventId;
  final EventModel? initialEvent;

  const EventDetailsScreen({super.key, required this.eventId, this.initialEvent});

  @override
  ConsumerState<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends ConsumerState<EventDetailsScreen> {
  EventModel? _event;
  bool _loading = true;
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    _event = widget.initialEvent;
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await ref.read(apiClientProvider).get('/events/${widget.eventId}') as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _event = EventModel.fromJson(raw);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleSave() async {
    if (_event == null) return;
    final res = await ref.read(apiClientProvider).post('/events/${_event!.id}/save') as Map<String, dynamic>;
    ref.invalidate(eventsProvider);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] as String? ?? 'Updated bookmark')),
      );
    }
  }

  Future<void> _confirmAndRegister() async {
    final user = ref.read(authStateProvider).user;
    final ev = _event;
    if (ev == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Confirm Registration', style: KpritTypography.heading(18)),
        content: Text(
          'Register ${user?.fullName ?? 'Student'} (${user?.displayId ?? ''}) for ${ev.title}? A confirmation pass will be added to your profile.',
          style: KpritTypography.body(14, color: KpritColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _actionBusy = true);
    try {
      await ref.read(apiClientProvider).post('/events/${ev.id}/register');
      ref.invalidate(eventsProvider);
      ref.invalidate(notificationsProvider);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Successfully registered for ${ev.title}')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _cancelRegistration() async {
    if (_event == null) return;
    setState(() => _actionBusy = true);
    try {
      await ref.read(apiClientProvider).delete('/events/${_event!.id}/register');
      ref.invalidate(eventsProvider);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event registration cancelled.')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _showAttendeesSheet() async {
    if (_event == null) return;
    final list = await ref.read(apiClientProvider).get('/events/${_event!.id}/registrations') as List<dynamic>;
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: KpritColors.surfaceCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Registered Students (${list.length})', style: KpritTypography.heading(18)),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const Text('No registrations yet.')
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (_, i) {
                    final row = list[i] as Map<String, dynamic>;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: KpritColors.royalBlueContainer,
                        child: Text((row['user_name'] as String? ?? 'S')[0]),
                      ),
                      title: Text(row['user_name'] as String? ?? 'Student'),
                      subtitle: Text('ID: ${row['student_id'] ?? 'N/A'}', style: KpritTypography.mono(12)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: KpritColors.successContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(row['pass_code'] as String? ?? '', style: KpritTypography.mono(11)),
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final ev = _event;

    return Scaffold(
      backgroundColor: KpritColors.background,
      appBar: AppBar(
        title: const Text('Event Details'),
        actions: [
          if (ev != null) ...[
            IconButton(
              icon: Icon(
                ev.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: ev.isSaved ? KpritColors.campusOrange : KpritColors.navy,
              ),
              onPressed: _toggleSave,
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '${ev.title} • ${formatKpritDateTime(ev.startAt)} @ ${ev.venue}'));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Event summary copied to clipboard')),
                );
              },
            ),
          ],
        ],
      ),
      body: ev == null && _loading
          ? const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 3))
          : ev == null
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: KpritStateCard(
                    icon: Icons.event_busy,
                    title: 'Event not found',
                    subtitle: 'This event may have been removed.',
                    isError: true,
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Hero(
                        tag: 'event_banner_${ev.id}',
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            height: 196,
                            padding: const EdgeInsets.all(20),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF0A1B35), KpritColors.navy, KpritColors.royalBlue],
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: KpritColors.campusOrange,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    ev.category,
                                    style: KpritTypography.body(12, weight: FontWeight.w600, color: Colors.white),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(ev.title, style: KpritTypography.heading(22, color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: ev.isRegistered ? KpritColors.successContainer : KpritColors.royalBlueContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    ev.isRegistered ? 'Registered' : 'Registration Open',
                                    style: KpritTypography.body(
                                      12,
                                      weight: FontWeight.w600,
                                      color: ev.isRegistered ? KpritColors.onSuccessContainer : KpritColors.onRoyalBlueContainer,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${ev.registeredCount} / ${ev.maxSeats} seats filled',
                                  style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            if (ev.isRegistered && ev.myPassCode != null) ...[
                              Card(
                                color: KpritColors.successContainer,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.qr_code_2_rounded, size: 36, color: KpritColors.onSuccessContainer),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Confirmed Event Pass',
                                              style: KpritTypography.heading(14, color: KpritColors.onSuccessContainer),
                                            ),
                                            Text(
                                              'Pass Code: #${ev.myPassCode}',
                                              style: KpritTypography.mono(15, color: KpritColors.onSuccessContainer),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: KpritColors.navyContainer,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Icon(Icons.calendar_today_outlined, size: 18, color: KpritColors.onNavyContainer),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(formatKpritDate(ev.startAt), style: KpritTypography.body(13, weight: FontWeight.w600)),
                                              Text(
                                                '${formatKpritTime(ev.startAt)} – ${formatKpritTime(ev.endAt)}',
                                                style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 22),
                                    Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: KpritColors.accentContainer,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Icon(Icons.location_on_outlined, size: 18, color: KpritColors.onAccentContainer),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(ev.venue, style: KpritTypography.body(13, weight: FontWeight.w600)),
                                              Text('KPRIT Campus, Ghatkesar', style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('About This Event', style: KpritTypography.heading(16)),
                                    const SizedBox(height: 8),
                                    Text(ev.description, style: KpritTypography.body(14, color: KpritColors.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: KpritColors.navy,
                                      foregroundColor: Colors.white,
                                      child: Text(ev.organizerName.substring(0, 2).toUpperCase()),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(ev.organizerName, style: KpritTypography.body(13, weight: FontWeight.w600)),
                                          if (ev.coordinatorInfo != null)
                                            Text(ev.coordinatorInfo!, style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant)),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: KpritColors.surfaceContainer,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text('Verified', style: KpritTypography.body(11, weight: FontWeight.w600)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (ev.isRegistered)
                              OutlinedButton.icon(
                                onPressed: _actionBusy ? null : _cancelRegistration,
                                icon: const Icon(Icons.cancel_outlined, color: KpritColors.error),
                                label: const Text('Cancel Registration', style: TextStyle(color: KpritColors.error)),
                              )
                            else
                              KpritPressable(
                                onTap: _actionBusy ? null : _confirmAndRegister,
                                child: ElevatedButton.icon(
                                  onPressed: _actionBusy ? null : _confirmAndRegister,
                                  icon: const Icon(Icons.how_to_reg_rounded),
                                  label: Text(_actionBusy ? 'Registering...' : 'Register Now'),
                                  style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                                ),
                              ),
                            if (user?.canManageEvents ?? false) ...[
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _showAttendeesSheet,
                                icon: const Icon(Icons.people_alt_outlined),
                                label: Text('View Registered Students (${ev.registeredCount})'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
