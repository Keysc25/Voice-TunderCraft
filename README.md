# TunderCraft Voice

Aplikasi Android supaya pemain Bedrock di TunderCraft SMP bisa ikut Simple Voice Chat.

- Suara lewat plugin [SimpleVoice-Geyser](https://github.com/TheodoreMeyer/SimpleVoice-Geyser) di server Minecraft. Aplikasi ini tidak butuh VPS.
- Alamat server, nama, dan tautan ada di `lib/src/server_config.dart`.
- Semua teks ada di `lib/l10n/app_id.arb`.

## Membuat APK

Butuh Flutter 3.50.3, JDK 21, dan Android SDK. Kunci tanda tangan tidak ada di repo ini; letakkan di folder `voice-tundercraft-signing` di sebelah folder proyek (`key.properties` dan `tundercraft-voice.jks`). Tanpa kunci yang sama, pemain tidak bisa memperbarui aplikasi lama.

```
flutter test
flutter build apk --release --split-per-abi --target-platform android-arm64,android-arm
```

## Lisensi

Versi modifikasi dari [Svg-App](https://github.com/TheodoreMeyer/Svg-App) karya Pbarrera813, lisensi MIT (lihat `LICENSE`). Lisensi bagian lain ada di `assets/NOTICE.md`. Aplikasi ini tidak berafiliasi dengan Mojang atau Microsoft.
