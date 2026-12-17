/// Semua yang khusus server TunderCraft ada di sini.
///
/// Alamat tanpa "https://" supaya aplikasi membaca
/// `https://<alamat>/.well-known/simplevoice-geyser.json` lebih dulu. Kalau
/// hosting pindah, cukup ubah file itu; APK tidak perlu dibuat ulang.
const voiceServer = String.fromEnvironment(
  'VOICE_SERVER',
  defaultValue: 'voice.tundercraft.store',
);

const serverName = 'TunderCraft SMP';
const appTitle = 'TunderCraft Voice';
const storeUrl = 'https://tundercraft.store';
const voteUrl = 'https://vote.tundercraft.store';
const discordUrl = 'https://discord.tundercraft.store';

/// Nama pemain seperti yang dilihat server.
///
/// Floodgate memberi awalan titik pada pemain Bedrock, mengganti spasi dengan
/// garis bawah, dan memotong hasilnya sampai 16 huruf.
String gameName(String input, {required bool bedrock}) {
  final name = input.trim();
  if (!bedrock || name.isEmpty) return name;
  final bare = name.startsWith('.') ? name.substring(1) : name;
  final cut = bare.length > 15 ? bare.substring(0, 15) : bare;
  return '.${cut.replaceAll(' ', '_')}';
}
