# Android: latihan akaun offline dan sync

Status: diluluskan pengguna pada 17 November 2026, dengan peluasan eksplisit kepada PWA.

## Keputusan pengguna

- Tambah kemampuan offline dalam app Android yang diedarkan melalui Play Store.
- PWA turut mendapat latihan akaun offline dan sync; offline tetamu sedia ada dikekalkan.
- Pengguna yang telah log masuk boleh berlatih offline dan menyelaraskan kemajuan ke akaun apabila Internet kembali.

## Asas kod yang diperiksa

- GuestLearningRepository menggunakan katalog terbina dan journal tempatan; katalog semasa mempunyai 541 soalan dan 13 topik.
- Provider topik/kuiz/Buku Kesilapan memilih repository tetamu apabila guestMode aktif, dan Supabase apabila menggunakan akaun.
- AppAuthenticatedSessionController membersihkan state mengikut akaun dan cuba memindahkan journal tetamu sebelum membuka Home.
- Draf kuiz sedia ada menyimpan sesi untuk disambung; submission akaun masih bergantung pada RPC pelayan.
- import_my_guest_learning sudah mempunyai receipts untuk deduplikasi dan mengira jawapan daripada bank pelayan. Kreditnya menambah kemajuan/XP peribadi, manakala earned_xp untuk ranking kekal sifar.
- Esei mempunyai salinan tersimpan/fallback terbina; latihan ABK menyimpan kemajuan setempat mengikut owner. Ciri baharu tidak menjanjikan sync merentas peranti untuk modul tersebut.

## Pengalaman pengguna yang dicadangkan

1. Pengguna log masuk sekurang-kurangnya sekali ketika online. Pendaftaran, login pertama dan reset kata laluan terus memerlukan Internet.
2. App menyediakan bank objektif terbina serta menyimpan salinan data akaun yang berjaya dimuatkan. Versi pertama menggunakan bank dalam keluaran Android; kemas kini bank melalui keluaran app, tanpa endpoint baharu yang mendedahkan answer key bank persendirian.
3. Ketika offline, pengguna boleh memulakan kuiz objektif Practice/Exam daripada bank terbina, melihat jawapan/penerangan, menyambung draf, melihat sejarah tersimpan dan menggunakan Buku Kesilapan tersimpan.
4. Keputusan disimpan pada telefon sebelum UI menyatakan simpan berjaya. Rekod belum diselaraskan ditandakan dengan jelas; angka pelayan terakhir tidak digambarkan sebagai data live.
5. Sync dicuba apabila Internet kembali semasa app aktif, ketika app dibuka/disambung semula, dan melalui tindakan Cuba semula. Background sync ketika app ditutup tidak dijanjikan.
6. Esei/ABK yang sudah tersedia setempat kekal boleh digunakan melalui aliran sedia ada. AI, ranking live, operasi akaun dan fungsi pelayan lain memerlukan Internet.

## Keputusan XP yang memerlukan persetujuan

Diluluskan: latihan offline dikreditkan kepada kemajuan dan XP peribadi selepas pelayan mengesahkannya, tetapi tidak menambah XP ranking kompetitif. Ini mengekalkan dasar import offline/tetamu sedia ada. Answer key diperlukan untuk maklum balas offline, jadi keputusan client tidak boleh dianggap bukti pertandingan yang setara dengan sesi online.

XP pelayan tidak diterima daripada nilai yang dihantar client. Pelayan mengira semula markah/kredit menggunakan soalan kanonik. UI membezakan keputusan setempat daripada kredit yang sudah disahkan. Perubahan dasar ranking, jika diminta, memerlukan reka bentuk tersendiri sebelum pelaksanaan.

## Penyimpanan dan pemilikan

