import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/camera_capture.dart';
import '../providers/driver_jobs_providers.dart';
import '../../../core/theme/responsive.dart';

/// Cargo-verification capture flow. Uses the in-app camera
/// ([CameraCapture], camera only — no picking existing photos), collects
/// up to four photos and the box's condition (Good / Damaged — the
/// baseline for any later claim), then uploads them to the job and the box.
///
/// Opened by the scanner right after a box's label is read ([afterScan]),
/// so the photo is always filed against the box in the driver's hands —
/// its code and name are shown large to check. Pops `true` once saved.
/// Design: driver_photo_capture/screen.png.
class DriverPhotoCaptureScreen extends ConsumerStatefulWidget {
  const DriverPhotoCaptureScreen({
    super.key,
    required this.jobId,
    required this.boxId,
    this.afterScan = false,
  });

  final String jobId;
  final String boxId;

  /// Opened from the scanner: "Save & scan next" returns to it.
  final bool afterScan;

  @override
  ConsumerState<DriverPhotoCaptureScreen> createState() =>
      _DriverPhotoCaptureScreenState();
}

class _DriverPhotoCaptureScreenState
    extends ConsumerState<DriverPhotoCaptureScreen> {
  static const _maxPhotos = 4;
  final List<Uint8List> _photos = [];
  UnitCondition _condition = UnitCondition.good;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    // Jump straight to the camera on open.
    WidgetsBinding.instance.addPostFrameCallback((_) => _capture());
  }

  Future<void> _capture() async {
    if (_photos.length >= _maxPhotos) return;
    // Our own camera screen — live preview, then Retake / Use photo. Never
    // the gallery: evidence photos must be taken now, at the door.
    final bytes = await CameraCapture.open(
      context,
      title: _condition == UnitCondition.damaged
          ? 'Photograph the damage'
          : 'Photograph the box and its label',
      allowFiles: false,
    );
    if (bytes == null || !mounted) return;
    setState(() => _photos.add(bytes));
  }

  /// Back to the scanner or job this was opened from (or open the job,
  /// from a link), saying whether photos were [saved].
  void _back([bool saved = false]) => context.canPop()
      ? context.pop(saved)
      : context.go('/driver/jobs/${widget.jobId}');

  Future<void> _finish() async {
    if (_photos.isEmpty) {
      _back();
      return;
    }
    setState(() => _uploading = true);
    try {
      final actions = ref.read(driverJobActionsProvider.notifier);
      for (final bytes in _photos) {
        await actions.uploadCapturePhoto(widget.jobId, widget.boxId, bytes,
            condition: _condition);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_photos.length == 1
                  ? 'Photo saved'
                  : '${_photos.length} photos saved')),
        );
        _back(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _uploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final unit = (ref.watch(jobManifestProvider(widget.jobId)).valueOrNull ??
            const <StorageUnit>[])
        .where((u) => u.id == widget.boxId)
        .firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _uploading ? null : _back,
        ),
        title: Column(
          children: [
            Text('Cargo verification',
                style: tt.titleMedium?.copyWith(color: Colors.white)),
            Text('Box capture',
                style: tt.bodySmall?.copyWith(color: Colors.white70)),
          ],
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (unit != null) ...[
                      Text('PHOTOGRAPHING',
                          style: tt.labelSmall?.copyWith(
                              color: AppColors.sky, letterSpacing: 1)),
                      const SizedBox(height: 4),
                      Text(unit.displayCode,
                          style: tt.displaySmall
                              ?.copyWith(color: Colors.white)),
                      const SizedBox(height: 4),
                      Text(
                        [
                          unit.label.isEmpty ? 'Box' : unit.label,
                          if (unit.sizeLabel.isNotEmpty) unit.sizeLabel,
                        ].join(' · '),
                        textAlign: TextAlign.center,
                        style: tt.titleMedium?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      Text('Make sure this label is in the photo.',
                          style:
                              tt.bodySmall?.copyWith(color: Colors.white70)),
                    ] else ...[
                      const Icon(Icons.center_focus_strong,
                          size: 64, color: AppColors.sky),
                      const SizedBox(height: 16),
                      Text('Center cargo inside the frame',
                          style:
                              tt.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                    const SizedBox(height: 24),
                    Text('${_photos.length} / $_maxPhotos Photos',
                        style: tt.titleMedium
                            ?.copyWith(color: Colors.white)),
                  ],
                ),
              ),
            ),
            SegmentedButton<UnitCondition>(
              style: SegmentedButton.styleFrom(
                foregroundColor: Colors.white,
                selectedForegroundColor: AppColors.onAccent,
                selectedBackgroundColor: _condition == UnitCondition.damaged
                    ? AppColors.statusError
                    : AppColors.accent,
                side: const BorderSide(color: Colors.white54),
              ),
              segments: [
                for (final c in UnitCondition.values)
                  ButtonSegment(value: c, label: Text(c.label)),
              ],
              selected: {_condition},
              onSelectionChanged: (picked) =>
                  setState(() => _condition = picked.first),
            ),
            if (_condition == UnitCondition.damaged)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Photograph the damage clearly.',
                    style: tt.bodySmall?.copyWith(color: Colors.white70)),
              ),
            const SizedBox(height: 16),
            // Photo strip.
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var i = 0; i < _maxPhotos; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: i < _photos.length
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(_photos[i],
                                  width: 60, height: 60, fit: BoxFit.cover),
                            )
                          : Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: const Icon(Icons.image_outlined,
                                  color: Colors.white24),
                            ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.buttonHeight),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    onPressed: _photos.length >= _maxPhotos || _uploading
                        ? null
                        : _capture,
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Capture'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        minimumSize: Size(0, context.buttonHeight)),
                    onPressed: _uploading ? null : _finish,
                    icon: _uploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accentDeep),
                          )
                        : const Icon(Icons.check),
                    label: Text(!widget.afterScan
                        ? 'Done'
                        : _photos.isEmpty
                            ? 'Skip'
                            : 'Save & scan next'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
