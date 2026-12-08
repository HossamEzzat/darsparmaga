import 'package:flutter/material.dart';

import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/validation.dart';
import '../../../core/widgets/reference_field.dart';

class RecordEditor extends StatefulWidget {
  const RecordEditor({super.key, required this.module, this.record});
  final ModuleSpec module;
  final SchoolRecord? record;
  @override
  State<RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends State<RecordEditor> {
  final form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> controllers;
  late final Map<String, dynamic> data;
  Iterable<FieldSpec> get fields {
    final hidden = {
      'academicYearId',
      'groupId',
      'termId',
      'code',
      'enrollmentDate',
      'phone',
      'guardianPhone',
      // إضافة طالب = الاسم فقط؛ الملاحظات عند التعديل فقط
      if (widget.module.collection == 'students' && widget.record == null)
        'notes',
      if (widget.module.collection == 'sessions') ...[
        'startTime',
        'endTime',
        'description',
      ],
    };
    return widget.module.fields.where((f) => !hidden.contains(f.key));
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    data = {
      'date': now.toIso8601String().substring(0, 10),
      'dueDate': now.toIso8601String().substring(0, 10),
      'startTime': '09:00',
      'endTime': '10:00',
      if (widget.module.collection == 'sessions')
        'title': 'حصة ${now.toIso8601String().substring(0, 10)}',
      if (widget.module.collection == 'homework' ||
          widget.module.collection == 'exams')
        'maxScore': 10,
      ...?widget.record?.data,
    };
    controllers = {
      for (final f in fields)
        if (f.kind != 'reference')
          f.key: TextEditingController(text: data[f.key]?.toString() ?? ''),
    };
  }

  Future<void> pickValue(FieldSpec field) async {
    final controller = controllers[field.key]!;
    if (field.kind == 'date') {
      final date = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (date != null) {
        controller.text = date.toIso8601String().substring(0, 10);
      }
      return;
    }
    final parts = controller.text.split(':');
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: parts.length == 2 ? int.tryParse(parts[0]) ?? 9 : 9,
        minute: parts.length == 2 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
    );
    if (time != null) {
      controller.text =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
  }

  String? validateSpec(FieldSpec field, String value) {
    final error = validateField(
      value,
      required: field.required,
      kind: field.kind,
    );
    if (error != null) return error;
    if (field.key == 'cost') {
      final number = num.tryParse(value);
      if (number == null || number != number.roundToDouble() || number <= 0) {
        return 'أدخل عددًا صحيحًا أكبر من صفر';
      }
    }
    if (field.key == 'maxScore') {
      final number = num.tryParse(value);
      if (number == null || number <= 0) return 'أدخل درجة أكبر من صفر';
    }
    return null;
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final addingStudent =
        widget.module.collection == 'students' && widget.record == null;
    return AlertDialog(
      title: Text(
        addingStudent
            ? 'إضافة طالب'
            : '${widget.record == null ? 'إضافة' : 'تعديل'} ${widget.module.singular}',
      ),
      content: SizedBox(
        width: addingStudent ? 420 : 520,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (addingStudent)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: Text(
                      'اكتب اسم الطالب فقط. الكود يُنشأ تلقائيًا.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                if (widget.module.collection == 'sessions')
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: Text(
                      'الاسم والتاريخ يكفيان. وقت الحصة يُحفظ تلقائيًا.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                for (final field in fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: field.kind == 'reference'
                        ? ReferenceField(
                            collection: field.source!,
                            required: field.required,
                            label: field.label,
                            value: data[field.key] as String?,
                            onChanged: (v) => setState(() {
                              data[field.key] = v;
                              if (field.key == 'academicYearId') {
                                data.remove('groupId');
                                data.remove('termId');
                              }
                            }),
                            year:
                                (field.source == 'groups' ||
                                    field.source == 'terms')
                                ? data['academicYearId'] as String?
                                : null,
                          )
                        : TextFormField(
                            controller: controllers[field.key],
                            autofocus: addingStudent && field.key == 'name',
                            decoration: InputDecoration(
                              labelText: field.label,
                              hintText: addingStudent && field.key == 'name'
                                  ? 'مثال: أحمد محمد'
                                  : widget.module.collection == 'exams' &&
                                        field.key == 'title' &&
                                        widget.record == null
                                  ? 'مثال: كويز ١ أو امتحان شهري'
                                  : null,
                              suffixIcon: field.kind == 'date'
                                  ? const Icon(Icons.calendar_today_outlined)
                                  : null,
                            ),
                            textInputAction: addingStudent
                                ? TextInputAction.done
                                : TextInputAction.next,
                            onFieldSubmitted: addingStudent
                                ? (_) => submit()
                                : null,
                            keyboardType: field.kind == 'number'
                                ? TextInputType.number
                                : TextInputType.text,
                            readOnly:
                                field.kind == 'date' || field.kind == 'time',
                            onTap: field.kind == 'date' || field.kind == 'time'
                                ? () => pickValue(field)
                                : null,
                            validator: (v) => validateSpec(field, v ?? ''),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: submit,
          child: Text(addingStudent ? 'إضافة' : 'حفظ'),
        ),
      ],
    );
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    for (final f in fields) {
      if (f.kind != 'reference') {
        data[f.key] = f.kind == 'number'
            ? num.parse(controllers[f.key]!.text)
            : controllers[f.key]!.text.trim();
      }
    }
    Navigator.pop(context, data);
  }
}
