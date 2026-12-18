// Bot gema untuk tes voice dengan satu HP.
// Masuk voice sebagai akun bot yang sedang online di game, mendengar pemain
// di dekatnya, lalu memutar ulang satu kalimat setelah pemain diam.
// Selama memutar ulang (dan sebentar sesudahnya) bot tidak mendengar,
// supaya tidak terjadi gema berulang.
//
// Pakai: ECHO_PASS=<sandi voice bot> dart run tool/echo_bot.dart <nama bot>
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:tundercraft_voice/src/protocol/packets.dart';
import 'package:tundercraft_voice/src/protocol/simple_voice_client.dart';

const frameBytes = 1920; // 20 ms PCM16 mono 48 kHz
const silenceToPlay = Duration(milliseconds: 700);
const maxRecordBytes = 96 * 8000; // 8 detik
const loudRms = 500.0;

void log(String m) => stdout.writeln('[${DateTime.now().toIso8601String().substring(11, 19)}] $m');

Uint8List toMono(Uint8List b) {
  if (b.lengthInBytes % 4 != 0) return b;
  final inp = ByteData.sublistView(b);
  final out = Uint8List(b.lengthInBytes ~/ 2);
  final o = ByteData.sublistView(out);
  for (var i = 0, j = 0; i + 3 < b.lengthInBytes; i += 4, j += 2) {
    final m = (inp.getInt16(i, Endian.little) + inp.getInt16(i + 2, Endian.little)) ~/ 2;
    o.setInt16(j, m, Endian.little);
  }
  return out;
}

double rms(Uint8List b) {
  final d = ByteData.sublistView(b);
  var s = 0.0;
  final n = b.lengthInBytes ~/ 2;
  if (n == 0) return 0;
  for (var i = 0; i < n * 2; i += 2) {
    final v = d.getInt16(i, Endian.little).toDouble();
    s += v * v;
  }
  return sqrt(s / n);
}

Future<void> main(List<String> args) async {
  final name = args.isNotEmpty ? args[0] : 'ClaudeTester';
  final pass = Platform.environment['ECHO_PASS'] ?? '';
  final client = SimpleVoiceClient(Uri.parse('wss://voice.tundercraft.store/ws'));
  final rec = BytesBuilder(copy: false);
  var heardSpeech = false;
  DateTime? lastLoud;
  var playing = false;
  var deafUntil = DateTime.fromMillisecondsSinceEpoch(0);
  var echoes = 0;
  final done = Completer<void>();

  Future<void> playBack() async {
    final pcm = rec.takeBytes();
    heardSpeech = false;
    lastLoud = null;
    if (pcm.lengthInBytes < 96 * 300) return;
    playing = true;
    echoes++;
    log('memutar ulang ${(pcm.lengthInBytes / 96 / 1000).toStringAsFixed(1)} detik (gema #$echoes)');
    final start = DateTime.now();
    for (var off = 0, k = 0; off + frameBytes <= pcm.lengthInBytes; off += frameBytes, k++) {
      client.sendMicPacket(Uint8List.sublistView(pcm, off, off + frameBytes));
      final target = start.add(Duration(milliseconds: 20 * (k + 1)));
      final wait = target.difference(DateTime.now());
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    playing = false;
    deafUntil = DateTime.now().add(const Duration(milliseconds: 900));
  }

  Timer.periodic(const Duration(milliseconds: 100), (_) {
    if (!playing && heardSpeech && lastLoud != null &&
        DateTime.now().difference(lastLoud!) > silenceToPlay) {
      unawaited(playBack());
    }
  });

  await client.connect(
    username: name,
    password: pass,
    onControlPacket: (p) {
      final type = controlPacketType(p);
      log('server: $type ${controlPacketMessage(p)}');
      if (isConnectedStatusPacket(p)) client.sendCapabilities();
    },
    onAudioFrame: (bytes) {
      if (playing || DateTime.now().isBefore(deafUntil)) return;
      final mono = toMono(bytes);
      final level = rms(mono);
      if (level > loudRms) {
        heardSpeech = true;
        lastLoud = DateTime.now();
      }
      if (heardSpeech && rec.length < maxRecordBytes) rec.add(mono);
    },
    onClosed: (code, reason) {
      log('terputus: $code $reason');
      if (!done.isCompleted) done.complete();
    },
  );
  await done.future;
  exit(0);
}
