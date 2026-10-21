# Protocol: tensor versus profile-wise form of the data for NCA prediction

Tracking issue: mantra-opnca/opnca-pub#3. Status: **FINAL for the full run** (pilot gate applied, see "Pilot"); committed before any full run. Any later change is logged under "Deviations".

## Question

Deep-NCA (Liu et al., CPT:PSP 2024) shows that a neural network can predict conventional NCA metrics from sparse concentration-time profiles. The question here is not whether that works but whether **the form of the data** matters to such a model: formal masked tensors with actual times (as exported by `opnca tensors`) or profile-wise records (a variable-length list of time-concentration pairs per profile, one profile at a time). No claim is made, or tested, that tensors as such improve accuracy.

Task: from a sparse, noisy, irregularly timed sample of a profile, predict AUClast, Cmax, and the terminal half-life of the **full noise-free profile** as computed by opnca (conventional estimand: linear-up/log-down, terminal window by adjusted R-squared with Tmax excluded, actual times).

## Hypotheses (fixed before any full run)

- **H-E (encoding).** With identical single-profile information, a model on the padded masked tensor and a model on profile-wise records have equivalent accuracy, within an equivalence margin of 5% of the relative error (TOST on the paired log ratio of the median absolute relative error). Any difference is efficiency.
- **H-S (structure).** A model that receives the subject x period tensor (the subject's other period as context) predicts a sparsely sampled profile's metrics more accurately than the same model on independent profiles; the benefit is reported as a function of the within-subject correlation (IOV/IIV ratio, ICC of log AUC). Superiority is judged against a smallest meaningful effect of a 10% reduction in the median absolute relative error.
- **H-J (join control).** A profile-wise pipeline that explicitly joins the subject's other profile reaches the same accuracy as the subject x period tensor (equivalence margin 5%). The expected result is parity: the tensor form then supplies the structure by construction, not extra information.
- **H-X (efficiency, descriptive).** Throughput of training and inference with collation and padding included, for tensors and for ragged records, and the code needed for masks and for the subject x period view in each form. No hypothesis test.

## Arms

All arms share the optimizer (Adam), loss (MSE on standardized log targets), early stopping rule (validation loss, patience 15, max 150 epochs), batch size 128, and tuning budget; parameter counts are matched within 5% (tested). Within each pair the information is identical (tested).

| Arm | Form of the data | Model |
|---|---|---|
| P1 | profile-wise: variable-length records (log(1+t), scaled concentration), padded per batch with a mask | set encoder: token MLP, masked mean and max pooling, head |
| T1b | tensor tokens: the same set encoder on the 11 nominal slots (slot embedding, concentration, mask, actual time), key-padding mask | same architecture as P1 (isolates the encoding) |
| T1 | tensor: [slot x (concentration, mask, actual time)] flattened | MLP (the natural model for the tensor; isolates the architecture from T1b) |
| T2 | tensor with the subject x period axis: [period x slot x channel] plus a context-present flag | shared slot-MLP per period, concatenated, head |
| T2b | the same subject x period tensor, tokens = nominal slots with a key-padding mask | same set encoder as P2 (matched architecture) |
| P2 | profile-wise plus explicit join of the subject's other profile | P1 encoder for each profile (shared), concatenated, head |

**Matched-architecture pairs carry the hypotheses** so that the form of the data is not confounded with the model class: H-E is judged on P1 versus T1b; H-S on T2b versus T1b (and P2 versus P1); H-J on T2b versus P2. The natural tensor models (T1, T2: MLP on the flattened tensor) are reported as secondary contrasts (form and architecture together; T1 versus T1b is the architecture effect).

Baselines (not trained): sparse-sample NCA (opnca on the observed samples only) and, for simulated data, an oracle MAP/empirical-Bayes fit of the true model with and without the other period (the latter gives the headroom of the context before any network is trained).

## Data

**Simulated.** Two-period crossover, one-compartment oral model with ka 1.5, ke 0.15, V 50 (dose 100), lognormal IIV 0.4, 0.4, 0.25; occasion-to-occasion variability (IOV) with SD equal to r times the IIV SD for each parameter, r in {0.25, 0.5, 1.0}. Eleven slots at the Theoph median times (0, 0.27, 0.54, 1.02, 2.02, 3.53, 5.02, 7.03, 9.03, 12.07, 24.2 h) with 3% lognormal jitter of the actual times after the first. Observations: multiplicative lognormal error SD 0.10; the pre-dose sample (concentration 0) is always observed; K in {3, 4, 6} of the 10 post-dose slots are observed, chosen at random per profile; each selected sample is missing with probability 0.05; samples below a quantification limit of 0.05 are BLQ and masked. Labels come from the **noise-free full profile at the actual (jittered) times of all slots** through `opnca calculate`. Training 1,500 subjects, validation 500, one fixed test set of 5,000 subjects shared by all arms, replicates and designs (common random numbers). Seeds are derived from a hash of (master seed, scenario, replicate, role) with roles data, init, batch, tune.

**Real.** Mavoglurant (validation/ml/public_datasets/mavoglurant; IV infusion): 120 subjects, 78 with two occasions (156 profiles of 11 to 15 samples), sparsified to random designs of K post-dose samples; grouped cross-validation by subject, repeated; labels from the full observed profiles through opnca. Small N: wide intervals, supporting evidence only, never the primary test.

## Endpoints and analysis

Primary (co-primary): median absolute relative error of AUClast and of Cmax on the test set. Secondary: half-life, signed bias, P90 error. Paired differences between arms over 20 replicates (shared splits, initialization, and batch order across arms); estimate, 95% t-interval, and win count; Holm correction across the three sparsity levels; results by IOV/IIV ratio. For H-E and H-J, TOST at the 5% margin; for H-S, the 10% smallest meaningful effect. Tables: A accuracy; B equivalence of information (tests below) and parameter counts; C efficiency. Speed never appears in the accuracy tables.

## Pilot gate

(1) Oracle headroom of the context: MAP with versus without the other period, for each IOV/IIV ratio and K; (2) K = 4, r = 0.5, three seeds of all arms with default hyperparameters (lr 3e-3, weight decay 1e-5, about 20,000 parameters). **Stop and report a null, or reframe, if** the oracle headroom of the context is below 5% on both estimands, or P1 is within about 5% of the oracle floor. Otherwise the number of replicates is sized from the pilot SD (minimum 20).

## Interpretation rules (fixed in advance)

- P1 ~ T1b and T2 ~ P2 (expected): the tensor form is an equivalent encoding, it exposes the subject x period structure by construction, and a profile-wise pipeline reaches the same accuracy with an explicit join; efficiency is reported as measured. No accuracy claim for tensors.
- T2 better than T1 (and P2 better than P1): the value of context, which depends on the within-subject correlation; it is information, not form.
- T2 better than P2 beyond the margin: investigate confounds first (capacity, tuning, information leakage, collation) before it is reported.
- T1b or T1 worse than P1: reported as is.
- Real-data results that disagree with the simulation are reported next to it with the sample size.

## Tests that must pass before the pilot

Labels from the CLI equal an independent numpy AUClast and Cmax; the `opnca tensors` export round-trips to the directly constructed arrays; padding, record order, and masked-entry invariance for every model; parameter-count parity; determinism by seed.

## Tuning and replication of the full run

Per scenario (K x r, nine scenarios) and arm: random search of 20 configurations (learning rate log-uniform 1e-3 to 1e-2; weight decay in {0, 1e-6, 1e-5, 1e-4}; parameter budget in {10,000, 20,000, 40,000}), the same 20 configurations for every arm, two tuning seeds (training data drawn under roles tune0 and tune1), the configuration with the lowest mean validation loss is fixed. Then 20 replicates (training data drawn per replicate; validation set and the 5,000-subject test set fixed; initialization and batch-order streams shared across arms). Sparse-sample NCA and the oracle floors are computed once per scenario.

## Pilot (applied before this version; K = 4, r = 0.5, 2,000 test subjects, 3 seeds)

Oracle (known model, 600 test subjects): median absolute relative error of AUClast 0.048 without and 0.044 with the other period, Cmax 0.053 and 0.048; headroom of the context 8.8% (AUClast) and 8.9% (Cmax) at K = 4, r = 0.5, 15 to 18% at r = 0.25, below 5% at r = 1.0 (ICC of log AUClast 0.94, 0.80, 0.48 for r = 0.25, 0.5, 1.0). Sparse-sample NCA errors are 0.29 (AUClast) and 0.11 (Cmax) at K = 4. Learners (mean of three seeds, AUClast / Cmax): P1 0.0555 / 0.0632, T1b 0.0585 / 0.0605, T1 0.0620 / 0.0679, T2 0.0677 / 0.0669, T2b 0.0553 / 0.0577, P2 0.0545 / 0.0594. Paired log ratios (mean, sd over seeds, AUClast): P1/T1b -0.054 (0.049); T2b/T1b -0.056 (0.028); T2b/P2 +0.016 (0.018). **Gate passed**: context headroom above 5% on both estimands at the pilot scenario, and P1 is about 16% above the oracle floor (not within 5%). The paired SDs of 0.02 to 0.05 support 20 replicates for the 5% margin.

## Secondary efficiency endpoints (declared before the full-run results are analyzed; exploratory)

After the pilot, where accuracy differed little between the matched forms but training length and time differed, efficiency is given its own secondary endpoints, on the matched-architecture pairs only (P1 versus T1b, P2 versus T2b), so that form is not confounded with the model class: (1) **epochs to the best validation loss** under early stopping (patience 15), from every replicate of the full run (paired over replicates and scenarios; not affected by machine load); (2) **wall-clock seconds per epoch and per training to early stopping** with each arm's tuned configuration, measured on a quiet machine in a separate run (`bench_throughput.py`, three repeats; the full run is not used for timing because nine scenarios share the machine); (3) the descriptive H-X measures. These are reported as exploratory, with the pipeline caveat in advance: collating ragged records per batch is a cost the tensor form pays once, because padding and masking are what the tensor form is, so a profile-wise pipeline that pre-pads and caches its batches would remove most of the difference. The accuracy conclusions are those of H-E, H-S, and H-J as stated above, whatever these endpoints show.

## Deviations

- Before the full run, after the pilot: the matched-architecture arm T2b was added because T2 (MLP) versus P2 (set encoder) confounds the form of the data with the model class; the hypotheses H-S and H-J are judged on matched-architecture pairs as stated above; the maximum epochs were raised from 80 to 150 and the patience from 10 to 15 (P2 had not converged at 80 epochs).
- After the pilot, before the full-run results were analyzed: secondary efficiency endpoints added (section above); timing of training to early stopping is measured in a separate quiet-machine run, not in the full run.
- After the first efficiency run (committed at 8e7d761), before it was repeated: an exploratory control tests the claim that the construction-cost difference is about when padding is paid, not about records versus tensors. Arms **P1p** and **P2p** are P1 and P2 with the records padded once to the global maximum length (a tensor with a record-position axis) and indexed per batch; they have the identical model, data, batch order, and initialization as P1 and P2, so their models and epochs must equal those of P1 and P2 and only the pipeline cost differs (checked). Training to early stopping is repeated five times (not three) with the tuned configurations. Prediction (stated in advance): P1p and P2p have construction cost like the tensors and a step cost like P1 and P2, hence an end-to-end cost below T1b and T2b at large batch sizes.

## Addendum: multi-occasion extension (inter-occasion variability), declared before it was run

Motivation. The first full run showed that context from a second occasion helps only when the within-subject correlation is high, and that a profile-wise join obtains the same benefit as the tensor's period axis. The tensor form handles any number of occasions with the same construction (a period axis with masks), so the question is how the benefit grows with the number of occasions and how it depends on the IOV/IIV ratio. An oracle exploration on 400 simulated subjects per cell (known model, joint MAP over all occasions, K = 4) gave a reduction of the median absolute relative error of AUClast from the other occasions of 34% to 57% at IOV/IIV 0 (2 to 4 occasions), 25% to 39% at 0.1, 13% to 21% at 0.25, 3% to 11% at 0.5, 0% to 5% at 1.0, and none at 2.0.

Hypotheses (fixed before the run). **H-O1:** at a fixed IOV/IIV ratio the benefit of context increases with the number of occasions P (2, 3, 4) and is largest at the lowest ratios; at IOV/IIV 1.0 it is small. **H-O2:** the tensor with the period axis (TJ) and the profile-wise join (PJ) are equivalent in accuracy (margin 5% on the paired log ratio). **H-O3 (descriptive efficiency):** the cost of assembling the context as a function of P, for the period axis and for the key lookup and padding of a join, on a quiet machine.

Design. K = 4 post-dose samples; P in {2, 3, 4}; IOV/IIV in {0.1, 0.25, 0.5, 1.0} (twelve scenarios); arms T1b (the profile alone), TJ (shared set encoder per period over the tensor tokens, masked mean over the other periods), PJ (shared record encoder per profile, the subject's other profiles found by an explicit key lookup, masked mean); parameter counts matched within 5%; 1,500 training subjects (so the number of profiles grows with P), 500 validation, 3,000 test subjects fixed per scenario; tuning, early stopping, and 20 replicates as in the main protocol (the same 20 configurations for every arm, two tuning seeds); oracle with and without context on the first 600 test subjects. Because the training set has more profiles at larger P, **contrasts are made within a scenario** (TJ/T1b, PJ/T1b, TJ/PJ), not across P.

Analysis. Paired ratios of the median absolute relative error (AUClast and Cmax) with 95% t-intervals over the 20 replicates; the fraction of the oracle's reduction captured; error reduction against P by IOV/IIV ratio. Interpretation in advance: TJ ~ PJ is expected; a benefit that grows with P at low ratios is information from the other occasions, available to any pipeline that assembles it; no accuracy claim is made for tensors per se. Limitations: simulated one-compartment data with a known variance structure.

