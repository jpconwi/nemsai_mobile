import 'dart:math' as math;
import 'dart:ui';

bool faceFitsGuide(Rect bounds, Size imageSize, {required bool rotated}) {
  final width = rotated ? imageSize.height : imageSize.width;
  final height = rotated ? imageSize.width : imageSize.height;
  if (width <= 0 || height <= 0) return false;

  final cropSize = math.min(width, height);
  final cropX = (width - cropSize) / 2;
  final cropY = (height - cropSize) / 2;
  final left = (bounds.left - cropX) / cropSize;
  final top = (bounds.top - cropY) / cropSize;
  final right = (bounds.right - cropX) / cropSize;
  final bottom = (bounds.bottom - cropY) / cropSize;
  final centerX = (left + right) / 2;
  final centerY = (top + bottom) / 2;

  return left >= 0.06 &&
      top >= 0.06 &&
      right <= 0.94 &&
      bottom <= 0.94 &&
      (centerX - 0.5).abs() <= 0.15 &&
      (centerY - 0.5).abs() <= 0.15 &&
      right - left >= 0.18 &&
      right - left <= 0.88 &&
      bottom - top >= 0.2 &&
      bottom - top <= 0.9;
}
