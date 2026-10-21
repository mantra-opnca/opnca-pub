"""The five arms of PROTOCOL.md. All take the same usable samples; they differ in the form of the data and the model.

  P1   profile-wise records (variable length, padded per batch), set encoder
  T1b  tensor tokens (10 nominal slots with a key-padding mask), the same set encoder as P1
  T1   tensor flattened (10 slots x concentration/mask/time), MLP
  T2   tensor with the subject x period axis: shared slot-MLP per period, self and other period concatenated
  T2b  the same tensor with the set encoder of P2 (matched architecture)
  P2   profile-wise plus an explicit join of the subject's other profile: shared set encoder per profile

Raw values at masked positions never reach the output: features are formed with `torch.where(mask, ...)`.
"""
from __future__ import annotations

import math

import torch
from torch import nn

N_OUT = 3
N_SLOTS = 10


def cfeat(c: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    c = torch.where(mask, c, torch.ones_like(c))
    return torch.where(mask, (torch.log(c + 0.01) + 2.0) / 2.0, torch.zeros_like(c))


def tfeat(t: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    t = torch.where(mask, t, torch.zeros_like(t))
    return torch.where(mask, torch.log1p(t) / 3.0, torch.zeros_like(t))


class SetEncoder(nn.Module):
    """Token MLP, masked mean and max pooling, projection: tokens [B, L, F], mask [B, L] -> [B, H]."""

    def __init__(self, feat: int, h: int):
        super().__init__()
        self.token = nn.Sequential(nn.Linear(feat, h), nn.ReLU(), nn.Linear(h, h), nn.ReLU())
        self.proj = nn.Sequential(nn.Linear(2 * h, h), nn.ReLU())

    def forward(self, tok: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
        z = self.token(tok)
        m = mask.unsqueeze(-1)
        n = m.sum(1).clamp(min=1)
        mean = (z * m).sum(1) / n
        mx = torch.where(m, z, torch.full_like(z, -1e9)).max(1).values
        mx = torch.where(mask.any(1, keepdim=True), mx, torch.zeros_like(mx))
        return self.proj(torch.cat([mean, mx], dim=-1))


def head(inp: int, h: int) -> nn.Module:
    return nn.Sequential(nn.Linear(inp, h), nn.ReLU(), nn.Linear(h, N_OUT))


def record_tokens(tok: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    """Records [B, L, 2] (time, concentration) -> token features [B, L, 2]."""
    return torch.stack([tfeat(tok[..., 0], mask), cfeat(tok[..., 1], mask)], dim=-1)


def slot_tokens(conc: torch.Tensor, time: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    """Tensor slots [B, 10] -> token features [B, 10, 2 + 10]: time, concentration, one-hot slot identity."""
    eye = torch.eye(N_SLOTS, device=conc.device).expand(conc.shape[0], -1, -1)
    return torch.cat([torch.stack([tfeat(time, mask), cfeat(conc, mask)], dim=-1), eye], dim=-1)


def flat_slots(conc: torch.Tensor, time: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    return torch.cat([cfeat(conc, mask), tfeat(time, mask), mask.float()], dim=-1)   # [B, 30]


class P1(nn.Module):
    def __init__(self, h: int):
        super().__init__()
        self.enc = SetEncoder(2, h); self.head = head(h, h)

    def forward(self, b: dict) -> torch.Tensor:
        return self.head(self.enc(record_tokens(b["rec"], b["rec_mask"]), b["rec_mask"]))


class T1b(nn.Module):
    def __init__(self, h: int):
        super().__init__()
        self.enc = SetEncoder(2 + N_SLOTS, h); self.head = head(h, h)

    def forward(self, b: dict) -> torch.Tensor:
        return self.head(self.enc(slot_tokens(b["conc"], b["time"], b["mask"]), b["mask"]))


class T1(nn.Module):
    def __init__(self, h: int):
        super().__init__()
        self.net = nn.Sequential(nn.Linear(3 * N_SLOTS, h), nn.ReLU(), nn.Linear(h, h), nn.ReLU(), nn.Linear(h, N_OUT))

    def forward(self, b: dict) -> torch.Tensor:
        return self.net(flat_slots(b["conc"], b["time"], b["mask"]))


class T2(nn.Module):
    """Subject x period tensor: the same slot encoder for the target period and for the other period."""

    def __init__(self, h: int):
        super().__init__()
        self.enc = nn.Sequential(nn.Linear(3 * N_SLOTS, h), nn.ReLU(), nn.Linear(h, h), nn.ReLU())
        self.head = head(2 * h + 1, h)

    def forward(self, b: dict) -> torch.Tensor:
        e = self.enc(flat_slots(b["conc"], b["time"], b["mask"]))
        o = self.enc(flat_slots(b["ctx_conc"], b["ctx_time"], b["ctx_mask"]))
        flag = b["ctx_flag"].unsqueeze(-1)
        return self.head(torch.cat([e, o * flag, flag], dim=-1))


class T2b(nn.Module):
    """Subject x period tensor with the same set encoder as P2 (tokens are the nominal slots, key-padding mask)."""

    def __init__(self, h: int):
        super().__init__()
        self.enc = SetEncoder(2 + N_SLOTS, h); self.head = head(2 * h + 1, h)

    def forward(self, b: dict) -> torch.Tensor:
        e = self.enc(slot_tokens(b["conc"], b["time"], b["mask"]), b["mask"])
        o = self.enc(slot_tokens(b["ctx_conc"], b["ctx_time"], b["ctx_mask"]), b["ctx_mask"])
        flag = b["ctx_flag"].unsqueeze(-1)
        return self.head(torch.cat([e, o * flag, flag], dim=-1))


class P2(nn.Module):
    """Profile-wise with an explicit join: the same record encoder for the profile and for the joined profile."""

    def __init__(self, h: int):
        super().__init__()
        self.enc = SetEncoder(2, h); self.head = head(2 * h + 1, h)

    def forward(self, b: dict) -> torch.Tensor:
        e = self.enc(record_tokens(b["rec"], b["rec_mask"]), b["rec_mask"])
        o = self.enc(record_tokens(b["ctx_rec"], b["ctx_rec_mask"]), b["ctx_rec_mask"])
        flag = b["ctx_flag"].unsqueeze(-1)
        return self.head(torch.cat([e, o * flag, flag], dim=-1))


ARMS = {"P1": P1, "T1b": T1b, "T1": T1, "T2": T2, "T2b": T2b, "P2": P2}
CONTEXT_ARMS = {"T2", "T2b", "P2"}


def n_params(m: nn.Module) -> int:
    return sum(p.numel() for p in m.parameters())


def width_for(arm: str, target: int) -> int:
    """Hidden width whose parameter count is closest to the target (parameter-count parity across arms)."""
    best = min(range(4, 513), key=lambda h: abs(n_params(ARMS[arm](h)) - target))
    return best
