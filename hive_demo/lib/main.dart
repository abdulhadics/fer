import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:pytorch_lite/pytorch_lite.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:image/image.dart' as img;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Hive.initFlutter();
  await Hive.openBox('mood_history');

  final cameras = await availableCameras();
  final frontCamera = cameras.firstWhere(
    (camera) => camera.lensDirection == CameraLensDirection.front,
    orElse: () => cameras.first,
  );

  runApp(EmotionTrackerApp(camera: frontCamera));
}

class EmotionTrackerApp extends StatelessWidget {
  final CameraDescription camera;

  const EmotionTrackerApp({Key? key, required this.camera}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Emotion Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.deepPurple,
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: EmotionTrackerScreen(camera: camera),
    );
  }
}

class EmotionTrackerScreen extends StatefulWidget {
  final CameraDescription camera;

  const EmotionTrackerScreen({Key? key, required this.camera}) : super(key: key);

  @override
  _EmotionTrackerScreenState createState() => _EmotionTrackerScreenState();
}

class _EmotionTrackerScreenState extends State<EmotionTrackerScreen> {
  late CameraController _cameraController;
  
  // ── CHANGE 1: was ClassificationModel?, now ModelObjectDetection? ──
  ModelObjectDetection? _detectorModel;
  
  bool _isPredicting = false;
  String _currentEmotion = "Scanning...";
  String _debugRaw = "";
  Timer? _timer;
  Uint8List? _lastProcessedBytes;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _loadModel();
  }

  Future<void> _initializeCamera() async {
    _cameraController = CameraController(
      widget.camera,
      ResolutionPreset.max, // Upgraded from medium to max to fix blurriness
      enableAudio: false,
    );

    await _cameraController.initialize();
    if (!mounted) return;

    setState(() {});

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _processCameraFrame();
    });
  }

  Future<void> _loadModel() async {
    try {
      // ── CHANGE 2: load as object detector, point to best.torchscript ──
      // 8 classes, 640×640 (YOLOv8 default input size)
      _detectorModel = await PytorchLite.loadObjectDetectionModel(
        "assets/best.torchscript",
        8,    // number of classes in data.yaml
        640,
        640,
        labelPath: "assets/labels.txt",
        objectDetectionModelType: ObjectDetectionModelType.yolov8, // Fix model parsing
      );
      debugPrint("Model loaded OK");
    } catch (e) {
      debugPrint("Error loading model: $e");
    }
  }

  Color _getEmotionColor() {
    switch (_currentEmotion) {
      case "Happy":    return Colors.amber;
      case "Sad":      return Colors.blueAccent;
      case "Angry":    return Colors.redAccent;
      case "Surprise": return Colors.cyanAccent;
      case "Fear":     return Colors.deepPurpleAccent;
      case "Neutral":  return Colors.greenAccent;
      case "Disgust":  return Colors.orangeAccent;
      case "Bored":    return Colors.grey;
      default:         return Colors.white54;
    }
  }

  Future<void> _processCameraFrame() async {
    if (_isPredicting || _detectorModel == null || !_cameraController.value.isInitialized) return;

    if (mounted) setState(() => _isPredicting = true);

    try {
      final XFile imageFile = await _cameraController.takePicture();
      final bytes = await File(imageFile.path).readAsBytes();
      
      img.Image? image = img.decodeImage(bytes);
      if (image != null) {
        // ── CHANGE 3: resize to 640×640 to match YOLOv8 input ──
        image = img.copyRotate(image, angle: 270);
        image = img.flipHorizontal(image);
        image = img.copyResize(image, width: 640, height: 640);
        
        final processedBytes = Uint8List.fromList(img.encodeJpg(image));

        // ── CHANGE 4: call getImagePrediction instead of getImagePredictionList ──
        final List<ResultObjectDetection?> predictions =
            await _detectorModel!.getImagePrediction(
          processedBytes,
          minimumScore: 0.25,
          iOUThreshold: 0.45,
        );

        // Pick the detection with the highest confidence score
        ResultObjectDetection? best;
        for (final p in predictions) {
          if (p == null) continue;
          if (best == null || p.score > best.score) best = p;
        }

        String emotion = "No face";
        String debugStr = "";

        if (best != null) {
          // best.className comes from labels.txt; fall back to class index
          emotion = best.className ?? "Class ${best.classIndex}";

          // Show top-3 detections as debug text
          final top = predictions
              .whereType<ResultObjectDetection>()
              .toList()
            ..sort((a, b) => b.score.compareTo(a.score));
          for (final p in top.take(3)) {
            debugStr += "${p.className ?? p.classIndex}:${p.score.toStringAsFixed(2)} ";
          }
        } else {
          debugStr = "no detections above threshold";
        }

        if (mounted) {
          setState(() {
            _currentEmotion = emotion;
            _debugRaw = debugStr;
            _lastProcessedBytes = processedBytes;
          });
        }
      }
      
      final file = File(imageFile.path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint("AI Error: $e");
      if (mounted) setState(() => _currentEmotion = "Error");
    } finally {
      if (mounted) setState(() => _isPredicting = false);
    }
  }

  void _saveMood() {
    if (_currentEmotion == "Scanning..." ||
        _currentEmotion == "No face" ||
        _currentEmotion.contains("Error")) return;

    final box = Hive.box('mood_history');
    box.add({
      'emotion': _currentEmotion,
      'timestamp': DateTime.now().toIso8601String(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Emotion saved: $_currentEmotion'),
        backgroundColor: _getEmotionColor().withOpacity(0.8),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cameraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final emotionColor = _getEmotionColor();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Camera Layer
          if (_cameraController.value.isInitialized)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: size.width,
                height: size.width / _cameraController.value.aspectRatio,
                child: CameraPreview(_cameraController),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),
          
          // 2. Gradient Overlay
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  emotionColor.withOpacity(0.1),
                  Colors.transparent,
                  Colors.black.withOpacity(0.8),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),

          // 3. Face Guide Frame
          Center(
            child: Container(
              width: size.width * 0.7,
              height: size.width * 0.7,
              decoration: BoxDecoration(
                border: Border.all(color: emotionColor.withOpacity(0.3), width: 2),
                borderRadius: BorderRadius.circular(40),
              ),
              child: Stack(
                children: [
                  _buildCorner(Alignment.topLeft, emotionColor),
                  _buildCorner(Alignment.topRight, emotionColor),
                  _buildCorner(Alignment.bottomLeft, emotionColor),
                  _buildCorner(Alignment.bottomRight, emotionColor),
                ],
              ),
            ),
          ),
          
          // 4. Top Bar
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "AI EMOTION TRACKER",
                      style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14),
                    ),
                    IconButton(
                      icon: const Icon(Icons.history_rounded),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (c) => const MoodHistorySheet(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 5. Emotion Result & Save
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: emotionColor.withOpacity(0.5), width: 1.5),
                        ),
                        child: Text(
                          _currentEmotion.toUpperCase(),
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: emotionColor,
                            letterSpacing: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: _saveMood,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emotionColor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                      elevation: 10,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    icon: const Icon(Icons.favorite_rounded),
                    label: const Text("LOG THIS MOMENT", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _debugRaw,
                    style: const TextStyle(fontSize: 8, color: Colors.white24, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
          ),
          
          // 6. Mini preview
          if (_lastProcessedBytes != null)
            Positioned(
              bottom: 20,
              left: 20,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  border: Border.all(color: emotionColor.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_lastProcessedBytes!, fit: BoxFit.cover),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCorner(Alignment align, Color color) {
    return Align(
      alignment: align,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          border: Border(
            top:    (align == Alignment.topLeft    || align == Alignment.topRight)    ? BorderSide(color: color, width: 4) : BorderSide.none,
            bottom: (align == Alignment.bottomLeft || align == Alignment.bottomRight) ? BorderSide(color: color, width: 4) : BorderSide.none,
            left:   (align == Alignment.topLeft    || align == Alignment.bottomLeft)  ? BorderSide(color: color, width: 4) : BorderSide.none,
            right:  (align == Alignment.topRight   || align == Alignment.bottomRight) ? BorderSide(color: color, width: 4) : BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class MoodHistorySheet extends StatelessWidget {
  const MoodHistorySheet({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final box = Hive.box('mood_history');
    
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 15),
          Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
          const Padding(
            padding: EdgeInsets.all(25.0),
            child: Text("YOUR MOOD JOURNEY", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2)),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: box.listenable(),
              builder: (context, Box box, _) {
                if (box.isEmpty) return const Center(child: Text("Start tracking to see your history!"));
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: box.length,
                  itemBuilder: (context, index) {
                    final item = box.getAt(box.length - 1 - index) as Map;
                    final emotion = item['emotion'] as String;
                    final time = DateTime.parse(item['timestamp']);
                    
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _getColorForEmotion(emotion),
                          radius: 5,
                        ),
                        title: Text(emotion, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Text(DateFormat('EEEE, MMM d • h:mm a').format(time), style: const TextStyle(color: Colors.white38)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.white12),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _getColorForEmotion(String emotion) {
    switch (emotion) {
      case "Happy":   return Colors.amber;
      case "Sad":     return Colors.blueAccent;
      case "Angry":   return Colors.redAccent;
      case "Neutral": return Colors.greenAccent;
      case "Bored":   return Colors.grey;
      default:        return Colors.deepPurpleAccent;
    }
  }
}
