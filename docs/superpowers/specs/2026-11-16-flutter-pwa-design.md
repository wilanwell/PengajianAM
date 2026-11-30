# Pengajian Am: Flutter Web / PWA pertama

Tarikh: 16 November 2026
Status: Diluluskan pengguna pada 16 November 2026

## Tujuan dan keputusan pendekatan

Melanjutkan aplikasi Flutter sedia ada kepada PWA supaya pelajar boleh mula belajar melalui pautan, termasuk menggunakan laptop dan iPhone. Pengguna menerima cadangan menambah Flutter Web/PWA sambil mengekalkan Android, kemudian meluluskan dokumen ini dengan arahan “Ya saya meluluskannya”.

## Approaches

1. **Flutter Web/PWA bersama Android — pilihan disyorkan yang diterima untuk dimulakan.** Berkongsi fungsi pembelajaran, tema dan backend; perlu menyesuaikan browser, callback akaun serta cache offline.
2. **PWA berasingan dalam React.** Memberi kawalan UI web yang luas tetapi menggandakan pembangunan dan penyelenggaraan fungsi yang sudah ada. Tidak dipilih untuk versi pertama.
3. **PWA sahaja dan menghentikan Android.** Mengurangkan saluran keluaran tetapi memerlukan pemindahan pengguna. Tidak dipilih kerana Android sedia ada masih berguna.

## Keadaan kod yang disahkan

- `pubspec.yaml`: versi 1.5.0+19; Flutter setempat dan CI menggunakan 3.44.4 / Dart 3.12.2. Tiada folder `web/` pada permulaan kerja ini.
- Aplikasi menggunakan Riverpod, GoRouter dan Supabase Flutter v2. Guest learning disimpan melalui `SharedPreferences`; aset soalan tersedia setempat.
- `AuthCallbackLinks` menerima host HTTPS legal sedia ada dan custom scheme Android; reset kata laluan dihantar ke custom scheme Android.
- SDK auto-detection callback dimatikan; `AuthCallbackNavigationListener` mengurus pertukaran callback. Web mesti mengekalkan satu pemilik pertukaran tersebut.
- `GooglePlayUpdateGateway` sudah mempunyai guard platform, tetapi controller masih membaca polisi `platform=android` sebelum memanggil gateway.
- Pemilihan foto menggunakan bytes dan `image_picker`; pemulihan lost data sudah dikecualikan pada web. Tingkah laku browser masih belum diuji.
- Checkout mengandungi perubahan pengguna, termasuk ABK, leaderboard, router dan pubspec. Kerja ini mesti membina atas keadaan tersebut dan mengekalkan perubahan itu.

## Skop keluaran pertama

Hasil awal ialah build PWA dan preview setempat yang boleh dinilai. Nama aplikasi, Bahasa Melayu, tema dan kandungan pembelajaran dikekalkan.

- Buka aplikasi melalui browser; gunakan guest mode, pilih topik, jawab kuiz dan lihat keputusan/Buku Kesilapan yang sudah tersedia kepada guest.
- Tambah ke Home Screen apabila disokong browser; sediakan manifest, ikon dan startup yang sesuai.
- Selepas muat turun offline lengkap semasa online, aplikasi boleh ditutup dan dibuka semula tanpa Internet untuk latihan guest. Paparkan status jika aset offline belum siap atau gagal disimpan.
- Log masuk akaun sedia ada dan gunakan fungsi akaun melalui backend yang sama semasa online. Pendaftaran, hantar semula pengesahan dan reset kata laluan menerima callback web yang betul.
- Semak fungsi esei, ABK, profil, analitik dan leaderboard sedia ada pada web; betulkan ketidakserasian platform yang ditemui tanpa membina ciri baharu.
- Pastikan halaman utama, topik, kuiz, keputusan dan borang akaun boleh digunakan pada lebar 360, 768 dan 1280 piksel; kekalkan navigasi sedia ada dengan had lebar kandungan jika perlu.

## Reka bentuk teknikal

### Shell, routing dan konfigurasi

Tambah sasaran `web/` sahaja menggunakan SDK terkunci. Kekalkan struktur Flutter dan dependency utama. Gunakan hash routing sedia ada untuk laluan aplikasi pada preview supaya refresh tidak memerlukan SPA rewrites khas. Sediakan callback HTTPS khusus pada origin PWA, dengan path tetap `/auth/callback` dan query/fragment auth diproses sebelum navigasi Flutter membuangnya; hosting akhir perlu menyajikan app shell pada path tersebut. Preview server juga mesti menyokong path callback ini.

Origin web diperoleh daripada origin browser untuk binaan setempat; konfigurasi eksplisit boleh digunakan pada deployment. Callback web hanya diterima pada origin aplikasi sendiri dan path callback yang ditetapkan, bukan host sewenang-wenangnya daripada parameter URL. Pautan Android dan laman legal sedia ada terus berfungsi.

### Akaun dan data

Kekalkan backend, peraturan pemarkahan pelayan dan polisi akses sedia ada. Web hanya menggunakan URL dan publishable key yang memang untuk client. Tiada migrasi schema atau perubahan pemarkahan diperlukan.

Bezakan callback pengesahan dan recovery secara eksplisit tanpa kehilangan parameter SDK. Proses URI awal browser sekali sahaja, urus callback tidak sah/tamat tempoh, kosongkan credentials daripada URL selepas pemprosesan, dan jangan log token atau kod. Uji juga pautan yang dibuka pada browser berlainan tanpa PKCE verifier: paparkan kegagalan/panduan log masuk yang selamat.

