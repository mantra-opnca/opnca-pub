# Protocol: a bounded search for a benefit of the tensor formulation (declared before any of the runs below)

Status: written 2026-10-21, before experiments E2-E4 were run. Edits after a run are listed under Deviations.

## Why

Every matched comparison so far found no benefit of tensor execution over a profile-wise implementation: the exposure and
terminal kernels (S_execution), the blocked layout, the data-form experiment for machine learning
(`scripts/ml_data_form/PROTOCOL.md`), and its pre-padded control. Reusing sums (S_math) is an algorithm that a loop can use
too. This protocol fixes, in advance, the remaining places where a benefit is plausible, the baselines that make each
comparison fair, and the thresholds below which the result is reported as null. A benefit of the *formulation* must be
shown against a profile-wise implementation that does the same work with the same algorithm; a gain from a better algorithm,
a more specific kernel, more threads, or a different language is not a tensor result.

Mechanisms that can produce a benefit on a CPU or accelerator: (1) several profiles in the lanes of one SIMD instruction in a
compute-bound kernel; (2) matrix multiplication where the work is matrix-shaped; (3) accelerator residency; (4) automatic
differentiation of the same operators (effort and capability, not speed). A loop over profiles maps onto a GPU as well as
tensor operations do (one thread per profile); the tensor route is the cheaper one to write.

## E1 Claims audit (done before the repositories are public; opnca#65)

Every speed statement in the opnca repository is labelled as an algorithm effect, a flawed baseline, a language effect, or a
fair matched comparison, and the flawed ones are corrected or withdrawn. The simulation benchmark now has three arms with
agreement asserted before timing. Figures kept in the repository come from a quiet cloud VM
(`scripts/cloud_bench_audit.sh`, `OUTPUTS/validation/raw-audit/`).

## E2 Compute-bound kernel with profiles in the lanes (FIM; kill test)

Question: does a layout with profiles in the inner (SIMD) dimension speed up the Jacobian, information matrix and Cholesky
solve that dominate the natural-gradient fit of `opnca-ml::geometry::fim_analysis`, compared with a loop over profiles?

