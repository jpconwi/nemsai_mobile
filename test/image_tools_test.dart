import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nemsai/util/image_tools.dart';

void main() {
  test('center-square crop keeps the middle of a landscape image', () async {
    final directory =
        await Directory.systemTemp.createTemp('nemsai-crop-test-');
    addTearDown(() => directory.delete(recursive: true));

    final source = img.Image(width: 120, height: 80);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, x, y, 0);
      }
    }
    final sourcePath = '${directory.path}/source.png';
    final outputPath = '${directory.path}/square.jpg';
    await File(sourcePath).writeAsBytes(img.encodePng(source));

    final path = await cropCenterSquareToFile(
        src: sourcePath, dst: outputPath, maxSide: 120);
    final cropped = img.decodeImage(await File(path).readAsBytes())!;

    expect(cropped.width, 80);
    expect(cropped.height, 80);
    expect(cropped.getPixel(0, 0).r, closeTo(20, 2));
    expect(cropped.getPixel(79, 0).r, closeTo(99, 2));
  });
}
