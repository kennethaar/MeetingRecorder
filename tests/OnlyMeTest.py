"""Checks that a recording made with Only me is transcribed from Me alone (#39).

Usage: python -I tests/OnlyMeTest.py <repository root>
Prints one line per failed case, then "done".

With Only me the speakers are not recorded, so the Others channel is silence. Writing down
silence takes as long as speech and can make up words, so Others is skipped when it is silent.
"""
import sys

import numpy as np

sys.path.insert(0, sys.argv[1])
from Transcribe import others_recorded  # noqa: E402

cases = [
    # name, Others channel, recorded?
    ("Only me: exact silence", np.zeros(16000 * 5, dtype=np.float32), False),
    ("no audio at all", np.zeros(0, dtype=np.float32), False),
    ("one stray sample of rounding noise", np.concatenate([np.zeros(16000, dtype=np.float32), [1 / 32768]]).astype(np.float32), False),
    ("a quiet call", (np.sin(np.arange(16000) / 5) * 0.01).astype(np.float32), True),
    ("speech", (np.sin(np.arange(16000) / 5) * 0.5).astype(np.float32), True),
]
for name, left, want in cases:
    got = others_recorded(left)
    if got != want:
        print("%s: others_recorded said %s, expected %s" % (name, got, want))
print("done")
