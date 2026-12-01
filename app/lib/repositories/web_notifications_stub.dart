// Stands in for web_notifications.dart outside the browser.

void listen() {}

Future<bool> show({
  required String tag,
  required String title,
  required String body,
  required String? route,
  required bool important,
}) async => false;

Stream<String> get taps => const Stream.empty();

bool get standalone => false;
