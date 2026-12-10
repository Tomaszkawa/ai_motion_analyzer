import 'dart:math';
import 'dart:ui' show Color, Offset;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Kąt w stawie B utworzony przez punkty A–B–C (stopnie).
/// Wzór z instrukcji: θ = arccos((BA · BC) / (|BA| · |BC|)) × 180 / π
double calculateAngle(Point<double> a, Point<double> b, Point<double> c) {
  final ba = Point(a.x - b.x, a.y - b.y);
  final bc = Point(c.x - b.x, c.y - b.y);

  final dot = ba.x * bc.x + ba.y * bc.y;
  final magBA = sqrt(ba.x * ba.x + ba.y * ba.y);
  final magBC = sqrt(bc.x * bc.x + bc.y * bc.y);

  if (magBA == 0 || magBC == 0) return double.nan;

  final cosAngle = (dot / (magBA * magBC)).clamp(-1.0, 1.0);
  return acos(cosAngle) * 180 / pi;
}

enum TrackedJoint {
  leftElbow,
  rightElbow,
  leftKnee,
  rightKnee,
  leftShoulder,
  rightShoulder,
}

extension TrackedJointLabel on TrackedJoint {
  String get label => switch (this) {
        TrackedJoint.leftElbow => 'L łokieć',
        TrackedJoint.rightElbow => 'P łokieć',
        TrackedJoint.leftKnee => 'L kolano',
        TrackedJoint.rightKnee => 'P kolano',
        TrackedJoint.leftShoulder => 'L bark',
        TrackedJoint.rightShoulder => 'P bark',
      };
}

class JointAngle {
  const JointAngle({
    required this.joint,
    required this.degrees,
    required this.vertex,
  });

  final TrackedJoint joint;
  final double degrees;
  final Offset vertex;
}

const double landmarkMinLikelihood = 0.5;

PoseLandmark? _lm(Pose pose, PoseLandmarkType type) {
  final landmark = pose.landmarks[type];
  if (landmark == null) return null;
  if (landmark.likelihood < landmarkMinLikelihood) return null;
  return landmark;
}

Point<double>? _point(PoseLandmark? landmark) {
  if (landmark == null) return null;
  return Point(landmark.x, landmark.y);
}

JointAngle? angleForJoint(Pose pose, TrackedJoint joint) {
  late final PoseLandmarkType aType;
  late final PoseLandmarkType bType;
  late final PoseLandmarkType cType;

  switch (joint) {
    case TrackedJoint.leftElbow:
      aType = PoseLandmarkType.leftShoulder;
      bType = PoseLandmarkType.leftElbow;
      cType = PoseLandmarkType.leftWrist;
    case TrackedJoint.rightElbow:
      aType = PoseLandmarkType.rightShoulder;
      bType = PoseLandmarkType.rightElbow;
      cType = PoseLandmarkType.rightWrist;
    case TrackedJoint.leftKnee:
      aType = PoseLandmarkType.leftHip;
      bType = PoseLandmarkType.leftKnee;
      cType = PoseLandmarkType.leftAnkle;
    case TrackedJoint.rightKnee:
      aType = PoseLandmarkType.rightHip;
      bType = PoseLandmarkType.rightKnee;
      cType = PoseLandmarkType.rightAnkle;
    case TrackedJoint.leftShoulder:
      aType = PoseLandmarkType.leftElbow;
      bType = PoseLandmarkType.leftShoulder;
      cType = PoseLandmarkType.leftHip;
    case TrackedJoint.rightShoulder:
      aType = PoseLandmarkType.rightElbow;
      bType = PoseLandmarkType.rightShoulder;
      cType = PoseLandmarkType.rightHip;
  }

  final a = _point(_lm(pose, aType));
  final bLm = _lm(pose, bType);
  final b = _point(bLm);
  final c = _point(_lm(pose, cType));
  if (a == null || b == null || c == null || bLm == null) return null;

  final degrees = calculateAngle(a, b, c);
  if (degrees.isNaN) return null;

  return JointAngle(
    joint: joint,
    degrees: degrees,
    vertex: Offset(bLm.x, bLm.y),
  );
}

List<JointAngle> computeJointAngles(Pose pose, List<TrackedJoint> joints) {
  final result = <JointAngle>[];
  for (final joint in joints) {
    final angle = angleForJoint(pose, joint);
    if (angle != null) result.add(angle);
  }
  return result;
}

/// Kolor szkieletu zależny od kąta (lab: zmiana koloru zależnie od kąta).
Color skeletonColorForAngle(double degrees) {
  if (degrees.isNaN) return const Color(0xFF90A4AE);
  if (degrees < 60) return const Color(0xFFE53935); // ostry / głęboki
  if (degrees < 100) return const Color(0xFFFB8C00); // środkowy
  if (degrees < 150) return const Color(0xFF43A047); // prawie prosty
  return const Color(0xFF1E88E5); // wyprostowany
}
