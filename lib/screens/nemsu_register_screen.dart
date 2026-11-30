/// nemsu_register_screen.dart - first sign-in with a NEMSU Google account (port of NemsuRegister.jsx).
/// Choose Student or Instructor, confirm the name, take one front-facing selfie, then sign in right away.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/auth_state.dart';
import '../theme.dart';
import '../util/image_tools.dart';
import '../widgets/common.dart';
import '../widgets/department_field.dart';
import '../widgets/registration_help.dart';
import '../widgets/selfie_capture.dart';

class NemsuRegisterScreen extends StatefulWidget {
  const NemsuRegisterScreen({super.key});

  @override
  State<NemsuRegisterScreen> createState() => _NemsuRegisterScreenState();
}

class _NemsuRegisterScreenState extends State<NemsuRegisterScreen> {
  late final TextEditingController _fullName;
  String _role = 'student';
  String _department = '';
  bool _consent = false;
  File? _selfie;
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _fullName = TextEditingController(text: context.read<AuthState>().pending?.googleName ?? '');
  }

  @override
  void dispose() {
    _fullName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _fullName.text.trim();
    if (_selfie == null) return setState(() => _error = 'Take the front-facing selfie.');
    if (!_consent) return setState(() => _error = 'Consent is required to store your selfie for administrator review.');
    if (name.length < 3) return setState(() => _error = 'Enter your full name.');
    if (_department.isEmpty) return setState(() => _error = 'Select a department.');

    setState(() {
      _busy = true;
      _error = '';
    });
    final problem = await context
        .read<AuthState>()
        .registerNemsu(fullName: name, role: _role, department: _department, selfie: toUpload(_selfie!, 'face-front'));
    // on success the app switches to the home screen by itself
    if (mounted) {
      setState(() {
        _busy = false;
        if (problem != null) _error = problem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final email = auth.pending?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('NEMSU account setup'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _busy ? null : auth.cancelRegistration,
        ),
      ),
      body: Column(children: [
        const SlowServerBanner(),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Center(child: AppLogo(size: 64)),
                const SizedBox(height: 10),
                const Center(child: Text('NEMSU Tandag Main Campus', style: TextStyle(color: C.muted))),
                const SizedBox(height: 12),
                Text.rich(TextSpan(text: 'NEMSU Google account: ', children: [
                  TextSpan(text: email, style: const TextStyle(fontWeight: FontWeight.w700)),
                ])),
                const SizedBox(height: 8),
                const Text(
                  'Your NEMSU account needs only a selfie, not an ID or COR. '
                  'An administrator can review your selfie after setup.',
                  style: TextStyle(color: C.muted, fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 14),
                if (_error.isNotEmpty) Message(_error, isError: true),
                DropdownButtonFormField<String>(
                  value: _role,
                  decoration: const InputDecoration(labelText: 'Register as'),
                  items: const [
                    DropdownMenuItem(value: 'student', child: Text('Student')),
                    DropdownMenuItem(value: 'instructor', child: Text('Instructor')),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _role = v ?? 'student'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _fullName,
                  enabled: !_busy,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Full name', counterText: ''),
                ),
                const SizedBox(height: 14),
                DepartmentField(value: _department, disabled: _busy, onChanged: (v) => setState(() => _department = v)),
                const SizedBox(height: 14),
                SelfieCapture(
                  file: _selfie,
                  consent: _consent,
                  disabled: _busy,
                  onConsentChanged: (v) => setState(() => _consent = v),
                  onChanged: (f) => setState(() => _selfie = f),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? 'Activating account...' : 'Finish and sign in'),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : auth.cancelRegistration,
                    child: const Text('Return to sign in'),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            RegistrationHelp(name: _fullName.text, email: email, applicantType: _role),
          ]),
        ),
      ]),
    );
  }
}
