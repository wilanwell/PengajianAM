<a id="cadangan-latihan-merangka-esei-bahagian-c"></a>

# Proposed Section C essay planning practice

<a id="latihan-semester-2-dalam-aplikasi"></a>

## Semester 2 practice in the app

Three essays are provided: **Kejiranan di bandar** (5+0), **Penggunaan air di rumah** (1+4) and **Pembaziran makanan di kantin** (2+3 or 3+2). Each session saves progress on the device and distinguishes correct first attempts, answers after hints, and supplied corrections. These keys are editorial proposals for the three original exercises.

Open **Topik Pembelajaran → Semester 2 → Bahagian C · Latihan merangka esei**. Before answering, students read the instructions and press **Mula latihan**. The app assigns one essay automatically. Each task allows a maximum of two attempts. After the first incorrect attempt, students receive a hint; after the second incorrect attempt, a correction appears. To try the module separately, run `flutter run -t tools/essay_preview/main.dart`.

This proposal is for Semester 2. The module assesses the ability to plan five points. The MPM 900/2 sample paper, Section C, printed page 52, asks candidates to choose one essay, write 300 to 350 words and present five ideas. Question 6 asks for causes and measures. [Official MPM syllabus and sample papers](https://portal.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2)

<a id="aliran-yang-dicadangkan"></a>

## Proposed flow

One menu: **Bahagian C → Latihan merangka esei**. A session displays one original essay question, which remains visible throughout the three steps. Students can change their selections before pressing **Semak**.

| Step | Interaction | Feedback after pressing Semak |
|---|---|---|
| 1. Identify the requirements | Select every focus requested. Options name the focus together with the issue or responsible party, such as causes of supply disruptions in an area. | Highlight the wording in the question that establishes each focus, and distinguish background information from instructions. |
| 2. Choose an allocation of five points | Choose a pattern that fits the practice outline. If both arrangements are allowed, show one combined option, **2+3 or 3+2**. | Explain what each number represents in the order of the focuses. If the stem specifies one mandatory idea, identify it. |
| 3. Build the outline | Students select and group point cards by focus until they have five distinct ideas. Include options that are off topic or overlap. | Accept every outline that meets the requirements and permitted allocation. Give a specific reason for each error and distinguish a new idea from an example of the same idea. |

In guided practice, provide feedback after each step. After an incorrect first attempt, offer a hint and another attempt. Distinguish unaided answers from answers after assistance. If students are still incorrect, show the correction so they can continue to the next step. In a future independent mode, show feedback after all three steps. Practice targeting specific skills can reuse the same essay collection for revision.

<a id="cara-menentukan-pola"></a>

## Determining the pattern

| Student choice | How to establish the key for an item |
|---|---|
| 5+0 | All five ideas address one focus. |
| 1+4 | In the reviewed bank examples, one idea is specified and candidates must provide four other ideas. Identify the mandatory idea and explain why that sentence is more than background information. |
| 2+3 or 3+2 | Two focuses must be addressed. Record the accepted allocations for the item. The number of points for each focus can be flexible when the item guidance allows it. |

The numbers summarise the point allocation. Trial materials also contain other patterns, such as 1+2+2. If the stem supports more than one pattern, accept the valid patterns or clarify the stem before publication. For the first version, choose stems that clearly fit the three target patterns.

<a id="contoh-satu-sesi"></a>

## Example session

**Original practice question:** *Huraikan punca pembaziran makanan di kantin sekolah dan langkah yang boleh diambil oleh pengusaha kantin untuk mengurangkannya.*

1. **Requirements.** The card options are *punca pembaziran*, *kesan kepada murid*, *langkah pengusaha kantin* and *tindakan penguatkuasaan kementerian*. The two correct choices are *punca pembaziran* and *langkah pengusaha*. If students select ministry action, the feedback refers to the phrase *oleh pengusaha kantin*.
2. **Allocation.** For this practice item, accept two causes and three measures, or three causes and two measures. Combine both arrangements into one option.
3. **Points.** Provide at least three distinct ideas for each focus so that both allocations can actually be constructed. Example causes are *murid membeli melebihi keperluan*, *saiz hidangan tetap yang terlalu besar*, and *lebihan masakan akibat anggaran kehadiran yang tersasar*. Example measures are *menawarkan pilihan saiz hidangan*, *menggunakan prapesanan untuk menganggar permintaan*, and *memasak secara berperingkat*. The option *kos pelupusan sisa meningkat* describes an effect. The option *kementerian menggubal peraturan baharu* proposes action by another party. Both can test whether students have read the requirements accurately.

The example outline contains two causes (*pembelian berlebihan* and *hidangan terlalu besar*) and three measures (*pilihan saiz*, *prapesanan* and *masakan berperingkat*). An outline with three causes and two measures is also accepted. Practice scores should be shown by skill; the module does not yet assess elaboration, examples, language or the quality of a complete essay.

<a id="pelaksanaan-yang-dicadangkan"></a>

## Proposed implementation

The multiple-choice quiz model uses one correct-answer index. In the essay module, each record contains a question, focuses, accepted allocations, a mandatory idea (if any) and point cards. The app evaluates selections after students press **Semak** and distinguishes ideas by focus so that two paraphrases of the same point are not counted twice. The current task, attempts and feedback are saved so that students can resume practice. For additional sets, review the questions, accepted outlines and reasons for incorrect options before adding them to the app.

<a id="asas-daripada-bank-rujukan"></a>

## Basis in the reference bank

- Cikgu Laila, message 507, Semester 2 trial analysis by Cikgu Faezz, PDF pages 1–3. Page 1 distinguishes *kepentingan* from *cabaran*. Page 2 provides examples of a single focus and one supplied idea. Page 3 also uses 1+2+2. [Bank material](<../reference_bank/private/telegram-selective-2026-11-02/laila/selected-files/507__ANALISIS_ISU_ESEI_PENGGAL_2_2021_BERDASARKAN_TRIAL_SELURUH_MALAYSIA.pdf>)
- Kelas Maya, message 34820, Semester 2 theme and focus analysis, PDF page 1. The table distinguishes themes from focuses and shows that the party named in a question also determines the answer's scope. [Bank material](<../reference_bank/private/telegram-selective-2026-11-02/kelas-maya/selected-files/34820__ANALISIS Tema dan Fokus Soalan Esei PA Sem 2 2013-2021.pdf>)

The two bank links above point to local-only evidence under Git-ignored `private/` folders. They are unavailable on GitHub and in fresh clones.

These teachers' analyses help shape the exercises. Each allocation key intended for publication needs a review specific to that item.
