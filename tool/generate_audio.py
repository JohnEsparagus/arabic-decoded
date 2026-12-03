"""Records everything the app reads aloud as MP3s in audio/, one folder per
kind, for uploading to the audio host the app plays from:

    audio/roots/      a root's verb (كَتَبَ for ك ت ب), or for a root with no
                      verb in the content its first word; named k-t-b.mp3
    audio/words/      each word and pattern
    audio/letters/    each letter's name
    audio/examples/   the example sentences on word and letter cards
    audio/sentences/  the sentence corpus

All but roots are named by the start of the SHA-1 of the text, as
speechFileName in lib/utils/speech_audio.dart works it out.

    pip install edge-tts
    flutter test tool/speech_texts_test.dart   # lists what the app says
    python3 tool/generate_audio.py

Files already there are skipped, so a rerun only records what's new or
failed. Roots saying a word rather than a verb are listed in
audio_no_verb.txt, to give them a verb in the content some time.
"""
import asyncio
import hashlib
import json
import os
import sys

import edge_tts

sys.path.insert(0, os.path.dirname(__file__))
from root_verbs import root_spoken, root_verbs, slug  # noqa: E402

OUT = 'audio'
TEXTS = 'build/speech_texts.json'
VOICE = 'ar-SA-HamedNeural'
RATE = '-10%'
AT_ONCE = 6  # requests in flight; the service drops connections above ~10


def file_name(text):
    """Must match speechFileName in lib/utils/speech_audio.dart."""
    return hashlib.sha1(text.strip().encode('utf-8')).hexdigest()[:16]


async def record(text, path, gate):
    async with gate:
        for attempt in range(4):
            try:
                partial = path + '.part'
                await edge_tts.Communicate(text, VOICE, rate=RATE).save(partial)
                os.replace(partial, path)
                return True
            except Exception as error:  # dropped connection, rate limit
                if attempt == 3:
                    print(f'failed: {path}: {error}', file=sys.stderr)
                    return False
                await asyncio.sleep(2 ** attempt)


def jobs():
    """(text, path) for every recording there should be."""
    yield from ((text, os.path.join(OUT, 'roots', f'{slug(root)}.mp3'))
                for root, text in sorted(root_spoken().items()) if text)
    if not os.path.exists(TEXTS):
        sys.exit(f'{TEXTS} is missing: run '
                 '`flutter test tool/speech_texts_test.dart` first')
    for folder, texts in json.load(open(TEXTS, encoding='utf-8')).items():
        yield from ((text, os.path.join(OUT, folder, f'{file_name(text)}.mp3'))
                    for text in texts)


async def main():
    todo = [(text, path) for text, path in jobs() if not os.path.exists(path)]
    for folder in {os.path.dirname(path) for _, path in todo}:
        os.makedirs(folder, exist_ok=True)
    print(f'{len(todo)} to record', file=sys.stderr)

    gate = asyncio.Semaphore(AT_ONCE)
    results = []
    for start in range(0, len(todo), 200):
        batch = todo[start:start + 200]
        results += await asyncio.gather(*(record(t, p, gate) for t, p in batch))
        print(f'{start + len(batch)}/{len(todo)}', file=sys.stderr, flush=True)

    spoken = root_spoken()
    no_verb = sorted(root for root, verb in root_verbs().items() if not verb)
    # Notes, not audio: kept out of the folder that gets uploaded.
    with open('audio_no_verb.txt', 'w', encoding='utf-8') as f:
        f.write('Roots with no verb in the content; their audio says this '
                'word instead:\n')
        f.writelines(f'{root}\t{spoken[root]}\t{slug(root)}\n'
                     for root in no_verb)
    print(f'recorded {sum(results)}, failed {results.count(False)}',
          file=sys.stderr)


if __name__ == '__main__':
    asyncio.run(main())
