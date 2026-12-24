# Worksheet import

> **App:** Easy Study · Figma UI spec: [design/FIGMA_AI_SPEC.md](design/FIGMA_AI_SPEC.md)

Two scanners, both admin-only on web, both ending on the same *Check before adding* review:

| | **Scan paper with AI** (question bank main button, since 2026-11-13) | **Scan without AI** (⋮ menu, exercise form) |
|---|---|---|
| Reads | PDF (any page count up to 900) or JPG/PNG/WebP, scanned or text | text PDFs, DOCX, images; scanned PDFs up to 8 pages (Tesseract OCR) |
| Where | Gemini `gemini-3.8-flash` through **Firebase AI Logic** (no API key in the app) | on your device |
| Returns | every question typed and in its printed part, keys for reading/writing (solved by the model or read from a printed key), pictures cut out and uploaded, HSK level and paper code | plain text → `QuestionImportUtils` layout parser |
| Code | `lib/services/worksheet_ai_import_service.dart`, `worksheet_page_images.dart`, `lib/features/question_bank/question_bank_ai_import*.dart` | `worksheet_import_service.dart`, `worksheet_text/`, `question_import_utils.dart` |

## AI reader: one-time setup (owner, Firebase console)

1. **AI Services → AI Logic → Get started.** Choose the **Gemini Developer API** (free tier, no card). The wizard enables the API and turns on App Check enforcement for AI Logic (required by Google since 2026-11-02).
2. **Create a reCAPTCHA Enterprise key** (the Firebase console no longer offers v3, 2026-11-16): **Google Cloud console → Security → reCAPTCHA → Create key**, platform **Website**, **score-based** (no checkbox), domains `chinese-tracker.web.app` and `chinese-tracker.firebaseapp.com` only (never `localhost` on a production key; local runs use the debug provider, step 4). Copy the key. Then **Firebase → Build & Release → App Check → Apps → Web app → Register → reCAPTCHA Enterprise** and paste it.
3. Give the key to Claude: it is public and becomes the default `APP_CHECK_SITE_KEY` in `scripts/deploy_web.sh` (a `deploy.env` in the repo, git-ignored, can still override it). Then `scripts/deploy_web.sh --web-only`.
4. For local runs, App Check → Apps → ⋮ → **Manage debug tokens**: add the token the browser console prints when the app runs with `--dart-define=APP_CHECK_DEBUG=true`.
5. Leave **Firestore, Functions and Storage unenforced** (the Android APK is sideloaded and has no Play Integrity).

Until step 3 is live, **Scan paper with AI** says "AI reading is not set up for this project yet". Checked on 2026-11-17: a call without an App Check token gets `401 Firebase App Check token is invalid` from AI Logic, so the site key is the only thing that switches the scan on; the model name is on Firebase's supported list. Since the owner's decision of 2026-11-17 the AI scan is an extra: papers are read by the built-in reader (Build 1B in `docs/PLAN.md` §4), which needs no key. Cost: Gemini 3.8 Flash has a free tier; one 16-page paper is a fraction of a cent beyond it.

## After an AI scan of an HSK paper

- The sheet is one worksheet (the paper code, e.g. `H326202Z`) with part headings (`一、听力 · 第一部分 · 第1-5题`), category **HSK Simulation**, level from the paper.
- Listening keys are unknown (the reader has no audio): open the worksheet → **Answer key** (key icon) and type the printed key (`1 D 2 A …`, `11 √ 12 ×`, `41-45 ECBAD`). The reader solves reading and writing itself when the paper prints no key, so type the official key for those numbers too, and check the writing answers (ordering, characters) in the editor: the dialog reads letters and √ × only.
- Upload the **Listening recording** on the worksheet screen (one MP3 for the whole listening part; students get one player while answering those questions). **Limit today: 10 MB**, less than a normal 30-minute HSK recording; Build 1B raises it to 60 MB. Until then shrink the file to a mono 32 kbps `.m4a`. A question's own clip goes in the editor's *Add audio*.
- Pictures the reader cut out appear on the questions (a picture per choice for part 1). Wrong crop → open the question in the editor and replace the choice's picture.
- Build the package: Exercises → New → pick the worksheet, set the time limit (HSK 3: 85 minutes), publish, assign. The player gives one attempt with a server clock and shows HSK marks per part at the end.

---

## Exercise Books (since 2026-12-24, v0.1.110)

The centre's own **Exercise Book** PDFs are recognised by their header. Use **Scan paper** as usual; no other setting.

1. **Slot 1:** the book. Answers on its own KUNCI pages are read with it.
2. **Slot 2 (optional):** an answer PDF, for a book with no KUNCI pages. A chosen PDF wins over the book's own key.
   Layout: a heading per package or story, then `1. B  2. A …`.
3. The **Check the exercise book** page shows how many questions and answers were found. Open a package to read it,
   change an answer, untick what you do not want, then **Add**. An answer that is not clear is marked; the worksheet
   cannot be assigned until it is filled in.

