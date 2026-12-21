"""Build the Korean completion word list (cyime-words-ko-v1.txt).

Frequencies come from FrequencyWords (OpenSubtitles 2018, pinned commit). Only words written all in
Hangul syllables (가–힣) are kept; English, digits and mixed spellings are dropped. Every single
syllable is kept (난, 왜, 좀 are words), and words seen at least 5 times are kept. The keyboard matches
them key by key (WordLexicon folds a syllable into the two-beolsik keys that type it), so 안녕핫
already completes 안녕하세요.

    python tools/wordlists/build_words.py

Output: one word per line, most frequent first. The list ships as a market download, not in the APK:
upload the file unchanged to the GitHub Release `models` and ModelScope Cyletix/cyime-model, then put its
sha256 and size into BuiltinModelCatalog (WordListCatalogTest checks they match this folder).
"""
import re
import sys
import unicodedata
import urllib.request

SOURCE = "https://raw.githubusercontent.com/hermitdave/FrequencyWords/525f9b560de45753a5ea01069454e72e9aa541c6/content/2018/ko/ko_50k.txt"
LIMIT = 40000
MIN_COUNT = 5


def frequencies():
    lines = urllib.request.urlopen(SOURCE).read().decode("utf-8").splitlines()
    counts = {}
    for line in lines:
        word, count = line.split()
        word = unicodedata.normalize("NFC", word)
        counts[word] = counts.get(word, 0) + int(count)
    return counts


def main(output: str) -> None:
    pattern = re.compile("^[가-힣]+$")
    counts = frequencies()
    words = sorted((word for word, count in counts.items() if pattern.match(word) and count >= MIN_COUNT),
                   key=lambda word: (-counts[word], word))[:LIMIT]
    with open(output, "w", encoding="utf-8", newline="\n") as file:
        file.write("\n".join(words) + "\n")
    print(f"{len(words)} words -> {output}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "tools/wordlists/cyime-words-ko-v1.txt")
