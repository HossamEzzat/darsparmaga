import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/reference_field.dart';
import '../../../core/widgets/async_action.dart';
import '../../activity/presentation/history_page.dart';

class PointsPage extends StatefulWidget {
  const PointsPage({super.key});
  @override
  State<PointsPage> createState() => _PointsPageState();
}

class _PointsPageState extends State<PointsPage> {
  final form = GlobalKey<FormState>(),
      amount = TextEditingController(),
      reason = TextEditingController(),
      transaction = TextEditingController();
  String action = 'adjustPoints';
  String? year, student, reward, badge;
  String balanceText = '';
  String requestId = DateTime.now().microsecondsSinceEpoch.toString();
  @override
  void dispose() {
    amount.dispose();
    reason.dispose();
    transaction.dispose();
    super.dispose();
  }

  Future<void> loadBalance() async {
    if (year == null || student == null) {
      setState(() => balanceText = '');
      return;
    }
    try {
      final page = await GetIt.I<SchoolRepository>().list(
        'pointBalances',
        year: year,
        student: student,
        limit: 20,
      );
      final row = page.records
          .where((record) => record.text('studentId') == student)
          .firstOrNull;
      if (mounted) {
        setState(
          () => balanceText = row == null
              ? 'لا يوجد رصيد لهذا الطالب في العام المحدد.'
              : 'الرصيد الحالي: ${row.number('balance')}',
        );
      }
    } catch (_) {
      if (mounted) setState(() => balanceText = '');
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    if (!await confirm(context, 'تنفيذ العملية وتسجيلها في سجل الطالب؟')) {
      return;
    }
    if (!mounted) return;
    final success = await perform(
      context,
      () => GetIt.I<SchoolRepository>().command(action, {
        'studentId': student,
        'academicYearId': year,
        'amount': int.tryParse(amount.text),
        'reason': reason.text.trim(),
        'rewardId': reward,
        'badgeId': badge,
        'transactionId': transaction.text.trim(),
        'requestId': requestId,
      }),
    );
    if (success && mounted) {
      setState(
        () => requestId = DateTime.now().microsecondsSinceEpoch.toString(),
      );
      await loadBalance();
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(
        'النقاط والإنجازات',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'كل عملية موثقة. لا يُعدّل السجل التاريخي؛ التصحيح بمعاملة عكسية.',
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButton<String>(
                  isExpanded: true,
                  value: action,
                  items: const [
                    DropdownMenuItem(
                      value: 'adjustPoints',
                      child: Text('إضافة أو خصم نقاط'),
                    ),
                    DropdownMenuItem(
                      value: 'reversePoints',
                      child: Text('عكس معاملة خاطئة'),
                    ),
                    DropdownMenuItem(
                      value: 'redeemReward',
                      child: Text('استبدال مكافأة'),
                    ),
                    DropdownMenuItem(
                      value: 'awardBadge',
                      child: Text('منح شارة'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    action = v!;
                    requestId = DateTime.now().microsecondsSinceEpoch
                        .toString();
                  }),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: 260,
                      child: ReferenceField(
                        collection: 'academicYears',
                        label: 'العام الدراسي',
                        value: year,
                        onChanged: (v) {
                          setState(() => year = v);
                          loadBalance();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: ReferenceField(
                        collection: 'students',
                        label: 'الطالب',
                        value: student,
                        onChanged: (v) {
                          setState(() => student = v);
                          loadBalance();
                        },
                      ),
                    ),
                  ],
                ),
                if (balanceText.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(balanceText),
                ],
                const SizedBox(height: 20),
                if (action == 'adjustPoints')
                  TextFormField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'عدد النقاط (سالب للخصم)',
                    ),
                    validator: (v) =>
                        int.tryParse(v ?? '') == null || int.parse(v!) == 0
                        ? 'أدخل عددًا صحيحًا غير صفري'
                        : null,
                  ),
                if (action == 'reversePoints')
                  TextFormField(
                    controller: transaction,
                    decoration: const InputDecoration(
                      labelText: 'معرف المعاملة الأصلية',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'أدخل المعرف' : null,
                  ),
                if (action == 'redeemReward')
                  ReferenceField(
                    collection: 'rewards',
                    label: 'المكافأة',
                    value: reward,
                    onChanged: (v) => reward = v,
                  ),
                if (action == 'awardBadge')
                  ReferenceField(
                    collection: 'badges',
                    label: 'الشارة',
                    value: badge,
                    onChanged: (v) => badge = v,
                  ),
                if (action == 'adjustPoints' || action == 'reversePoints')
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextFormField(
                      controller: reason,
                      decoration: const InputDecoration(
                        labelText: 'سبب العملية',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'السبب مطلوب' : null,
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: submit,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('تنفيذ وتوثيق'),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      const SizedBox(
        height: 500,
        child: HistoryPage(collection: 'pointTransactions', embedded: true),
      ),
    ],
  );
}
