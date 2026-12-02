# Stage 0 evidence pack (2026-10-21)

Checked against publication HEAD `944ebf9` and opnca HEAD `b4b4775` (release binary `target/release/opnca` 0.1.4, built 2026-10-21 13:13; R interface 0.2.4). Commands were run in the session scratchpad on Theoph; nothing in either repository was changed.

## 1. Provenance and hashing as implemented (what "auditable" can truthfully mean)

| Property | Observed | Consequence for wording |
|---|---|---|
| Per-result provenance | JSON output carries `provenance` on every result: `engine`, `backend`, `plan_hash`, and `observations` (structural, missing, excluded, BLQ, BLQ substituted/excluded, bridged and unbridged gaps). `schema_version` at the top level | Safe: "each result row carries its engine, backend, policy hash and observation-state counts" |
| `plan_hash` content | SHA-256 of the serialized execution plan (metrics + integration, terminal, missingness, BLQ, route, numerical policy). Same value from `tensor` and `reference:rolling` (c99bf59e…); changed when a policy changed (a86b0fc5…) and when the metric set changed (0b21bc61…) | Hash identifies the **calculation specification**, independent of engine |
| Data coverage | Changing one concentration left `plan_hash` unchanged | The hash does **not** cover input data. Never say "hash-verified results" or "tamper-evident output" |
| Where it appears | JSON only. The CSV output has engine/backend/observation counts/model columns but **no `plan_hash`**; `as.data.frame()` in the R interface (52 columns) has `engine`, `backend`, `estimand`, `flags` but no hash | The hash is not carried through the two most common output routes. State this, or file an issue to add it |
| Input hash | `opnca tensors` writes `<stem>.manifest.json` with `input_sha256` (SHA-256 of the input file), schema `opnca-analysis-tensors/v1`, `data_basis: conventional`, axes and per-array dtype/shape | Input integrity exists only for the tensor export |
| Estimand separation | `estimand: ObservedOnly` on every row here; model-assisted and imputation provenance structs exist but were not exercised in this check | Exercise `--blq-policy censored-lognormal` before citing as demonstrated |
| Reproducibility bundle | `reproducibility/bundle_manifest.json` (126 fixture SHA-256 checksums, canonical plan hashes, environment, numeric policy). `opnca bundle --verify` on the current tree: **FAILED**, 121 of 126 match, canonical plan hashes match, 5 mismatches, all under `validation/ml/public_datasets/` (cefamandole and indometh `nca_results.csv` and `reference_nca_results.csv`, `validation_summary.json`) | Do **not** cite the bundle as passing. The manifest and those files were committed together in `e543001` (2026-10-12, IV-bolus fix, #58) and the files have not changed since, so the commit is internally inconsistent. The manifest field `generated_at` still reads 2026-08-26 |

Open: exercise the censored and imputation routes; decide whether to regenerate the manifest and file an opnca issue (a change in the opnca repo, needs the author's go-ahead).

## 2. Who wrote the benchmark behind the withdrawn claims? (item 4)

- The claims ("~3.4-4.8x" simulation, "~7x" gradient) were made in the close-out of opnca#16 on 2026-08-26 for commit `451bd05` (2026-08-25). The audit (#65, opened and closed 2026-10-21) withdrew them in a correction comment at 23:35 UTC and in commits `159c0bb` and `5018367`.
- `451bd05` has no `Co-Authored-By` trailer and git author is the user. Trailers exist on 75 of the 112 commits since 2026-08-24 (Claude Sonnet 5.5: 43; Sonnet 5: 32), so the absence on `451bd05` neither shows nor excludes agent authorship.
- **Git cannot settle whether the flawed baseline was agent-written.** Only the author's recollection can. Until then the paper may say the claims were the project's own and were withdrawn by its audit, and may not say an agent produced the error.

## 3. Chronology (timestamps are commit times, 2026-10-21 unless stated; type per proposal)

| When | Commit / source | Item | Type |
|---|---|---|---|
| 08-24 | opnca `860a167`, `0224ee4` | Spec, CLAUDE.md: independent reference engine, three-condition benchmark (S_math / S_execution), matched-benchmark invariants, PKNCA not a speed baseline; Phase 0 independent-reviewer sign-off | Constitutive rule |
| 08-26 | opnca#16 close-out | "3.4-4.8x" and "~7x" claims made | (later withdrawn) |
| 10-12 | opnca `e543001` | IV-bolus leading-area fix (#58), regenerated manifest | Correction after comparator disagreement (Indometh vs NonCompart) |
| 12:55 | pub `0f0a2ed` | Manuscript reframed as equivalence and controlled-timing study | Reframing after layout benchmark found no gain |
| 13:20 | pub `70cb40c` | ML data-form protocol (final for the full run), pilot gate applied | Pilot-informed criterion |
| 13:36 | pub `8d3ab72` | Secondary efficiency endpoints declared before analysis | Pre-analysis declaration |
| 13:52 | pub `b1c5149` | ML full run (9 scenarios × 20 replicates) | Run |
| 14:18 / 14:23 / 14:42 | pub `8e7d761`, `bc6d429`, `18cc486` | Efficiency run 1; pre-padded record control declared; run 2 | Post-look control, declared before its run |
| 14:26 / 19:21 | pub `a080970`, `04f3ca6` | Multi-occasion extension declared, then run | Pre-run declaration |
| 19:21 | pub `5541b85` | Tensor-benefit protocol: baselines and kill thresholds before E2–E4 | Pre-run declaration (author already knew all earlier comparisons were null) |
| 19:22–19:34 | opnca `159c0bb`, `5018367` | E1 claims audit: strawman simulation baseline replaced by three matched arms; crossover ratio reversed; trajectory-Mahalanobis ratio withdrawn | Retrospective correction of own earlier claims |
| 19:32 / 19:35 | pub `d44f75f`, `8b152b5` | E2 kernel corrected to what the code does; B2 profile-wise perturbation lanes added, **before E2 ran** | Pre-run declaration |
| 19:41 | pub `f9b6c0d` | E3: lean same-work loop added **after a first look** at the cost arm; logged as a deviation | Post-look disclosed control |
| 19:55 | pub `0c10265` | E2 result: 1.15 and 1.45 vs 1.5 threshold | Result |
| 20:02 / 20:37 | pub `4e12b9a`, `83239f4` | E4 arms and pre-run clarifications; float32 CPU baselines added **after run 1** | Pre-run declaration; post-look disclosed control |
| 20:46 | pub `f178efb` | Search closed; outcome recorded in the protocol | Result |
| 20:57 | pub `944ebf9` | Results integrated in the manuscript | Reporting |

Observations to state, not hide: the whole declared-and-run sequence from the ML protocol to the closing commit took about 7.5 hours of one day (the tensor-benefit protocol to its closing, about 85 minutes); thresholds were chosen by the author after all earlier matched comparisons had come out null; E3 cost arm was timed once on a loaded laptop and E4 on a consumer GPU in a PC with load 2 to 4.

## 4. Corrections to the proposal confirmed here

1. E2's stronger control (B2) was pre-run, not a revision (19:35 commit precedes the 19:55 result).
2. Post-look controls that changed what could be claimed: E3 lean loop, E4 float32 CPU baselines, ML pre-padded records; plus the E1 audit of earlier public claims.
3. "Isolate the research branch" belongs to `opnca-ml-research`, not the data-form experiment.
