/// selfie_capture.dart - consent + one front-facing selfie + an instant AI framing check.
/// Used by the personal Gmail registration and the NEMSU account setup (like the website's face scan).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/auth_state.dart';
import '../config.dart';
import '../screens/face_scan_screen.dart';
import '../theme.dart';
import '../util/image_tools.dart';

class SelfieCapture extends StatefulWidget {
  const SelfieCapture({
    super.key,
    required this.file,
    required this.consent,
    required this.onConsentChanged,
    required this.onChanged,
    this.disabled = false,
  });

  final File? file;
  final bool consent;
  final ValueChanged<bool> onConsentChanged;
  final ValueChanged<File?> onChanged;
  final bool disabled;

  @override
  State<SelfieCapture> createState() => _SelfieCaptureState();
}

class _SelfieCaptureState extends State<SelfieCapture> {
  bool _checking = false;
  bool _passed = false;
  String _status = '';
  String _error = '';

  Future<void> _take() async {
    setState(() => _error = '');
    try {
      final photo = await Navigator.of(context).push<File>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const FaceScanScreen()),
      );
      if (!mounted || photo == null) return;
      var path = photo.path;
      if (sniffImage(path) == null) {
        setState(() => _error = 'Please take a JPG, PNG or WEBP photo.');
        return;
      }
      if (File(path).lengthSync() > AppConfig.maxImageBytes) {
        path = await shrinkToJpeg(path, '${path}_small.jpg');
      }
      if (File(path).lengthSync() > AppConfig.maxImageBytes) {
        setState(() => _error = 'The selfie must be 5 MB or smaller.');
        return;
      }
      final file = File(path);
      widget.onChanged(file);
      await _check(file);
    } catch (_) {
      if (mounted) setState(() => _error = 'The camera could not be opened. Allow camera access and try again.');
    }
  }

  Future<void> _check(File file) async {
    setState(() {
      _checking = true;
      _passed = false;
      _status = 'Checking your selfie…';
    });
    try {
      final idToken = await context.read<AuthState>().freshIdToken();
      if (idToken == null) throw ApiError(401, 'Your Google sign-in expired. Go back and sign in again.');
      final form = await api.buildForm(
        {'id_token': idToken, 'consent': 'true'},
        files: {'frame': toUpload(file, 'selfie-check')},
      );
      final r = await api.postForm('/api/auth/mobile/register/face-check', form);
      if (!mounted) return;
      final ready = r['ready'] == true;
      setState(() {
        _passed = ready;
        _status = ready
            ? 'Face check passed. Your selfie looks good.'
            : '${r['instruction'] ?? 'Face the camera in good light, then retake the selfie.'} '
                'You can retake it, or submit it for administrator review.';
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _passed = false;
        _status = e.status == 401
            ? e.message
            : 'The face check is unavailable right now. An administrator will review your selfie.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _passed = false;
        _status = 'The face check is unavailable right now. An administrator will review your selfie.';
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final off = widget.disabled;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Face scan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.blueDeep)),
      const SizedBox(height: 4),
      const Text('Use the in-app front camera. The selfie captures automatically when your face is centered.',
          style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.35)),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: widget.consent,
        onChanged: off ? null : (v) => widget.onConsentChanged(v ?? false),
        title: const Text(
          'I consent to on-device face detection for selfie framing and to the configured AI provider checking '
          'only the captured photo’s face visibility and framing. One front-facing selfie is saved with my account '
          'for administrator review. The AI does not identify me or compare my face to any document.',
          style: TextStyle(fontSize: 12.5, height: 1.35, color: C.muted),
        ),
      ),
      const SizedBox(height: 6),
      Center(
        child: widget.file == null
            ? const CircleAvatar(
                radius: 46,
                backgroundColor: C.blueSoft,
                child: Icon(Icons.face_outlined, size: 46, color: C.blue),
              )
            : CircleAvatar(radius: 46, backgroundImage: FileImage(widget.file!)),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: (off || _checking || !widget.consent) ? null : _take,
          icon: const Icon(Icons.photo_camera_outlined, size: 20),
          label: Text(widget.file == null ? 'Start face scan' : 'Retake selfie'),
        ),
      ),
      if (!widget.consent)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Tick the consent box to enable the camera.', style: TextStyle(color: C.muted, fontSize: 12.5)),
        ),
      if (_error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_error, style: const TextStyle(color: C.error, fontSize: 13)),
        ),
      if (_checking || _status.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_checking)
              const Padding(
                padding: EdgeInsets.only(right: 8, top: 2),
                child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 1),
                child: Icon(_passed ? Icons.check_circle : Icons.info_outline,
                    size: 16, color: _passed ? const Color(0xFF1E6B2A) : C.muted),
              ),
            Expanded(
              child: Text(_status,
                  style: TextStyle(color: _passed ? const Color(0xFF1E6B2A) : C.muted, fontSize: 12.5, height: 1.35)),
            ),
          ]),
        ),
    ]);
  }
}
