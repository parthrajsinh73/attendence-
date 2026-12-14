import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router.dart';
import 'features/reminders/presentation/reminder_providers.dart';
import 'core/design/glass.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: Daymark()));
}

final _startup = FutureProvider<void>((ref) async {
  await Firebase.initializeApp();
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );
}, retry: (attempt, error) => null);

class Daymark extends ConsumerWidget {
  const Daymark({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(_startup);
    final light = daymarkTheme(Brightness.light);
    final dark = daymarkTheme(Brightness.dark);
    if (ready is! AsyncData) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Daymark',
        theme: light,
        darkTheme: dark,
        home: GlassPage(
          child: ready.hasError
              ? GlassCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Daymark could not start. Please try again.'),
                      const SizedBox(height: 16),
                      GlassButton(
                        label: 'Try again',
                        primary: true,
                        onPressed: () => ref.invalidate(_startup),
                      ),
                    ],
                  ),
                )
              : const CircularProgressIndicator(
                  semanticsLabel: 'Opening Daymark',
                ),
        ),
      );
    }
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Daymark',
      theme: light,
      darkTheme: dark,
      themeAnimationDuration: const Duration(milliseconds: 240),
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => ReminderBinding(child: child!),
    );
  }
}
