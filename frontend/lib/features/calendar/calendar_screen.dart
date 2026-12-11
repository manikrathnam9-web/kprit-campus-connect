import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedMonth;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'event':
        return KpritColors.orangeBright;
      case 'placement':
        return KpritColors.royalBlue;
      case 'holiday':
        return KpritColors.success;
      case 'exam':
        return KpritColors.error;
      default:
        return KpritColors.navy;
    }
  }

  Color _typeBg(String type) {
    switch (type) {
      case 'event':
        return KpritColors.accentContainer;
      case 'placement':
        return KpritColors.royalBlueContainer;
      case 'holiday':
        return KpritColors.successContainer;
      case 'exam':
        return KpritColors.errorContainer;
      default:
        return KpritColors.navyContainer;
    }
  }

  Future<void> _showAddCalendarDialog() async {
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    String entryType = 'academic';
    DateTime pickedDate = _selectedDay ?? DateTime.now().add(const Duration(days: 2));
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add Calendar Entry', style: KpritTypography.heading(18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: entryType,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const ['academic', 'exam', 'placement', 'holiday', 'event']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) => setDialogState(() => entryType = v ?? 'academic'),
              ),
              const SizedBox(height: 10),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location')),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Date'),
                subtitle: Text(formatKpritDate(pickedDate)),
                trailing: TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: pickedDate,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (d != null) setDialogState(() => pickedDate = d);
                  },
                  child: const Text('Select'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().length < 3) return;
                      setDialogState(() => busy = true);
                      await ref.read(apiClientProvider).post('/calendar', body: {
                        'title': titleCtrl.text.trim(),
                        'entry_type': entryType,
                        'start_at': DateTime(pickedDate.year, pickedDate.month, pickedDate.day, 9, 0)
                            .toUtc()
                            .toIso8601String(),
                        'location': locCtrl.text.trim().isEmpty ? 'KPRIT Campus' : locCtrl.text.trim(),
                      });
                      ref.invalidate(calendarEntriesProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final calAsync = ref.watch(calendarEntriesProvider);
    final monthLabel = DateFormat('MMMM yyyy').format(_focusedMonth);
    final shortMonth = DateFormat('MMM yyyy').format(_focusedMonth);

    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekdayOffset = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday % 7; // Sun=0

    return Scaffold(
      backgroundColor: KpritColors.background,
      floatingActionButton: (user?.canManageEvents ?? false)
          ? FloatingActionButton(
              onPressed: _showAddCalendarDialog,
              backgroundColor: KpritColors.navy,
              foregroundColor: Colors.white,
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: KpritColors.surfaceCard,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Academic Calendar', style: KpritTypography.heading(22)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: KpritColors.navyContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      shortMonth,
                      style: KpritTypography.body(12, weight: FontWeight.w600, color: KpritColors.onNavyContainer),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: calAsync.when(
                loading: () => const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 3)),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: KpritStateCard(
                    icon: Icons.error_outline,
                    title: 'Calendar unavailable',
                    subtitle: err.toString(),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(calendarEntriesProvider),
                    isError: true,
                  ),
                ),
                data: (entries) {
                  final monthEntries = entries
                      .where((e) => e.startAt.year == _focusedMonth.year && e.startAt.month == _focusedMonth.month)
                      .toList();

                  final scheduleList = _selectedDay == null
                      ? (monthEntries.isNotEmpty ? monthEntries : entries)
                      : entries
                          .where((e) =>
                              e.startAt.year == _selectedDay!.year &&
                              e.startAt.month == _selectedDay!.month &&
                              e.startAt.day == _selectedDay!.day)
                          .toList();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(monthLabel, style: KpritTypography.heading(16)),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.chevron_left_rounded),
                                        onPressed: () => setState(() {
                                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
                                          _selectedDay = null;
                                        }),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.chevron_right_rounded),
                                        onPressed: () => setState(() {
                                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
                                          _selectedDay = null;
                                        }),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                                    .map(
                                      (d) => Expanded(
                                        child: Text(
                                          d,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: KpritColors.onSurfaceVariant),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 8),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 7,
                                  childAspectRatio: 1.05,
                                ),
                                itemCount: firstWeekdayOffset + daysInMonth,
                                itemBuilder: (context, idx) {
                                  if (idx < firstWeekdayOffset) return const SizedBox.shrink();
                                  final day = idx - firstWeekdayOffset + 1;
                                  final date = DateTime(_focusedMonth.year, _focusedMonth.month, day);
                                  final dayEntries = monthEntries.where((e) => e.startAt.day == day).toList();
                                  final isSelected = _selectedDay?.year == date.year &&
                                      _selectedDay?.month == date.month &&
                                      _selectedDay?.day == date.day;
                                  final isToday = DateUtils.isSameDay(date, DateTime.now());

                                  return GestureDetector(
                                    onTap: () => setState(() {
                                      _selectedDay = isSelected ? null : date;
                                    }),
                                    child: AnimatedContainer(
                                      duration: KpritMotion.stateChange,
                                      margin: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? KpritColors.navy
                                            : (isToday ? KpritColors.royalBlueContainer : Colors.transparent),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            '$day',
                                            style: KpritTypography.body(
                                              13,
                                              weight: (isSelected || dayEntries.isNotEmpty) ? FontWeight.w700 : FontWeight.w400,
                                              color: isSelected ? Colors.white : KpritColors.onSurface,
                                            ),
                                          ),
                                          if (dayEntries.isNotEmpty)
                                            Container(
                                              margin: const EdgeInsets.only(top: 2),
                                              width: 5,
                                              height: 5,
                                              decoration: BoxDecoration(
                                                color: isSelected ? Colors.white : _typeColor(dayEntries.first.entryType),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const Divider(height: 20),
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                alignment: WrapAlignment.center,
                                children: const [
                                  _LegendDot(label: 'Events', color: KpritColors.orangeBright),
                                  _LegendDot(label: 'Placements', color: KpritColors.royalBlue),
                                  _LegendDot(label: 'Holiday', color: KpritColors.success),
                                  _LegendDot(label: 'Exams', color: KpritColors.error),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedDay == null
                                ? 'Upcoming Schedule'
                                : 'Schedule • ${formatKpritDate(_selectedDay!)}',
                            style: KpritTypography.heading(17),
                          ),
                          if (_selectedDay != null)
                            TextButton(
                              onPressed: () => setState(() => _selectedDay = null),
                              child: const Text('Show All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (scheduleList.isEmpty)
                        const KpritStateCard(
                          icon: Icons.event_available_outlined,
                          title: 'No scheduled items on this day',
                          subtitle: 'Tap another highlighted date or clear selection to see upcoming campus dates.',
                        )
                      else
                        for (var i = 0; i < scheduleList.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: StaggeredFadeSlide(
                              index: i,
                              child: _ScheduleRowCard(
                                entry: scheduleList[i],
                                bg: _typeBg(scheduleList[i].entryType),
                                fg: _typeColor(scheduleList[i].entryType),
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: KpritTypography.body(11, weight: FontWeight.w600, color: KpritColors.onSurfaceVariant)),
      ],
    );
  }
}

class _ScheduleRowCard extends StatelessWidget {
  final CalendarEntryModel entry;
  final Color bg;
  final Color fg;

  const _ScheduleRowCard({required this.entry, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('MMM').format(entry.startAt).toUpperCase(),
                    style: KpritTypography.body(10, weight: FontWeight.w700, color: fg),
                  ),
                  Text(
                    '${entry.startAt.day}',
                    style: KpritTypography.heading(16, color: fg),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title, style: KpritTypography.heading(15)),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.isAllDay ? 'All Day' : formatKpritTime(entry.startAt)} • ${entry.location ?? 'KPRIT Campus'}',
                    style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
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
