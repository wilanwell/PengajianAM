# Flutter Web / PWA

PWA berkongsi aplikasi Flutter dan backend Android sedia ada. Versi awam tersedia di **https://pengajian-am-stpm.vercel.app**. Arahan deployment dan bukti semakan ada dalam [vercel-deployment.md](vercel-deployment.md); preview setempat masih boleh digunakan untuk pembangunan.

## Bina dan buka

Keperluan: Flutter **3.44.4**, Dart **3.12.2**, Node.js **20 atau lebih baharu**.

```powershell
flutter pub get
node tools/build_pwa.mjs
node tools/serve_pwa.mjs
```

Buka **http://localhost:8787/**. Kekalkan origin dan port ini semasa mencuba supaya sesi serta kemajuan browser yang sama digunakan. `127.0.0.1` dan port lain mempunyai storan berasingan.

Build biasa `flutter build web` tidak menggantikan skrip PWA: skrip di atas menjana senarai aset, SHA-256 setiap fail dan versi cache daripada keluaran sebenar. Bootstrap menggunakan CanvasKit dan Roboto tempatan; build mematikan CDN, semakan percubaan Wasm dan service worker caching Flutter. Pilihan SDK `--pwa-strategy=none` deprecated tetapi masih digunakan oleh SDK terkunci ini. Semak semula apabila menaik taraf Flutter. Font Roboto dibundel bersama lesen dalam `web/fonts/`.

Preview hanya mendengar pada loopback komputer. Ia menyajikan `/auth/callback` sebagai app shell, menghantar MIME `.wasm` yang betul dan memulangkan 404 sebenar untuk fail tiada. Jangan dedahkan server pembangunan ini sebagai production server.

## Splash PWA

PWA menggunakan satu splash aplikasi: `SplashPage` biru sedia ada. Shell HTML tidak lagi memaparkan logo/tajuk/loading berasingan. Warna latar HTML dan manifest ialah `#123a72`, sepadan `AppColors.primary`; semasa Flutter menginisialisasi servis dan menunggu kunci tab, latar biru kosong dikekalkan sehingga splash asal dipaparkan. Ini mengelakkan urutan splash putih kemudian biru. Ralat startup masih membuka mesej dan butang retry; paparan tab bertindih juga dikekalkan. Paparan loading Android tidak diubah.

Pemasangan PWA boleh turut memaparkan launch screen yang dijana browser/OS menggunakan manifest. Warna launch screen itu kini biru; kemas kini metadata pemasangan bergantung pada browser/peranti. Uji cold launch selepas build baharu diaktifkan melalui **Kemas kini → Muat semula**.

## Nama dan ikon pemasangan

`name`, `short_name`, tajuk HTML dan `apple-mobile-web-app-title` menggunakan nama rasmi **Pengajian AM STPM Objektif**, sepadan Android manifest serta listing Play Store yang diperiksa pada 17 November 2026. Launcher mungkin memendekkan teks mengikut ruang yang tersedia.

Ikon biasa 512px (`web/icons/app-icon-512.png`) ialah salinan tepat `release/google-play/graphics/app-icon-512.png` (SHA-256 `7f876c8a57560dc26171ae6f67e89aff14a78284e8479fac7659a3027d6794bf`). Ikon 192px, Apple touch 180px dan favicon 48px dieksport daripada aset sama. Versi maskable mengekalkan artwork yang sama dengan ruang selamat di sekelilingnya supaya nib/buku tidak terpotong oleh bentuk launcher. Semua latar ikon biru gelap; tiada logo putih lama digunakan untuk pemasangan.

Manifest dan HTML merujuk URL ikon baharu supaya browser boleh mengesan perubahan branding. URL ikon lama turut mengandungi artwork baharu bagi keserasian pemasangan terdahulu. `id`, scope dan start URL dikekalkan supaya identiti aplikasi/storan tidak berubah. Kemas kini service worker dan metadata pemasangan dikendalikan berasingan oleh browser; semak nama/ikon pada pemasangan baharu serta pemasangan sedia ada selepas browser menerima metadata terkini. Jangan padam data browser untuk memaksa perubahan ikon kerana kemajuan guest tersimpan di situ.

