import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_cubit.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool obscure = true;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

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
                  return Form(
                    key: form,
                    child: Column(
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
                        if (const bool.fromEnvironment(
                          'CLOUD_SERVICES_PENDING',
                        ))
                          const Padding(
                            padding: EdgeInsets.only(top: 16),
                            child: Text(
                              'الدخول جاهز، لكن خدمات الحفظ السحابي قيد التفعيل. يمكنك استخدام سجل هذا الجهاز مؤقتًا.',
                            ),
                          ),
                        const SizedBox(height: 32),
                        if (!cubit.repository.configured) ...[
                          const Text(
                            'يمكنك العمل على سجل محفوظ في هذا الجهاز. البيانات تبقى بعد إعادة فتح التطبيق ولا تُرفع إلى السحابة.',
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: cubit.preview,
                            icon: const Icon(Icons.preview_outlined),
                            label: const Text('استكشاف الواجهة'),
                          ),
                        ] else ...[
                          TextFormField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(
                              labelText: 'البريد الإلكتروني',
                            ),
                            validator: (v) => v != null && v.contains('@')
                                ? null
                                : 'أدخل بريدًا صحيحًا',
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: password,
                            obscureText: obscure,
                            textDirection: TextDirection.ltr,
                            decoration: InputDecoration(
                              labelText: 'كلمة المرور',
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => obscure = !obscure),
                                icon: Icon(
                                  obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (v) => v == null || v.isEmpty
                                ? 'أدخل كلمة المرور'
                                : null,
                            onFieldSubmitted: (_) {
                              if (form.currentState!.validate() &&
                                  !state.busy) {
                                cubit.login(email.text, password.text);
                              }
                            },
                          ),
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: state.busy
                                ? null
                                : () {
                                    if (form.currentState!.validate()) {
                                      cubit.login(email.text, password.text);
                                    }
                                  },
                            child: Text(
                              state.busy
                                  ? 'جارٍ تسجيل الدخول…'
                                  : 'تسجيل الدخول',
                            ),
                          ),
                          TextButton(
                            onPressed: state.busy
                                ? null
                                : () {
                                    if (email.text.contains('@')) {
                                      cubit.reset(email.text);
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'أدخل البريد الإلكتروني أولًا',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                            child: const Text('نسيت كلمة المرور؟'),
                          ),
                          TextButton(
                            onPressed: state.busy ? null : cubit.preview,
                            child: const Text('العمل على سجل هذا الجهاز'),
                          ),
                        ],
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
                    ),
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
