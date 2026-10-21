"""The benchmark ratios quoted in the manuscript, as a function of one run's measurements.

ratios(d) maps {(harness, group, condition, size): mean_us} to {name: value}. Used by benchmark_facts.py (the runs on the
laptop) and collect_platforms.py (every platform).
"""


def ratios(d):
    g = lambda h, gr, c, s: d[(h, gr, c, str(s))]
    out = {}
    for t in [12, 24, 48, 96, 192, 384, 768, 1536]:
        rf, ro, st = (g("terminal_sweep", "terminal_by_time", c, t) for c in ("reference:refit", "reference:rolling", "tensor:staged"))
        out[f"terminal S_math, T={t}"] = rf / ro
        out[f"terminal S_execution, T={t}"] = ro / st
        out[f"terminal S_combined, T={t}"] = rf / st
        out[f"terminal ns per profile-sample, refit, T={t}"] = rf * 1000 / (64 * t)
        out[f"terminal total ms, refit, T={t}"] = rf / 1000
    for n in [8, 32, 128, 512, 2048, 8192]:
        rf, ro, st = (g("terminal_sweep", "terminal_by_profiles_t24", c, n) for c in ("reference:refit", "reference:rolling", "tensor:staged"))
        out[f"terminal S_math, N={n}"] = rf / ro
        out[f"terminal S_execution, N={n}"] = ro / st
        out[f"terminal S_combined, N={n}"] = rf / st
    for n in [8, 32, 128, 512, 2048]:
        ref = g("auc", "exposure_metrics", "reference", n)
        out[f"exposure fused/reference, N={n}"] = g("auc", "exposure_metrics", "tensor:fused", n) / ref
        out[f"exposure eager/reference, N={n}"] = g("auc", "exposure_metrics", "tensor:eager", n) / ref
    for t in [12, 24, 48, 96]:
        ref = g("auc", "exposure_metrics_by_time", "reference", t)
        out[f"exposure fused/reference, T={t}"] = g("auc", "exposure_metrics_by_time", "tensor:fused", t) / ref
        out[f"exposure eager/reference, T={t}"] = g("auc", "exposure_metrics_by_time", "tensor:eager", t) / ref
    for tag, gr, sz in (("N", "layout_by_profiles_t24", [8, 32, 128, 512, 2048]), ("T", "layout_by_time_n128", [12, 24, 48, 96])):
        for s in sz:
            # every condition does the same work: the exposure kernel alone (opnca#64)
            pm = g("layout_simd", gr, "profile_major:exposure_only", s)
            out[f"layout blocked/profile-major, {tag}={s}"] = g("layout_simd", gr, "blocked_aosoa:exposure_only", s) / pm
            out[f"layout blocked+conversion/profile-major, {tag}={s}"] = g("layout_simd", gr, "blocked_aosoa:exposure_with_conversion", s) / pm
            out[f"layout time-major/profile-major, {tag}={s}"] = g("layout_simd", gr, "time_major:exposure_only", s) / pm
            out[f"layout time-major+conversion/profile-major, {tag}={s}"] = g("layout_simd", gr, "time_major:exposure_with_conversion", s) / pm
    for t in [16, 64, 256, 1024]:
        a = g("associative", "segment_tree_point_update", "full_recompute", t)
        b = g("associative", "segment_tree_point_update", "segment_tree_update", t)
        out[f"segment tree factor, T={t}"] = a / b
        out[f"segment tree rebuild us, T={t}"] = a
        out[f"segment tree update us, T={t}"] = b
    for tag, gr, sz in (("N", "exposure_apso_by_n_t24", [8, 32, 128, 512, 2048]), ("T", "exposure_apso_by_time_n64", [12, 24, 48, 96])):
        for s in sz:
            out[f"apso/fused, {tag}={s}"] = g("exposure_apso", gr, "apso", s) / g("exposure_apso", gr, "fused", s)
    return out
