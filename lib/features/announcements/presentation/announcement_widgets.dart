import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'announcement_providers.dart';

class AnnouncementBinding extends ConsumerStatefulWidget {
  const AnnouncementBinding({
    super.key,
    required this.uid,
    required this.child,
  });
  final String uid;
  final Widget child;
  @override
  ConsumerState<AnnouncementBinding> createState() => _BindingState();
}

class _BindingState extends ConsumerState<AnnouncementBinding> {
  late final StreamSubscription<String> _refreshes;
  late final StreamSubscription<RemoteMessage> _messages;
  late final AppLifecycleListener _lifecycle;

  Future<void> _sync([String? fid]) async {
    try {
      await ref.read(announcementsProvider).sync(widget.uid, fid);
    } on Exception {
      // Retry on resume or fid refresh, including after a period offline.
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshes = ref
        .read(announcementsProvider)
        .refreshes
        .listen(_sync, onError: (Object _) {});
    _lifecycle = AppLifecycleListener(onResume: _sync);
    _messages = FirebaseMessaging.onMessage.listen((message) {
      final notice = message.notification;
      if (!mounted ||
          notice == null ||
          ref.read(announcementPreference(widget.uid)).value != true) {
        return;
      }
      final text = [notice.title, notice.body].whereType<String>().join('\n');
      if (text.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(text),
            duration: const Duration(seconds: 8),
            showCloseIcon: true,
          ),
        );
      }
    });
    unawaited(_sync());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _messages.cancel();
    _refreshes.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(announcementPreference(widget.uid));
    return widget.child;
  }
}

class AnnouncementToggle extends ConsumerStatefulWidget {
  const AnnouncementToggle({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<AnnouncementToggle> createState() => _ToggleState();
}

class _ToggleState extends ConsumerState<AnnouncementToggle> {
  bool _busy = false;
  Future<void> _change(bool value) async {
    setState(() => _busy = true);
    try {
      await ref.read(announcementsProvider).change(widget.uid, value);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message
                : 'Could not update announcements. Check your connection.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(announcementPreference(widget.uid));
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: const Text('Campus announcements'),
      subtitle: Text(
        setting.hasError
            ? 'Could not load preference'
            : 'Receive updates on your signed-in devices.',
      ),
      value: setting.value ?? false,
      onChanged: _busy || !setting.hasValue ? null : _change,
    );
  }
}