- Tambah repository akaun offline khusus Android; jangan menukar akaun menjadi guest untuk mendapatkan akses offline.
- Gunakan storan transaksi tempatan untuk snapshot akaun, draf/sesi dan outbox. Dengan peluasan kepada PWA, gunakan Sembast (fail peribadi app Android dan IndexedDB pada web), dengan komit rekod berserta outbox atomik. SQLite dalam cadangan asal digantikan supaya kedua-dua platform menggunakan kontrak transaksi yang sama.
- Setiap rekod mempunyai userId dan UUID percubaan yang stabil. Akses serta sync disemak semula terhadap owner semasa, termasuk selepas operasi async.
- Tiada kata laluan disimpan oleh ciri ini. Identiti pernah disahkan hanya membenarkan akses pembelajaran setempat; akses pelayan masih memerlukan sesi Auth sah.
- Logout menutup akses akaun tempatan. Percubaan pending kekal terasing dan hanya boleh disambung oleh akaun asal selepas login semula. Akaun berlainan tidak boleh melihat atau menghantar rekod tersebut.
- Penghapusan akaun membersihkan cache/draf/outbox akaun mengikut aliran pembersihan projek. Kerosakan storan tidak menyebabkan reset/pemadaman senyap.

## Sesi, sync dan konsistensi

- Sumber sesi ditetapkan semasa sesi diwujudkan (server atau offline); perubahan rangkaian tidak boleh menukar identiti/sumber sesi yang sama.
- Sesi online yang terputus disimpan sebagai draf atau submission pending bagi ID pelayan asal. Jangan mencipta percubaan offline kedua untuk sesi itu.
- Percubaan offline disimpan sekali secara transaksi sebelum keputusan dipaparkan. Retry menggunakan UUID yang sama, termasuk selepas restart/timeout.
- Pelayan mengesahkan Auth/owner, soalan, pilihan jawapan, saiz batch dan asal mistake-review; satu transaksi merekodkan receipt dan kemajuan. Receipt kekal selepas sejarah disembunyikan/dipadam supaya XP tidak diberi dua kali.
- Penggunaan semula fungsi import sedia ada mesti mengekalkan semua semakan dan sifat idempotent. Jangan menghantar outbox akaun ke journal tetamu atau menukar hak akaun lain.
- Queue diproses mengikut turutan yang diperlukan (percubaan asal sebelum review), dengan satu sync aktif bagi satu akaun. Kegagalan satu rekod tidak memadam rekod lain.
- Jika soalan/opsyen berubah dan tidak lagi boleh disahkan, kekalkan keputusan tempatan serta status perlu semakan; jangan mereka kredit atau menandakan sync berjaya.
- Snapshot pelayan dan percubaan pending digabungkan berdasarkan receipts/ID supaya pengesahan sync tidak menggandakan jumlah tempatan.

## Batas platform dan keluaran

- Android dan PWA menggunakan adapter offline akaun; mod tetamu dikekalkan. Storan browser kekal terasing mengikut origin.
- Pemasangan debug diperlukan untuk QA; tiada andaian bahawa kebenaran pelayan boleh bergantung pada nama installer di client.
- Ciri ini memerlukan build Android/AAB dan kemas kini melalui Play Store. Deployment Vercel sahaja tidak menyampaikan ciri baharu kepada app Android.
- Kekalkan perubahan ABK/leaderboard/version dan fail kerja pengguna yang belum dikomit. Jangan membawa sumber lama ke production atau mengubah release Play Store tanpa hasil build yang boleh disemak.

## Pengesahan yang diperlukan

- Cold start offline selepas login online, termasuk sesi token yang perlu diperbaharui apabila online semula.
- Standard quiz dan mistake-review offline, draf selepas force-close, serta maklum balas segera.
- Sambungan terputus semasa sesi online, sebelum/selepas commit pelayan, dan semasa acknowledgement client.
- Retry/timeout/restart tidak menggandakan sejarah, kiraan kuiz atau XP.
- Pertukaran akaun/logout/penghapusan akaun dengan outbox pending tidak membocorkan atau memindahkan rekod kepada owner lain.
- Soalan berubah, storan gagal/rosak, sync separa, dan bank lama kekal mempunyai tindakan pemulihan.
- PWA akaun/tetamu, guest Android, ranking online, esei/ABK dan aliran authentication kekal lulus regresi.
- Ujian pada peranti Android sebenar dengan Internet dimatikan dan dipulihkan sebelum AAB dicadangkan untuk penerbitan.