Rujukan metadata pemasangan: [Google web.dev — manifest updates](https://web.dev/articles/manifest-updates) dan [PWA update](https://web.dev/learn/pwa/update). Pemasangan yang berupa shortcut dan sesetengah platform mungkin memerlukan penambahan semula ke Home Screen; jangan anggap butang kemas kini service worker turut menggantikan metadata ikon OS dengan segera.

## Offline, pemasangan dan tab

- Worker mengesahkan cache mengandungi semua aset wajib sebelum menandakan latihan tetamu sedia offline. Status kejayaan tidak dipaparkan pada footer; status penyediaan, kegagalan dan tindakan retry kekal tersedia. Kegagalan muat turun atau storan tidak menandakan aplikasi sedia offline.
- Integrity setiap fail diperiksa ketika dimuat turun. Respons HTML yang salah atau fail keluaran berlainan ditolak. **Cuba semula** membaiki aset cache yang hilang pada keluaran sama; jika pelayan sudah mempunyai keluaran baharu, gunakan **Kemas kini**.
- Guest mode menggunakan soalan terbina. Login, leaderboard dan fungsi pelayan memerlukan Internet. Lawatan pertama tanpa Internet tidak boleh memuat turun aplikasi.
- **Pasang** ditawarkan apabila browser menyediakan install prompt. Ikon **Cara memasang** memberi panduan menu browser dan Kongsi → Tambah ke Skrin Utama untuk iPhone/iPad. Sokongan pemasangan sebenar perlu diuji pada peranti sasaran.
- Satu tab aplikasi aktif dibenarkan bagi setiap origin. Tab kedua meminta pengguna menutup tab pertama dan memilih **Cuba semula**. Web Locks dilepaskan browser apabila tab ditutup/reload. Ini melindungi semua latihan setempat, termasuk esei dan ABK, daripada penulisan silang tab.
- Transaksi journal guest turut menggunakan Web Lock dan memuat semula preferences. Browser yang tidak menyokong Web Locks meminta pengguna menggunakan browser terkini; tiada fallback penulisan yang berisiko menimpa data.
- Kemas kini baru menunggu; pengguna memilih **Kemas kini**, kemudian mengesahkan **Muat semula** selepas menyimpan latihan. Tab lain perlu ditutup sebelum worker diaktifkan. Tiada reload automatik ketika menjawab.
- Storan browser boleh dibersihkan atau kehabisan ruang. Kemajuan guest tidak berpindah secara automatik daripada pemasangan Android ke browser.

## Callback akaun

Android mengekalkan pautan HTTPS legal dan custom scheme asal. Pada web, signup/pengesahan menggunakan:

```text
http://localhost:8787/auth/callback?flow=confirmation
http://localhost:8787/auth/callback?flow=recovery
```

Tambahkan kedua-dua URL tepat ini secara additive pada **Supabase → Authentication → URL Configuration → Redirect URLs** sebelum ujian e-mel sebenar. Kekalkan Site URL dan semua redirect Android sedia ada. Untuk QA pada `127.0.0.1`, senaraikan origin itu secara berasingan jika menguji aliran e-mel di situ. Untuk production, gunakan URL HTTPS tepat pada domain akhir, tanpa wildcard luas.

Semak template pengesahan/recovery menggunakan redirect yang dihantar (contohnya `ConfirmationURL` yang disediakan Supabase atau konfigurasi `RedirectTo` yang sesuai), bukan memaksa semua pengguna kembali ke Site URL Android/legal.

`pwa.js` menangkap callback awal, kemudian membersihkan query/fragment daripada address bar sebelum Flutter dimulakan. Auto-detection SDK kekal dimatikan; satu listener aplikasi melakukan pertukaran callback. Origin lain, path yang salah dan callback tidak sah ditolak.

Reset web menggunakan `supabase/templates/recovery.html`: pautan e-mel membawa `TokenHash` sekali guna dalam fragment ke callback recovery yang tepat. Aplikasi memanggil `verifyOTP(type: OtpType.recovery, tokenHash: ...)` dan hanya membuka borang reset apabila respons mempunyai sesi sah. Ini menyokong pautan yang dibuka dalam browser berlainan tanpa verifier PKCE asal. Token tidak dimasukkan ke log, route Flutter atau cache. Pautan lama berasaskan PKCE masih memerlukan browser asal; minta e-mel baharu selepas perubahan template. Pautan Android mengekalkan `ConfirmationURL`.

Shell callback sentiasa dimuatkan melalui network. Untuk mengelakkan runtime lama daripada service worker terdahulu, callback memuatkan bootstrap dan Dart entrypoint dengan query `auth_entry=2`; worker lama dan baharu tidak memintas URL yang mempunyai query. Sumber latihan biasa terus menggunakan cache offline. Ini tidak memaksa kemas kini tab kuiz lain.

Build hanya mengandungi publishable key untuk client. Service worker hanya menyimpan aset statik yang disenaraikan oleh build: tiada respons API, token, callback atau foto profil peribadi dicache olehnya. Sesi auth browser masih diurus storan SDK biasa dan berasingan daripada Cache Storage service worker.

## Semakan

```powershell
node --test tools/pwa/*.test.mjs
flutter analyze --no-pub
flutter test --no-pub
node tools/build_pwa.mjs
flutter build apk --debug --no-pub
```

CI menjalankan ujian Node dan build PWA bersama semakan Flutter sedia ada. Status pengesahan browser, offline, Android dan batas aliran e-mel direkod selepas pemeriksaan pelaksanaan; jangan menganggap ujian mock mengesahkan penghantaran e-mel sebenar.
