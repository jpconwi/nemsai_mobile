import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/auth_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/registration_help.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String _error = '';

  Future<void> _go() async {
    final auth = context.read<AuthState>();
    auth.clearFlash();
    setState(() {
      _busy = true;
      _error = '';
    });
    final err = await auth.continueWithGoogle();
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err ?? '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final flash = context.watch<AuthState>().flash;
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Panel(
                  padding: const EdgeInsets.all(22),
                  child: Column(children: [
                    const AppLogo(size: 84),
                    const SizedBox(height: 8),
                    const Text('North Eastern Mindanao State University',
                        textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12.5)),
                    const SizedBox(height: 10),
                    const Text('NEMSAI',
                        style: TextStyle(fontFamily: serif, fontSize: 28, fontWeight: FontWeight.w700, color: C.blueDeep)),
                    const SizedBox(height: 4),
                    const Text('NEMSU Tandag Main Campus Assistant', style: TextStyle(color: C.muted)),
                    const SizedBox(height: 6),
                    const Text('YOUR CAMPUS, CONNECTED',
                        style: TextStyle(color: C.blue, fontWeight: FontWeight.w700, letterSpacing: 1.1, fontSize: 12)),
                    const SizedBox(height: 18),
                    if (_error.isNotEmpty) Message(_error, isError: true),
                    if (_error.isEmpty && flash != null) Message(flash.text, isError: flash.isError),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: C.ink,
                          minimumSize: const Size(0, 52),
                        ),
                        onPressed: _busy ? null : _go,
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                            : Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                                Text('G',
                                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
                                SizedBox(width: 12),
                                Text('Continue with Google'),
                              ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('✓ Secure sign-in with Google',
                        style: TextStyle(color: Color(0xFF1E6B2A), fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 10),
                    const Text(
                      'Sign in with NEMSU Google, or apply with personal Gmail as a Student or Instructor '
                      '(admin approval required). Google handles your password securely.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.muted, fontSize: 13, height: 1.45),
                    ),
                    const SizedBox(height: 6),
                    Wrap(alignment: WrapAlignment.center, children: [
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse('https://nemsai.vercel.app/privacy-policy'),
                            mode: LaunchMode.externalApplication),
                        child: const Text('Privacy Policy', style: TextStyle(fontSize: 13)),
                      ),
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse('https://nemsai.vercel.app/terms-of-service'),
                            mode: LaunchMode.externalApplication),
                        child: const Text('Terms of Service', style: TextStyle(fontSize: 13)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    const RegistrationHelp(),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
