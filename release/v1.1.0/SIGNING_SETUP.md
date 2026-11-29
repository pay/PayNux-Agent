# Signing setup untuk release v1.1.0

Lakukan ini **secara lokal** di mesin Anda. Jangan kirim keystore, password, atau isi `key.properties` ke chat, issue, atau log CI.

## Temuan audit
- Tidak ada release keystore di dalam repository maupun di lokasi lokal yang sudah dicari.
- Yang ada hanya debug keystore (`/root/.android/debug.keystore`, `/root/workspace/inchat/debug.keystore`) — **jangan dipakai untuk rilis**.
- Tidak ada environment variable signing yang tersedia.
- `key.properties`, `*.jks`, dan `*.keystore` sudah masuk `.gitignore` (root dan `flutter_app/.gitignore`).

## 1. Buat keystore (password dimasukkan tersembunyi)
Jalankan dari direktori `flutter_app/android`:

```bash
read -rsp "Store password: " STORE_PASS; echo
read -rsp "Key password: " KEY_PASS; echo

keytool -genkeypair -v \
  -keystore ../paynux-release.jks \
  -alias paynux-release \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass "$STORE_PASS" -keypass "$KEY_PASS" \
  -dname "CN=PayNux Agent, OU=Mobile, O=PayNux, L=Jakarta, ST=Jakarta, C=ID"

unset STORE_PASS KEY_PASS
```

Simpan `paynux-release.jks` **di luar repository** (contoh di atas menaruhnya satu level di atas `android/`). File `.jks` sudah diabaikan git, tetapi tetap jangan ikut commit.

## 2. Buat key.properties secara lokal
Masih di `flutter_app/android`:

```bash
read -rsp "Store password: " STORE_PASS; echo
read -rsp "Key password: " KEY_PASS; echo

cat > key.properties <<EOF
storeFile=../paynux-release.jks
storePassword=$STORE_PASS
keyAlias=paynux-release
keyPassword=$KEY_PASS
EOF

unset STORE_PASS KEY_PASS
chmod 600 key.properties
```

`key.properties` sudah diabaikan git. Verifikasi sebelum lanjut:

```bash
git check-ignore -v key.properties ../paynux-release.jks
```

## 3. Build & verifikasi setelah keystore tersedia

```bash
flutter build apk --release
/root/android-sdk/build-tools/36.0.0/apksigner verify --verbose --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
sha256sum build/app/outputs/flutter-apk/app-release.apk
```

Jangan menjalankan `flutter build apk --release` sebelum `key.properties` dan keystore tersedia: konfigurasi saat ini akan jatuh ke `signingConfigs.debug`, yang **bukan** release signing.
