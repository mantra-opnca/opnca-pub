"""E3 of PROTOCOL.md: gradients through the batch. Autograd of tensor-operation NCA (tnca.py) against the hand-derived
Jacobians of opnca-ml (through the example binary `tensor_win_sensitivity`) and against central differences.

Run from scripts/tensor_win:  OPNCA_EXAMPLE=/path/to/tensor_win_sensitivity ../ml_data_form/.venv/bin/python e3_gradients.py
Writes OUTPUTS/tensor_win/e3_gradients.json.
"""
import json
import os
import re
import subprocess
import tempfile
import time
from pathlib import Path

import numpy as np
import torch

import tnca

torch.set_num_threads(1)
BIN = os.environ.get("OPNCA_EXAMPLE", "/Users/jprybylski/opnca/target/release/examples/tensor_win_sensitivity")
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "OUTPUTS" / "tensor_win"
OPNCA_SRC = Path(os.environ.get("OPNCA_SRC", "/Users/jprybylski/opnca/crates/opnca-ml/src"))
T = 12
SUFFIX = 4


def profiles(n, rng, near_ties=False):
    ka, ke = 1.5 * np.exp(rng.normal(0, .4, n)), 0.15 * np.exp(rng.normal(0, .4, n))
    base = np.array([0.0, .25, .5, 1, 2, 3.5, 5, 7, 9, 12, 16, 24])
    t = np.sort(base[None, :] * np.exp(rng.normal(0, .03, (n, T))), axis=1)
    t[:, 0] = 0.0
    c = 100 * ka[:, None] / (50 * (ka[:, None] - ke[:, None])) * (np.exp(-ke[:, None] * t) - np.exp(-ka[:, None] * t))
    c = c * np.exp(rng.normal(0, .1, (n, T)))
    c[:, 0] = 0.0
    if near_ties:   # make consecutive descending concentrations nearly (or exactly) equal in some segments
        for p in range(n):
            i = int(rng.integers(T - 6, T - 1)); eps = [0.0, 1e-13, 1e-9, 1e-6][p % 4]
            c[p, i + 1] = c[p, i] * (1 - eps)
    mask = np.zeros((n, T), bool); mask[:, -SUFFIX:] = True
    return t, c, mask


def write_grads_input(path, t, c, mask):
    n = t.shape[0]
    with open(path, "wb") as f:
        f.write(np.array([n, T], np.uint64).tobytes())
        for a in (t, c, mask.astype(float)):
            f.write(np.ascontiguousarray(a, "<f8").tobytes())


def rust_grads(t, c, mask):
    with tempfile.TemporaryDirectory() as d:
        write_grads_input(f"{d}/in.bin", t, c, mask)
        subprocess.run([BIN, "grads", f"{d}/in.bin", f"{d}/out.bin"], check=True)
        raw = np.fromfile(f"{d}/out.bin", "<f8")
    n = t.shape[0]; s = n * T
    parts = np.split(raw, np.cumsum([n, s, s, n, s]))
    auc, dc, dt, lz, lz_dc, lz_dt = parts[0], parts[1], parts[2], parts[3], parts[4], parts[5]
    return auc, dc.reshape(n, T), dt.reshape(n, T), lz, lz_dc.reshape(n, T), lz_dt.reshape(n, T)


def autograd(t, c, mask):
    tt = torch.tensor(t, requires_grad=True); cc = torch.tensor(c, requires_grad=True)
    mm = torch.tensor(mask)
    out = {}
    auc = tnca.hybrid_auc(tt, cc)
    gc, gt = torch.autograd.grad(auc.sum(), (cc, tt))
    out["auc"], out["auc_dc"], out["auc_dt"] = auc.detach().numpy(), gc.numpy(), gt.numpy()
    tt = torch.tensor(t, requires_grad=True); cc = torch.tensor(c, requires_grad=True)
    lz = tnca.lambda_z(tt, cc, mm)
    gc, gt = torch.autograd.grad(lz.sum(), (cc, tt))
    out["lz"], out["lz_dc"], out["lz_dt"] = lz.detach().numpy(), gc.numpy(), gt.numpy()
    return out


