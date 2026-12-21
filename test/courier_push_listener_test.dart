import 'package:courier_flutter/courier_flutter.dart';
import 'package:courier_flutter/models/courier_push_listener.dart';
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

  // iOS keeps a clicked push until this reply is true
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

  group('Clicked push delivery', () {
    setUp(() => Courier.shared.removeAllPushListeners());
    tearDown(() => Courier.shared.removeAllPushListeners());

    Future<Object?> click(int id) => _sendEvent('push.clicked', {'title': 'Hi', 'courier_click_id': id});

    test('a replayed click only reaches the listener that has not had it', () async {
      final first = <dynamic>[];
      final second = <dynamic>[];
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: first.add);
      expect(await click(1), true);
      expect(await click(1), false);

      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: second.add);
      expect(await click(1), true);

      // The listeners get the push without the id
      expect(first, [{'title': 'Hi'}]);
      expect(second, [{'title': 'Hi'}]);
    });

    test('two clicks on the same push both arrive', () async {
      final clicks = <dynamic>[];
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      expect(await click(1), true);
      expect(await click(2), true);
      expect(clicks.length, 2);
    });

    test('clicks without an id all arrive, as on Android', () async {
      final clicks = <dynamic>[];
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      await _sendEvent('push.clicked', {'title': 'Hi'});
      await _sendEvent('push.clicked', {'title': 'Hi'});
      expect(clicks.length, 2);
    });

    test('a listener that throws does not stop the others', () async {
      final clicks = <dynamic>[];
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: (_) => throw StateError('test'));
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      expect(await click(1), true);
      expect(clicks.length, 1);
    });

    test('a listener that removes itself does not stop the others', () async {
      final clicks = <dynamic>[];
      late CourierPushListener once;
      once = await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: (_) => once.remove());
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      expect(await click(1), true);
      expect(clicks.length, 1);
    });

    test('a listener removed by an earlier one is not called', () async {
      final clicks = <dynamic>[];
      late CourierPushListener second;
      await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: (_) => second.remove());
      second = await Courier.shared.addPushListener(onPushDelivered: null, onPushClicked: clicks.add);
      expect(await click(1), true);
      expect(clicks, isEmpty);
    });
  });
}
