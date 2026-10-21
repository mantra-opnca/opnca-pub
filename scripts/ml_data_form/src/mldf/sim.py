"""Simulated two-period crossover data (PROTOCOL.md, section Data).

One-compartment oral model; lognormal IIV on (ka, ke, V); occasion-to-occasion variability (IOV) with SD
r times the IIV SD; eleven slots at the Theoph median times with 3% lognormal jitter of the actual times;
multiplicative lognormal error; K of the ten post-dose slots observed per profile; missing and BLQ samples.
The labels are NCA metrics of the noise-free full profile at the actual times of all slots (computed in
labels.py through opnca); this module only generates the profiles.
"""
from __future__ import annotations

import hashlib
from dataclasses import dataclass

import numpy as np

SCHEDULE = np.array([0.0, 0.27, 0.54, 1.02, 2.02, 3.53, 5.02, 7.03, 9.03, 12.07, 24.2])  # Theoph medians
N_SLOTS = len(SCHEDULE)          # 11 including the pre-dose slot
POP = {"ka": 1.5, "ke": 0.15, "v": 50.0}
DOSE = 100.0
OMEGA = np.array([0.4, 0.4, 0.25])   # IIV SD of log(ka), log(ke), log(V)
SIGMA = 0.10                     # multiplicative lognormal residual SD
JITTER = 0.03
P_MISSING = 0.05
LLOQ = 0.05


def seed_for(*keys) -> int:
    """Independent, reproducible RNG streams: a seed from a hash of the keys."""
    h = hashlib.sha256("|".join(str(k) for k in keys).encode()).digest()
    return int.from_bytes(h[:8], "little")


def rng_for(*keys) -> np.random.Generator:
    return np.random.default_rng(seed_for(*keys))


def conc_1cmt(t: np.ndarray, ka: np.ndarray, ke: np.ndarray, v: np.ndarray, dose: float = DOSE) -> np.ndarray:
    """C(t) = dose ka / (V (ka - ke)) (exp(-ke t) - exp(-ka t)); ka and ke are nudged apart where equal."""
    ka = np.where(np.abs(ka - ke) < 1e-3, ka + 0.01, ka)
    return dose * ka / (v * (ka - ke)) * (np.exp(-ke * t) - np.exp(-ka * t))


@dataclass
class Dataset:
    """Arrays are [subject, period, slot]; slot 0 is the pre-dose sample (concentration 0, always usable)."""
    ior_ratio: float
    k: int
    times: np.ndarray       # actual times of all slots (jittered); the model never sees unobserved ones
    truth: np.ndarray       # noise-free concentration at the actual times
    obs: np.ndarray         # noisy concentration where observed (NaN elsewhere)
    observed: np.ndarray    # sampled by the design and not missing
    blq: np.ndarray         # observed but below the quantification limit
    params: np.ndarray      # [subject, period, 3]: ka, ke, V

    @property
    def usable(self) -> np.ndarray:
        return self.observed & ~self.blq

    @property
    def n_subjects(self) -> int:
        return self.times.shape[0]


def draw_truth(n_subjects: int, ior_ratio: float, periods: int = 2, *keys) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Subject-level and occasion-level parameters, jittered times, and the noise-free profiles.

    The same keys give the same subjects, so that a test set is shared by every arm and design.
    """
    rng = rng_for("truth", ior_ratio, periods, *keys)
    eta = rng.normal(size=(n_subjects, 1, 3)) * OMEGA                       # subject level
    kappa = rng.normal(size=(n_subjects, periods, 3)) * (OMEGA * ior_ratio)  # occasion level
    base = np.log(np.array([POP["ka"], POP["ke"], POP["v"]]))
    params = np.exp(base + eta + kappa)                                      # [S, P, 3]
    jit = np.exp(rng.normal(size=(n_subjects, periods, N_SLOTS)) * JITTER)
    times = SCHEDULE * jit
    times[..., 0] = 0.0
    times = np.sort(times, axis=-1)
    ka, ke, v = (params[..., i][..., None] for i in range(3))
    truth = conc_1cmt(times, ka, ke, v)
    return params, times, truth


def observe(params, times, truth, ior_ratio: float, k: int, *keys) -> Dataset:
    """Sparse noisy observations: K of the ten post-dose slots at random per profile, noise, missing, BLQ."""
    s, p, n = truth.shape
    rng = rng_for("observe", ior_ratio, k, *keys)
    noise = np.exp(rng.normal(size=truth.shape) * SIGMA)
    scores = rng.random(size=(s, p, n - 1))
    chosen = np.zeros((s, p, n), dtype=bool)
    order = np.argsort(scores, axis=-1)[..., :k] + 1                         # post-dose slot indices
    np.put_along_axis(chosen, order, True, axis=-1)
    chosen[..., 0] = True                                                    # the pre-dose sample
    dropped = rng.random(size=truth.shape) < P_MISSING
    dropped[..., 0] = False
    observed = chosen & ~dropped
    obs = np.where(observed, truth * noise, np.nan)
    obs[..., 0] = np.where(observed[..., 0], 0.0, np.nan)
    blq = observed & (obs < LLOQ)
    blq[..., 0] = False                                                      # pre-dose zero is handled by policy
    return Dataset(ior_ratio, k, times, truth, obs, observed, blq, params)


def simulate(n_subjects: int, ior_ratio: float, k: int, *keys, periods: int = 2) -> Dataset:
    params, times, truth = draw_truth(n_subjects, ior_ratio, periods, *keys)
    return observe(params, times, truth, ior_ratio, k, *keys)


def icc_log_auc(truth: np.ndarray, times: np.ndarray) -> float:
    """Intraclass correlation of log AUClast (linear trapezoid) between the two periods of a subject."""
    auc = 0.5 * np.sum((times[..., 1:] - times[..., :-1]) * (truth[..., 1:] + truth[..., :-1]), axis=-1)
    x = np.log(auc)
    return float(np.corrcoef(x[:, 0], x[:, 1])[0, 1])