def central_difference(fn, x, h):
    g = np.zeros_like(x)
    for j in range(x.shape[1]):
        up, dn = x.copy(), x.copy()
        up[:, j] += h * np.maximum(np.abs(x[:, j]), 1.0); dn[:, j] -= h * np.maximum(np.abs(x[:, j]), 1.0)
        g[:, j] = (fn(up) - fn(dn)) / (up[:, j] - dn[:, j])
    return g


def rel(a, b):
    """Largest difference relative to the largest gradient entry of the same profile."""
    scale = np.abs(b).max(axis=1, keepdims=True) + 1e-12
    return float((np.abs(a - b) / scale).max())


def correctness(n=2000):
    rng = np.random.default_rng(20261021)
    t, c, mask = profiles(n, rng)
    ag, ru = autograd(t, c, mask), rust_grads(t, c, mask)
    auc_np = lambda tt, cc: tnca.hybrid_auc(torch.tensor(tt), torch.tensor(cc)).numpy()
    lz_np = lambda tt, cc, mm: tnca.lambda_z(torch.tensor(tt), torch.tensor(cc), torch.tensor(mm)).numpy()
    sub = slice(0, 200)
    fd = {
        "auc_dc": central_difference(lambda x: auc_np(t[sub], x), c[sub], 1e-6),
        "auc_dt": central_difference(lambda x: auc_np(x, c[sub]), t[sub], 1e-6),
        "lz_dc": central_difference(lambda x: lz_np(t[sub], x, mask[sub]), c[sub], 1e-6),
        "lz_dt": central_difference(lambda x: lz_np(x, c[sub], mask[sub]), t[sub], 1e-6),
    }
    res = {"n_profiles": n,
           "values_autograd_vs_rust": {"auc": rel(ag["auc"][:, None], ru[0][:, None]), "lambda_z": rel(ag["lz"][:, None], ru[3][:, None])},
           "autograd_vs_rust": {"auc_dc": rel(ag["auc_dc"], ru[1]), "auc_dt": rel(ag["auc_dt"], ru[2]),
                                "lz_dc": rel(ag["lz_dc"], ru[4]), "lz_dt": rel(ag["lz_dt"], ru[5])},
           "autograd_vs_central_difference": {k: rel(ag[k][sub], v) for k, v in fd.items()},
           "rust_vs_central_difference": {"auc_dc": rel(ru[1][sub], fd["auc_dc"]), "auc_dt": rel(ru[2][sub], fd["auc_dt"]),
                                          "lz_dc": rel(ru[4][sub], fd["lz_dc"]), "lz_dt": rel(ru[5][sub], fd["lz_dt"])}}
    # near ties of consecutive concentrations (relative differences 0, 1e-13, 1e-9, 1e-6)
    t2, c2, m2 = profiles(400, np.random.default_rng(7), near_ties=True)
    ag2, ru2 = autograd(t2, c2, m2), rust_grads(t2, c2, m2)
    per_eps = {}
    for k, eps in enumerate([0.0, 1e-13, 1e-9, 1e-6]):
        s = slice(k, None, 4)
        per_eps[str(eps)] = {"auc_dc": rel(ag2["auc_dc"][s], ru2[1][s]), "auc_dt": rel(ag2["auc_dt"][s], ru2[2][s]),
                             "autograd_has_nan": bool(np.isnan(ag2["auc_dc"][s]).any() or np.isnan(ag2["auc_dt"][s]).any())}
    res["near_ties_autograd_vs_rust"] = per_eps
    return res


def code_lines(text):
    return sum(1 for ln in text.splitlines() if ln.strip() and not ln.strip().startswith(("//", "#", '"""')))


def fn_span(src, name):
    m = re.search(rf"^(?:pub )?(?:fn|def) {name}\b", src, re.M)
    start = m.start()
    if name in {"hybrid_auc", "lambda_z", "one_compartment_oral", "design_loss"}:
        nxt = re.search(r"^\ndef ", src[m.end():], re.M)
        return src[start: m.end() + nxt.start()] if nxt else src[start:]
    depth, i = 0, src.index("{", start)
    for j in range(i, len(src)):
        depth += (src[j] == "{") - (src[j] == "}")
        if depth == 0:
            return src[start: j + 1]


