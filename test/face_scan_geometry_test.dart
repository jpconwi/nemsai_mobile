import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nemsai/util/face_scan_geometry.dart';

void main() {
  test('accepts a centered face with small position variation', () {
    expect(
      faceFitsGuide(
          const Rect.fromLTRB(280, 550, 440, 730), const Size(720, 1280),
          rotated: false),
      isTrue,
    );
  });

  test('rejects a face outside the guide center', () {
    expect(
      faceFitsGuide(
          const Rect.fromLTRB(60, 430, 220, 610), const Size(720, 1280),
          rotated: false),
      isFalse,
    );
  });

  test('uses the rotated camera dimensions when fitting a face', () {
    expect(
      faceFitsGuide(
          const Rect.fromLTRB(280, 560, 440, 720), const Size(1280, 720),
          rotated: true),
      isTrue,
    );
  });
}
