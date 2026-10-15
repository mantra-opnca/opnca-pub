# Prior-art and novelty audit for operator-based NCA (opnca)

**Audit date:** 28 August 2026  
**Manuscript reviewed:** `mantra-opnca/opnca-pub`, default branch as inspected on the audit date  
**Provisional manuscript title:** *Tensor-Native Operator Noncompartmental Analysis: Whole-Batch Operator Graphs and Exact Associative Reductions for Pharmacokinetics*

## Executive conclusion

The proposed work has a credible publication-level contribution, but it should be presented as a **new pharmacokinetic specialization and synthesis of established mathematical and computer-science ideas**, not as the invention of matrix NCA, scans, associative reductions, vectorized quadrature, or automated terminal-slope selection.

The strongest defensible core is:

1. a formal, policy-aware operator graph for conventional NCA over a batch of masked, irregular, actual-time profiles;
2. an order-sensitive associative NCA summary algebra that retains enough boundary state to calculate cross-block exposure exactly under specified interpolation and missingness rules;
3. a reverse segmented scan of mergeable centered regression statistics that evaluates all admissible terminal suffixes in linear work, followed by explicit rules and deterministic tie-breaking; and
4. an unusually rigorous equivalence and performance study against a matched, independently implemented same-language reference engine.

These are **incremental contributions with real value**. Their value is less “NCA becomes parallel” than “a historically procedural method is made compositional, testable, backend-portable, incrementally maintainable, and capable of participating in differentiable or simulation-resident workflows.”

No direct published analogue of a broad, policy-complete NCA library formulated as one batched operator graph plus an NCA-specific associative segment algebra was found in this bounded search. That is encouraging, but it is not proof of priority. The paper should report the search boundary and use phrasing such as “we are not aware of” rather than “the first,” unless a formal systematic and patent search is later completed.

The current draft has no visible bibliography or in-text citation apparatus. It also combines the core operator-NCA contribution with ML reconstruction, outlier methods, bioequivalence simulation, differentiable design, and a speculative geodesic-morphometry method. Those additions obscure the strongest contribution and dramatically expand the validation burden. The core publication will be stronger if these are framed as future extensions or split into separate papers.

## What is genuinely new, and what is prior art?

| Manuscript idea | Closest prior art | Assessment | Recommended claim |
|---|---|---|---|
| Batched tensor representation of subjects × times × analytes/occasions | Array programming, vectorized quadrature, population-oriented NCA APIs | Representation alone is not novel | “A named-axis tensor representation designed to preserve NCA policy and provenance across a complete batch” |
| AUC/AUMC as interval maps followed by reductions/scans | Classical composite quadrature; statistical-moment NCA; cumulative trapezoid array routines | Established mathematics | Do not claim novelty for the individual formulas; claim unified policy-complete composition and validation |
| Actual sampling time in the operator graph | Conventional NCA and ICH M13A require actual times | Required standard practice | State that irregular actual time is a native coordinate, not a correction to nominal time |
| Order-sensitive block summary with a cross-boundary trapezoid | List homomorphisms, monoids, scans, algebraic aggregates | Generic pattern is established; NCA state and boundary law may be original | “We construct an NCA-specific associative summary algebra” |
| Missing/BLQ-aware boundary state that bridges retained observations | Boundary-carrying list summaries; existing NCA missing/BLQ policies | Plausibly useful PK specialization | Define each policy precisely and prove/test that every retained adjacent interval is counted exactly once |
| All terminal-slope candidates from reverse centered-statistic scans | Automated terminal selection; Welford/Chan/Pébay mergeable statistics; suffix scans | Terminal automation and statistics are old; their NCA-specific factorization is plausibly new | “A linear-work factorization of established terminal-slope candidate evaluation” |
| Adjusted-R² terminal optimization | Kowalski automation; current packages; Noe evaluation | Established and scientifically imperfect | Treat as one explicit policy among several, with diagnostics and user override |
| Segment-tree/range-query NCA | Fenwick/range trees and monoidal folds | Data structure is established | Claim an NCA service architecture, not a new range-query algorithm |
| O(1) streaming updates | Online reductions and mergeable summaries | Established computational pattern | Say O(1) work per appended observation for compatible summaries, not O(1) total analysis |
| Differentiable NCA | Differentiable programming, neural PK/PD, Deep-NCA, prior NCA sampling design | Incremental extension | Claim exact conventional NCA exposed as a differentiable graph, while identifying nondifferentiable policy points |
| ML/BLQ imputation | Beal M3/M4, Ahn et al., direct NCA-BLQ comparisons, PKNCA Tobit half-life | Strong prior art; not a conventional NCA default | Label as model-assisted sensitivity analysis and propagate uncertainty; do not silently replace observations |
| “Clean profile” reconstruction | Sparse functional data, FPCA/PACE, splines, Gaussian processes, neural PK | Extensive adjacent literature | Separate latent-profile model from exact NCA evaluator and benchmark against established reconstruction methods |
| NCA-targeted sample-time optimization | D'Argenio & Katz (1983); Hughes et al. (2019) | Clearly established | Novelty can only be gradient implementation, scale, constraints, or a better objective—not the concept |
| Outlier and decision-leverage methods | PK Mahalanobis diagnostics, functional-data outlier detection, regulatory restrictions | Separate statistical contribution | Remove from the core paper or validate as a dedicated exploratory method |
| “Geodesic morphometry” of PK curves | Curve registration, elastic functional data analysis, Fisher–Rao geometry | Current draft does not establish a geodesic method | Omit or develop separately with an explicit manifold, metric, geodesic equation, estimator, and validation |

