import 'dart:typed_data';

class AudioGate {
  const AudioGate({required this.connected, required this.muted});

  static const packetBytes = 1920;

  final bool connected;
  final bool muted;

  bool shouldSend(Uint8List packet) =>
      connected && !muted && packet.lengthInBytes == packetBytes;
}
