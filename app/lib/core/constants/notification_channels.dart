/// An Android notification channel: how the phone shows a notification
/// (heads-up and sound, or quietly in the notification bar), and what the
/// user sees in Settings → Notifications to turn each kind on or off.
typedef NotificationChannelSpec = ({
  String id,
  String name,
  String description,
  bool important,
});

/// The app's two channels. Cloud Functions name one on every push
/// (`android.notification.channelId`, `ANDROID_CHANNEL` in
/// functions/src/constants.js) and the app creates both at start-up — keep
/// the ids in step (test/core/notification_channels_test.dart).
abstract final class NotificationChannels {
  /// High-priority notifications ("Action needed"): pops up over the screen
  /// with sound.
  static const actionNeeded = (
    id: 'action_needed',
    name: 'Action needed',
    description:
        'Things to do now — a contract to sign, your driver has '
        'arrived, a new or changed job, an overdue invoice.',
    important: true,
  );

  /// Everything else: in the notification bar, with the default sound.
  static const updates = (
    id: 'updates',
    name: 'Updates',
    description: 'Order progress, invoices, receipts and reminders.',
    important: false,
  );

  static const all = [actionNeeded, updates];

  /// The channel a push goes to.
  static NotificationChannelSpec forPush({required bool important}) =>
      important ? actionNeeded : updates;
}
