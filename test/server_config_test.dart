import 'package:flutter_test/flutter_test.dart';
import 'package:tundercraft_voice/src/server_config.dart';

void main() {
  test('nama Bedrock mengikuti aturan Floodgate', () {
    expect(gameName('Steve', bedrock: true), '.Steve');
    expect(gameName(' .Steve ', bedrock: true), '.Steve');
    expect(gameName('Budi Jago 99', bedrock: true), '.Budi_Jago_99');
    expect(gameName('NamaYangPanjangSekali', bedrock: true), hasLength(16));
    expect(gameName('', bedrock: true), isEmpty);
  });

  test('nama Java tidak diubah', () {
    expect(gameName('Key_scribes', bedrock: false), 'Key_scribes');
  });
}
