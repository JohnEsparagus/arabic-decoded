"""Records every root's verb (كَتَبَ for ك ت ب) as an MP3 in audio/, for
uploading to the audio host the app plays from.

    pip install edge-tts
    python3 tool/generate_audio.py

Files are named by tool/root_verbs.py's slug (k-t-b.mp3). Ones already
there are skipped, so a rerun only records what's new or failed. Roots
with no verb in the content get no file; they're listed in
audio/missing.txt.
"""
import asyncio
import os
import sys

import edge_tts

sys.path.insert(0, os.path.dirname(__file__))
from root_verbs import root_verbs, slug  # noqa: E402

OUT = 'audio'
VOICE = 'ar-SA-HamedNeural'
RATE = '-10%'
AT_ONCE = 6  # requests in flight; the service drops connections above ~10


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


async def main():
    os.makedirs(OUT, exist_ok=True)
    verbs = root_verbs()
    todo = [(verb, os.path.join(OUT, f'{slug(root)}.mp3'))
            for root, verb in sorted(verbs.items()) if verb]
    todo = [(verb, path) for verb, path in todo if not os.path.exists(path)]
    print(f'{len(todo)} to record', file=sys.stderr)

    gate = asyncio.Semaphore(AT_ONCE)
    results = []
    for start in range(0, len(todo), 100):
        batch = todo[start:start + 100]
        results += await asyncio.gather(*(record(v, p, gate) for v, p in batch))
        print(f'{start + len(batch)}/{len(todo)}', file=sys.stderr)

    missing = sorted(root for root, verb in verbs.items() if not verb)
    with open(os.path.join(OUT, 'missing.txt'), 'w', encoding='utf-8') as f:
        f.write('Roots with no verb in the content, so no audio:\n')
        f.writelines(f'{root}\t{slug(root)}\n' for root in missing)
    print(f'recorded {sum(results)}, failed {results.count(False)}, '
          f'no verb {len(missing)} (see {OUT}/missing.txt)', file=sys.stderr)


if __name__ == '__main__':
    asyncio.run(main())
