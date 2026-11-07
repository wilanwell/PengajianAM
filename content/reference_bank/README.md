> Pengumpulan Telegram kini mengutamakan PDF akademik dan mengecualikan bahan portal berita. Foto yang telah disimpan dikekalkan. Rekod aktif ialah `private/telegram-batch-2026-11-02-selective.json`.

# Bank rujukan Pengajian Am STPM

Untuk mencari PDF terpilih daripada Telegram Web, gunakan indeks `private/reviewed-web-pdfs.jsonl`. Setiap rekod memautkan mesej asal, sebab pemilihan, laluan fail dalam bank dan SHA-256. Kiriman semula yang disahkan melalui pautan Telegram boleh merujuk fail asal yang sama. Ringkasan bilangannya tersedia dalam bahagian `reviewed_web_pdf_bank` di `private/catalog.json`. Liputan rekod ini terhad kepada PDF terpilih.

Kohort permulaan: **2026**, dengan **Semester 2 / ABK dahulu**, kemudian Semester 1 dan 3. Ini keputusan susunan kerja berdasarkan persetujuan pengguna, bukan penetapan susunan rasmi peperiksaan. Tetapan dan batas pengesahan berada dalam `profile.json`.

Skill peribadi dipasang di `C:/Users/acera/.codex/skills/stpm-pengajian-am/SKILL.md`. Contoh arahan: `Gunakan $stpm-pengajian-am untuk analisis bahan rujukan Semester 2 dan sediakan draf soalan berserta skema cadangan.`

## Menggubal soalan berpandukan MPM

