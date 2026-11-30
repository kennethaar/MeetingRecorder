"""Checks that running out of memory retries with smaller batches instead of failing (#26).

Usage: python -I tests/MemoryTest.py <repository root>
Prints one line per failed case, then "done".

With the accurate model the PC ran out of memory ("mkl_malloc: failed to allocate memory") with
8 pieces of 30 s at once. Fewer at once needs less memory, so that side is tried again with 4,
then 1. Any other error is passed on at once.
"""
import contextlib
import io
import sys

sys.path.insert(0, sys.argv[1])
from Transcribe import with_less_memory  # noqa: E402


def worker(fail_at, error):
    tried = []

    def work(batch_size):
        tried.append(batch_size)
        if batch_size in fail_at:
            raise error
        return "transcript"
    return work, tried


cases = [
    # name, batch sizes that fail, error, expected result, expected batch sizes tried
    ("out of memory twice, then it fits", {8, 4}, RuntimeError("mkl_malloc: failed to allocate memory"), "transcript", [8, 4, 1]),
    ("out of memory once", {8}, MemoryError(), "transcript", [8, 4]),
    ("torch out of memory", {8}, RuntimeError("[enforce fail at alloc_cpu.cpp:114] DefaultCPUAllocator: not enough memory"), "transcript", [8, 4]),
    ("no memory even for one", {8, 4, 1}, RuntimeError("mkl_malloc: failed to allocate memory"), "error", [8, 4, 1]),
    ("another error is not retried", {8}, ValueError("bad audio"), "error", [8]),
    ("enough memory", set(), None, "transcript", [8]),
]
for name, fail_at, error, expected, sizes in cases:
    work, tried = worker(fail_at, error)
    try:
        with contextlib.redirect_stdout(io.StringIO()):   # its log lines
            got = with_less_memory(work)
    except Exception as e:
        got = "error" if e is error else "other error %r" % e
    if got != expected or tried != sizes:
        print("%s: got %s after batch sizes %s, expected %s after %s" % (name, got, tried, expected, sizes))

# WhisperX times Norwegian words with a 1-billion-parameter model (3.7 GB) that took as long as
# the transcript. The 300-million one is a third of the size, 2.5 times faster, and on a test
# meeting it followed the sound where the big one squeezed 21 words into 3 s.
from Transcribe import align_repo  # noqa: E402

for language, expected in [("no", "NbAiLab/nb-wav2vec2-300m-bokmaal-v2"), ("en", None), ("nl", "jonatasgrosman/wav2vec2-large-xlsr-53-dutch")]:
    if align_repo(language) != expected:
        print("Word-timing model for %s: %s, expected %s" % (language, align_repo(language), expected))
print("done")
