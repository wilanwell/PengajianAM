# Semester 2 — Alih Bentuk Komunikasi: Kenal Pasti Graf

100 soalan objektif asal, disediakan pada 26 Oktober 2026. Setiap item mempunyai arahan bergaya Bahagian B, empat pilihan, jawapan dan penerangan. Ini latihan mengenal pasti media, bukan soalan rasmi MPM, salinan kertas peperiksaan atau pengganti latihan membina graf penuh. Situasi, tarikh dan angka latihan tidak didakwa sebagai statistik rasmi.

- `question-bank.txt`: semua soalan dan skema untuk semakan manusia.
- `question-bank.json`: kandungan, kunci jawapan dan rujukan pola setiap item.
- `validation.json`: pemeriksaan struktur, liputan dan imbangan jawapan.
- `research-notes.md`: kaedah penyelidikan, rujukan serta batas pemilihan media.

Semua maklumat struktur yang diperlukan dinyatakan dalam arahan; pelajar tidak perlu meneka petikan yang tidak disertakan. Frasa “Antara pilihan berikut” digunakan kerana sesetengah arahan boleh menerima media alternatif. Pilihan setara yang sah tidak dijadikan pengalih perhatian.

## Liputan

| Jenis media | Soalan |
|---|---:|
| Bar mudah / garis tunggal | 2 / 2 |
| Bar kompaun / garis kompaun | 8 / 8 |
| Bar komponen / garis komponen | 10 / 10 |
| Gabungan bar kompaun dan garis | 10 |
| Gabungan bar komponen dan garis | 10 |
| Bar piramid kompaun / komponen | 10 / 5 |
| Histogram piramid | 5 |
| Bar memesong / garis memesong | 5 / 5 |
| Pai mudah / berbanding / bertingkat | 4 / 3 / 3 |
| **Jumlah** | **100** |

Jawapan asal A–D masing-masing 25; aplikasi mengacak pilihan apabila sesuai. Metadata rujukan disimpan bersama sumber kandungan. Kunci jawapan akaun berdaftar dimuatkan ke skema `private`, mengikut kontrak kuiz sedia ada.

Semester semasa dalam profil tetap maklumat pengguna. Penambahan topik ini tidak menukar profil, sejarah, XP atau kemajuan semester lain. Katalog tetamu ialah aset luar talian; telefon memerlukan binaan aplikasi baharu untuk menerima tambahan kandungan tersebut.

## Status penyepaduan

Diimport ke projek Supabase `lsgthdkglziuzitkmcyn` pada 26 Oktober 2026: 1 topik, 100 soalan aktif dan 100 kunci jawapan peribadi. Import berulang tidak menambah pendua. Cap kandungan Semester 1/3 serta kiraan 28 sejarah kuiz dan 270 respons sedia ada kekal selepas import. Import manual SQL Editor ini tidak mendaftarkan rekod dalam sejarah migrasi CLI.

Ujian transaksi pelayan meliputi 4 kombinasi 10/20 soalan × latihan/peperiksaan, 60 respons, penskoran pilihan teracak, penerangan dan penulisan sejarah. Semua aktiviti sintetik dibatalkan dan ketiadaannya disahkan semula. 55 ujian Flutter tetamu/topik turut lulus, termasuk keserasian katalog, kuiz, jurnal pemindahan dan navigasi Semester 2/3. Ini ujian automatik, bukan ujian versi baharu pada telefon.

Katalog sumber kini 13 topik/340 soalan. Semua 12 topik/240 soalan dalam katalog sebelumnya dikekalkan tepat mengikut ID dan kandungan. Bukti import dan keputusan pelayan berada di `supabase/verification/semester2/`; log Flutter di `build/release-checks/semester2-guest-tests.log`.

Susulan: AAB **1.2.0 (5)** sudah dibina, disahkan kandungan/tandatangannya dan dihantar ke Closed testing Alpha pada 26 Oktober 2026. Semua 508 ujian Flutter lulus. Google Play memaparkan **Changes in review**, dengan quick checks masih berjalan. Kemas kini belum tersedia untuk telefon pada semakan ini. Lihat `docs/google-play-release.md` dan `build/release-checks/release-1.2.0-5-status.json`.
