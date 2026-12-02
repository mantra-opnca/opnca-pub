# Prior art for reverse scans in terminal λz selection

## What does the bounded source audit establish?

### Takeaway

In the inspected versions of PKNCA, NonCompart, ncappc, and MetidaNCA, ordinary candidate suffix regressions are evaluated separately; the inspected paths do not reuse a running sufficient-statistic state across suffix candidates. This supports a concrete implementation comparison, **not a claim that opnca first introduced backward sums into NCA**. Audit performed 21 October 2026 using the GitHub connector for repository source and vendor documentation for proprietary products.

### Cited Findings

| Implementation inspected | Version and commit | Exact path / observed behavior |
|---|---|---|
| PKNCA CRAN release | 0.12.1; `72b3b14fa5d78dc59ee1e4c86d55a304fed723db` | [`R/half.life.R`, lines 195–227](https://github.com/cran/PKNCA/blob/72b3b14fa5d78dc59ee1e4c86d55a304fed723db/R/half.life.R#L195): sorts points by descending time, loops through candidate sizes, passes `1:i` subsets to `fit_half_life`. The [fitter at line 287](https://github.com/cran/PKNCA/blob/72b3b14fa5d78dc59ee1e4c86d55a304fed723db/R/half.life.R#L287) calls `stats::.lm.fit` anew and calculates residual and centered total sums of squares. [Version record](https://github.com/cran/PKNCA/blob/72b3b14fa5d78dc59ee1e4c86d55a304fed723db/DESCRIPTION). |
| PKNCA development | 0.12.1.9002; `6e5527228b8a11d3c098f10af9d6060c8c8e0747` | [`R/half.life.R`, lines 382–391](https://github.com/humanpred/pknca/blob/6e5527228b8a11d3c098f10af9d6060c8c8e0747/R/half.life.R#L382): constructs the descending-time data once, but still invokes `fit_half_life` separately for each `seq_len(i)` subset. [Fitter line 565](https://github.com/humanpred/pknca/blob/6e5527228b8a11d3c098f10af9d6060c8c8e0747/R/half.life.R#L565) still uses `.lm.fit`. [Version record](https://github.com/humanpred/pknca/blob/6e5527228b8a11d3c098f10af9d6060c8c8e0747/DESCRIPTION). |
| NonCompart CRAN release | 0.8.4; `733c65cbb6b3c94bd9b514a9a70e9485a7fae896` | [`R/BestSlope.R`](https://github.com/cran/NonCompart/blob/733c65cbb6b3c94bd9b514a9a70e9485a7fae896/R/BestSlope.R): `.findBestSlope` loops through starts and calls `Slope(x[i:locLast], log(y[i:locLast]))`. [`R/Slope.R`, lines 28–32](https://github.com/cran/NonCompart/blob/733c65cbb6b3c94bd9b514a9a70e9485a7fae896/R/Slope.R#L28) recomputes means and centered sums for the passed suffix. [Version record](https://github.com/cran/NonCompart/blob/733c65cbb6b3c94bd9b514a9a70e9485a7fae896/DESCRIPTION). |
| ncappc CRAN release | 1.0.0; `90b968ea99003755005e1b3e349f1ec0cc62961b` | [`R/est.nca.R`, lines 348–361](https://github.com/cran/ncappc/blob/90b968ea99003755005e1b3e349f1ec0cc62961b/R/est.nca.R#L348): loops over suffix starts and calls `lm(lconc[r:lnPt] ~ ltime[r:lnPt])`, then extracts the fit and score. [Version record](https://github.com/cran/ncappc/blob/90b968ea99003755005e1b3e349f1ec0cc62961b/DESCRIPTION). |
| MetidaNCA development | 0.8.0 in `Project.toml`; `7893180793fb655a344e7ac83bc6785b78e62605` | [`src/nca.jl`, lines 358–366](https://github.com/PharmCat/MetidaNCA.jl/blob/7893180793fb655a344e7ac83bc6785b78e62605/src/nca.jl#L358): backwards enumeration calls `slope` on each suffix view. [`slope`, lines 120–145](https://github.com/PharmCat/MetidaNCA.jl/blob/7893180793fb655a344e7ac83bc6785b78e62605/src/nca.jl#L120) initializes five sums to zero and loops through the whole supplied suffix. This is a particularly useful contrast: it already uses closed-form sufficient sums, but recomputes them across candidates. [Version record](https://github.com/PharmCat/MetidaNCA.jl/blob/7893180793fb655a344e7ac83bc6785b78e62605/Project.toml). |

- Phoenix WinNonlin 8.4 documents starting with the last three nonzero concentrations, then considering four, five, and so on, selecting by adjusted R² with eligibility and tolerance rules. This definitively establishes prior art for backwards candidate inclusion. Its prose does **not** establish the internal summation or regression-update algorithm. — [WinNonlin 8.4 Guide, printed pages 168–169 / PDF pages 167–168 zero-indexed](https://onlinehelp.certara.com/phoenix/8.4/responsive_html5_!MasterPage!/WinNonlin_Guide.pdf)
- Pumas stable documentation describes iterative best-fit regression and terminal-point controls. It does not disclose whether sufficient statistics are reused. The page currently links releases through Pumas 2.8.1, but the URL is a moving `stable` page, not a source-code version pin. — [Pumas NCA Functions, `lambdaz`](https://docs.pumas.ai/stable/nca/ncafunctions/#lambdaz)
- PKanalix 2024R1 documentation describes adjusted-R², R², interval, and point-count selection options, and records the included terminal points. These are observable selection semantics, not evidence about internal algorithmic complexity. — [PKanalix FAQ](https://monolixsuite.slp-software.com/pkanalix/2024R1/faq); [NCA documentation](https://monolixsuite.slp-software.com/pkanalix/2024R1/non-compartmental-analysis)

### Inferences

- With an eligible tail of length T, independently fitting all suffixes of sizes 3 through T requires work proportional to their total lengths, hence quadratic work in this portion of the inspected algorithms. This is a source-based complexity inference, not a timing measurement. Hard caps on candidate length, early exits, and filtering alter actual work; the claim assumes the full eligible suffix family is considered.
- The audited sources support saying “these inspected implementations refit candidates.” They do not support “conventional NCA is necessarily quadratic,” “all other NCA implementations are quadratic,” or a Rust-versus-R speed comparison as proof of mathematical advantage.

### Gaps

- This is a targeted code-path audit, not a systematic review, patent search, complete historical audit, or audit of every implementation and package branch.
- Proprietary internals for Phoenix, PKanalix, and Pumas were not inspected. Their documentation cannot exclude existing incremental or reverse-sum optimization. No maintainer contact was attempted.
- The ncappc finding is specifically for `est.nca.R`; all wrappers and alternative paths were not audited. MetidaNCA is an additional Julia implementation and **must not be conflated with Pumas NCA**. A similarly named `riels89/NCA.jl` search hit did not provide evidence of relevance and is excluded.
- Search terms used included `NCA lambda z reverse cumulative sums sufficient statistics`, `"noncompartmental" "cumsum"`, `"lambda_z" "cumsum"`, `"lambdaz" "sum" "github"`, `"terminal" "sufficient statistics" "pharmacokinetic"`, `"noncompartmental" "rolling" regression`, `NCA.jl`, and vendor-specific lambda-z searches. Broad queries were low yield; absence of a search hit is not evidence of novelty.

## What mathematical contribution can be claimed accurately?

### Takeaway

The safe contribution is an NCA application and implementation of established scan and incremental-statistics machinery, with explicit eligibility and selection policy. Backwards point inclusion, regression sufficient statistics, and associative scans are distinct concepts and all need to be kept separate.

### Cited Findings

- All-prefix-sums/scan is a classical parallel-algorithm primitive. Blelloch’s 1990 report establishes this foundation; calling an operation a scan does not establish a new algorithmic invention. — [Blelloch, *Prefix Sums and Their Applications*, CMU-CS-90-190](https://www.cs.cmu.edu/afs/cs.cmu.edu/project/scandal/public/papers/CMU-CS-90-190.html)
- Pébay provides established pairwise and incremental formulas for centered moments and covariance. This is directly relevant to numerically stable reuse of regression state, rather than naive differences of large raw sums. — [Pébay, *Formulas for robust, one-pass parallel computation of covariances and arbitrary-order statistical moments* (2008)](https://digital.library.unt.edu/ark:/67531/metadc837537/)
- opnca's local backend explicitly maintains six running centered states: count, mean time, mean log concentration, and three centered second moments. It traverses time backwards and updates all profiles. The source comments attribute the update to Welford/Chan/Pébay. — [Local backend, lines 585–632](/Users/jprybylski/opnca/crates/opnca-backend-ndarray/src/lib.rs:585) (parent repository HEAD inspected: `b4b4775af367437deb62ebea430e9a3378dbeecf`).
- opnca’s specification explicitly distinguishes naive refitting, profile-wise rolling sufficient statistics, and tensor execution, and notes that all-candidate censored likelihood generally lacks the same six parameter-independent sufficient statistics. — [Local specification §7.5–7.7](/Users/jprybylski/opnca/docs/opnca_tensor_native_specification.md:897)

### Inferences

- **Backwards candidate inclusion:** adding successively earlier observations to a terminal fit is established NCA practice.
- **Reverse sufficient-statistic reuse:** after adding one point, update a fixed-size state and calculate the next suffix’s OLS slope, intercept, and score in constant work. Enumerating all suffix fits then takes O(T) work per profile. This is the reusable computational benefit.
- **Tensor/batch organization:** apply that state update across N profiles to obtain O(NT) work. A profile-wise implementation can use the same recurrence and the same asymptotic work. The gain from reuse must be distinguished from any gain due to tensor layout or execution.
- **Stable centered implementation:** centered-state updates avoid a known source of cancellation in raw sums; this is an engineering and numerical-analysis choice with classical antecedents, not newly invented statistical theory.
- **Scope boundary:** the argument is for ordinary suffix-constrained OLS candidates, not arbitrary subsets, robust iteratively reweighted fits, or exhaustive censored likelihood fits. Statistical equivalence is mathematical; floating-point equality must be assessed with tolerances and adversarial numerical tests.

### Gaps

- The exact historical first application of incremental regression state to NCA terminal-suffix selection remains unresolved. A paper can be valuable without resolving priority.
- The earlier local audit already identified Welford (1962) and Chan, Golub and LeVeque (1983), but this pass independently verified the Pébay and Blelloch records, not the full texts of every foundational reference. — [Earlier local audit](/Users/jprybylski/opnca/publication/prior-art/opnca_prior_art_audit_2026-08-28.md)

## What wording and citations fit the reframed manuscript?

### Takeaway

Keep this as a useful, bounded by-product of the exploration. Do not make uncertain priority the replacement headline when the tensor-performance hypothesis is unsupported.

### Cited Findings

- The current manuscript already distinguishes the mathematical benefit from the absence of an observed tensor-execution benefit. This is compatible with an exploration narrative and should survive the rewrite. — [Current abstract](/Users/jprybylski/opnca/publication/manuscript.qmd:48)
- The highest-value new reproducibility artifact is the version-pinned comparison table above. Software citations should pair package papers with the actual source snapshots because a paper citation alone does not identify the inspected algorithm. — [PKNCA release source](https://github.com/cran/PKNCA/blob/72b3b14fa5d78dc59ee1e4c86d55a304fed723db/R/half.life.R); [NonCompart release source](https://github.com/cran/NonCompart/blob/733c65cbb6b3c94bd9b514a9a70e9485a7fae896/R/BestSlope.R); [ncappc release source](https://github.com/cran/ncappc/blob/90b968ea99003755005e1b3e349f1ec0cc62961b/R/est.nca.R)

### Inferences

Suggested main-text wording:

> One useful outcome was a linear-work implementation of ordinary terminal-slope candidate evaluation. In the inspected versions of PKNCA (0.12.1), NonCompart (0.8.4), ncappc (1.0.0), and MetidaNCA (0.8.0 development snapshot), candidate suffixes were fitted separately. opnca evaluates eligible OLS suffixes using a reverse scan of reusable centered sufficient statistics. This applies established incremental-statistics and scan methods to the terminal-selection calculation; the same reuse is available to a profile-wise implementation. We do not claim priority over all NCA software or infer the internal algorithms of proprietary tools from their user documentation.

For a tight word budget, put the package-version table, commit hashes, query scope, and limitations in a supplement or repository note; retain only the positive O(T) statement and the separation from tensor execution in the main text. Prefer “a useful implementation refinement” or “a linear-work factorization” over “a novel lambda-z estimator.”

The λz comparison is also a concrete example of **scientific governance of agentic work**: define the estimand and candidate rules first; verify equivalence independently; introduce a rolling profile-wise baseline that removes the favorable algorithmic-reuse confound; judge tensor execution against that stronger comparator; and narrow novelty language after inspecting external source. The result is not merely more generated code, but a claim that survived explicit acceptance criteria. The repository establishes the comparator architecture and claim limits; it does not by itself establish when those principles were introduced or that they were preregistered. Preserve development records if the manuscript will describe this governance chronologically.

Bibliography candidates, in priority order:

1. Pébay PP. *Formulas for robust, one-pass parallel computation of covariances and arbitrary-order statistical moments.* Sandia National Laboratories, 2008. DOI [10.2172/1028931](https://doi.org/10.2172/1028931). Direct foundation for the centered reusable state; [verified report record](https://digital.library.unt.edu/ark:/67531/metadc837537/).
2. Blelloch GE. *Prefix Sums and Their Applications.* CMU-CS-90-190, November 1990. [Verified author/institution record](https://www.cs.cmu.edu/afs/cs.cmu.edu/project/scandal/public/papers/CMU-CS-90-190.html). Foundation for scan formulation.
3. PKNCA, NonCompart, ncappc, and MetidaNCA source snapshots in the table. These substantiate the actual comparison more directly than general package descriptions.
4. Welford BP. *Note on a method for calculating corrected sums of squares and products.* Technometrics, 1962. [DOI](https://doi.org/10.1080/00401706.1962.10490022). Existing audit citation; verify full metadata before bibliography insertion.
5. Chan TF, Golub GH, LeVeque RJ. *Algorithms for computing the sample variance.* The American Statistician, 1983. [DOI](https://doi.org/10.1080/00031305.1983.10483115). Existing audit citation; verify full title/metadata before bibliography insertion.

### Gaps

- This note verifies an implementation distinction, not practical clinical importance. Whether O(T) suffix reuse matters at ordinary sampling densities must come from the manuscript’s matched benchmarks and realistic workload sizes.
- No manuscript or bibliography was edited. No external communication or issue was posted.
