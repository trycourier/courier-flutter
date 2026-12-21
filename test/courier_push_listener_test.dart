import 'package:courier_flutter/courier_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Sends an event the way the native side does, and returns Dart's reply to it
Future<Object?> _sendEvent(String method, Object? arguments) async {
  const codec = StandardMethodCodec();
  Object? reply;
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
    'courier_flutter_events',
    codec.encodeMethodCall(MethodCall(method, arguments)),
    (data) => reply = data == null ? null : codec.decodeEnvelope(data),
  );
  return reply;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The native side keeps a clicked push until this reply is true
  group('Clicked push reply', () {
    setUp(() => Courier.shared.removeAllPushListeners());
    tearDown(() => Courier.shared.removeAllPushListeners());

    test('false when there is no listener', () async {
      expect(await _sendEvent('push.clicked', {'title': 'Hi'}), false);
    });

    test('false when the listener only handles delivered pushes', () async {
      await Courier.shared.addPushListener(onPushDelivered: (_) {});
      expect(await _sendEvent('push.clicked', {'title': 'Hi'}), false);
    });

    test('true when a click listener gets it', () async {
      final clicks = <dynamic>[];
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      expect(await _sendEvent('push.clicked', {'title': 'Hi'}), true);
      expect(clicks, [{'title': 'Hi'}]);
    });

    test('false again after the listener is removed', () async {
      final listener = await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: (_) {});
      listener.remove();
      expect(await _sendEvent('push.clicked', {'title': 'Hi'}), false);
    });
  });
}