Origin preview yang dipilih menggunakan port tetap. URL callback tepat perlu ditambah secara additive kepada allowlist Supabase sebelum ujian e-mel hujung ke hujung; kekalkan URL Android dan Site URL sedia ada. Semak template e-mel sama ada menghormati redirect yang dihantar. Konfigurasi hosted belum diubah dalam fasa reka bentuk ini.

Storan guest browser berasingan daripada Android dan setiap origin. Jangan menjanjikan pemindahan guest Android-ke-web; kemajuan akaun menggunakan penyegerakan sedia ada. Kekalkan model pemilikan guest serta pembersihan data selepas sign out/padam akaun. Storan boleh gagal atau dibersihkan browser; kegagalan simpan mesti dimaklumkan dan tidak dipaparkan sebagai berjaya.

### Offline dan kemas kini

Gunakan service worker yang dikawal projek dan langkah build yang menyenaraikan aset sebenar keluaran. Cache hanya aset statik aplikasi, renderer/font yang diperlukan serta aset soalan guest. Hoskan keperluan renderer/font untuk offline daripada origin sendiri jika SDK menggunakannya dari CDN. Jangan cache respons API, callback auth, token atau foto profil peribadi dalam service worker.

Offline tersedia hanya selepas shell dan aset wajib selesai dicache; kegagalan/quota tidak boleh menandakan aplikasi sedia offline. Jika shell pernah disimpan tetapi aset belum lengkap, paparkan fallback yang jelas. Lawatan pertama tanpa Internet dan tanpa shell tersimpan bergantung pada halaman offline browser; aplikasi tidak boleh menjanjikan paparan sendiri dalam keadaan itu.

Cache versi baharu disiapkan sebelum diaktifkan. Minta pengguna memuat semula apabila kemas kini sedia dan elakkan reload automatik ketika menjawab kuiz. Cache lama hanya dibuang apabila selamat; upgrade tidak memadam `SharedPreferences` atau sesi auth. Jangan menyimpan dua mekanisme service worker Flutter/projek yang bersaing.

Web tidak menjalankan semakan minimum build Android atau memaparkan tindakan Google Play. Android mengekalkan aliran kemas kini sedia ada.

## Batas skop dan keputusan pelaksana

- Fasa pertama dibina dan disemak secara setempat. Pemilihan domain serta penerbitan awam ialah langkah susulan selepas preview dinilai; tiada hosting baharu dibeli atau diterbitkan dalam fasa ini.
- Tiada migrasi framework, naik taraf major Flutter/Supabase, penulisan semula kandungan peperiksaan, push notification atau billing.
- Fungsi akaun yang bergantung pada pelayan memerlukan Internet; offline pertama menyasarkan guest mode.
- Satu tab menulis kemajuan guest pada satu masa disokong pada keluaran pertama. Jika lebih satu tab dibuka, pelaksanaan mesti mengelakkan penulisan guest serentak atau memaparkan arahan untuk meneruskan pada satu tab; jangan membiarkan data saling menimpa secara senyap.
- Pelaksana memilih butiran cache, struktur bridge browser, nama fail sokongan dan reka letak responsive minimum selepas menyemak SDK sebenar. Tiada reka bentuk visual baharu diperlukan.

## Pengesahan dan syarat penerimaan

1. `flutter analyze`, ujian berkaitan auth/guest/update/router dan suite Flutter yang relevan lulus; masalah sedia ada direkod berasingan dengan bukti.
2. Build web release lulus pada Flutter 3.44.4 dan proses build PWA boleh diulang melalui arahan terdokumen. Tambah semakan build web dalam CI.
3. Browser QA Chrome/Edge mengesahkan guest: buka, jawab, simpan keputusan, reload, tutup/buka semula offline selepas cache siap; semak offline belum siap dan storan gagal.
4. Ujian kemas kini antara dua build membuktikan reload selamat dan kemajuan guest kekal.
5. Log masuk, log keluar, pendaftaran/pengesahan serta recovery diuji dengan akaun ujian; expired callback dan URL luar ditolak. Jika allowlist/SMTP menghalang ujian sebenar, laporkan blocker; mock tidak menggantikan pengesahan hujung ke hujung.
6. Refresh/back/forward, lebar 360/768/1280 dan pemilihan foto diperiksa. Safari/iPhone install/offline disenaraikan belum disahkan jika tiada peranti/browser sesuai; jangan mendakwa sokongan telah diuji.
7. Ujian regresi update Android membuktikan polisi Android masih dipakai; build Android debug sekurang-kurangnya lulus. Tiada upload/release Play Store dalam fasa ini.

## Rujukan semasa

- Flutter Web FAQ: https://docs.flutter.dev/platform-integration/web/faq
- Flutter web initialization: https://docs.flutter.dev/platform-integration/web/initialization
- Supabase redirect URLs: https://supabase.com/docs/guides/auth/redirect-urls
- Supabase changelog: https://supabase.com/changelog.md (perubahan major v3 tidak diambil dalam kerja v2 ini)
- MDN offline: https://developer.mozilla.org/en-US/docs/Web/Progressive_web_apps/Guides/Offline_and_background_operation

Dokumentasi Flutter semasa mungkin merujuk versi SDK lebih baharu daripada 3.44.4; semak bantuan CLI dan kod template SDK setempat sebelum menentukan strategi bootstrap/service worker.
