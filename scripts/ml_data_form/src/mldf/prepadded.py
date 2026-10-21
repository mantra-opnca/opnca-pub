"""P1/P2 with the records padded once to the global maximum length (a tensor with a record-position axis), indexed per batch.

Arms "P1p" and "P2p": the same models, data, batch order and initialization as P1 and P2; only the pipeline differs (padding is
paid once instead of per batch), so their trained models must equal those of P1 and P2 (tests/test_prepadded.py).
"""
from __future__ import annotations

import numpy as np
import torch

from . import models as M
from . import train as T

M.ARMS["P1p"], M.ARMS["P2p"] = M.P1, M.P2
M.CONTEXT_ARMS.add("P2p")


class PrePadded(T.Tensors):
    def __init__(self, split):
        super().__init__(split)
        self.tok, self.rmask = self._pad(np.arange(self.n))

    def batch(self, arm: str, idx: np.ndarray) -> dict:
        if arm not in ("P1p", "P2p"):
            return super().batch(arm, idx)
        i = torch.from_numpy(idx)
        b = {"rec": self.tok[i], "rec_mask": self.rmask[i]}
        if arm == "P2p":
            o = torch.from_numpy(idx ^ 1)
            b.update(ctx_rec=self.tok[o], ctx_rec_mask=self.rmask[o], ctx_flag=self.rmask[o].any(1).float())
        return b
