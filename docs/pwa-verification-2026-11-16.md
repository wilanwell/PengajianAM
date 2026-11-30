# Pengesahan PWA — 16 November 2026

Build setempat: **31d86daf832069a317ad**, 46 aset offline, Flutter 3.44.4 / Dart 3.12.2. Preview: **http://localhost:8787/**.

## Keputusan yang diperiksa

| Semakan | Hasil |
| --- | --- |
| Suite Flutter penuh selepas pembetulan review | **703 lulus**, tiada kegagalan; `tmp/pwa-full-tests-delivery.log` |
| Ujian Node cache/runtime/startup/server | **19 lulus**, tiada kegagalan; `tmp/pwa-node-delivery.log` |
| Flutter analyze | **No issues found**; `tmp/pwa-analyze-delivery.log` |
| Dart format | 456 fail diperiksa, tiada perubahan diperlukan selepas satu pembetulan format test lama; `tmp/pwa-format-delivery.log` |
| Build PWA release | Berjaya, 46 aset; `tmp/pwa-build-delivery.log` |
| Android debug selepas perubahan akhir | Berjaya; `tmp/pwa-android-delivery.log` |
| Aliran guest dalam browser | Kuiz 10 soalan dihantar dan keputusan dipaparkan |
| Kemajuan selepas cache bertukar versi | Kekal 1 kuiz, markah 10%, 30XP dalam origin QA yang berasingan |
| Tab kedua pada origin sama | Disekat sebelum auth/latihan dipasang, dengan arahan menutup tab pertama |
| Pembukaan semula tanpa server preview | Server dihentikan dan probe HTTP gagal; PWA ditutup/dibuka semula dan dashboard guest serta Buku Kesilapan 9 soalan masih tersedia |
| Back/forward browser tanpa server preview | Halaman home/topics boleh dinavigasi dalam kedua-dua arah |
| Dialog pemasangan dalam aplikasi sebenar | Berfungsi selepas pembetulan konteks Navigator |
| Lebar 360, 768, 1280 piksel | Widget tests lulus; browser sebenar diperiksa pada 1280 piksel |

Internet komputer tidak dimatikan semasa ujian server terhenti; keputusan itu mengesahkan shell/aset pembelajaran daripada cache apabila origin aplikasi tidak dapat dicapai. Roboto dan CanvasKit kini dihoskan pada origin sendiri dan termasuk dalam cache wajib dengan integrity setiap fail.

## Supabase

ID projek pada dashboard sepadan dengan URL aplikasi (`lsgthdkglziuzitkmcyn`). Dua redirect berikut ditambah dan disahkan tersimpan melalui UI:

```text
http://localhost:8787/auth/callback?flow=confirmation
http://localhost:8787/auth/callback?flow=recovery
```

Jumlah redirect berubah daripada 2 kepada 4. Site URL dan kedua-dua pautan Android asal dikekalkan. Template pengesahan dan reset dilihat secara read-only; kedua-duanya menggunakan `{{ .ConfirmationURL }}`.

Sesi akaun sedia ada turut dilihat aktif dalam preview browser dan dipulihkan selepas tab dibuka semula menggunakan build PWA terkini; ringkasan kemajuan akaun kekal. Penghantaran e-mel baharu, pertukaran pautan sebenar, log keluar dan reset kata laluan sebenar tidak dijalankan hujung ke hujung menggunakan akaun ujian. Ujian kontrak HTTP/PKCE dan kegagalan callback lulus tetapi tidak menggantikan pengesahan e-mel sebenar.

## Semakan bebas dan pembetulan

Enam isu penting ditemui dan ditangani dengan ujian yang gagal sebelum pembetulan:

- Dialog diletakkan di atas Navigator sebenar; kini menggunakan overlay Navigator router. Butang panduan juga tidak lagi bergantung pada Tooltip di atas Overlay.
- Roboto lalai kini dibundel bersama lesen dan `fontFallbackBaseUrl` menunjuk kepada origin setempat.
- Shell HTML mengendalikan kegagalan bootstrap/main/engine serta menawarkan cuba semula.
- Retry membaiki aset yang hilang dalam cache keluaran sama.
- SHA-256 per fail menolak HTML fallback HTTP 200 dan fail daripada keluaran berlainan.
- Refresh callback yang sudah dibersihkan membawa kepada panduan membuka semula pautan atau meminta pautan baharu.

Tingkah laku recovery Android asal turut dikekalkan melalui ujian regresi. Tiada isu review kod yang sengaja ditangguhkan.

## Batas pengesahan

- Safari/iPhone dan pemasangan Home Screen sebenar pada telefon belum diuji.
- Capability viewport browser dicuba tetapi ukuran browser kekal 1280; tiada dakwaan browser mudah alih 360/768 telah diuji. Susun atur saiz tersebut diperiksa melalui widget tests.
- Pemilihan foto browser dan semua fungsi akaun/esei/ABK tidak dijalankan hujung ke hujung dalam browser. Ujian Flutter sedia ada meliputi logik dan UI berkaitan.
- App belum diterbitkan pada domain awam. Server preview mendengar pada loopback komputer sahaja.

## Keputusan pelaksanaan

- Kerja dibuat pada `codex/flutter-pwa` dalam checkout semasa supaya perubahan pengguna yang belum dikomit kekal utuh; tiada worktree baharu, merge atau push dilakukan.
- Satu tab aktif per origin melindungi latihan setempat sedia ada tanpa menulis semula storan esei/ABK. Kosnya: pengguna perlu menutup tab pertama sebelum meneruskan pada tab kedua.
- Wasm dry-run tidak dijalankan dalam build JavaScript/CanvasKit ini; tiada tuntutan bahawa binaan Wasm telah diuji.
- Catatan kemajuan menggunakan PowerShell/Node setempat; rekod terperinci dan screenshot berada dalam `tmp/pwa-progress.md` dan `tmp/pwa-*.jpg`.
