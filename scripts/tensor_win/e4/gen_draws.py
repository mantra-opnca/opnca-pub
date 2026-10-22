"""Writes the standard-normal draws every arm consumes: float64 little endian, per trial eta[S,3], iov[S,2], eps[S,2,K]."""
import sys
from pathlib import Path

import numpy as np

from common import PER_TRIAL

n = int(sys.argv[1]) if len(sys.argv) > 1 else 100_000
out = Path(sys.argv[2] if len(sys.argv) > 2 else "draws.bin")
rng = np.random.default_rng(20261021)
with open(out, "wb") as f:
    for start in range(0, n, 10_000):
        f.write(rng.standard_normal((min(10_000, n - start), PER_TRIAL)).astype("<f8").tobytes())
print("wrote", out, n, "trials", out.stat().st_size / 1e6, "MB")