def effort():
    py = Path(__file__).with_name("tnca.py").read_text()
    exp = (OPNCA_SRC / "differentiable/exposure.rs").read_text()
    ter = (OPNCA_SRC / "differentiable/terminal.rs").read_text()
    des = (OPNCA_SRC / "optimization/design.rs").read_text()
    log_spans = [fn_span(exp, n) for n in ("hybrid_auc_sensitivity", "log_auc_sensitivity", "log_mean_and_derivatives")]
    auto = {"hybrid_auc": code_lines(fn_span(py, "hybrid_auc")), "lambda_z": code_lines(fn_span(py, "lambda_z")),
            "design_loss_with_one_compartment_model": code_lines(fn_span(py, "one_compartment_oral")) + code_lines(fn_span(py, "design_loss"))}
    hand = {"hybrid_auc": sum(code_lines(s) for s in log_spans),
            "lambda_z_and_auc_inf_terminal_sensitivity": code_lines(fn_span(ter, "frozen_suffix_terminal_sensitivity")),
            "design_loss_and_gradient": sum(code_lines(fn_span(des, n)) for n in
                                            ("auc_term_loss_and_gradient", "spacing_penalty_loss_and_gradient", "compute_dc_dt", "evaluate_composite_design_loss_and_gradient"))}
    return {"autograd_lines": auto, "hand_derived_lines": hand,
            "note": "non-blank non-comment lines of the functions concerned; the hand-derived terminal function also covers AUC_inf and t1/2, and the "
                    "hand-derived design code does not include one_compartment_sensitivities (the model and its parameter derivatives)"}


def cost(S_list=(1000, 10000), K=8, repeats=200):
    out = {}
    times0 = np.linspace(0, 24, K) ** 1.0
    for S in S_list:
        rng = np.random.default_rng(S)
        cl = 5 * np.exp(rng.normal(0, .3, S)); v = 20 * np.exp(rng.normal(0, .25, S)); ka = 1.5 * np.exp(rng.normal(0, .3, S))
        dose, f = np.full(S, 100.0), np.ones(S)
        with tempfile.TemporaryDirectory() as d:
            with open(f"{d}/in.bin", "wb") as fh:
                fh.write(np.array([S, K], np.uint64).tobytes()); fh.write(times0.astype("<f8").tobytes())
                fh.write(np.stack([dose, cl, v, ka, f], 1).astype("<f8").tobytes())
            iters = max(20, 2_000_000 // S)
            subprocess.run([BIN, "design", f"{d}/in.bin", f"{d}/out.bin", str(iters)], check=True)
            raw = np.fromfile(f"{d}/out.bin", "<f8")
            subprocess.run([BIN, "design-lean", f"{d}/in.bin", f"{d}/out_lean.bin", str(iters)], check=True)
            lean = np.fromfile(f"{d}/out_lean.bin", "<f8")
        spacing_w, rust_loss, rust_grad, rust_sec = raw[0], raw[1], raw[2:2 + K], raw[-1]
        lean_loss, lean_grad, lean_sec = lean[1], lean[2:2 + K], lean[-1]
        tt = torch.tensor(times0, requires_grad=True)
        args = [torch.tensor(a) for a in (dose, cl, v, ka, f)]
        def step():
            tt.grad = None
            loss = tnca.design_loss(tt, *args, spacing_w); loss.backward(); return loss
        loss = step(); g = tt.grad.numpy().copy()
        agree = {"loss_rel": float(abs(loss.item() - rust_loss) / abs(rust_loss)), "grad_rel": float(np.abs(g - rust_grad).max() / np.abs(rust_grad).max()),
                 "lean_loss_rel": float(abs(lean_loss - rust_loss) / abs(rust_loss)), "lean_grad_rel": float(np.abs(lean_grad - rust_grad).max() / np.abs(rust_grad).max())}
        step()
        t0 = time.perf_counter()
        for _ in range(repeats):
            step()
        torch_sec = (time.perf_counter() - t0) / repeats
        out[str(S)] = {"K": K, "subjects": S, "agreement": agree, "rust_library_per_subject_loop_s": float(rust_sec),
                       "rust_lean_scalar_loop_s": float(lean_sec),
                       "torch_batched_autograd_cpu_1thread_s": torch_sec, "rust_calls": iters, "torch_calls": repeats}
    return out


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    result = {"correctness": correctness(), "effort": effort(), "cost_per_iteration": cost()}
    (OUT / "e3_gradients.json").write_text(json.dumps(result, indent=1))
    print(json.dumps(result, indent=1))
