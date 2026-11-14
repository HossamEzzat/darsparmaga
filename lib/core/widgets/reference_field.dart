import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../domain/record.dart';
import '../domain/school_repository.dart';
import '../utils/errors.dart';

class ReferenceField extends StatefulWidget {
  const ReferenceField({
    super.key,
    required this.collection,
    required this.label,
    required this.onChanged,
    this.value,
    this.required = true,
    this.year,
    this.group,
  });
  final String collection, label;
  final String? value, year, group;
  final bool required;
  final ValueChanged<String?> onChanged;
  @override
  State<ReferenceField> createState() => _ReferenceFieldState();
}

class _ReferenceFieldState extends State<ReferenceField> {
  String? selected;
  String? label;
  @override
  void initState() {
    super.initState();
    selected = widget.value;
    resolveLabel();
  }

  @override
  void didUpdateWidget(covariant ReferenceField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      selected = widget.value;
      label = null;
      resolveLabel();
    }
  }

  Future<void> resolveLabel() async {
    final id = selected;
    if (id == null || id.isEmpty) return;
    try {
      final record = await GetIt.I<SchoolRepository>().get(
        widget.collection,
        id,
      );
      if (!mounted || selected != id || record == null) return;
      final title = record.title.isEmpty
          ? record.text('description')
          : record.title;
      setState(() => label = title.isEmpty ? id : title);
    } catch (_) {}
  }

  Future<void> pick() async {
    final result = await showDialog<SchoolRecord>(
      context: context,
      builder: (_) => _ReferenceDialog(
        collection: widget.collection,
        year: widget.year,
        group: widget.group,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        selected = result.id;
        label = result.title.isEmpty ? result.id : result.title;
      });
      widget.onChanged(result.id);
    }
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: ValueKey(selected),
    initialValue: selected,
    validator: (v) => widget.required && (selected == null || selected!.isEmpty)
        ? 'اختر ${widget.label}'
        : null,
    builder: (state) => InkWell(
      onTap: pick,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: state.errorText,
          suffixIcon: !widget.required && selected?.isNotEmpty == true
              ? IconButton(
                  tooltip: 'إلغاء الاختيار',
                  onPressed: () {
                    setState(() {
                      selected = null;
                      label = null;
                    });
                    widget.onChanged(null);
                  },
                  icon: const Icon(Icons.clear),
                )
              : const Icon(Icons.expand_more),
        ),
        child: Text(
          label ??
              (selected?.isNotEmpty == true
                  ? 'سجل محدد • ${selected!}'
                  : 'اختر ${widget.label}'),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}

class _ReferenceDialog extends StatefulWidget {
  const _ReferenceDialog({required this.collection, this.year, this.group});
  final String collection;
  final String? year, group;
  @override
  State<_ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<_ReferenceDialog> {
  final records = <SchoolRecord>[];
  bool busy = false, more = true;
  String query = '', error = '';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    try {
      final page = await GetIt.I<SchoolRepository>().list(
        widget.collection,
        year: widget.year,
        group: widget.group,
        afterId: records.lastOrNull?.id,
      );
      if (mounted) {
        setState(() {
          records.addAll(page.records);
          more = page.hasMore;
          error = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('اختيار سجل'),
    content: SizedBox(
      width: 500,
      height: 450,
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'بحث في السجلات المحملة',
            ),
            onChanged: (v) => setState(() => query = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              children: [
                for (final r in records.where(
                  (r) =>
                      !r.archived &&
                      (r.title.contains(query) ||
                          r.text('code').contains(query)),
                ))
                  ListTile(
                    title: Text(
                      r.title.isEmpty ? r.text('description') : r.title,
                    ),
                    subtitle: Text(r.text('code')),
                    onTap: () => Navigator.pop(context, r),
                  ),
                if (error.isNotEmpty) Text(error),
                if (busy) const Center(child: CircularProgressIndicator()),
                if (!busy && more)
                  TextButton(
                    onPressed: load,
                    child: const Text('تحميل المزيد'),
                  ),
                if (!busy && records.isEmpty)
                  const Text('لا توجد سجلات. أضف سجلًا أولًا.'),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إغلاق'),
      ),
    ],
  );
}
