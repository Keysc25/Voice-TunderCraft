# Plugin server (SimpleVoice-Geyser 0.1.5, MIT)

- Jar asli: Modrinth `Svg-Spigot-0.1.5.jar` (sha512 diperiksa).
- `patch.py` mengganti teks yang dilihat pemain di game (chat, bantuan, form Bedrock) ke Bahasa Indonesia
  dengan menulis ulang konstanta string di class. Pesan login ke aplikasi sengaja TIDAK diubah
  (aplikasi menerjemahkan dan mengenali pesan itu sendiri).
  Pakai: `python3 -I patch.py Svg-Spigot-0.1.5.jar Svg-Spigot-0.1.5-id.jar` (folder yang sama dengan cp.py).
- `config-tc.yml`: config yang dipasang di hosting (port 25466, default group mati, pesan join Indonesia).
- Alamat: `voice.tundercraft.store` (nginx VPS -> hyborea.arqonara.com:25466); JSON discovery di
  `/.well-known/simplevoice-geyser.json`.
