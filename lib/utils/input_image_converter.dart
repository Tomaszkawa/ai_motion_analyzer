import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';

InputImage? inputImageFromCameraImage({
  required CameraImage image,
  required CameraDescription camera,
  required DeviceOrientation deviceOrientation,
  required int sensorOrientation,
}) {
  final rotation = _rotationCompensation(
    camera: camera,
    deviceOrientation: deviceOrientation,
    sensorOrientation: sensorOrientation,
  );
  if (rotation == null) return null;

  final format = InputImageFormatValue.fromRawValue(image.format.raw);
  if (format == null) return null;

  // On Android we typically get nv21; on iOS bgra8888.
  if (Platform.isAndroid && format != InputImageFormat.nv21) return null;
  if (Platform.isIOS && format != InputImageFormat.bgra8888) return null;

  if (image.planes.isEmpty) return null;

  final WriteBuffer allBytes = WriteBuffer();
  for (final plane in image.planes) {
    allBytes.putUint8List(plane.bytes);
  }
  final bytes = allBytes.done().buffer.asUint8List();

  final plane = image.planes.first;

  return InputImage.fromBytes(
    bytes: bytes,
    metadata: InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: plane.bytesPerRow,
    ),
  );
}

InputImageRotation? _rotationCompensation({
  required CameraDescription camera,
  required DeviceOrientation deviceOrientation,
  required int sensorOrientation,
}) {
  final orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  final rotationCompensation = orientations[deviceOrientation];
  if (rotationCompensation == null) return null;

  if (Platform.isIOS) {
    return InputImageRotationValue.fromRawValue(sensorOrientation);
  }

  var compensation = rotationCompensation;
  if (camera.lensDirection == CameraLensDirection.front) {
    compensation = (sensorOrientation + compensation) % 360;
  } else {
    compensation = (sensorOrientation - compensation + 360) % 360;
  }
  return InputImageRotationValue.fromRawValue(compensation);
}