## Prior-art map

### 1. Classical NCA and numerical integration

NCA’s core exposure and moment calculations long predate tensor programming. Statistical-moment theory provides AUC, AUMC, mean residence time, and related quantities; see [Yamaoka, Nakagawa, and Uno (1978)](https://doi.org/10.1007/BF01062109). Numerical integration rules and their PK-specific behavior were studied extensively, including [Purves (1992)](https://doi.org/10.1007/BF01062525) and [Yu and Tse (1995)](https://doi.org/10.1002/bdd.2510160105). Consequently, representing linear/log trapezoids as interval tensors and reducing them is a modern computational formulation of established mathematics.

An older paper titled [“The matrix representation of pharmacokinetic models” (1979)](https://doi.org/10.1016/0022-5193(79)90360-6) is superficially close in wording but addresses linear compartmental state-space models and matrix exponentials, not empirical noncompartmental evaluation of observed profiles. It should be cited when distinguishing operator NCA from matrix compartmental PK.

Software precedents demonstrate that broad automated NCA libraries already exist: [NCOMP](https://doi.org/10.1021/js9503744), [PKSolver](https://pubmed.ncbi.nlm.nih.gov/20176408/), [Pk-fit](https://pubmed.ncbi.nlm.nih.gov/11017724/), [PKNCA](https://doi.org/10.1007/s10928-015-9432-2), [NonCompart/ncar](https://pubmed.ncbi.nlm.nih.gov/32055542/), [ncappc](https://doi.org/10.1016/j.cmpb.2016.01.013), [Pumas NCA](https://docs.pumas.ai/stable/nca/introduction/), and [SimBiology `sbionca`](https://www.mathworks.com/help/simbio/ref/sbionca.html). Population/batch-facing APIs are therefore not themselves novel. The paper should compare observable semantics and documented implementations rather than assert anything about proprietary Phoenix internals.

There is also a distinct statistical literature for cohort designs in which subjects do not all contribute complete profiles: [Wolfsegger and Jaki (2005)](https://doi.org/10.1007/s10928-005-0044-0), [Jaki and Wolfsegger (2009)](https://doi.org/10.1198/sbr.2009.0025), [Wolfsegger and Jaki (2009)](https://doi.org/10.1007/s10928-009-9133-9), and [Jaki and Wolfsegger (2012)](https://doi.org/10.1002/sim.4386) cover serial-sacrifice, batch, incomplete, and flexible sampling designs. These papers do not describe the same tensor/operator execution model, but they rule out broad claims such as “the first batch-level NCA.”

### 2. Scans, monoids, list homomorphisms, and range queries

The foundational operator machinery is classical computer science. [Blelloch](https://www.cs.cmu.edu/~guyb/papers/Ble93.pdf) defines scan over an associative operator and notes that commutativity is unnecessary when order is preserved. [Chatterjee, Blelloch, and Zagha](https://www.cs.cmu.edu/~scandal/papers/cray-scan-supercomputing90.html) and [Sengupta, Harris, and Garland](https://research.nvidia.com/publication/2008-12_efficient-parallel-scan-algorithms-gpus) establish segmented scans as a standard way to flatten many logical sequences into one data-parallel operation. [Gibbons’ third homomorphism theorem](https://ora.ox.ac.uk/objects/uuid%3A9d4f43b2-b06b-4441-acee-86a8972bc1b2) supplies a precise theoretical vocabulary: opnca’s block summary is an order-sensitive list homomorphism into an NCA summary monoid.

The pharmacokinetic specialization is nevertheless meaningful. If a block state retains the first and last eligible observations, within-block AUC/AUMC, extrema with tie policy, regression summaries, counts, and quality flags, then a chronological merge can add the one newly adjacent cross-block interval. Associativity follows because every retained adjacent edge appears exactly once under either parenthesization. The operator is generally noncommutative because chronological order matters.

This proof should be given for each interpolation and missingness policy. “Boundary correction” is clearer than “2-cocycle” unless the manuscript formally defines the relevant cohomological structure and shows why it contributes explanatory value.

Prefix sums, Fenwick/range trees, and point-update/range-fold complexity are also established; see [Fenwick (1994)](https://doi.org/10.1002/spe.4380240306). An opnca range tree would be a useful application of the NCA monoid, not a novel data structure. State build cost, storage, point-update cost, and range-fold cost separately.

### 3. Terminal-slope selection and mergeable regression

Automated terminal-phase selection is old prior art. [Kowalski (1994)](https://doi.org/10.1016/0169-2607(94)90048-5) used regression diagnostics to automate selection. Current NCA tools implement adjusted-R² or related candidate rules, and [Noe (2020)](https://doi.org/10.1002/pst.1979) showed that adjusted-R² selection can identify the terminal start poorly in some settings. [Toutain and Bousquet-Mélou (2004)](https://doi.org/10.1111/j.1365-2885.2004.00600.x) also emphasize that an observed terminal half-life may not equal an intrinsic elimination half-life.

[Scheerans, Derendorf, and Kloft (2008)](https://doi.org/10.1002/bdd.596) proposed standardized terminal-phase identification rules, including the relationship to Tmax. This further supports presenting opnca's rules as explicit, configurable policy rather than a new scientific definition of the terminal phase.

What may be new is the factorization. Stable incremental and pairwise-merge formulas for centered sums of squares and cross-products are established by [Welford (1962)](https://doi.org/10.1080/00401706.1962.10490022), [Chan, Golub, and LeVeque (1983)](https://doi.org/10.1080/00031305.1983.10483115), and [Pébay (2008)](https://doi.org/10.2172/1028931). Applying those summaries in a reverse segmented scan yields every suffix regression in linear work; eligibility masks and scores can then be evaluated elementwise and selected with a deterministic reduction. The novelty is the NCA-specific construction and policy parity, not the estimator or scan.

The current open [PKNCA half-life source](https://github.com/cran/PKNCA/blob/master/R/half.life.R) is a particularly useful comparator because it refits candidate suffixes. It supports a concrete relative claim that opnca's rolling/reverse-scan path improves that implementation's candidate-evaluation work from quadratic to linear. Do not generalize this observation to every procedural engine or to proprietary Phoenix internals.

The software should expose several explicit terminal policies rather than equate adjusted R² with scientific optimality: fixed user points; minimum-count/minimum-span constrained adjusted R²; information-criterion or prediction-error alternatives; exclusion of Cmax and nonpositive/BLQ observations; maximum extrapolated-AUC thresholds; and a “no defensible slope” result with full candidate diagnostics. Rules, ties, and fallback behavior must be versioned.

### 4. Numerical analysis and performance

The real-number merge can be associative while its binary64 implementation is not bitwise associative. Parallel tree shape, SIMD width, and backend may change last-bit results. The manuscript should distinguish algebraic associativity from floating-point reproducibility and cite [Higham](https://doi.org/10.1137/0914050) and [Demmel and Nguyen](https://doi.org/10.1109/TC.2014.2345391). A deterministic mode, pairwise or compensated accumulation, backend-specific tolerance contracts, and metamorphic/property tests are more defensible than claims of “exact” floating-point equality.

Log-linear AUC can be expressed with the exponential-integrator function \(\phi_1(d)=(e^d-1)/d\); the corresponding AUMC interval uses the next related quotient. Stable implementations should use `expm1`, `log1p`, and limiting series near zero. The mathematics is standard—see [Niesen and Wright](https://doi.org/10.1145/2168773.2168781)—but a carefully validated PK implementation is useful.

Tensor syntax does not automatically create a speedup. The plausible performance advantages are:

- fewer host-language dispatches and allocations;
- fused preparation, masking, interval evaluation, and multi-metric accumulation;
- contiguous structure-of-arrays layouts that improve vectorization and cache use;
- reuse of prefix/suffix summaries across interval endpoints and terminal candidates;
- accelerator execution for very large simulated batches; and
- incremental/range recomputation when profiles are edited or streamed.

Array fusion itself is established; see [Wadler’s deforestation](https://doi.org/10.1016/0304-3975(90)90147-A) and [McDonell et al.](https://doi.org/10.1145/2500365.2500595). Short clinical profiles may be faster with a tight scalar fold because scan setup and memory traffic dominate. Benchmarks should therefore separate algorithmic improvement, execution organization, and hardware parallelism. Use a same-language imperative reference engine and report profile shapes, padding, compiler flags, CPU features, warm-up, repetitions, uncertainty, allocation volume, and break-even regions; [Hoefler and Belli](https://doi.org/10.1145/2807591.2807644) provide a useful scientific-benchmarking framework.

### 5. Missing values and BLQ observations

Missingness and BLQ are not one problem. Missing observations require an explicit missing-data assumption; BLQ observations are interval-censored by an assay limit. A mask-only calculation produces a conventional observed-data estimand, while likelihood or latent-profile approaches produce model-assisted estimands.

[Beal (2001)](https://doi.org/10.1023/A:1012299115260) and [Ahn et al. (2008)](https://doi.org/10.1007/s10928-008-9094-4) are foundational censored-likelihood references in population PK, but their conclusions do not transfer automatically to NCA. The direct NCA comparison by [Barnett, Geys, Jacobs, and Jaki](https://doi.org/10.1080/19466315.2019.1701546) is mandatory: it evaluates eight BLQ approaches and does not establish maximum likelihood as uniformly superior for AUC or variance. Current [PKNCA documentation](https://humanpred.github.io/pknca/articles/v01-introduction-and-usage.html) already includes a Tobit option for half-life when LLOQ information is present, so censored terminal regression is not unprecedented.

[Fang, Chen, Ke, and Lee (2011)](https://doi.org/10.1080/10543400903572241) specifically proposed maximum-likelihood estimation of AUC and relative exposure with data below the quantification limit. This is direct prior art against any claim that likelihood-based BLQ AUC is new.

For a fixed parameter vector, observation-level log-likelihoods, gradients, and Hessians can be mapped and reduced. The MLE generally still requires an iterative optimizer and is not a parameter-independent fixed-dimensional monoid. Thus BLQ likelihood fitting can be operator-composed without claiming that every estimator is a closed-form associative reduction.

Recommended product behavior:

1. keep regulatory/conventional NCA as the default, preserving raw values, assay limits, masks, reasons, and exact policies;
2. expose censored terminal regression, multiple imputation, or latent-profile reconstruction as separately labelled sensitivity modes;
3. return the distribution of downstream NCA metrics across imputations/posterior draws, not only a filled-in profile;
4. distinguish structural missingness, intermittent missingness, BLQ before Cmax, BLQ after Cmax, and a terminal run of BLQs;
5. record model, prior, optimizer, seed, convergence, and effective sample information; and
6. never silently substitute an ML-imputed concentration into the submission-style NCA result.

ICH M13A requires actual sampling times for PK calculations, disclosure of the NCA method and terminal points, and specific conventional handling of BLQ observations; see the [FDA-hosted ICH M13A guideline](https://www.fda.gov/media/165049/download). Model-assisted analyses should therefore have a declared context of use. If retained, they can be discussed under the risk-based framework of [ICH M15 on model-informed drug development](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/m15-general-principles-model-informed-drug-development).

### 6. Learned or reconstructed profiles

[Deep-NCA](https://doi.org/10.1002/psp4.13124) directly predicts selected NCA metrics from sparse profiles using a neural network trained on simulated PK. opnca should distinguish exact evaluation from learned inference: a learned front end may predict a latent dense profile or a distribution over profiles, after which the exact operator engine computes metrics and propagates uncertainty. That modular boundary enables calibration checks and prevents the ML model from silently redefining the NCA formulas.

“Sparse profile to clean profile” has substantial prior art. Relevant comparators include PK-specific functional principal-component reconstruction by [Yao et al. (2003)](https://doi.org/10.1111/1541-0420.00078), the general sparse/irregular PACE framework of [Yao, Müller, and Wang (2005)](https://doi.org/10.1198/016214504000001745), Bayesian adaptive P-splines for PK parameters by [Jullion et al. (2009)](https://doi.org/10.1002/pst.336), and censored functional Gaussian-process regression by [Hoffmann et al. (2025)](https://doi.org/10.1002/sim.70277). Neural PK/PD and profile-prediction work such as [Lu et al. (2021)](https://doi.org/10.1038/s42256-021-00357-4) is also adjacent.

A sound ML extension would predict a distribution over positive, unit-consistent, temporally ordered profiles; calculate NCA metrics through the exact engine; train with profile likelihood plus endpoint-aware losses; and evaluate calibration, coverage, extrapolation, missingness shifts, assay censoring, and new-drug generalization. It should compare “predict profile then exact NCA” with “predict metrics directly” as in Deep-NCA.

### 7. Differentiable NCA and design optimization

Differentiability is useful but not wholly new. NCA-targeted sampling design dates at least to [D'Argenio and Katz (1983)](https://doi.org/10.1007/BF01058960), who optimized sampling for noncompartmental mean residence time, and [Hughes et al. (2019)](https://doi.org/10.1111/jphp.13154), who optimized sampling times to reduce trapezoidal AUC error. The contribution can be an efficient gradient-bearing implementation, a broader constraint set, end-to-end uncertainty propagation, or differentiable integration into simulations—not the first use of optimization for NCA sampling.

The manuscript must also identify nondifferentiable points: argmax/ties, threshold masks, branch-selected interpolation, terminal-candidate selection, and missingness policies. Straight-through estimators or soft relaxations change the method and must be validated against the exact forward calculation. A useful architecture keeps the exact forward engine canonical and makes smooth surrogate operators optional for training/design.

### 8. Outliers, bioequivalence, and morphometry

PK/profile anomaly methods already include correspondence analysis, Mahalanobis distance, and curve displays; see [Mentré et al. (2008)](https://doi.org/10.1007/s10928-008-9082-8). Functional outlier detection also has a substantial literature, including [Febrero-Bande, Galeano, and González-Manteiga (2008)](https://doi.org/10.1002/env.878). ICH M13A warns against removing extreme PK values solely because a statistical test identifies them, and [ICH M10](https://www.ema.europa.eu/en/documents/scientific-guideline/ich-guideline-m10-bioanalytical-method-validation-step-5_en.pdf) rejects sample reanalysis merely because a concentration does not fit an expected PK profile. Outlier and influence outputs therefore need cautious exploratory language, provenance, and prospective rules.

The current “geodesic morphometry” section is not supported by the stated Matérn-GP smoother plus curvature penalty. Functional curve registration, elastic functional analysis, and Fisher–Rao geometry are mature fields; relevant starting points include [Bayesian hierarchical curve registration](https://doi.org/10.1198/016214507000001139), [elastic analysis of sparse irregular curves](https://doi.org/10.1111/biom.13706), and [Fisher–Rao geometry for positive functions](https://arxiv.org/abs/1607.04550). A genuine geodesic claim requires an explicitly defined manifold and metric, a geodesic equation or variational problem, and evidence that the estimator computes or approximates those geodesics. Without that, use ordinary language such as “latent functional profile model,” or remove the section from the operator-NCA paper.

## Recommended paper boundary

### Core paper

- formal tensor axes, masks, and policy tensors;
- map/scan/reduce formulation of the standard NCA library;
- NCA-specific chronological summary monoid with proofs;
- reverse-scan terminal candidate algorithm;
- numerical kernels and floating-point contract;
- matched Rust imperative baseline;
- equivalence, property, metamorphic, and performance validation;
- precise limits: policies/metrics not expressible as a fixed exact summary, padding costs, and nondifferentiability.

### Future or sister work

- learned sparse-to-dense profile reconstruction and Deep-NCA comparisons;
- multiple-imputation/censored-likelihood NCA with uncertainty propagation;
- differentiable sampling/design optimization;
- simulation-resident bioequivalence workflows;
- outlier and decision-influence methodology;
- functional/morphometric cohort analysis.

This separation is not cosmetic. Each sister topic has its own mature prior art, estimand, regulatory context, and validation requirements.

## Suggested novelty statement

> We formulate conventional noncompartmental pharmacokinetic analysis as a product of named-axis array maps, segmented associative scans and reductions, and deterministic policy projections. Our central construction is an order-sensitive NCA summary algebra that retains the boundary, exposure, extrema, quality, and centered regression state required to reproduce cross-segment integration and terminal-slope candidate statistics. Combined with a reverse segmented scan, the formulation evaluates all admissible terminal suffixes in linear work while preserving explicit conventional selection rules. The contribution is the pharmacokinetic construction, breadth, numerical treatment, and validation of this algebra; scans, mergeable statistical summaries, quadrature rules, and array fusion are established prior art.

Avoid “NCA without loops.” Compiled kernels necessarily iterate. Prefer “without host-language per-profile dispatch” or “one operator program over the complete batch.” Avoid “exact” without qualification: formulas may be exact over real arithmetic, while binary64 results require a stated tolerance/reproducibility contract.

## Validation implications from the prior art

1. **Independent truth sources.** Validate against hand-worked examples, multiple open NCA implementations, and an independently written matched Rust reference engine. Do not treat agreement with one package as mathematical truth.
2. **Property tests.** Verify monoid identity and real-arithmetic associativity; compare all parenthesizations within floating tolerances; verify split-then-merge equals direct evaluation; check that every retained adjacent edge is counted once.
3. **Policy matrix.** Cross products should cover interpolation, missing/BLQ handling, actual-time irregularity, duplicate times, partial intervals, dosing routes, steady state, extrapolation, terminal eligibility, ties, and invalid profiles.
4. **Numerical stress.** Include nearly equal concentrations, extreme dynamic range, tiny and large time gaps, subnormal/overflow risks, cancellation, and different reduction trees/backends.
5. **Complexity evidence.** Count work and allocations as well as wall time. Demonstrate the expected quadratic-to-linear terminal-candidate change independently of batch parallelism.
6. **Performance fairness.** Compare tensor, fused imperative, and straightforward refit engines in Rust. Add external R packages only as ecological context, not as the primary speed claim.
7. **Regulatory traceability.** Preserve raw data, actual time, nominal time as metadata, assay limits, exclusions, rules, terminal candidates, selected points, warnings, software/version/backend, and reproducibility mode.
8. **Empirical claims.** Exact timing and simulation tables in the current draft need committed generation scripts, raw results, environment descriptions, uncertainty intervals, and a clear marker if any values are provisional.

## Search method and stopping rule

This was a broad scoping audit, not a PRISMA systematic review. Searches were performed through 28 August 2026 using web-indexed PubMed, publisher/DOI records, official regulatory guidance, package documentation and source pages, computer-science archives, GitHub materials, and targeted Google Patents/dissertation-style queries. Search concepts included combinations and synonyms for:

- noncompartmental analysis, NCA, statistical moments, AUC, AUMC, terminal slope, lambda-z;
- matrix, tensor, vectorized, array, GPU, SIMD, batch, parallel, scan, prefix/suffix, associative, monoid, segment tree, streaming;
- irregular/actual time, missing concentration, BLQ/BQL/LLOQ, censoring, Tobit, maximum likelihood, multiple imputation;
- sparse PK, profile reconstruction, functional data, FPCA/PACE, spline, Gaussian process, neural PK, Deep-NCA;
- optimal sampling, differentiable PK/NCA, simulation, bioequivalence, outlier, influence, curve registration, Fisher–Rao, geodesic; and
- patents, dissertations, software manuals, and open-source package implementations.

The search proceeded in two waves: broad discovery, then claim-specific citation chaining and contradiction checks. It was stopped when additional query variants repeatedly returned the same foundational NCA software, Deep-NCA, ordinary quadrature, compartmental matrix methods, or unrelated uses of “AUC.”

Important limitations remain. No subscription-only Scopus/Web of Science/Embase search was conducted; conference abstracts, non-English sources, historical commercial source code, Phoenix internals, and unindexed patents may be missed. Search-engine failure to find a direct analogue is not evidence of absence. Before submission, the authors should run a librarian-assisted database search and a dedicated patent search, preserve full queries/export files, and forward/backward-chain the most relevant papers.

## Priority citation set

The following references should appear in or directly inform the core paper:

1. Yamaoka K, Nakagawa T, Uno T. Statistical moments in pharmacokinetics. *J Pharmacokinet Biopharm.* 1978. [doi:10.1007/BF01062109](https://doi.org/10.1007/BF01062109).
2. Purves RD. Optimum numerical integration methods for estimation of area-under-the-curve and area-under-the-moment-curve. *J Pharmacokinet Biopharm.* 1992. [doi:10.1007/BF01062525](https://doi.org/10.1007/BF01062525).
3. Yu LX, Tse FLS. Evaluation of mathematical algorithms for the calculation of the area under the curve. *Biopharm Drug Dispos.* 1995. [doi:10.1002/bdd.2510160105](https://doi.org/10.1002/bdd.2510160105).
4. Denney W, Duvvuri S, Buckeridge C. Simple, automatic noncompartmental analysis: the PKNCA R package. *J Pharmacokinet Pharmacodyn.* 2015. [doi:10.1007/s10928-015-9432-2](https://doi.org/10.1007/s10928-015-9432-2).
5. Blelloch GE. Prefix sums and their applications. CMU-CS-90-190. 1990. [Primary manuscript](https://www.cs.cmu.edu/~guyb/papers/Ble93.pdf).
6. Gibbons J. The third homomorphism theorem. *J Funct Program.* 1996. [Oxford record](https://ora.ox.ac.uk/objects/uuid%3A9d4f43b2-b06b-4441-acee-86a8972bc1b2).
7. Sengupta S, Harris M, Garland M. Efficient parallel scan algorithms for GPUs. NVR-2008-003. 2008. [NVIDIA Research](https://research.nvidia.com/publication/2008-12_efficient-parallel-scan-algorithms-gpus).
8. Welford BP. Note on a method for calculating corrected sums of squares and products. *Technometrics.* 1962. [doi:10.1080/00401706.1962.10490022](https://doi.org/10.1080/00401706.1962.10490022).
9. Chan TF, Golub GH, LeVeque RJ. Algorithms for computing the sample variance. *Am Stat.* 1983. [doi:10.1080/00031305.1983.10483115](https://doi.org/10.1080/00031305.1983.10483115).
10. Pébay PP. Formulas for robust, one-pass parallel computation of covariances and arbitrary-order statistical moments. 2008. [doi:10.2172/1028931](https://doi.org/10.2172/1028931).
11. Kowalski KG. An automated algorithm for estimating the terminal half-lives of drugs. 1994. [doi:10.1016/0169-2607(94)90048-5](https://doi.org/10.1016/0169-2607(94)90048-5).
12. Noe DA. Evaluation of an adjusted-R² algorithm for terminal-phase selection. 2020. [doi:10.1002/pst.1979](https://doi.org/10.1002/pst.1979).
13. Higham NJ. The accuracy of floating point summation. *SIAM J Sci Comput.* [doi:10.1137/0914050](https://doi.org/10.1137/0914050).
14. Demmel J, Nguyen H. Parallel reproducible summation. *IEEE Trans Comput.* 2015. [doi:10.1109/TC.2014.2345391](https://doi.org/10.1109/TC.2014.2345391).
15. Barnett HY, Geys H, Jacobs T, Jaki T. Methods for non-compartmental pharmacokinetic analysis with observations below the limit of quantification. *Stat Biopharm Res.* 2021. [doi:10.1080/19466315.2019.1701546](https://doi.org/10.1080/19466315.2019.1701546).
16. Liu G et al. Deep-NCA: a deep learning methodology for performing noncompartmental analysis of pharmacokinetic data. *CPT Pharmacometrics Syst Pharmacol.* 2024. [doi:10.1002/psp4.13124](https://doi.org/10.1002/psp4.13124).
17. D'Argenio DZ, Katz D. Optimal sampling times for pharmacokinetic experiments. Application to noncompartmental mean residence time. 1983. [doi:10.1007/BF01058960](https://doi.org/10.1007/BF01058960).
18. Hughes JH et al. Optimizing sampling times for noncompartmental AUC estimation. *J Pharm Pharmacol.* 2019. [doi:10.1111/jphp.13154](https://doi.org/10.1111/jphp.13154).
19. ICH M13A. Bioequivalence for immediate-release solid oral dosage forms. [FDA-hosted guideline](https://www.fda.gov/media/165049/download).
20. Hoefler T, Belli R. Scientific benchmarking of parallel computing systems. SC15. [doi:10.1145/2807591.2807644](https://doi.org/10.1145/2807591.2807644).
21. Scheerans C, Derendorf H, Kloft C. Proposal for a standardised identification of the mono-exponential terminal phase for orally administered drugs. 2008. [doi:10.1002/bdd.596](https://doi.org/10.1002/bdd.596).
22. Fang L, Chen C, Ke J, Lee L. Estimating AUC and relative exposure in a pharmacokinetic study with data below quantification limit. 2011. [doi:10.1080/10543400903572241](https://doi.org/10.1080/10543400903572241).
23. Jaki T, Wolfsegger MJ. A theoretical framework for estimation of AUCs in complete and incomplete sampling designs. 2009. [doi:10.1198/sbr.2009.0025](https://doi.org/10.1198/sbr.2009.0025).

Additional references in the prior-art map should be retained if the corresponding extensions remain in the manuscript.

## Bottom line

The work is most persuasive when it says: **the components are established, but their pharmacokinetically exact composition is new and useful**. That framing is scientifically mature and likely more durable than a broad “first tensor NCA” claim. It makes the operator algebra, proofs, numerical contract, and validation—not raw parallelism—the center of the paper.
