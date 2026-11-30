# Ujian akaun production — 16 November 2026

Origin sasaran: https://pengajian-am-stpm.vercel.app

Pengguna memilih ujian akaun/e-mel sebagai keutamaan selepas deployment. Kata laluan, token dan URL e-mel yang mengandungi kod tidak disimpan dalam laporan ini. Pengguna mengisi serta menghantar borang kata laluan sendiri.

| Kes | Jangkaan | Keputusan semasa |
| --- | --- | --- |
| Log masuk akaun yang dipilih pengguna | Dashboard akaun sebenar dimuatkan | Lulus; pengguna melengkapkan login dan dashboard akaun dilihat pada origin production |
| Refresh sesi | Kekal pada akaun sama dengan kemajuan yang sama | Lulus; selepas reload penuh, identiti serta ringkasan kuiz/markah/XP/ranking kekal sama |
| Log keluar dan log masuk semula | Sesi browser ditutup dan boleh diwujudkan semula | Log keluar diperhatikan; ujian reset/login selepas pembaikan disahkan pengguna berjaya |
| Permintaan e-mel reset | Mesej penghantaran dan penerimaan e-mel sebenar disahkan | Lulus; UI menunjukkan penghantaran dan pengguna menerima pautan |
| Pautan reset | Kembali kepada origin production dan membuka borang reset | Lulus berdasarkan pengesahan pengguna selepas pembaikan; kegagalan aliran asal direkodkan di bawah |
| Tukar kata laluan dan log masuk semula | Pengguna menyelesaikan borang dan boleh log masuk semula | Pengguna mengesahkan ujian reset/login sudah berjaya; langkah dalam browser luaran tidak diperhatikan secara langsung |
| Pendaftaran serta pengesahan e-mel | Akaun ujian baharu disahkan melalui pautan production | Belum diuji; memerlukan alamat ujian milik pengguna |

## Susulan 17 November 2026: reset merentas browser

Punca disahkan melalui SDK gotrue 2.26.0: pertukaran kod PKCE memerlukan verifier dalam storan browser peminta. Pengguna mengesahkan pautan dibuka dalam browser/aplikasi lain; callback lama kembali ke login dengan mesej pengesahan e-mel yang tidak tepat.

Pembaikan menggunakan pautan `TokenHash` sekali guna dalam fragment bagi redirect web production/localhost yang tepat. Supabase mengesahkan proof dengan `verifyOTP` jenis recovery; hanya sesi sah yang dipulangkan oleh panggilan tersebut membolehkan borang reset. Sesi lama tidak boleh digunakan untuk meluluskan token gagal. Redirect Android mengekalkan template asal. Callback memintas runtime cached lama menggunakan query pada bootstrap dan Dart entrypoint; aktivasi worker tidak dipaksa semasa tab lain belajar.

Ujian regresi gagal sebelum pembaikan dan lulus selepasnya: reset tanpa verifier, pautan digunakan semula, respons tanpa sesi, niat/credentials bercampur, serta mesej reset PKCE lama. Ujian browser meliputi pembersihan token dan callback menggunakan runtime terkini walaupun worker lama masih aktif. Bukti dalam `tmp/pwa-recovery-*.log`.

Build `cc798afe1c2db3c3d862` diterbitkan pada 17 November 2026 kepada alias production, kemudian template recovery hosted disimpan dan disahkan sepadan dengan fail sumber. Subject asal dikekalkan. Semua 708 ujian Flutter, 25 ujian Node dan analyzer lulus. Semua 46 aset production sepadan SHA-256 serta semakan routing/header lulus.

Regresi browser production: tab asal yang masih mempunyai worker terdahulu membuka callback dengan proof rekaan tidak sah. DOM mengesahkan bootstrap serta `main.dart.js` mempunyai query `auth_entry=2`, token dibersihkan daripada address bar, dan halaman login menunjukkan mesej khusus "Pautan reset belum dapat disahkan..." daripada kod baharu. Tiada borang reset dibuka untuk proof tidak sah. Bukti: `tmp/production-recovery-invalid.jpg`, `tmp/recovery-template-saved.jpg`, `tmp/vercel-live-verification.json`.

Borang Lupa Kata Laluan dibuka semula untuk pengguna meminta e-mel baharu. Selepas diminta menguji pautan melalui browser/aplikasi e-mel, menetapkan kata laluan sendiri dan mencuba login, pengguna menjawab "Sekarang sudah okey" pada 17 November 2026. Aliran reset ditandakan berjaya berdasarkan pengesahan pengguna; browser luaran dan langkah kata laluan tidak diperhatikan secara langsung. Tiada kata laluan atau pautan sebenar dikumpulkan.

Jika callback memaparkan tab lain masih aktif, tutup tab aplikasi asal sebelum memilih Cuba semula. Jangan refresh callback sebelum selesai diproses.

Auto-deploy GitHub belum diaktifkan. Sumber committed masih berbeza daripada checkout yang membina PWA live: versi `1.5.0+19`, ABK dan beberapa perubahan leaderboard belum dikomit. Perkara ini perlu diselaraskan sebelum auto-deploy production.

Bukti login/refresh: `tmp/production-account-before-refresh.jpg` dan `tmp/production-account-after-refresh.jpg`. Tiada kata laluan atau token dibaca untuk langkah ini.
