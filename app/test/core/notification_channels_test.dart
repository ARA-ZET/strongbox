import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/constants/notification_channels.dart';

/// Cloud Functions name a channel on every push (functions/src/push.js);
/// the app creates them. A renamed id on one side would drop pushes into
/// Android's catch-all "Miscellaneous" channel.
void main() {
  test('the channels match the ones Cloud Functions push to', () {
    final constants = File('../functions/src/constants.js').readAsStringSync();
    final match = RegExp(
      r'ANDROID_CHANNEL = \{ important: "([a-z_]+)", normal: "([a-z_]+)" \}',
    ).firstMatch(constants);
    expect(match, isNotNull, reason: 'ANDROID_CHANNEL in constants.js');
    expect(match!.group(1), NotificationChannels.actionNeeded.id);
    expect(match.group(2), NotificationChannels.updates.id);
    expect(NotificationChannels.forPush(important: true).important, isTrue);
  });

  test('Android falls back to Updates and has the status-bar icon', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      manifest,
      contains(
        'default_notification_channel_id"\n'
        '            android:value="${NotificationChannels.updates.id}"',
      ),
    );
    expect(manifest, contains('@drawable/ic_notification'));
    expect(manifest, contains('android:label="StrongBox"'));
    expect(
      File(
        'android/app/src/main/res/drawable/ic_notification.xml',
      ).existsSync(),
      isTrue,
    );
  });
}
