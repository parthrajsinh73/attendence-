import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
export '../../../core/design/sections.dart';

typedef FormBody =
    List<Widget> Function(BuildContext context, StateSetter change);

Future<bool> editPanel(
  BuildContext context, {
  required String title,
  required String save,
  required FormBody fields,
  required Future<void> Function() onSave,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _Editor(title, save, fields, onSave),
  );
  return result == true;
}

class _Editor extends StatefulWidget {
  const _Editor(this.title, this.save, this.fields, this.onSave);
  final String title, save;
  final FormBody fields;
  final Future<void> Function() onSave;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;
  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failureText(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.title,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context, false),
                          icon: const Icon(LucideIcons.x),
                        ),
                      ],
                    ),
                    AbsorbPointer(
                      absorbing: _busy,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final child in widget.fields(
                            context,
                            setState,
                          )) ...[const SizedBox(height: 16), child],
                        ],
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    GlassButton(
                      label: widget.save,
                      onPressed: _save,
                      busy: _busy,
                      primary: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget field(
  String label,
  String initial,
  ValueChanged<String> changed, {
  int max = 90,
  int lines = 1,
  bool email = false,
  int? minValue,
  int? maxValue,
}) => TextFormField(
  key: ValueKey(label),
  initialValue: initial,
  onChanged: changed,
  maxLength: max,
  maxLines: lines,
  keyboardType: minValue != null
      ? TextInputType.number
      : email
      ? TextInputType.emailAddress
      : lines > 1
      ? TextInputType.multiline
      : TextInputType.text,
  autocorrect: !email,
  textCapitalization: email || minValue != null
      ? TextCapitalization.none
      : TextCapitalization.sentences,
  decoration: InputDecoration(
    labelText: label,
    counterText: lines == 1 ? '' : null,
    errorMaxLines: 2,
  ),
  validator: (raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return 'Enter ${label.toLowerCase()}.';
    if (email && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email.';
    }
    if (minValue != null) {
      final n = int.tryParse(value);
      if (n == null || n < minValue || n > maxValue!) {
        return 'Use a whole number from $minValue to $maxValue.';
      }
    }
    return null;
  },
);

Future<bool> confirmChange(
  BuildContext context,
  String title,
  String message,
  String button,
  Future<void> Function() run,
) => editPanel(
  context,
  title: title,
  save: button,
  fields: (_, _) => [Text(message)],
  onSave: run,
);
