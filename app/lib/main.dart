import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/firebase_options.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/responsive.dart';
import 'features/admin/widgets/view_as.dart';
import 'features/notifications/widgets/push_listener.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    // Placeholder firebase_options.dart — UI still runs, backend calls fail.
    // Run `flutterfire configure` to connect a real Firebase project.
    debugPrint('Firebase initialization failed: $error');
  }

  runApp(const ProviderScope(child: StrongBoxApp()));
}

class StrongBoxApp extends ConsumerWidget {
  const StrongBoxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'StrongBox Logistics',
      // On the web this sets <meta name="theme-color">: the phone's status
      // bar / browser chrome matches the light page headers instead of
      // the theme's accent blue.
      color: AppColors.scaffold,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      builder: (context, child) => ResponsiveTheme(
        child: PushListener(
          child: ViewAsBanner(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
