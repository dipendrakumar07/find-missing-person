import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class CroppedPhotoResult {
  final File file;
  final String dataUri;
  final Uint8List bytes;

  CroppedPhotoResult({
    required this.file,
    required this.dataUri,
    required this.bytes,
  });
}

class CirclePhotoCropperDialog extends StatefulWidget {
  final File imageFile;

  const CirclePhotoCropperDialog({
    super.key,
    required this.imageFile,
  });

  static Future<CroppedPhotoResult?> show({
    required BuildContext context,
    required File imageFile,
  }) {
    return showDialog<CroppedPhotoResult>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CirclePhotoCropperDialog(imageFile: imageFile),
    );
  }

  @override
  State<CirclePhotoCropperDialog> createState() => _CirclePhotoCropperDialogState();
}

class _CirclePhotoCropperDialogState extends State<CirclePhotoCropperDialog> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformController = TransformationController();

  int _rotationQuarterTurns = 0;
  bool _isProcessing = false;

  void _rotatePhoto() {
    setState(() {
      _rotationQuarterTurns = (_rotationQuarterTurns + 1) % 4;
      _transformController.value = Matrix4.identity();
    });
  }

  void _resetTransform() {
    setState(() {
      _rotationQuarterTurns = 0;
      _transformController.value = Matrix4.identity();
    });
  }

  Future<void> _captureCrop() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // 1. Wait a frame to ensure clean repaint
      await Future.delayed(const Duration(milliseconds: 50));

      final boundary = _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Crop boundary context not found');
      }

      // Render at 2.0 pixel ratio for high-density circular avatar
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception('Failed to encode cropped image');
      }

      final Uint8List bytes = byteData.buffer.asUint8List();

      // Write to temp directory
      final tempDir = Directory.systemTemp;
      final fileName = 'profile_crop_${DateTime.now().millisecondsSinceEpoch}.png';
      final croppedFile = File('${tempDir.path}/$fileName');
      await croppedFile.writeAsBytes(bytes);

      // Create standard data URI for instant web & local rendering
      final base64String = base64Encode(bytes);
      final dataUri = 'data:image/png;base64,$base64String';

      if (!mounted) return;
      Navigator.of(context).pop(CroppedPhotoResult(
        file: croppedFile,
        dataUri: dataUri,
        bytes: bytes,
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to crop photo: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final double cropSize = math.min(screenSize.width - 64, 270.0);

    return Dialog(
      backgroundColor: const Color(0xFF0F172A), // Sleek deep slate backdrop
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  tooltip: 'Cancel',
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text(
                    'Crop Profile Picture',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _rotatePhoto,
                  icon: const Icon(Icons.rotate_right_rounded, color: Color(0xFF38BDF8)),
                  tooltip: 'Rotate 90°',
                ),
                IconButton(
                  onPressed: _resetTransform,
                  icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70),
                  tooltip: 'Reset',
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFF1E293B)),

          // 2. Interactive Circular Crop Area
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // RepaintBoundary wrapping the circular avatar
                  RepaintBoundary(
                    key: _cropKey,
                    child: ClipOval(
                      child: Container(
                        width: cropSize,
                        height: cropSize,
                        color: Colors.black,
                        child: RotatedBox(
                          quarterTurns: _rotationQuarterTurns,
                          child: InteractiveViewer(
                            transformationController: _transformController,
                            boundaryMargin: const EdgeInsets.all(250),
                            minScale: 0.5,
                            maxScale: 4.5,
                            panEnabled: true,
                            scaleEnabled: true,
                            child: Image.file(
                              widget.imageFile,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Overlay guideline ring
                  IgnorePointer(
                    child: Container(
                      width: cropSize,
                      height: cropSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. User Guidance
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.pinch_rounded, size: 16, color: Color(0xFF94A3B8)),
                SizedBox(width: 8),
                Text(
                  'Pinch to zoom · Drag to adjust avatar',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFF1E293B)),

          // 4. Action Buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isProcessing ? null : () => Navigator.of(context).pop(null),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF94A3B8),
                      side: const BorderSide(color: Color(0xFF334155)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _captureCrop,
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isProcessing ? 'Cropping...' : 'Crop & Set Photo',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED), // Royal Violet
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