Kernel (read from the code before the run; this replaces the closed-form kernel first written here, a deviation made before
any run). `PkManifoldModel::evaluate_concentrations_and_jacobians` is not analytic: the concentration comes from a fixed-step
RK4 integration of an 11-state ODE (`evaluate_states`; step at most 0.125 h, about 1,000 steps to 24 h, with the schedule fixed by
the sampling times and the structure's event times), and the Jacobian is a central difference that repeats the integration 2P
times. One natural-gradient step is that, then the P x P information matrix `J' W J` with proportional-error weights, the
gradient, and the solve for the step (no line search). Structures: first-order absorption, linear clearance, no
enterohepatic recycling, so that no event time depends on the parameters and every profile shares the step schedule;
one-compartment (P = 3: CL, V1, ka) and two-compartment (P = 5: CL, V1, Q2, V2, ka). K = 11 sampling times to 24 h; N profiles
in {64, 1024, 4096}, each with its own parameters and data; 2 steps (the cost per profile is constant, so the ratios do not
depend on the number of steps; A is timed at N = 64 and 1024 only).

Arms (all single thread, release build, f64):
- A: the existing code path, one profile at a time (`evaluate_concentrations_and_jacobians`, `compute_natural_gradient`).
- B: a standalone scalar kernel for these structures with the same RK4 schedule, the same finite-difference widths and the
  same arithmetic per profile, only the states that matter, no allocation in the loop, and a Cholesky solve. The gain from A to B is
  specialisation of an implementation, not a tensor effect; B is the baseline for the formulation.
- B2: a profile-wise kernel that exploits the 2P + 1 independent integrations of one profile (the nominal and the 2P perturbed
  parameter sets) as the lanes of one integration (padded to 8 or 12 lanes). This is the same work in the same order for one
  profile, no tensor over profiles, and it answers whether any gain of C is only the independence of the integrations.
  The baseline for the formulation is the faster of B and B2 at each size.
- C: B with profiles in the inner dimension (structure of arrays; lane groups of 4 and 8; one step schedule shared by the group),
  the same arithmetic order per profile as B.
- D (labelled as an algorithm effect, not a competitor): closed-form concentrations and analytic sensitivities for the same
  models, to show how much a better algorithm is worth next to the layout.

Agreement before timing: the step of C equals that of B to a relative 1e-12 for every profile (same arithmetic); the step of B
agrees with that of A to a relative 1e-6 (A inverts by Gauss-Jordan with a ridge; B uses Cholesky).

Decision (fixed now): if C is less than 1.5 times as fast as the better of B and B2 at N = 1024 and 4096 on the quiet VM (95% interval on the ratio of
medians of at least 20 repetitions excludes 1.5, or the point estimate is below it) for both structures, the FIM, morphometry and
outlier modules are dropped from the search and the manuscript states in one sentence that a lane-batched kernel was not faster.
If C is at least 1.5 times as fast, a masked-convergence batched fit (finished profiles masked out, line search per lane) is
designed as E2b with a comparison of full fits including the cost of divergence, and the claim stays "for this kernel and these
structures"; threads (rayon across profiles) are then added as the competing baseline, because a threaded loop is the realistic
alternative.

Not tested, with reasons: the outlier screens are cohort reductions with no profile-wise counterpart (the cohort statistic
needs all profiles in any implementation); the morphometry linear algebra differs from a library routine, not from a loop; the
elastic-warping dynamic programme is sequential.

## E3 Gradients through the batch (capability and effort)

Question: does writing the operators as tensor operations in an automatic-differentiation framework give the derivatives of the
estimands, and what does it cost to write and to run, compared with the hand-derived Jacobians of `opnca-ml::differentiable`?

Operators: linear-up/log-down AUClast, Cmax, and lambda_z with the suffix selected by the forward pass held fixed
(`differentiable::terminal`). Float64 PyTorch implementation `scripts/tensor_win/tnca.py` with masks, checked against the
independent numpy reference of `scripts/ml_data_form/src/mldf/reference.py` for values.

(a) Correctness. Gradients of AUClast, Cmax, lambda_z with respect to concentrations and sampling times from autograd,
from the Rust analytic code (through a small example binary that reads binary f64), and by central differences, on 2,000
random profiles away from selection boundaries (concentration ties, the log-down switch, the Cmax tie): maximum relative
difference between autograd and the analytic code below 1e-6; where they differ the cause is reported.

(b) Effort. Lines of code (non-blank, non-comment) of the autograd implementation and of the hand-derived implementation for
the same quantities.

(c) Cost. Population design optimisation: S = 1000 subjects with their own parameters, one shared sampling-time vector of K
points, the loss of `evaluate_design_loss_and_gradient` summed over subjects, 30 Adam iterations. Arms: batched autograd
(PyTorch CPU), the per-subject analytic loop in Rust, and central finite differences (reported as an algorithm effect). Time
per iteration, single thread, quiet VM.

Decision: this experiment supports a statement about capability and effort, never speed. If autograd needs per-operator special
cases beyond the hand derivation (for the log-down switch, masks, or the frozen suffix) or disagrees with the analytic
derivatives by more than 1e-6 away from the boundaries, that is reported as the finding.

## E4 Trial simulation on an accelerator (trial on the author's RTX 4070 SUPER)

Question: for bioequivalence power and type I error by simulation, does the data-parallel formulation reach an accelerator
cheaply, and does the accelerator beat the best CPU implementation?

Task: two-period crossover, one-compartment oral model with between-subject, between-occasion and residual variability, 24
subjects per trial, K = 11 times, T trials in {1e4, 1e5, 1e6}, AUClast and Cmax, the geometric mean ratio, the 90% interval
and the TOST decision. All random numbers are generated once (numpy, fixed seed) and written as binary f64, so every arm
consumes the same draws; their generation is timed separately and not included.

Arms: scalar Rust, one thread; scalar Rust, all cores (rayon); numpy vectorised on the CPU; PyTorch eager, CPU and GPU;
PyTorch with `torch.compile`, GPU; a hand-written one-thread-per-profile CUDA kernel (Numba or CuPy RawKernel), GPU. Each in
f64 and f32 where the arm allows it. Lines of code are reported for each.

Agreement before timing: the pass/fail decisions are identical and the geometric mean ratios agree to 1e-12 (f64 arms); f32
arms are compared with f64 (agreement of decisions in at least 99.99% of trials, relative GMR difference reported).

Reading: time per million trials, median of at least 5 repetitions, machine state (other CPU and GPU load) recorded. The card is
a consumer GPU with f64 at about 1/64 of its f32 rate, and the machine is not quiet, so the result is a labelled trial. Decision
(fixed now): the best GPU arm must be at least 3 times as fast as the best all-cores CPU arm *on the same machine* to be reported
as a benefit; a win only in f32 supports a statement about portability and precision, not the f64 engine; anything less is
reported as null. A cloud accelerator with proper f64 remains an open item (GPU quota in the project is 0).

## Interpretation (fixed now)

If every experiment is null, the manuscript reports them together, once, as results (the claims in the repositories having been
corrected under E1), next to the equivalence results, and makes no claim that the tensor formulation is faster or more
accurate. A positive result is reported with its conditions (which kernel, which hardware, which baseline) and nothing wider.

## Outcome (2026-10-21; the search is closed)

- E1: the claims in the repositories were corrected (opnca#65). The simulation "speedup" was input-object construction; the tensor crossover
  projection is slower than the profile loop; two ratios are algorithm effects.
- E2: lanes with profiles in the inner dimension were 1.15 times (one-compartment) and 1.45 times (two-compartment) as fast as the better
  profile-wise kernel on the default build, below the 1.5 threshold; FIM, morphometry and outlier modules were dropped from the search.
- E3: autograd reproduces the hand-derived derivatives (about 1e-9) in far fewer lines, but is wrong near ties of consecutive concentrations
  without the special case the hand-derived code has, and a lean scalar loop was 2.3 times faster than batched autograd. The cost arm was
  first timed once on a machine that was not dedicated to the benchmark; it was repeated on a c3-standard-4 VM on 2026-10-22 (see
  Deviations), which supersedes the first timing: 4.0 and 2.2 times at 1,000 and 10,000 subjects.
- E4: on a consumer GPU the tensor-operation route was 1.7 to 2.2 times as fast as the all-core CPU in float64 (below the 3-times rule), 19
  times in float32 when compiled; a hand-written kernel was 4.9 times (float64) and 68 times (float32). No benefit of the formulation as such.
- The manuscript reports these once, as results, and makes no claim that the formulation is faster or more accurate.

## Deviations

- 2026-10-21, before E2 was run: arm B2 added (profile-wise lanes over the Jacobian perturbations); N = 16384 replaced by 4096 and 5 steps
  by 2 for run time (an estimate of 30 s per iteration at the old size); the build is run twice, the default target (decides) and
  `-C target-cpu=native` (reported).
- 2026-10-21, before E2 was run: the E2 kernel was changed from a closed-form prediction and Jacobian to the RK4 integration with
  finite-difference Jacobian that the existing code performs (the closed form is arm D); arm B was defined as a specialised scalar
  kernel so that specialisation is not credited to the layout.
- 2026-10-21, E3 (after a first development run of its cost arm; correctness was run in the same pass): batched autograd was 1.3 times
  (S = 1,000) and 2.4 times (S = 10,000) faster per iteration than the library's per-subject loop
  (`evaluate_composite_design_loss_and_gradient`). That loop also computes the parameter sensitivities and allocates per subject, which
  the loss does not need, so a lean scalar Rust loop that computes only the loss and its gradient with respect to the times (arm
  `design-lean`, same results to 1e-15) was added and is the baseline for the formulation; the library loop is reported as it
  stands. The effort comparison counts the functions named in `e3_gradients.py`; the hand-derived terminal function also covers
  AUC_inf and t1/2, so the line counts are not like for like and are reported with that note.
- 2026-10-21, before E4 was run: the hand-written GPU kernel is a CuPy RawKernel (CUDA C, NVRTC) rather than Numba; one set of 100,000
  trials of draws is generated and trials beyond that reuse them cyclically (so T = 1e6 is ten passes over the same draws; timing is
  unaffected, and the agreement and power numbers use the first 100,000); the torch CPU arm is run with 1 and with 20 threads; the GPU
  chunk is 50,000 trials; the trial has 24 subjects, 12 times (the first at 0), proportional residual error and a relative bioavailability
  of 1 (reference and test equal); random draws and host-to-device transfer are excluded from the timed region, the transfer is reported
  separately; 5 repetitions at every size; the machine is the author's Windows PC (i9-10850K, 20 threads, RTX 4070 SUPER) through WSL
  Ubuntu with torch 2.7.1+cu126.
- 2026-10-21, E4 as run: a first complete run (archived as `e4_gpu_trial_run1_no_f32_cpu.json`) lacked a float32 CPU baseline, so float32 GPU
  numbers could not be attributed to the hardware rather than the precision; scalar Rust (1 thread and all threads) and PyTorch CPU
  float32 arms were added and the whole run repeated (`e4_gpu_trial.json`, the one reported). The PC was not idle: the load average
  was 3.4 to 4.4 at the start of the repeat and 2.2 to 4.2 during the first (browser and background tasks of the owner); the two runs agree
  within 7% for the arms compared. Rust uses ln/exp from the platform libm in both precisions; PyTorch GPU uses its own CUDA math.
- 2026-10-22, after the search was closed: the E3 script was run again, unchanged, on a throwaway c3-standard-4 VM
  (`scripts/cloud_e3_cost.sh`; opnca f4d3cfc, torch 2.14.1+cpu, one thread, us-east1-b) so that the cost arm no longer rests on one timing on a
  machine that was not dedicated to it. Correctness and agreement are unchanged (gradients agree to 4e-15 or better). The lean scalar loop was 4.0 times
  (1,000 subjects) and 2.2 times (10,000) as fast as batched autograd, against 4.2 and 2.35 in the first timing; the library's per-subject loop
  was 5.1 and 5.0 times slower than the lean loop. The direction and the decision are the same. The VM result is
  `OUTPUTS/tensor_win/e3_gradients_vm.json` (with `e3_vm_machine.txt`, `e3_vm_run.log`); the first file is kept as the first record.
