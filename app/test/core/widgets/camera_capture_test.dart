import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/widgets/camera_capture.dart';
import 'package:strong_box/core/widgets/photo_upload_zone.dart';

void main() {
  tearDown(() => CameraCapture.listCameras = availableCameras);

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: CameraCapture(title: 'Box photo')));
    await tester.pumpAndSettle();
  }

  testWidgets('with no camera it offers choosing a photo instead',
      (tester) async {
    CameraCapture.listCameras = () async => const [];
    await pump(tester);
    expect(find.text('No camera found on this device.'), findsOneWidget);
    expect(find.text('Choose a photo instead'), findsOneWidget);
    expect(find.bySemanticsLabel('Take photo'), findsNothing); // no shutter
  });

  testWidgets('a blocked camera says how to allow it', (tester) async {
    CameraCapture.listCameras =
        () async => throw CameraException('CameraAccessDenied', 'denied');
    await pump(tester);
    expect(find.textContaining('Camera access is blocked'), findsOneWidget);
    expect(find.text('Try the camera again'), findsOneWidget);
  });

  testWidgets('camera-only never offers the gallery (drivers)', (tester) async {
    CameraCapture.listCameras = () async =>
        throw CameraException('CameraAccessDenied', 'denied');
    await tester.pumpWidget(
      const MaterialApp(
        home: CameraCapture(title: 'Box photo', allowFiles: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Camera access is blocked'), findsOneWidget);
    expect(find.textContaining('choose a photo'), findsNothing);
    expect(find.text('Choose a photo instead'), findsNothing);
    expect(find.text('Try the camera again'), findsOneWidget);
  });

  testWidgets('a camera-only upload zone opens the camera, not the gallery', (
    tester,
  ) async {
    CameraCapture.listCameras = () async => const [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PhotoUploadZone(
            cameraOnly: true,
            label: 'Tap to photograph the issue',
            onPhotosSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Tap to photograph the issue'));
    await tester.pumpAndSettle();
    expect(find.byType(CameraCapture), findsOneWidget);
    expect(find.text('No camera found on this device.'), findsOneWidget);
    expect(find.text('Choose a photo instead'), findsNothing);
  });
}
