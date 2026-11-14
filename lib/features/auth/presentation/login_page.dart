import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/theme/app_theme.dart';
import 'auth_cubit.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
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
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1120), Color(0xFF121C2E), Color(0xFF182447)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
                child: BlocBuilder<AuthCubit, AuthState>(
                  builder: (context, state) {
                    final cubit = context.read<AuthCubit>();
                    return Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Icon(
                                Icons.code_rounded,
                                size: 38,
                                color: accentSoft,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'جينيس',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'متابعة طلاب الصف الثاني الثانوي',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'م. حسام عزت • برمجة بكالوريا',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white54),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceRaised,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: border),
                            ),
                            child: const Text(
                              'حساب واحد مشترك • البيانات على Firestore',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          if (!cubit.repository.configured) ...[
                            const Text(
                              'وضع محلي للاختبار أو المعاينة على هذا الجهاز.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: cubit.enterLocal,
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('فتح السجل المحلي'),
                            ),
                          ] else ...[
                            TextFormField(
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(
                                labelText: 'البريد الإلكتروني',
                                prefixIcon: Icon(Icons.mail_outline),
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
                                prefixIcon: const Icon(Icons.lock_outline),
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
                                    : 'دخول إلى السجل المشترك',
                              ),
                            ),
                            TextButton(
                              onPressed: state.busy
                                  ? null
                                  : () {
                                      if (email.text.contains('@')) {
                                        cubit.reset(email.text);
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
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
                          ],
                          if (state.message != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Text(
                                state.message!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color:
                                      state.message!.contains('خطأ') ||
                                          state.message!.contains('فشل')
                                      ? danger
                                      : success,
                                ),
                              ),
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
    ),
  );
}
