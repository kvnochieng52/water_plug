import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/env.dart';
import 'core/mock/mock_store.dart';
import 'core/router/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Build the store, then restore any previously-saved session from disk
  // before we hand the ProviderScope its overrides. This means the first
  // frame of the app already knows whether the user is signed in, so the
  // router doesn't flash the public landing page before redirecting.
  final store = MockStore();
  await store.bootstrapSession();

  runApp(
    ProviderScope(
      overrides: [
        mockStoreProvider.overrideWith((_) => store),
      ],
      child: const WaterPlugApp(),
    ),
  );
}

class WaterPlugApp extends ConsumerWidget {
  const WaterPlugApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: Env.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
