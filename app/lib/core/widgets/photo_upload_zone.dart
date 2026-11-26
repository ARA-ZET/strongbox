import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_colors.dart';
import 'camera_capture.dart';

/// Dashed-border upload zone. Tap to pick photos; shows thumbnails once added.
/// With [cameraOnly], a tap opens the in-app camera instead and adds one
/// photo per tap — nothing can be picked from the gallery (drivers).
class PhotoUploadZone extends StatelessWidget {
  const PhotoUploadZone({
    super.key,
    required this.onPhotosSelected,
    this.photos = const [],
    this.label = 'Tap to photograph or upload',
    this.cameraOnly = false,
  });

  /// Called with the picked images' bytes.
  final ValueChanged<List<Uint8List>> onPhotosSelected;

  /// Already-selected photo bytes, rendered as thumbnails.
  final List<Uint8List> photos;

  final String label;

  /// Take photos with the camera only — never choose existing ones.
  final bool cameraOnly;

  Future<void> _pick(BuildContext context) async {
    if (cameraOnly) {
      final shot = await CameraCapture.open(context, allowFiles: false);
      if (shot != null) onPhotosSelected([shot]);
      return;
    }
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;
    final bytes = await Future.wait(picked.map((f) => f.readAsBytes()));
    onPhotosSelected(bytes);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(
        painter: _DashedBorderPainter(),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          child: photos.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.photo_camera_outlined,
                        size: 32, color: AppColors.textSecondary),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final photo in photos)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          photo,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child:
                          const Icon(Icons.add, color: AppColors.textSecondary),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    final path = Path()..addRRect(rrect);

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dashWidth),
          paint,
        );
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
