import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../timetable/domain/timetable.dart';
import '../domain/attendance.dart';
import 'attendance_providers.dart';
import 'daily_marks.dart';

class SubjectTotals extends StatelessWidget {
  const SubjectTotals({
    super.key,
    required this.request,
    required this.book,
    this.readOnly = false,
  });
  final BookRequest request;
  final AttendanceBook book;
  final bool readOnly;

  void _open(BuildContext context, SubjectAttendance stats) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SubjectSheet(
        request: request,
        subjectId: stats.subject.id!,
        readOnly: readOnly,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (book.totals.isEmpty) {
      return const GlassCard(child: Text('No subjects in this semester.'));
    }
    return PanelList([
      for (final stats in book.totals.values)
        _SubjectTile(stats: stats, onTap: () => _open(context, stats)),
    ]);
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.stats, required this.onTap});
  final SubjectAttendance stats;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final subject = stats.subject;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subject.name,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  stats.percentText,
                  style: t.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(LucideIcons.chevronRight, size: 16),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${subject.code} · ${stats.attended} / ${stats.total} attended · ${stats.minimum}% minimum',
              style: t.textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) => Stack(
                alignment: Alignment.centerLeft,
                children: [
                  LinearProgressIndicator(
                    value: (stats.percentage ?? 0) / 100,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(5),
                    color: c.primary,
                    backgroundColor: c.primary.withValues(alpha: .12),
                  ),
                  if (stats.minimum > 0)
                    Positioned(
                      left: (box.maxWidth - 2) * stats.minimum / 100,
                      child: Container(
                        width: 2,
                        height: 10,
                        color: c.onSurface,
                      ),
                    ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              stats.guidance,
              style: t.textTheme.bodyMedium?.copyWith(
                color: stats.below ? c.onSurface : c.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectSheet extends ConsumerStatefulWidget {
  const _SubjectSheet({
    required this.request,
    required this.subjectId,
    required this.readOnly,
  });
  final BookRequest request;
  final String subjectId;
  final bool readOnly;
  @override
  ConsumerState<_SubjectSheet> createState() => _SubjectSheetState();
}

class _SubjectSheetState extends ConsumerState<_SubjectSheet> {
  bool _editing = false;
  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final result = ref.watch(attendanceProvider(request));
    final t = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
          child: LoadView(
            result,
            retry: () => retryAttendance(ref, request),
            builder: (book) {
              final stats = book.totals[widget.subjectId];
              if (stats == null) {
                return const Text('This subject is no longer available.');
              }
              final canEdit = !widget.readOnly && book.active;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stats.subject.name,
                          style: t.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x),
                      ),
                    ],
                  ),
                  Text('${stats.subject.code} · ${request.cycle.name}'),
                  SyncLine(book: book),
                  const SizedBox(height: 14),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          stats.percentText,
                          style: t.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(stats.guidance),
                        const SizedBox(height: 12),
                        _counts(
                          'Manual base',
                          stats.baseAttended,
                          stats.baseTotal,
                        ),
                        _counts(
                          'Daily marks',
                          stats.present,
                          stats.present + stats.absent,
                        ),
                        const Divider(height: 20),
                        _counts(
                          'Attended / total',
                          stats.attended,
                          stats.total,
                        ),
                      ],
                    ),
                  ),
                  if (canEdit) ...[
                    const SizedBox(height: 16),
                    if (_editing)
                      _EditBase(
                        request: request,
                        stats: stats,
                        onClose: () => setState(() => _editing = false),
                      )
                    else
                      GlassButton(
                        icon: LucideIcons.pencil,
                        label: 'Edit base counts',
                        onPressed: () => setState(() => _editing = true),
                      ),
                  ],
                  const SectionTitle('Edit history'),
                  if (stats.history.isEmpty)
                    const Text('No manual edits yet.')
                  else
                    for (final (index, edit) in stats.history.indexed)
                      _EditRow(
                        edit: edit,
                        previous: stats.history.elementAtOrNull(index + 1),
                        latest: index == 0,
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _counts(String label, int attended, int total) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          '$attended / $total',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _EditBase extends ConsumerStatefulWidget {
  const _EditBase({
    required this.request,
    required this.stats,
    required this.onClose,
  });
  final BookRequest request;
  final SubjectAttendance stats;
  final VoidCallback onClose;
  @override
  ConsumerState<_EditBase> createState() => _EditBaseState();
}

class _EditBaseState extends ConsumerState<_EditBase> {
  final _form = GlobalKey<FormState>();
  late final String? _revision;
  late final _total = TextEditingController(text: '${widget.stats.baseTotal}');
  late final _attended = TextEditingController(
    text: '${widget.stats.baseAttended}',
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    _revision = widget.stats.history.firstOrNull?.id;
  }

  @override
  void dispose() {
    _total.dispose();
    _attended.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final stats = widget.stats;
    final total = int.parse(_total.text), attended = int.parse(_attended.text);
    if (_revision != stats.history.firstOrNull?.id) {
      setState(
        () => _error =
            'Base counts changed elsewhere. Cancel and reopen to use the latest counts.',
      );
      return;
    }
    try {
      if (total != stats.baseTotal || attended != stats.baseAttended) {
        ref
            .read(attendanceRepositoryProvider)
            .adjust(
              widget.request.uid,
              widget.request.cycle,
              stats.subject,
              total,
              attended,
            );
      }
      widget.onClose();
    } catch (error) {
      setState(() => _error = failureText(error));
    }
  }

  Widget _number(
    TextEditingController controller,
    String label, {
    bool attended = false,
  }) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(9),
    ],
    textInputAction: attended ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: attended ? (_) => _save() : null,
    decoration: InputDecoration(labelText: label, errorMaxLines: 2),
    validator: (value) {
      final count = int.tryParse(value ?? '');
      if (count == null || count < 0) {
        return 'Enter a non-negative whole number.';
      }
      if (attended && count > (int.tryParse(_total.text) ?? 0)) {
        return 'Attended cannot exceed total.';
      }
      return null;
    },
  );
  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Enter lectures outside your daily marks. The app adds your daily marks on top. Set both counts to zero to reset the base.',
        ),
        const SizedBox(height: 14),
        _number(_total, 'Total lectures'),
        const SizedBox(height: 12),
        _number(_attended, 'Attended lectures', attended: true),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!),
          ),
        const SizedBox(height: 14),
        GlassButton(
          label: 'Save counts',
          icon: LucideIcons.save,
          primary: true,
          onPressed: _save,
        ),
        TextButton(onPressed: widget.onClose, child: const Text('Cancel')),
      ],
    ),
  );
}

class _EditRow extends StatelessWidget {
  const _EditRow({
    required this.edit,
    required this.previous,
    required this.latest,
  });
  final Adjustment edit;
  final Adjustment? previous;
  final bool latest;
  @override
  Widget build(BuildContext context) {
    final date = edit.at.toUtc().add(const Duration(minutes: 330));
    final time = clockTime(date.hour * 60 + date.minute);
    return PanelRow(
      title:
          '${previous?.attended ?? 0} / ${previous?.total ?? 0}  →  ${edit.attended} / ${edit.total}',
      detail:
          '${shortDate(date)} · $time IST${edit.pending ? ' · Pending' : ''}',
      leading: LucideIcons.history,
      trailing: latest ? const Text('Latest') : null,
    );
  }
}