| Book form | Saved as |
|---|---|
| Stories with questions | Multiple choice, the story kept with its questions |
| Fill from a word box | Fill in the blank, the box of its own part as choices |
| Match the sentences | Matching, the printed letters |
| Reading, A B C | Multiple choice |
| Write the characters / the pinyin | Typing, every accepted answer |
| Words in order | Compose sentences (`/` in the key = a second right order) |
| Picture and word | Picture sentence, marked by a teacher |

Code: `lib/services/exercise_book/` (`BookPage` = the glyphs with their places, `ExerciseBookReader`, `BookKey`,
`book_pictures.dart`) and `lib/features/question_bank/exercise_book_*.dart`. The books and their text are never
committed; tests build made-up pages with `test/support/book_page_builder.dart`.

Not read: the pinyin above the characters and the small extra tasks under a story.

---

## On-device scanner (the original path)

Admins upload **PDF, Word, or image** worksheets on the exercise form or from the bank's ⋮ menu (**web only**). The app reads the file **on your device**, detects the worksheet type, and builds draft questions for review.

> **Platform:** Worksheet import and the question bank are **admin-only on web**. Since 2026-11-13 Gurus build their own practice packages from the bank (web), assign them and edit or delete only the packages they created. Murid can still **do** exercises on mobile.

---

## Where the scanner is used

- **Exercises → Scan worksheet** (top button / FAB): pick a file → review → the exercise form opens filled in.
- **Question bank → ⋮ → Load the centre's sample sheets**: the ten CONTOH LATIHAN SOAL sheets, already scanned and keyed (`assets/question_sets/contoh_latihan_soal.json`), added to the bank without duplicates.

- **Question bank → Scan worksheet** (main button): detected questions go through a *Check before adding* list (type + answer per question, untick to skip, set level) and then into the bank **as one worksheet**: the bank lists one row per sheet (code, title, type, level, question count); open it to see and edit the questions in sheet order. If a sheet with the same code is already in the bank, the review offers *Replace it* (default) or *Keep both*. In the exercise form, *From bank* shows the worksheets of that type; ticking a worksheet adds all its questions.
- **Quizzes → edit → Scan worksheet**: the multiple-choice questions become quiz questions.
- **Exercise form → Import from worksheet**: fills the whole exercise (type, instructions, passage, questions).

All three share `lib/features/teacher/worksheet_scan_flow.dart` (pick file → read → review screen).

## Admin workflow

1. Sign in as **Admin**
2. **Exercises → New exercise** (or edit an existing draft)
3. Tap **Choose file to upload**
4. Wait for progress: **Prepare file → Read file → Detect questions**.
   The dialog shows the time elapsed, a rough time left and what is happening
   (page *n* of *m*, OCR phase). Text PDFs and Word files take a few seconds;
   scanned pages and photos 20–40 s each, and the first scan in a session
   also downloads the Chinese OCR data (about 15 MB).
5. In the review dialog:
   - Check the **detected type** and question preview
   - Check the **answer key** line. The centre's own sheets carry no key; when
     the sheet code (`310001-RDG`) is in the bundled sample set
     (`assets/question_sets/contoh_latihan_soal.json`,
     `lib/core/utils/worksheet_answer_keys.dart`) the answers are filled in
     from it and the line says how many. Otherwise every choice defaults to
     **A** and compose sentences keep the order on the sheet: fix them in the
     question bank after importing.
   - Edit extracted text if OCR missed anything
   - Tap **Re-analyze** after edits
6. **Import questions**, then publish and assign as usual

Always review before saving — OCR can misread handwriting, small text, or watermarks.

---

## Supported files

| Format | How it is read |
|--------|----------------|
| **PDF** (text-based) | Text layer extracted directly (`pdfrx`) |
| **PDF** (scanned) | Each page rendered and OCR’d in the browser (Tesseract.js) |
| **DOCX** | Word XML parsed locally |
| **JPG / PNG / WebP** | OCR in the browser |
| **DOC** (legacy Word) | Not supported — save as **DOCX** or **PDF** |

**Limits**

- Max file size: **15 MB**
- Scanned PDF OCR: up to **8 pages** (split larger files)

---

## Question detection

After text is extracted, `QuestionImportUtils` (`lib/core/utils/question_import_utils.dart`) inspects layout and keywords to pick an exercise type and parse questions.

