import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

class AdminConsoleScreen extends ConsumerStatefulWidget {
  const AdminConsoleScreen({super.key});

  @override
  ConsumerState<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends ConsumerState<AdminConsoleScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  List<UserModel> _users = [];
  List<Map<String, dynamic>> _roster = [];
  List<AuditLogModel> _auditLogs = [];
  List<Map<String, dynamic>> _settings = [];
  Map<String, dynamic> _integrations = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait<dynamic>([
        api.get('/admin/users'),
        api.get('/admin/roster'),
        api.get('/admin/audit-logs'),
        api.get('/admin/settings'),
        api.get('/admin/integrations-status'),
      ]);
      if (!mounted) return;
      setState(() {
        _users = (results[0] as List<dynamic>).map((e) => UserModel.fromJson(e as Map<String, dynamic>)).toList();
        _roster = (results[1] as List<dynamic>).cast<Map<String, dynamic>>();
        _auditLogs = (results[2] as List<dynamic>).map((e) => AuditLogModel.fromJson(e as Map<String, dynamic>)).toList();
        _settings = (results[3] as List<dynamic>).cast<Map<String, dynamic>>();
        _integrations = results[4] as Map<String, dynamic>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _updateRole(UserModel u, String newRole) async {
    await ref.read(apiClientProvider).patch('/admin/users/${u.id}/role', body: {'role': newRole});
    await _loadAll();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated ${u.fullName} role to $newRole')),
      );
    }
  }

  Future<void> _showAddRosterDialog() async {
    final sidCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final deptCtrl = TextEditingController(text: 'CSE');
    final yearCtrl = TextEditingController(text: '2025');
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Add Authorized Student ID', style: KpritTypography.heading(17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: sidCtrl, decoration: const InputDecoration(labelText: 'Student ID (e.g. 25K91A0510)')),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Student Full Name')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Dept'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: yearCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Year'))),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (sidCtrl.text.trim().length < 6 || nameCtrl.text.trim().length < 2) return;
                      setDialogState(() => busy = true);
                      await ref.read(apiClientProvider).post('/admin/roster', body: {
                        'student_id': sidCtrl.text.trim().toUpperCase(),
                        'full_name': nameCtrl.text.trim(),
                        'department': deptCtrl.text.trim(),
                        'admission_year': int.tryParse(yearCtrl.text) ?? 2025,
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                    },
              child: const Text('Enroll ID'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateStaffDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final empCtrl = TextEditingController();
    final deptCtrl = TextEditingController(text: 'CSE');
    final passCtrl = TextEditingController();
    String role = 'faculty';
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Provision Faculty / Admin', style: KpritTypography.heading(17)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email (@kprit.ac.in)')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: empCtrl, decoration: const InputDecoration(labelText: 'Employee ID'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: role,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(value: 'faculty', child: Text('Faculty')),
                          DropdownMenuItem(value: 'admin', child: Text('Admin')),
                        ],
                        onChanged: (v) => setDialogState(() => role = v ?? 'faculty'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department')),
                const SizedBox(height: 8),
                TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Initial Password')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (passCtrl.text.length < 8) return;
                      setDialogState(() => busy = true);
                      await ref.read(apiClientProvider).post('/admin/users/staff', body: {
                        'full_name': nameCtrl.text.trim(),
                        'email': emailCtrl.text.trim(),
                        'employee_id': empCtrl.text.trim().toUpperCase(),
                        'department': deptCtrl.text.trim(),
                        'role': role,
                        'password': passCtrl.text,
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                    },
              child: const Text('Create Account'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KpritColors.background,
      appBar: AppBar(
        title: const Text('Admin Management Console'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadAll),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: KpritColors.navy,
          indicatorColor: KpritColors.campusOrange,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Users & Roles'),
            Tab(text: 'ID Roster'),
            Tab(text: 'Audit Logs'),
            Tab(text: 'System & Integrations'),
          ],
        ),
      ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: ShimmerCardList(count: 4))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: KpritStateCard(
                    icon: Icons.lock_outline,
                    title: 'Admin Console Unavailable',
                    subtitle: _error!,
                    actionLabel: 'Retry',
                    onAction: _loadAll,
                    isError: true,
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Users & Roles
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        ElevatedButton.icon(
                          onPressed: _showCreateStaffDialog,
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: const Text('Provision Faculty or Admin Account'),
                        ),
                        const SizedBox(height: 12),
                        for (final u in _users)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                title: Text(u.fullName, style: KpritTypography.heading(14)),
                                subtitle: Text(
                                  '${u.email} • ${u.displayId}\nRole: ${u.role.toUpperCase()}',
                                  style: KpritTypography.body(12, color: KpritColors.onSurfaceVariant),
                                ),
                                isThreeLine: true,
                                trailing: PopupMenuButton<String>(
                                  onSelected: (role) => _updateRole(u, role),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'student', child: Text('Set Role: Student')),
                                    PopupMenuItem(value: 'faculty', child: Text('Set Role: Faculty')),
                                    PopupMenuItem(value: 'admin', child: Text('Set Role: Admin')),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Tab 2: Student ID Roster
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        ElevatedButton.icon(
                          onPressed: _showAddRosterDialog,
                          style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                          icon: const Icon(Icons.badge_outlined),
                          label: const Text('Add Authorized Student ID'),
                        ),
                        const SizedBox(height: 12),
                        for (final r in _roster)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                title: Text('${r['student_id']} • ${r['full_name']}', style: KpritTypography.mono(13)),
                                subtitle: Text('${r['department']} • Batch ${r['admission_year']}'),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (r['is_demo'] == true)
                                        ? KpritColors.warningContainer
                                        : KpritColors.successContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    (r['is_demo'] == true) ? 'DEMO' : 'OFFICIAL',
                                    style: KpritTypography.body(10, weight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Tab 3: Audit Logs
                    ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _auditLogs.length,
                      itemBuilder: (ctx, i) {
                        final log = _auditLogs[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: ListTile(
                              leading: Icon(
                                log.status == 'success' ? Icons.check_circle_outline : Icons.shield_outlined,
                                color: log.status == 'success' ? KpritColors.success : KpritColors.error,
                              ),
                              title: Text(log.action, style: KpritTypography.mono(12)),
                              subtitle: Text(
                                '${log.actorEmail ?? 'system'} (${log.actorRole ?? '-'}) • ${formatKpritDateTime(log.createdAt)}',
                                style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    // Tab 4: System Settings & External Integrations Status
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text('External Integrations Status', style: KpritTypography.heading(16)),
                        const SizedBox(height: 8),
                        for (final entry in _integrations.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                title: Text(entry.key.toUpperCase(), style: KpritTypography.heading(14)),
                                subtitle: Text(entry.value.toString(), style: KpritTypography.body(12)),
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        Text('System Settings', style: KpritTypography.heading(16)),
                        const SizedBox(height: 8),
                        for (final s in _settings)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                title: Text(s['key'] as String, style: KpritTypography.mono(12)),
                                subtitle: Text(s['description'] as String? ?? ''),
                                trailing: Text(
                                  s['value'] as String,
                                  style: KpritTypography.body(12, weight: FontWeight.w700, color: KpritColors.royalBlue),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
    );
  }
}
