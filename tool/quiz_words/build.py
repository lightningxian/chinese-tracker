"""Quiz word lists, HSK 3.0 (owner 2026-12-21, "I build them in").

Reads the centre's own word lists (six Word files "New HSK <n> 3.0 Words 2026.docx",
one word per paragraph: "汉字 = pinyin → Indonesian; meanings") and adds English
meanings from drkameleon/complete-hsk-vocabulary (MIT; meanings from CC-CEDICT,
CC BY-SA 4.0) at a pinned commit. Writes functions/quiz_words/hsk<n>.json as
[{s, p, i, m}]: simplified word, pinyin, Indonesian meanings, English meanings
(m may be empty: the Quiz then shows Indonesian only).

The Word files are not kept in the repository; the owner holds them.
Run: py -I tool/quiz_words/build.py <folder with the .docx files> <complete.min.json>
complete.min.json: https://raw.githubusercontent.com/drkameleon/complete-hsk-vocabulary/
7ac65bf1a6387d35f1ade478906172a19311c7f9/complete.min.json (sha256 52d8e64ba65a6db4…).
"""
import glob
import hashlib
import html
import json
import os
import re
import sys
import unicodedata
import zipfile

sys.stdout.reconfigure(encoding="utf-8")
LINE = re.compile(r"^\s*(\S+?)\s*=\s*(.+?)\s*(?:→|->)\s*(.+?)\s*$")
# Dictionary senses that are no use as a quiz meaning.
NOT_A_MEANING = re.compile(r"^(surname |(old |archaic |erhua )?variant of |used in |see |abbr\. for |CL:|Taiwan pr\.)", re.I)
SOURCE_SHA = "52d8e64ba65a6db4a38ea34302c6de5df53cdb5145254b25edcbf93b80676434"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "functions", "quiz_words")


def plain(pinyin):
    """Pinyin without tones, spaces or marks: "bú kèqi" -> "bukeqi"."""
    s = unicodedata.normalize("NFD", pinyin.lower())
    return "".join(c for c in s if "a" <= c <= "z")


def paragraphs(path):
    xml = zipfile.ZipFile(path).read("word/document.xml").decode("utf-8")
    for p in re.findall(r"<w:p[ >].*?</w:p>", xml, re.S):
        text = html.unescape("".join(re.findall(r"<w:t[^>]*>([^<]*)</w:t>", p))).strip()
        if text:
            yield text


def toned(pinyin):
    """Pinyin with its tones, no spaces: "Bú kèqi" -> "búkèqi" (NFC)."""
    s = unicodedata.normalize("NFC", pinyin.lower())
    return "".join(c for c in s if c.isalpha())


def english_index(path):
    raw = open(path, "rb").read()
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        sys.exit("complete.min.json is not the pinned file")
    index = {}
    for e in json.loads(raw.decode("utf-8")):
        for form in e.get("f") or []:
            meanings = [str(m).strip() for m in form.get("m") or []
                        if str(m).strip() and not NOT_A_MEANING.match(str(m).strip())]
            pin = (form.get("i") or {}).get("y") or ""
            if meanings:
                # A name (capital pinyin: 比 Bǐ "Belgium") comes after the word.
                proper = pin[:1].isupper()
                index.setdefault(e.get("s"), []).append((toned(pin), plain(pin), meanings, proper))
    for forms in index.values():
        forms.sort(key=lambda f: f[3])
    return index


def english_for(index, word, pinyin):
    forms = index.get(word) or []
    # Same tones first (吧 ba is the particle, not bā "bar"), then the same
    # letters, then the only reading (the lists write tone changes: bú kèqi).
    for want, key in ((toned(pinyin), 0), (plain(pinyin), 1)):
        hits = [f[2] for f in forms if f[key] == want]
        if hits:
            return hits[0][:2]
    return forms[0][2][:2] if len(forms) == 1 else []


def main(folder, source):
    index = english_index(source)
    for n in range(1, 7):
        files = glob.glob(os.path.join(folder, f"*HSK {n} *.docx"))
        if len(files) != 1:
            sys.exit(f"HSK {n}: expected one Word file, found {len(files)}")
        words, by_key, skipped = [], {}, []
        for text in list(paragraphs(files[0]))[1:]:
            m = LINE.match(text)
            if not m:
                skipped.append(text)
                continue
            s, p = m.group(1), m.group(2)
            ind = [x.strip() for x in m.group(3).split(";") if x.strip()]
            key = (s, toned(p))  # 只 zhī and 只 zhǐ are two words
            if key in by_key:  # the same word twice: one entry, both meanings
                w = by_key[key]
                w["i"] += [x for x in ind if x not in w["i"]]
                continue
            w = {"s": s, "p": p, "i": ind, "m": english_for(index, s, p)}
            by_key[key] = w
            words.append(w)
        with open(os.path.join(OUT, f"hsk{n}.json"), "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(words, ensure_ascii=False, separators=(",", ":")) + "\n")
        no_en = sum(1 for w in words if not w["m"])
        print(f"HSK {n}: {len(words)} words ({no_en} without English), {len(skipped)} lines skipped")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
