import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tundercraft_voice/src/audio/audio_gate.dart';

void main() {
  final packet = Uint8List(1920);

  test('mic sends when connected and unmuted', () {
    final gate = AudioGate(connected: true, muted: false);

    expect(gate.shouldSend(packet), isTrue);
  });

  test('gate blocks when muted or disconnected', () {
    expect(AudioGate(connected: true, muted: true).shouldSend(packet), isFalse);
    expect(
      AudioGate(connected: false, muted: false).shouldSend(packet),
      isFalse,
    );
  });

  test('gate blocks malformed mic packets', () {
    expect(
      AudioGate(connected: true, muted: false).shouldSend(Uint8List(10)),
      isFalse,
    );
  });
}
