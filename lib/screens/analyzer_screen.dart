import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../pose/angle_calculator.dart';
import '../pose/pose_painter.dart';
import '../pose/rep_counter.dart';
import '../utils/input_image_converter.dart';

enum ExerciseMode {
  squats,
  pushups,
  armRaises,
}

extension ExerciseModeX on ExerciseMode {
  String get title => switch (this) {
        ExerciseMode.squats => 'Przysiady (kolana)',
        ExerciseMode.pushups => 'Pompki (łokcie)',
        ExerciseMode.armRaises => 'Unoszenie ramion',
      };

  List<TrackedJoint> get joints => switch (this) {
        ExerciseMode.squats => [
            TrackedJoint.leftKnee,
            TrackedJoint.rightKnee,
          ],
        ExerciseMode.pushups => [
            TrackedJoint.leftElbow,
            TrackedJoint.rightElbow,
          ],
        ExerciseMode.armRaises => [
            TrackedJoint.leftShoulder,
            TrackedJoint.rightShoulder,
          ],
      };
}

class AnalyzerScreen extends StatefulWidget {
  const AnalyzerScreen({super.key, required this.cameras});

  final List<CameraDescription> cameras;

  @override
  State<AnalyzerScreen> createState() => _AnalyzerScreenState();
}

class _AnalyzerScreenState extends State<AnalyzerScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  late final PoseDetector _poseDetector;

  bool _isBusy = false;
  bool _isDetecting = false;
  bool _cameraReady = false;
  String _status = 'Oczekiwanie…';
  String? _error;

  List<Pose> _poses = [];
  List<JointAngle> _angles = [];
  Size _absoluteImageSize = Size.zero;
  InputImageRotation _rotation = InputImageRotation.rotation0deg;

  ExerciseMode _mode = ExerciseMode.squats;
  final RepCounter _repCounter = RepCounter();
  final List<FlSpot> _angleHistory = [];
  double _historyX = 0;

  int _frameCount = 0;
  double _fps = 0;
  double _inferenceMs = 0;
  DateTime _fpsWindowStart = DateTime.now();

  int _cameraIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poseDetector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.base,
      ),
    );
    _initCamera();
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      setState(() {
        _error = 'Brak uprawnień do kamery';
        _status = 'Brak uprawnień';
      });
      return;
    }

    if (widget.cameras.isEmpty) {
      setState(() {
        _error = 'Nie znaleziono kamery';
        _status = 'Brak kamery';
      });
      return;
    }

    _cameraIndex = widget.cameras.indexWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
    );
    if (_cameraIndex < 0) _cameraIndex = 0;

    await _startCamera(widget.cameras[_cameraIndex]);
  }

  Future<void> _startCamera(CameraDescription camera) async {
    await _controller?.dispose();
    final controller = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup:
          Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );

    try {
      await controller.initialize();
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _cameraReady = true;
        _error = null;
        _status = 'Kamera gotowa — naciśnij START';
      });
    } catch (e) {
      setState(() {
        _error = 'Błąd kamery: $e';
        _status = 'Błąd kamery';
        _cameraReady = false;
      });
    }
  }

  Future<void> _toggleDetection() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    if (_isDetecting) {
      await _controller!.stopImageStream();
      setState(() {
        _isDetecting = false;
        _status = 'Zatrzymano';
      });
      return;
    }

    setState(() {
      _isDetecting = true;
      _status = 'Detekcja…';
      _fpsWindowStart = DateTime.now();
      _frameCount = 0;
    });

    await _controller!.startImageStream(_processCameraImage);
  }

  void _reset() {
    _repCounter.reset();
    setState(() {
      _poses = [];
      _angles = [];
      _angleHistory.clear();
      _historyX = 0;
      _fps = 0;
      _inferenceMs = 0;
      _status = _isDetecting ? 'Detekcja…' : 'Zresetowano';
    });
  }

  Future<void> _switchCamera() async {
    if (widget.cameras.length < 2) return;
    final wasDetecting = _isDetecting;
    if (_isDetecting) {
      await _controller?.stopImageStream();
      _isDetecting = false;
    }
    _cameraIndex = (_cameraIndex + 1) % widget.cameras.length;
    setState(() => _cameraReady = false);
    await _startCamera(widget.cameras[_cameraIndex]);
    if (wasDetecting && _cameraReady) {
      await _toggleDetection();
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isBusy || !_isDetecting) return;
    _isBusy = true;

    final camera = widget.cameras[_cameraIndex];
    final inputImage = inputImageFromCameraImage(
      image: image,
      camera: camera,
      deviceOrientation:
          _controller?.value.deviceOrientation ?? DeviceOrientation.portraitUp,
      sensorOrientation: camera.sensorOrientation,
    );

    if (inputImage == null) {
      _isBusy = false;
      return;
    }

    final sw = Stopwatch()..start();
    try {
      final poses = await _poseDetector.processImage(inputImage);
      sw.stop();

      List<JointAngle> angles = [];
      if (poses.isNotEmpty) {
        angles = computeJointAngles(poses.first, _mode.joints);
        if (angles.isNotEmpty) {
          final avg =
              angles.map((a) => a.degrees).reduce((a, b) => a + b) / angles.length;
          _repCounter.update(avg);
          _historyX += 1;
          _angleHistory.add(FlSpot(_historyX, avg));
          if (_angleHistory.length > 60) {
            _angleHistory.removeAt(0);
          }
        }
      }

      _frameCount += 1;
      final elapsed =
          DateTime.now().difference(_fpsWindowStart).inMilliseconds;
      if (elapsed >= 1000) {
        _fps = _frameCount * 1000 / elapsed;
        _frameCount = 0;
        _fpsWindowStart = DateTime.now();
      }

      if (!mounted) return;
      setState(() {
        _poses = poses;
        _angles = angles;
        _inferenceMs = sw.elapsedMilliseconds.toDouble();
        _absoluteImageSize = inputImage.metadata?.size ??
            Size(image.width.toDouble(), image.height.toDouble());
        _rotation = inputImage.metadata?.rotation ?? InputImageRotation.rotation0deg;
        _status = poses.isEmpty
            ? 'Brak sylwetki w kadrze'
            : 'Wykryto pose (${angles.length} kątów)';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _status = 'Błąd inferencji');
      }
    } finally {
      _isBusy = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _startCamera(widget.cameras[_cameraIndex]);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _poseDetector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1419),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2332),
        title: const Text('AI Motion Analyzer'),
        actions: [
          IconButton(
            tooltip: 'Zmień kamerę',
            onPressed: widget.cameras.length > 1 ? _switchCamera : null,
            icon: const Icon(Icons.cameraswitch),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: _buildPreview(),
          ),
          _buildHud(),
          _buildChart(),
          _buildControls(),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (!_cameraReady || _controller == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _controller!.value.previewSize?.height ?? 1,
            height: _controller!.value.previewSize?.width ?? 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(_controller!),
                if (_poses.isNotEmpty)
                  CustomPaint(
                    painter: PosePainter(
                      poses: _poses,
                      absoluteImageSize: _absoluteImageSize,
                      rotation: _rotation,
                      angles: _angles,
                      cameraLensDirection:
                          widget.cameras[_cameraIndex].lensDirection,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHud() {
    final angleText = _angles.isEmpty
        ? '—'
        : _angles
            .map((a) => '${a.joint.label}: ${a.degrees.toStringAsFixed(0)}°')
            .join('  ·  ');

    return Container(
      width: double.infinity,
      color: const Color(0xFF1A2332),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status: $_status',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            angleText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _chip('Powtórzenia: ${_repCounter.reps}'),
              _chip('FPS: ${_fps.toStringAsFixed(1)}'),
              _chip('Inferencja: ${_inferenceMs.toStringAsFixed(0)} ms'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF243044),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    );
  }

  Widget _buildChart() {
    return Container(
      height: 110,
      width: double.infinity,
      color: const Color(0xFF121820),
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: _angleHistory.length < 2
          ? const Center(
              child: Text(
                'Wykres kąta w czasie',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            )
          : LineChart(
              LineChartData(
                minY: 0,
                maxY: 180,
                titlesData: const FlTitlesData(show: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: List.of(_angleHistory),
                    isCurved: true,
                    color: const Color(0xFF4FC3F7),
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0x334FC3F7),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildControls() {
    return Container(
      color: const Color(0xFF1A2332),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Tryb ćwiczenia',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ExerciseMode.values.map((mode) {
              final selected = _mode == mode;
              return ChoiceChip(
                label: Text(mode.title),
                selected: selected,
                onSelected: _isDetecting
                    ? null
                    : (_) {
                        setState(() {
                          _mode = mode;
                          _reset();
                        });
                      },
                selectedColor: const Color(0xFF1E88E5),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontSize: 12,
                ),
                backgroundColor: const Color(0xFF243044),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _cameraReady ? _toggleDetection : null,
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        _isDetecting ? Colors.redAccent : const Color(0xFF2E7D32),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Icon(_isDetecting ? Icons.stop : Icons.play_arrow),
                  label: Text(_isDetecting ? 'STOP' : 'START'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('RESET'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