Untuk kohort 2026, gunakan [sukatan rasmi 900 Pengajian Am dan kertas soalan contoh MPM](https://portal.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2) sebagai rujukan utama. Sebelum menggubal atau meminda item, catat **kod kertas, nombor tajuk, hasil pembelajaran yang diuji dan halaman bercetak**. Semak bentuk soalan terhadap skema pentaksiran (hlm. 4–6 bagi 900/1–900/3) dan contoh kertas berkenaan. Latihan objektif Semester 2 mesti dilabel sebagai latihan pengukuhan.

Contoh pemetaan: **900/1 → §2.3, MA63 → hlm. 11 (halaman ke-21 PDF)**. Bezakan soalan yang menguji pemahaman kandungan perjanjian **(a)** daripada soalan yang meminta pelajar mengenal pasti sebab sesuatu peruntukan itu penting **(b)**. Hafalan nombor perkara sahaja tidak menunjukkan bahawa pelajar memahami kepentingannya. Semak fakta jawapan dengan teks perjanjian apabila perlu dan rekod rujukan perkara secara berasingan.

Kertas percubaan dan bahan Telegram boleh mencetuskan idea atau menunjukkan salah faham lazim. Jika bercanggah tentang skop atau format, ikut MPM. Jika padanan hasil pembelajaran atau kunci belum dapat disokong, simpan item sebagai draf untuk semakan. Soalan ciptaan projek ialah latihan; jangan labelkan sebagai soalan rasmi MPM.

## Sumber yang sudah ada

`existing-summary.json` melaporkan hasil semakan kewujudan dan SHA-256 fail daripada manifest kajian terdahulu. Daftar terperinci berada di `private/existing-sources.json`. Cap sepadan hanya membuktikan salinan sama dengan rekod terdahulu; ia tidak membuktikan ketulenan kertas, ketepatan skema atau kesesuaian sukatan baharu.

Rujukan sedia ada:
- `../semester2/` dan `../semester3/`: bank latihan asal projek.
- `../../tools/ai_evaluation/reference_materials/abk-exam-evidence-draft.json`: rumusan ABK terdahulu, dengan kelulusan guru belum diperoleh.
- `../../build/release-checks/abk-past-year-trials-review/`: manifest, penunjuk halaman dan laporan kajian terdahulu. Fail asal didaftarkan mengikut lokasinya; persediaan ini tidak memindahkannya.

## Menyediakan eksport Telegram

Pilihan pengguna mulai 2 November 2026: kecualikan **Videos**, **Video messages** dan **Voice messages**. Sertakan chat, gambar dan dokumen. Video serta mesej suara yang sudah dimuat turun dikekalkan; ketiadaan media yang dikecualikan atas pilihan ini direkodkan sebagai pengecualian, bukan kegagalan mendapatkan lampiran. Pilihan ini tersimpan dalam `profile.json` dan rekod kelompok.

Dalam Telegram Desktop, buka kumpulan/saluran yang dipilih → menu `…` → `Export chat history`. Pilih **Machine-readable JSON**, sertakan fail dan gambar soalan/skema yang diperlukan, serta semak had saiz supaya lampiran tidak tertinggal. Simpan seluruh folder eksport bersama `result.json` dan subfolder media. Pilih bahan Pengajian Am yang anda berhak gunakan; asingkan perbualan peribadi yang tidak berkaitan.

Lokasi cadangan: `C:/Users/acera/Documents/PengajianAm/content/reference_bank/private/telegram/`. Anda sendiri mengendalikan log masuk Telegram. Eksport tidak memerlukan pemberian kata laluan, OTP atau fail sesi kepada pembantu.

Gunakan folder sumber berasingan bagi setiap chat. Telegram boleh menulis terus ke folder pilihan; pastikan tiada eksport chat lain di dalamnya. Alat import menginventori keseluruhan folder tersebut, termasuk subfolder. Jika `private/telegram/` sudah mengandungi satu eksport, gunakan folder saudara seperti `private/telegram-cnm/` untuk eksport berikutnya.

Rujukan: [Eksport chat rasmi Telegram](https://telegram.org/blog/export-and-more). Sokongan format peperiksaan bermula dengan [sukatan MPM](https://www.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2), bukan undian peserta chat.

## Mengimport

Jika eksport yang sedang berjalan menggunakan HTML sahaja, kekalkan proses itu. Selepas skrin Telegram mengesahkan selesai, gunakan `tools/convert_telegram_html_reference.py` dengan `--expected-messages`, `--metadata-from` dan `--completion-verified`. `--copy-to` menyalin arkib lengkap ke folder bank yang kosong sebelum mencipta `derived-from-html.json`. Import JSON terbitan itu dengan alat import biasa. Halaman HTML asal kekal sebagai sumber; JSON terbitan dilabel jelas, mengekalkan penunjuk halaman/ID mesej dan tidak mereka semula ID akaun yang tiada dalam HTML. Pengesahan bilangan mesej dan halaman lengkap menghalang import arkib separa.

Jalankan dari folder projek dengan Python 3.10 atau lebih baharu; tiada pakej tambahan diperlukan:

```powershell
py -3.13 tools/import_telegram_reference.py 'C:\lokasi\ChatExport\result.json'
```

Alat menerima eksport satu chat atau eksport akaun dengan `chats.list`. Ia membaca fail setempat dan menulis satu kelompok baharu ke `private/imports/tg-<cap>/`. Folder output mesti berada di luar folder eksport. Tiada panggilan API atau akses akaun Telegram dibuat.

Jika eksport masih berjalan, alat berikut boleh menunggu JSON lengkap dan arkib stabil sebelum mengimport sekali:

```powershell
py -3.13 tools/watch_telegram_reference.py content/reference_bank/private/telegram/result.json --status content/reference_bank/private/telegram-import-status.json
```

Pemantau berjalan setempat, memeriksa setiap 30 saat dan berhenti selepas import, kegagalan atau 24 jam. Ia tidak membuka Telegram, meneruskan muat turun selepas Telegram ditutup atau memulakan eksport kumpulan lain. Statusnya disimpan di fail yang dinyatakan; status `indexed` bermakna JSON lengkap sudah diindeks, bukan kandungan akademik telah disahkan. Jika komputer dimatikan, pemantau perlu dimulakan semula.

Hasil setiap kelompok:
- `manifest.json`: cap arkib, kiraan mesej/fail, lampiran hilang, pendua kandungan dan status belum disemak.
- `messages.jsonl`: teks boleh dicari, `chat_key`, ID mesej, ID mesej balasan, lampiran dan rekod mesej asal.
- `files.jsonl`: inventori laluan, saiz, SHA-256 dan fail pendua.

Import semula arkib yang sama tidak menambah kelompok. Perubahan kandungan arkib atau lampiran menghasilkan kelompok berbeza. Pendua ditandakan, bukan dipadam. Laluan lampiran yang keluar daripada folder eksport tidak dibaca. Folder asal perlu dikekalkan kerana alat menyimpan penunjuk lokasi, bukan menyalin keseluruhan arkib.

Contoh carian selepas import:

```powershell
rg -n -i 'graf|peratus|skema|pembetulan' content/reference_bank/private/imports -g messages.jsonl
```

Gunakan `chat_key` dan `reply_to_message_id` untuk menjejaki konteks balasan. Gambar/PDF belum di-OCR, dibaca atau disahkan melalui import; fail hilang perlu dieksport semula. Jangan anggap semua rekod sudah menjadi pasangan soalan-jawapan yang sah.

## Selepas import

Katalog gabungan berada di `private/catalog.json`: setiap sumber mempunyai ID kelompok, tempoh mesej, kiraan rekod dan senarai lampiran yang belum tersedia. `private/cross-source-duplicates.jsonl` memadankan media yang mempunyai SHA-256 sama antara kelompok tanpa memadam salinan asal atau hubungan mesej. Kemas kini kedua-duanya selepas import baharu dengan `py -3.13 tools/catalog_telegram_reference.py`.

Status eksport tambahan bermula 2 November 2026 direkodkan dalam `private/telegram-batch-2026-11-02.json`. Eksport mentah setiap kumpulan berada dalam folder saudara `private/telegram-<nama>/`, dan setiap pemantau menggunakan fail statusnya sendiri. Penandaan pendua mengesan kandungan fail yang sama; ia belum menilai kesamaan soalan atau ketepatan jawapan.

Pilih satu kelompok untuk analisis, padankan kertas dengan skema dan pembetulan chat, lalu petakan kepada sukatan kohort sasaran. Simpan nota semakan dalam `private/reviewed/` dan draf soalan baharu dalam `private/drafts/`.

Rekod bagi setiap dapatan: sumber dan penunjuk halaman/mesej, tahun/semester, kemahiran, jawapan asal, pembetulan, alasan, status ketulenan, kesesuaian sukatan, semakan jawapan dan semakan guru. Perbincangan peserta bermula dengan status belum disahkan; jawatan guru juga perlu disokong bukti, bukan diteka daripada nama.

`private/` diabaikan oleh Git supaya arkib chat dan lampiran kekal setempat. Ini bukan penyulitan atau sandaran; simpan salinan sandaran anda sendiri. Panduan, profil, ringkasan kiraan dan alat import boleh dijejaki dalam projek. Hasil kerja ini belum mengubah kandungan aplikasi atau menerbitkan bahan.

Pilihan kandungan CNM (2 November 2026): kecualikan fail portal berita dan edisi akhbar yang dikenal pasti. Fail yang dilangkau direkodkan dalam `private/telegram-cnm-content-exclusions.json`; nama tepat dalam polisi sumber membezakan pengecualian pengguna daripada kegagalan lampiran. Telegram Desktop tidak menyediakan penapis nama fail pukal, jadi semakan berkala tidak menjamin semua fail berita sempat dilangkau. Dokumen peperiksaan, skema, nota dan laporan peperiksaan dikekalkan.

## Eksport terpilih tanpa bahan berita

Rekod aktif ialah `private/telegram-batch-2026-11-02-selective.json`. Senarai mesej dieksport dengan SEMUA kotak lampiran tidak dipilih, supaya berita tidak dimuat turun dalam eksport pukal. `tools/plan_telegram_media_review.py` menyediakan giliran semakan sahaja; calon dokumen perlu disemak dalam konteks Telegram dan gambar perlu disemak secara visual sebelum Save As. Asal yang meragukan ditahan. Simpan fail terpilih dengan ID mesej dalam nama dan jejak keputusan semakan. Metadata lengkap bukan bermakna muat turun media atau import bank lengkap. Lampiran CNM dibuat terakhir selepas sumber lain diproses. Jangan jalankan pemantau import biasa pada arkib metadata sahaja.
