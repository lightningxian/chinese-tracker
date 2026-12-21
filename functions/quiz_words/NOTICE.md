# Quiz word lists

`hsk1.json` … `hsk6.json` are the centre's own **HSK 3.0** word lists (owner, 2026-12-21:
"kosakata 3.0" Word files), converted by `tool/quiz_words/build.py`. Each entry keeps the
simplified word (`s`), its pinyin (`p`), the centre's Indonesian meanings (`i`) and up to two
English meanings (`m`). The Word files themselves are not in the repository.

The English meanings were matched by word and pinyin from
[drkameleon/complete-hsk-vocabulary](https://github.com/drkameleon/complete-hsk-vocabulary)
(`complete.min.json` at commit `7ac65bf1a6387d35f1ade478906172a19311c7f9`, SHA-256
`52d8e64ba65a6db4a38ea34302c6de5df53cdb5145254b25edcbf93b80676434`; MIT License,
Copyright (c) 2026 Yanis Zafirópulos). Those meanings come from **CC-CEDICT**
(https://www.mdbg.net/chinese/dictionary?page=cedict), licensed under **Creative Commons
Attribution-ShareAlike 4.0**; the English in these files is shared under the same licence.
The app credits both sources on the Quiz page.

Admins may change the lists in the app (Quiz words); an edited level is kept in Firestore
`quiz_words/hsk<n>` and these files stay the built-in list it can go back to.