| Detected form (thesis code) | Worksheet signals | Saved as | Student UI |
|---|---|---|---|
| **Multiple choice** | Numbered questions with **A–D** options; `*`/`✓` marks the key | `multiple_choice` | Pick one answer |
| **R1 Fill in the blank (选词填空)** | 选词填空 / ISILAH DENGAN KATA; sentences with `（ ）`, `（B）` or `____`; a word bank (`A. 的 B. 了 …` or `（喜欢 因为 所以）`) | `reading_cloze` (shared word bank + one prompt per blank, same data as matching) | Choose the word for each blank |
| **R2 Matching (对话配对)** | Answer bank **A–F** listed once + numbered prompts ending `（ ）`/`（A）`; LATIHAN SOAL patterns | `matching` | Match prompts to options |
| **R3 Reading comprehension (阅读理解)** | 阅读理解 / 短文 / bacalah; a paragraph before numbered A–D questions | `multiple_choice` + `passage` | Passage card above every question |
| **R4 Order the sentences (句子排序)** | 句子排序 / urutkan; `1.` then lettered sentences `A …` `B …`; optional key `答案：BCA` | `compose_sentences` (one sentence per part, in the key's order) | Drag sentences into order |
| **True/false (判断对错, P1/L2)** | 判断对错 / benar atau salah; statements ending `（√）` `（×）` / 对 错 / (T) (F) | `multiple_choice` with options 对 (True) / 错 (False) | Pick 对 or 错 |
| **L3 Listening (听力)** | 听力 / 听录音 / dengarkan + A–D questions | `listening` (questions only; attach audio in the form) | Listen and pick |
| **Compose sentences (组词成句)** | 组词成句 / menyusun kalimat; spaced or `/`-separated parts | `compose_sentences` | Reorder word parts |
| **True/false with ★ statements** | numbered text, then `★ statement （ ）` | `multiple_choice` 对 / 错 (text + statement in the prompt) | Pick 对 or 错 |
| **Fill in the blank, several word lists** | boxed lists (`周末 带 游戏 跟 作业`) or lettered parts (`A想 B意思 …`), one per group of sentences | `multiple_choice`, each blank with its group's words | Pick the word |
| **T2 Type the hanzi (写汉字)** | sentence with `（gāng）` pinyin in the gap | `type_hanzi` (keyword = pinyin, accepted answers typed by the admin) | Type the character |
| **T5 Picture + keyword (看图写句子)** | Buatlah Kalimat + gambar; `1. 页：———` | `picture_sentence` (keyword, picture uploaded in the editor) | Write a sentence with the keyword |
| **Exam passage with numbered gaps** | `46-48.` passage with `46` gaps, then `46. A … B … C … D …` | `multiple_choice`, prompt = passage + （46） | Pick A–D |
| **Inline options** | `A 不是南方人 B 会说南方话 C 今天搬到南方` on one line, or `A xxx` lines | split into options before parsing | — |

Pinyin printed above the characters (HSK 1–2 sheets) is removed first
(`lib/core/utils/worksheet_text_normalizer.dart`), and the centre's file code
(`320001-WRT`) gives the HSK level and skill section.

The review screen names the detected form and counts in its summary (e.g. "Detected R1 fill in the blank (选词填空) · HSK 2 — 3 blanks, 4 words in the bank. 1 blank without an answer letter: set the correct word in the editor."). Unmarked true/false statements default to 对; unmarked blanks default to A; ordering groups without a key keep the printed order and say so in the prompt, so the admin fixes them before saving. The type dropdown on the review screen overrides the guess.

The parser also tries to read **HSK level** from the worksheet title (e.g. “HSK 3”) and filters noise (page numbers, watermarks).

---

## How it works (technical)

```
Upload file
    ↓
WorksheetImportService (client)
    ├── PDF  → PdfTextReader (text layer, then OCR fallback)
    ├── DOCX → DocxTextReader
    └── Image → Tesseract.js via web/worksheet_ocr.js (chi_sim+eng)
    ↓
Plain text
    ↓
QuestionImportUtils.parseWorksheet()
    ↓
Review dialog → Import into exercise form
```

**Web (Chrome):** full support — PDF, Word, and image OCR.

**iOS / Android:** worksheet upload is **not available**. Create exercises manually on mobile, or use the web app to import worksheets.

Files are processed in the browser. Nothing is uploaded to Gemini, Cloud Vision, or any third-party AI service for import.

---

## Run the app

```bash
cd ~/Projects/chinese-tracker
flutter run -d chrome
```

Worksheet import requires **web** (`flutter run -d chrome`). It is not available on Android or iOS builds.

No extra setup, secrets, or Firebase Functions are required for worksheet import.

---

## Troubleshooting

| Error | Fix |
|-------|-----|
| No text found | Use a sharper scan, export as PDF/DOCX, or paste/edit text in the review dialog |
| Scanned PDF too many pages | Split into files of ≤ 8 pages |
| Old `.doc` file | Save as `.docx` or PDF in Word |
| OCR slow on first run | Tesseract downloads Chinese + English language data once |
| Wrong question type | Edit text in the review dialog → **Re-analyze**, or change type manually on the form |
| Matching split across sections | Parser may warn — create two exercises (Part 1 / Part 2) |
| “Cloud AI” / Gemini / quota errors | Hard-refresh the browser — you may be on an old build; current import is local only |

---

## Privacy

Worksheet files stay on your device during import. Only the exercise you save is stored in Firestore (questions, instructions, assignments).

---

## Related docs

- [APP_OVERVIEW.md](../APP_OVERVIEW.md) — exercise types and teacher workflows
- [SETUP.md](../SETUP.md) — Firebase and first-time app setup
- [Screen inventory](../screen-inventory/SCREEN_INVENTORY.md) — all screens, routes, and dialogs
