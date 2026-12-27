import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isCreating = false;
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _isBusy = true;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_isCreating) {
        await auth.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
         _error = '${_messageFor(error.code)} (${error.code}: ${error.message ?? ""})';
        _isBusy = false;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر الاتصال بالخدمة. تحقق من الإنترنت وحاول مجددًا.';
        _isBusy = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
  }

  String _messageFor(String code) => switch (code) {
    'invalid-email' => 'صيغة البريد الإلكتروني غير صحيحة.',
    'user-not-found' => 'لا يوجد حساب بهذا البريد الإلكتروني.',
    'wrong-password' || 'invalid-credential' => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
    'email-already-in-use' => 'هذا البريد الإلكتروني مستخدم بالفعل.',
    'weak-password' => 'كلمة المرور قصيرة جدًا، استخدم 6 أحرف على الأقل.',
    'network-request-failed' => 'تحقق من اتصال الإنترنت.',
    'too-many-requests' => 'محاولات كثيرة. حاول بعد قليل.',
    _ => 'حدث خطأ غير متوقع. حاول مرة أخرى.',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PymColors.forest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.spa_outlined, color: Colors.white),
                ),
                const SizedBox(height: 18),
                const Text(
                  'PYM',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: PymColors.ink,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'فيديو أقل. وقت أكثر لك.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF7C867F), fontSize: 13),
                ),
                const SizedBox(height: 30),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF9B443B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _isBusy ? null : _submit,
                  child: _isBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isCreating ? 'إنشاء حساب' : 'تسجيل الدخول'),
                ),
                TextButton(
                  onPressed: _isBusy
                      ? null
                      : () => setState(() {
                          _isCreating = !_isCreating;
                          _error = null;
                        }),
                  child: Text(
                    _isCreating
                        ? 'لدي حساب بالفعل. تسجيل الدخول'
                        : 'ليس لدي حساب. إنشاء حساب جديد',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
