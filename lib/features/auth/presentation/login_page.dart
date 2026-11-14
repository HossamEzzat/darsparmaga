import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_cubit.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: BlocBuilder<AuthCubit, AuthState>(
                builder: (context, state) {
                  final cubit = context.read<AuthCubit>();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.code_rounded,
                        size: 56,
                        color: Color(0xFF818CF8),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'جينيس',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const Text(
                        'إدارة الطلاب والتقدم الدراسي',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'م. حسام عزت • مدرس البرمجة',
                        textAlign: TextAlign.center,
                      ),
                      const Text(
                        'الصف الثاني الثانوي • البكالوريا',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'البيانات تُحفظ على هذا الجهاز فقط. صدّر نسخة احتياطية عند الحاجة.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        onPressed: cubit.enterLocal,
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('فتح السجل المحلي'),
                      ),
                      if (state.message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(
                            state.message!,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 24),
                      const Text(
                        'مساحة خاصة بالمعلم',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
