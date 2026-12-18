# Plugin server (SimpleVoice-Geyser 0.1.5, MIT)

- Jar asli: Modrinth `Svg-Spigot-0.1.5.jar` (sha512 diperiksa).
- `patch.py` mengganti teks yang dilihat pemain di game (chat, bantuan, form Bedrock) ke Bahasa Indonesia
  dengan menulis ulang konstanta string di class. Pesan login ke aplikasi sengaja TIDAK diubah
  (aplikasi menerjemahkan dan mengenali pesan itu sendiri).
  Pakai: `python3 -I patch.py Svg-Spigot-0.1.5.jar Svg-Spigot-0.1.5-id.jar` (folder yang sama dengan cp.py).
- `config-tc.yml`: config yang dipasang di hosting (port 25466, default group mati, pesan join Indonesia).
- Alamat (sejak 18 Des 2026, tanpa VPS): DNS `voice.tundercraft.store` = CNAME `hyborea.arqonara.com`, Proxied
  di Cloudflare. Aturan Cloudflare zona tundercraft.store:
  - Origin Rule `voice-port`: host voice.tundercraft.store -> port 25466 (web + WebSocket `/ws` plugin).
  - Configuration Rule `voice-ssl`: SSL Flexible (plugin hanya HTTP).
  - Redirect Rule `voice-unduh`: `/unduh*` -> https://keysc25.github.io/Voice-TunderCraft/ (302).
- Aplikasi mencoba `/.well-known/simplevoice-geyser.json` dulu; tidak ada (404) -> otomatis `wss://voice.tundercraft.store/ws`.
- Koneksi idle: server memutus setelah 2 menit, Cloudflare setelah 100 detik; aplikasi kirim ping tiap 30 detik.
- Halaman unduh: branch `unduh` (GitHub Pages). APK: GitHub Releases (tombol halaman = releases/latest/download).
