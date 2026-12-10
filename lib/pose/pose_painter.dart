import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';

import 'angle_calculator.dart';

class PosePainter extends CustomPainter {
  PosePainter({
    required this.poses,
    required this.absoluteImageSize,
    required this.rotation,
    required this.angles,
    required this.cameraLensDirection,
  });

  final List<Pose> poses;
  final Size absoluteImageSize;
  final InputImageRotation rotation;
  final List<JointAngle> angles;
  final CameraLensDirection cameraLensDirection;

  static const _connections = <List<PoseLandmarkType>>[
    [PoseLandmarkType.nose, PoseLandmarkType.leftEyeInner],
    [PoseLandmarkType.leftEyeInner, PoseLandmarkType.leftEye],
    [PoseLandmarkType.leftEye, PoseLandmarkType.leftEyeOuter],
    [PoseLandmarkType.leftEyeOuter, PoseLandmarkType.leftEar],
    [PoseLandmarkType.nose, PoseLandmarkType.rightEyeInner],
    [PoseLandmarkType.rightEyeInner, PoseLandmarkType.rightEye],
    [PoseLandmarkType.rightEye, PoseLandmarkType.rightEyeOuter],
    [PoseLandmarkType.rightEyeOuter, PoseLandmarkType.rightEar],
    [PoseLandmarkType.leftMouth, PoseLandmarkType.rightMouth],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (poses.isEmpty) return;

    final primaryAngle = angles.isEmpty ? double.nan : angles.first.degrees;
    final skeletonColor = skeletonColorForAngle(primaryAngle);

    final pointPaint = Paint()
      ..color = skeletonColor
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color = skeletonColor
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final arcPaint = Paint()
      ..color = skeletonColor.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    for (final pose in poses) {
      for (final connection in _connections) {
        final a = pose.landmarks[connection[0]];
        final b = pose.landmarks[connection[1]];
        if (a == null || b == null) continue;
        if (a.likelihood < landmarkMinLikelihood ||
            b.likelihood < landmarkMinLikelihood) {
          continue;
        }
        canvas.drawLine(
          _toCanvas(a.x, a.y, size),
          _toCanvas(b.x, b.y, size),
          linePaint,
        );
      }

      for (final landmark in pose.landmarks.values) {
        if (landmark.likelihood < landmarkMinLikelihood) continue;
        canvas.drawCircle(_toCanvas(landmark.x, landmark.y, size), 5, pointPaint);
      }

      for (final angle in angles) {
        final center = _toCanvas(angle.vertex.dx, angle.vertex.dy, size);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: 22),
          -pi / 2,
          (angle.degrees / 180) * pi,
          false,
          arcPaint,
        );
        _drawText(
          canvas,
          '${angle.degrees.toStringAsFixed(0)}°',
          center.translate(12, -28),
          skeletonColor,
        );
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, Color color) {
    final builder = ui.ParagraphBuilder(
      ui.ParagraphStyle(textAlign: TextAlign.left, fontSize: 14),
    )
      ..pushStyle(ui.TextStyle(
        color: color,
        fontWeight: FontWeight.w700,
        background: Paint()..color = const Color(0x99000000),
      ))
      ..addText(text);
    final paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: 80));
    canvas.drawParagraph(paragraph, offset);
  }

  /// Oficjalne mapowanie ML Kit → canvas (bez dodatkowego obrotu X/Y).
  Offset _toCanvas(double x, double y, Size canvasSize) {
    return Offset(
      _translateX(x, canvasSize),
      _translateY(y, canvasSize),
    );
  }

  double _translateX(double x, Size canvasSize) {
    double result;
    switch (rotation) {
      case InputImageRotation.rotation90deg:
        result = x *
            canvasSize.width /
            (Platform.isIOS ? absoluteImageSize.width : absoluteImageSize.height);
      case InputImageRotation.rotation270deg:
        result = canvasSize.width -
            x *
                canvasSize.width /
                (Platform.isIOS
                    ? absoluteImageSize.width
                    : absoluteImageSize.height);
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        result = x * canvasSize.width / absoluteImageSize.width;
    }

    if (cameraLensDirection == CameraLensDirection.front) {
      result = canvasSize.width - result;
    }
    return result;
  }

  double _translateY(double y, Size canvasSize) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return y *
            canvasSize.height /
            (Platform.isIOS ? absoluteImageSize.height : absoluteImageSize.width);
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return y * canvasSize.height / absoluteImageSize.height;
    }
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    return oldDelegate.poses != poses ||
        oldDelegate.angles != angles ||
        oldDelegate.absoluteImageSize != absoluteImageSize ||
        oldDelegate.rotation != rotation ||
        oldDelegate.cameraLensDirection != cameraLensDirection;
  }
}
