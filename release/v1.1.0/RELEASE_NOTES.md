# PayNux Agent v1.1.0 — Release Notes (DRAFT)

Status: **draft, belum dipublish**. Aset APK belum dibuat karena signing release belum tersedia.

## Ringkasan

Rilis ini memfinalisasi lifecycle Gateway, keamanan penghentian proses Terminal, konsistensi DNS PRoot, dan penyempurnaan UI Terminal serta branding PayNux Agent.

## Perubahan

### Gateway
- Stop dan Restart Gateway asynchronous dengan verifikasi proses nyata (`/proc`, identity/PPID), bukan hanya keberhasilan sinyal kill.
- Menghapus hard-exit `killProcess(myPid())` dari handler stop; aplikasi tetap terbuka saat Gateway dihentikan.
- Callback Stop/Restart diamankan terhadap permintaan bersamaan; `onDestroy` tidak membatalkan restart yang berjalan.
- Tombol Restart Gateway tersedia di Provider/Service/UI.
- Log Gateway: `SelectableText`, copy per baris, Copy All, Select All, dan Share Log melalui Android Share Sheet; filter dan auto-scroll tetap ada.

### Terminal
- Shutdown process tree dinatif (`TerminalProcessController`): fingerprint UID + `starttime`, rantai PPID, verifikasi descendant, fail-closed bila identitas tidak bisa dibuktikan.
- Tidak ada sinyal ke proses `UNKNOWN`; tidak memakai `pkill`/`killall`.
- Multi-session ditutup berdasarkan `sessionId`; unregister root hanya setelah tree terverifikasi bersih; retry cleanup mempertahankan root.
- Perbaikan race `fork()`/`execvp()` saat verifikasi PID PTY.
- Toolbar atas: Copy, Paste, Clear, Add, Enter, Close Session, Overflow (Show keyboard, Open selected URL).
- Extra Keys tetap ESC, TAB, CTRL, ALT, HOME, END, PGUP, PGDN dan navigasi; tombol Close dihapus dari Extra Keys.
- Clear benar-benar membersihkan viewport + scrollback session aktif tanpa mematikan PTY atau session lain.
- Tema gelap kontras tinggi dengan ANSI tajam; font monospace 13.5/1.2.
- Header: ikon launcher PayNux asli, status Ubuntu, overflow tanpa Copy All/Paste All, layout adaptif teruji pada 320/360/390/430 dp tanpa RenderFlex overflow.

### DNS & branding
- `ensureDnsConfig()` otoritatif dengan penulisan atomik dan verifikasi sebelum argumen bind disusun; bind `/etc/resolv.conf` tetap dipertahankan.
- DNS sistem Android diprioritaskan, termasuk DNS VPN sejauh API tersedia; fallback publik eksplisit hanya bila DNS sistem kosong.
- Aset launcher PayNux dan splash/branding diselaraskan sejak splash pertama.

## Validasi yang sudah dijalankan
- `flutter analyze` — No issues found.
- `flutter test` — 22/22 passed (termasuk tes layout header 320/360/390/430 dp).
- `./gradlew :app:compileDebugKotlin :app:testDebugUnitTest` — BUILD SUCCESSFUL; `DnsConfigTest` 8/8 dan `TerminalProcessControllerTest` 11/11.
- `flutter build apk --debug` — berhasil (sebelum bump versi); SHA-256 debug terakhir `0d2a3e4ec8a5895e52b91240bc729252e05540ddfc2da6740ae0b5705925d649`.

## Belum selesai / prasyarat rilis
- Versi sudah disinkronkan ke `1.1.0+3` (`versionName=1.1.0`, `versionCode=3`) di `pubspec.yaml`, `AppConstants`, `local.properties`, dan fallback `build.gradle`.
- Signing release masih belum tersedia: tidak ada `android/key.properties` maupun release keystore. Hanya debug keystore yang ditemukan, dan itu tidak digunakan untuk rilis. Lihat `release/v1.1.0/SIGNING_SETUP.md` untuk instruksi lokal dengan input password tersembunyi.
- APK release signed belum dibuat/diverifikasi dengan `apksigner`; tidak ada build release dengan debug signing.
- Validasi `compileReleaseKotlin` gagal di lingkungan ini: Flutter SDK aarch64 tidak memiliki `android-*-release/linux-arm64/gen_snapshot` (hanya `linux-x64`), sehingga AOT release tidak bisa dikompilasi. Perlu Flutter SDK/host yang artifacts-nya lengkap sebelum build release.
- Belum ada commit, push, upload, atau GitHub Publication untuk rilis ini.
- Verifikasi runtime pada perangkat Android fisik masih diperlukan.
