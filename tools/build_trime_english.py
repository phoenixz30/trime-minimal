"""Compile the public Tatoeba CC0 English snapshot into Trime's local word tables."""
import argparse
import bz2
import hashlib
import re
from collections import Counter, defaultdict
from pathlib import Path

CORPUS_SHA256 = 'c2e2edd063a31cbbc8e416a4858225e934bbb0afff485031821e59f230ccf1ca'
WORD = re.compile(r"(?<![A-Za-z])[A-Za-z]+(?:'[A-Za-z]+)*")


def build(source, output):
    if hashlib.sha256(source.read_bytes()).hexdigest() != CORPUS_SHA256:
        raise ValueError('Expected Tatoeba CC0 English snapshot from 2026-11-28')
    words = Counter()
    pairs = defaultdict(Counter)
    with bz2.open(source, 'rt', encoding='utf-8') as corpus:
        for row in corpus:
            fields = row.rstrip('\n').split('\t')
            if len(fields) != 4 or fields[1] != 'eng':
                continue
            sentence = fields[2].replace('’', "'")
            previous = None
            for match in WORD.finditer(sentence):
                word = match.group().lower()
                words[word] += 1
                if previous and sentence[previous.end():match.start()].isspace():
                    pairs[previous.group().lower()][word] += 1
                previous = match
    words = {word: freq for word, freq in words.items() if freq >= 2 and len(word) <= 32}
    with output.open('w', encoding='utf-8', newline='\n') as stream:
        for word, frequency in sorted(words.items()):
            following = sorted(
                ((w, n) for w, n in pairs[word].items() if n >= 2 and w in words),
                key=lambda item: (-item[1], item[0]),
            )
            print(word, frequency, ' '.join(w for w, _ in following), sep='\t', file=stream)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    build(args.source, args.output)
