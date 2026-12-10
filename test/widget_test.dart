import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:ai_motion_analyzer/pose/angle_calculator.dart';

void main() {
  test('calculateAngle returns ~90 for orthogonal vectors', () {
    final angle = calculateAngle(
      const Point(0, 0),
      const Point(0, 1),
      const Point(1, 1),
    );
    expect(angle, closeTo(90, 0.01));
  });

  test('calculateAngle returns nan for zero vector', () {
    final angle = calculateAngle(
      const Point(1, 1),
      const Point(1, 1),
      const Point(2, 2),
    );
    expect(angle.isNaN, isTrue);
  });
}
