import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/app_router.dart';
import 'core/theme/kprit_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: KpritCampusConnectApp()));
}

class KpritCampusConnectApp extends ConsumerWidget {
  final bool allowRuntimeFonts;
  const KpritCampusConnectApp({super.key, this.allowRuntimeFonts = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'KPRIT Campus Connect',
      debugShowCheckedModeBanner: false,
      theme: KpritTheme.light(allowRuntimeFonts: allowRuntimeFonts),
      routerConfig: router,
    );
  }
}
