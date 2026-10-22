"""The tensor-style arms of E4: NumPy (CPU), PyTorch eager and compiled (CPU/GPU), and a CuPy raw kernel (GPU)."""
import numpy as np

from common import *   # noqa: F401,F403

SPLIT = (S * 3, S * 3 + S * 2)


def split(d):
    """d: [B, PER_TRIAL] -> contiguous eta [B,S,3], iov [B,S,2], eps [B,S,2,K]."""
    b = d.shape[0]
    return (np.ascontiguousarray(d[:, :SPLIT[0]]).reshape(b, S, 3), np.ascontiguousarray(d[:, SPLIT[0]:SPLIT[1]]).reshape(b, S, 2),
            np.ascontiguousarray(d[:, SPLIT[1]:]).reshape(b, S, 2, K))


def sim_numpy(eta, iov, eps):
    cl = CL0 * np.exp(OMEGA_CL * eta[:, :, 0:1] + OMEGA_IOV * iov)
    v = V0 * np.exp(OMEGA_V * eta[:, :, 1:2])
    ka = KA0 * np.exp(OMEGA_KA * eta[:, :, 2:3])
    ke = cl / v
    amp = DOSE * ka / (v * (ka - ke)) * np.array(THETA)
    c = amp[..., None] * (np.exp(-ke[..., None] * TIMES) - np.exp(-ka[..., None] * TIMES)) * np.exp(SIGMA * eps)
    dt = TIMES[1:] - TIMES[:-1]
    auc = (0.5 * dt * (c[..., :-1] + c[..., 1:])).sum(-1)
    cmax = c.max(-1)
    return tost(np, np.log(auc[..., 1]) - np.log(auc[..., 0]), np.log(cmax[..., 1]) - np.log(cmax[..., 0]))


def tost(xp, d_auc, d_cmax):
    out = []
    for dd in (d_auc, d_cmax):
        m = dd.mean(1)
        sd = dd.std(1, ddof=1) if xp is np else dd.std(1, correction=1)
        out.append((m - TCRIT * sd / S ** 0.5 >= LO) & (m + TCRIT * sd / S ** 0.5 <= HI))
    # geometric mean ratios
    gm = [xp.exp(dd.mean(1)) for dd in (d_auc, d_cmax)]
    return out[0] & out[1], gm[0], gm[1]


def make_torch(device, dtype, compiled=False):
    import torch
    times = torch.tensor(TIMES, dtype=dtype, device=device)
    dt = times[1:] - times[:-1]
    theta = torch.tensor(THETA, dtype=dtype, device=device)

    def core(eta, iov, eps):
        cl = CL0 * torch.exp(OMEGA_CL * eta[:, :, 0:1] + OMEGA_IOV * iov)
        v = V0 * torch.exp(OMEGA_V * eta[:, :, 1:2])
        ka = KA0 * torch.exp(OMEGA_KA * eta[:, :, 2:3])
        ke = cl / v
        amp = DOSE * ka / (v * (ka - ke)) * theta
        c = amp[..., None] * (torch.exp(-ke[..., None] * times) - torch.exp(-ka[..., None] * times)) * torch.exp(SIGMA * eps)
        auc = (0.5 * dt * (c[..., :-1] + c[..., 1:])).sum(-1)
        cmax = c.amax(-1)
        return tost(torch, torch.log(auc[..., 1]) - torch.log(auc[..., 0]), torch.log(cmax[..., 1]) - torch.log(cmax[..., 0]))

    return torch.compile(core) if compiled else core


CUDA_SRC = r"""
#define S 24
#define K 12
extern "C" __global__ void profile_kernel(const REAL* eta, const REAL* iov, const REAL* eps, const REAL* tt,
                                          REAL* dauc, REAL* dcmax, long n) {
  long idx = (long)blockIdx.x * blockDim.x + threadIdx.x;
  if (idx >= n) return;
  const REAL* e = eta + idx * 3;
  REAL v = (REAL)20.0 * exp((REAL)0.25 * e[1]);
  REAL ka = (REAL)1.5 * exp((REAL)0.4 * e[2]);
  REAL auc[2], cmax[2];
  for (int p = 0; p < 2; ++p) {
    REAL cl = (REAL)5.0 * exp((REAL)0.3 * e[0] + (REAL)0.2 * iov[idx * 2 + p]);
    REAL ke = cl / v;
    REAL amp = (REAL)100.0 * ka / (v * (ka - ke));
    const REAL* ep = eps + (idx * 2 + p) * K;
    REAL prev = 0, a = 0, m = 0;
    for (int k = 0; k < K; ++k) {
      REAL c = amp * (exp(-ke * tt[k]) - exp(-ka * tt[k])) * exp((REAL)0.1 * ep[k]);
      if (k > 0) a += (REAL)0.5 * (tt[k] - tt[k - 1]) * (prev + c);
      m = c > m ? c : m;
      prev = c;
    }
    auc[p] = a; cmax[p] = m;
  }
  dauc[idx] = log(auc[1]) - log(auc[0]);
  dcmax[idx] = log(cmax[1]) - log(cmax[0]);
}
extern "C" __global__ void tost_kernel(const REAL* dauc, const REAL* dcmax, unsigned char* pass, REAL* gauc, REAL* gcmax,
                                       long b, REAL tcrit, REAL lo, REAL hi) {
  long i = (long)blockIdx.x * blockDim.x + threadIdx.x;
  if (i >= b) return;
  bool ok = true;
  for (int q = 0; q < 2; ++q) {
    const REAL* d = (q == 0 ? dauc : dcmax) + i * S;
    REAL m = 0;
    for (int s = 0; s < S; ++s) m += d[s];
    m /= S;
    REAL ss = 0;
    for (int s = 0; s < S; ++s) ss += (d[s] - m) * (d[s] - m);
    REAL se = sqrt(ss / (S - 1)) / sqrt((REAL)S);
    ok = ok && (m - tcrit * se >= lo) && (m + tcrit * se <= hi);
    if (q == 0) gauc[i] = exp(m); else gcmax[i] = exp(m);
  }
  pass[i] = ok ? 1 : 0;
}
"""


def make_cupy(dtype):
    import cupy as cp
    real = "double" if dtype == np.float64 else "float"
    mod = cp.RawModule(code=f"#define REAL {real}\n" + CUDA_SRC)
    prof, tost_k = mod.get_function("profile_kernel"), mod.get_function("tost_kernel")
    tt = cp.asarray(TIMES, dtype=dtype)

    def run(eta, iov, eps):
        b = eta.shape[0]
        dauc, dcmax = cp.empty(b * S, dtype), cp.empty(b * S, dtype)
        n = b * S
        prof(((n + 127) // 128,), (128,), (eta, iov, eps, tt, dauc, dcmax, np.int64(n)))
        ok, ga, gc = cp.empty(b, cp.uint8), cp.empty(b, dtype), cp.empty(b, dtype)
        tost_k(((b + 127) // 128,), (128,), (dauc, dcmax, ok, ga, gc, np.int64(b), dtype(TCRIT), dtype(LO), dtype(HI)))
        return ok.astype(cp.bool_), ga, gc

    return run
