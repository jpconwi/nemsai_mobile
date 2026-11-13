/// In-app front-camera selfie scanner with automatic on-device face framing.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../theme.dart';
import '../util/face_scan_geometry.dart';
import '../util/image_tools.dart';

class FaceScanScreen extends StatefulWidget {
  const FaceScanScreen({super.key});

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen> {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.1,
    ),
  );

  CameraController? _controller;
  bool _starting = false;
  bool _capturing = false;
  bool _processing = false;
  bool _autoCaptureAvailable = true;
  int _readyFrames = 0;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  String _status = 'Center your face inside the guide.';
  String _error = '';

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  @override
  void dispose() {
    unawaited(_detector.close());
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(_disposeCamera(controller));
    super.dispose();
  }

  Future<void> _disposeCamera(CameraController controller) async {
    if (controller.value.isStreamingImages) {
      try {
        await controller.stopImageStream();
      } on CameraException {
        // Continue disposing if the camera stream already stopped.
      }
    }
    try {
      await controller.dispose();
    } on CameraException {
      // The route is closing; no camera resources should remain active.
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _error = '';
    });
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('NoCamera', 'No camera was found.');
      }
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => throw CameraException(
            'NoFrontCamera', 'No front camera was found.'),
      );
      controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      _autoCaptureAvailable = true;
      _readyFrames = 0;
      await controller.startImageStream(_processCameraImage);
      if (mounted) setState(() => _starting = false);
    } on CameraException catch (error) {
      _controller = null;
      if (controller != null) await _disposeCamera(controller);
      if (mounted) {
        setState(() {
          _starting = false;
          _error = error.code == 'CameraAccessDenied'
              ? 'Allow camera access in your phone settings, then try again.'
              : 'The front camera could not start. Try again or close this screen.';
        });
      }
    } catch (_) {
      _controller = null;
      if (controller != null) await _disposeCamera(controller);
      if (mounted) {
        setState(() {
          _starting = false;
          _error =
              'The front camera could not start. Try again or close this screen.';
        });
      }
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_processing || _capturing || !_autoCaptureAvailable || !mounted) return;
    final now = DateTime.now();
    if (now.difference(_lastFrame).inMilliseconds < 140) return;
    _lastFrame = now;
    _processing = true;
    try {
      final controller = _controller;
      if (controller == null) return;
      final input = _inputImageFromCameraImage(image, controller);
      if (input == null) {
        _disableAutoCapture(
            'Automatic face detection is unavailable. You can still take a selfie manually.');
        return;
      }
      final faces = await _detector.processImage(input);
      if (!mounted || _capturing) return;

      final rotation = input.metadata!.rotation;
      final rotated = rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg;
      final fits = faces.length == 1 &&
          faceFitsGuide(
            faces.single.boundingBox,
            input.metadata!.size,
            rotated: rotated,
          );
      if (faces.length > 1) {
        _readyFrames = 0;
        _setStatus('Only one face can be in the frame.');
      } else if (faces.isEmpty) {
        _readyFrames = 0;
        _setStatus('Move your face into the guide.');
      } else if (fits) {
        _readyFrames++;
        _setStatus('Face centered. Capturing automatically…');
        if (_readyFrames >= 4) await _capture();
      } else {
        _readyFrames = math.max(0, _readyFrames - 1);
        _setStatus('Move closer and center your face in the guide.');
      }
    } catch (_) {
      _disableAutoCapture(
          'Automatic face detection is unavailable. You can still take a selfie manually.');
    } finally {
      _processing = false;
    }
  }

  void _setStatus(String status) {
    if (mounted && _status != status) setState(() => _status = status);
  }

  void _disableAutoCapture(String message) {
    if (!_autoCaptureAvailable) return;
    _autoCaptureAvailable = false;
    _readyFrames = 0;
    final controller = _controller;
    if (controller != null && controller.value.isStreamingImages) {
      unawaited(_stopImageStream(controller));
    }
    if (mounted) setState(() => _status = message);
  }

  Future<void> _stopImageStream(CameraController controller) async {
    try {
      await controller.stopImageStream();
    } on CameraException {
      if (mounted) {
        setState(() {
          _error = 'Automatic scanning stopped. Use the manual capture button.';
          _status = _error;
        });
      }
    }
  }

  InputImage? _inputImageFromCameraImage(
      CameraImage image, CameraController controller) {
    final camera = controller.description;
    final rotation = _imageRotation(camera, controller.value.deviceOrientation);
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;
    final Uint8List bytes;
    var resolvedFormat = format;
    if (image.planes.length == 1) {
      bytes = image.planes.first.bytes;
    } else if (Platform.isAndroid &&
        (format == InputImageFormat.yuv_420_888 ||
            format == InputImageFormat.yv12) &&
        image.planes.length == 3) {
      bytes = _convertYuv420ToNv21(image);
      resolvedFormat = InputImageFormat.nv21;
    } else {
      return null;
    }
    if ((Platform.isAndroid && resolvedFormat != InputImageFormat.nv21) ||
        (Platform.isIOS && resolvedFormat != InputImageFormat.bgra8888)) {
      return null;
    }
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: resolvedFormat,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  InputImageRotation? _imageRotation(
      CameraDescription camera, DeviceOrientation orientation) {
    if (Platform.isIOS) {
      return InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    }
    const degrees = <DeviceOrientation, int>{
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };
    final compensation = degrees[orientation];
    if (compensation == null) return null;
    final rotation = camera.lensDirection == CameraLensDirection.front
        ? (camera.sensorOrientation + compensation) % 360
        : (camera.sensorOrientation - compensation + 360) % 360;
    return InputImageRotationValue.fromRawValue(rotation);
  }

  Uint8List _convertYuv420ToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final ySize = width * height;
    final output = Uint8List(ySize + ySize ~/ 2);
    final yPlane = image.planes[0];
    var target = 0;
    for (var row = 0; row < height; row++) {
      final start = row * yPlane.bytesPerRow;
      output.setRange(target, target + width, yPlane.bytes, start);
      target += width;
    }

    final uPlane = image.planes[1];
    final vPlane = image.planes[2];
    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;
    var uvTarget = ySize;
    for (var row = 0; row < height ~/ 2; row++) {
      final uStart = row * uPlane.bytesPerRow;
      final vStart = row * vPlane.bytesPerRow;
      for (var column = 0; column < width ~/ 2; column++) {
        output[uvTarget++] = vPlane.bytes[vStart + column * vPixelStride];
        output[uvTarget++] = uPlane.bytes[uStart + column * uPixelStride];
      }
    }
    return output;
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _capturing || !controller.value.isInitialized) {
      return;
    }
    setState(() {
      _capturing = true;
      _status = 'Saving your selfie…';
      _error = '';
    });
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final shot = await controller.takePicture();
      final directory = await getTemporaryDirectory();
      final path = await cropCenterSquareToFile(
        src: shot.path,
        dst:
            '${directory.path}/face-selfie-${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      try {
        await File(shot.path).delete();
      } on FileSystemException {
        // The cropped file is still usable if the camera plugin already removed its temporary photo.
      }
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(File(path));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _readyFrames = 0;
        _status = 'Could not save the selfie. Try again.';
      });
      final controller = _controller;
      if (_autoCaptureAvailable &&
          controller != null &&
          !controller.value.isStreamingImages) {
        try {
          await controller.startImageStream(_processCameraImage);
        } on CameraException {
          _disableAutoCapture(
              'Automatic capture stopped. You can still take a selfie manually.');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready =
        controller != null && controller.value.isInitialized && !_starting;
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, constraints) {
        final guideWidth = math.min(constraints.maxWidth * 0.72, 300.0);
        final guideHeight = guideWidth * 1.18;
        final guide = Rect.fromCenter(
          center:
              Offset(constraints.maxWidth / 2, constraints.maxHeight * 0.43),
          width: guideWidth,
          height: guideHeight,
        );
        return Stack(fit: StackFit.expand, children: [
          if (ready) _preview(controller) else const SizedBox.expand(),
          if (ready)
            CustomPaint(
                painter: _FaceGuidePainter(
                    guide, _readyFrames > 0 ? C.gold : Colors.white)),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(children: [
                  IconButton(
                    onPressed:
                        _capturing ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Close face scan',
                  ),
                  const Expanded(
                    child: Text(
                      'Face scan',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 48),
                ]),
              ),
            ),
          ),
          if (ready)
            Positioned(
              left: 20,
              right: 20,
              top: guide.bottom + 14,
              child: const Text(
                'Center your face in the guide. Your selfie captures automatically when one face is framed.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
              ),
            ),
          if (_starting)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else if (!ready && _error.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _startCamera, child: const Text('Try again')),
                ]),
              ),
            ),
          if (ready)
            Positioned(
              left: 20,
              right: 20,
              bottom: 118,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    _status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          if (ready)
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    GestureDetector(
                      onTap: _capturing ? null : _capture,
                      child: Semantics(
                        button: true,
                        label: 'Capture selfie for administrator review',
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: C.gold, width: 4),
                          ),
                          child: _capturing
                              ? const Padding(
                                  padding: EdgeInsets.all(18),
                                  child:
                                      CircularProgressIndicator(strokeWidth: 3),
                                )
                              : const Icon(Icons.camera_alt_outlined,
                                  color: C.blueDeep),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Capture manually for administrator review',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ]),
                ),
              ),
            ),
        ]);
      }),
    );
  }

  Widget _preview(CameraController controller) {
    final previewSize = controller.value.previewSize ?? const Size(1280, 720);
    final width = math.min(previewSize.width, previewSize.height);
    final height = math.max(previewSize.width, previewSize.height);
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
            width: width, height: height, child: CameraPreview(controller)),
      ),
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter(this.guide, this.color);

  final Rect guide;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outside = Path()..addRect(Offset.zero & size);
    final inside = Path()..addOval(guide);
    canvas.drawPath(
      Path.combine(PathOperation.difference, outside, inside),
      Paint()..color = const Color(0x88000000),
    );
    canvas.drawOval(
      guide,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_FaceGuidePainter oldDelegate) =>
      oldDelegate.guide != guide || oldDelegate.color != color;
}
