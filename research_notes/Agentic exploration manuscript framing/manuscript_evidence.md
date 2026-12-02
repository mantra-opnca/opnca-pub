# Manuscript evidence and rewrite constraints

Research date: 21 October 2026. Publication snapshot at final check: `0c10265870b1dd5c4a175c725de4fb805d65df44`; local files can change concurrently, so all status statements refer to this inspection. Scope: manuscript, local evidence, journal constraints, and proposed architecture. No manuscript or benchmark artifacts were edited. The root `/Users/jprybylski/opnca/AGENTS.md` was read. It requires matched same-language comparisons, separation of algorithmic reuse from execution effects, independent scientific implementations, explicit estimand/status distinctions, and avoidance of unqualified speed/novelty claims. Those requirements are compatible with the proposed framing.

## What target and constraints should the reframing preserve?

### Takeaway

Keep The AAPS Journal, Original Research Paper, and use 5,000 words and 10 combined figures/tables as project design caps. The official wording describes these as a recommendation and a suggested display maximum; the abstract and reference limits are explicit maxima.

### Cited Findings

- The target and article type are recorded in [publication README](/Users/jprybylski/opnca/publication/README.md:79) and [manuscript source](/Users/jprybylski/opnca/publication/manuscript.qmd:30).
- Official instructions, checked on 21 October 2026: Original Research Paper; recommended 5,000 words; suggested maximum 10 combined tables/figures; maximum 100 references; abstract at most 250 words, one paragraph without subheadings, equations, tables, references, or graphics; at most five keywords. Main sections remain Introduction, Materials and Methods, Results, Discussion, Conclusion, with a 3–4 sentence conclusion. [Official instructions](https://link.springer.com/journal/12248/submission-guidelines).
- Pharmaceutical relevance is available through the journal's explicit pharmacokinetics, pharmacodynamics, and pharmacometrics scope. [AAPS journal page](https://www.aaps.org/education-and-research/journals/the-aaps-journal).
- Current active section sources contain four figure captions and two table captions: exposure, terminal selection, agreement, sampling schedules; five-participant example and schedule timing. Stale README comments refer to larger historic counts and must not be used to count the current paper. [Methods](/Users/jprybylski/opnca/publication/sections/02_materials_and_methods.qmd), [Results](/Users/jprybylski/opnca/publication/sections/03_results.qmd).
- An approximate source count, stripping comments, executable blocks, and display equations and replacing dynamic values with one token, gives Introduction 539, Methods 2,694, Results 1,156, Discussion 819, Conclusion 101, total 5,309. This is a working estimate, not a rendered Word count; it retains some captions/markup and excludes the abstract. The required compression is chiefly in the mathematical worked example. [Section sources](/Users/jprybylski/opnca/publication/sections).
- Existing style guidance favors impersonal, calibrated prose, no authorial “we,” concessions, explicit limitations, and short scope statements. Two old content rules, “framework versus tool” and avoiding development history, are intentionally superseded by the user's proposed case-study framing, while stylistic rules remain useful. [Writing style](/Users/jprybylski/opnca/publication/WRITING_STYLE.md).

### Inferences

- An empirical NCA investigation with an agentic-development interpretation is a plausible continuation of the existing research article. A generalized essay celebrating AI or productivity would weaken journal fit because the strongest data concern NCA, not AI productivity.
- A title should retain “noncompartmental analysis” for discoverability even if a literary allusion leads. “Fanciful” can signal curiosity, but could also suggest that rigor or clinical relevance is optional; a restrained subtitle or cover-letter explanation should make the scientific case concrete.
- Treat word/display allowances conservatively, rather than using their recommended status to expand scope. Plan 4,450 core-text words + 240 abstract + 310 legends/short table notes = 5,000 total as a deliberately stricter working budget. The journal wording does not resolve all counting conventions.

### Gaps

- The accessible Springer instructions contain visibly legacy administrative language (including old editor/submission-format details). Numeric article constraints agree with the local recorded instructions, and the current AAPS page links to this same page. Do not carry over stale administrative statements into a submission plan.
- A final word count must come from the fully rendered current manuscript after substitutions and captions; no render was needed for this proposal.

## Which proposed claims are supported, and which need a narrower statement or new evidence?

### Takeaway

The evidence strongly supports a mathematically faithful reformulation, close empirical agreement under matched policies, and no compelling execution advantage in the examined workloads. It supports a useful implementation and a bounded search for value; it does not establish an exhaustive absence of niches, global superiority, or measured savings in human effort.

### Cited Findings

| Proposed claim | Evidence and boundary | Defensible wording |
|---|---|---|
| Accurate and equivalent | The tensor formulas rearrange conventional exposure and terminal calculations under specified masks/policies. Empirical checks include closed-form profiles, independent profile-wise implementation, PKNCA and NonCompart. The manuscript explicitly warns that agreement with packages means policy agreement, not necessarily objective accuracy. | “The reformulation preserved the specified conventional calculations; the implementation agreed with analytical results and external comparators when conventions were matched.” |
| No beneficial niche | Existing performance studies find no material tensor gain; tests span finite generated workloads, three processors, two public datasets, and selected extensions. E4 accelerator evaluation is only a protocol in inspected files. | “No compelling practical advantage attributable to tensor execution was identified in the workloads examined.” |
| Rare computational benefit | At 12 samples, mathematical-reuse speed ratio is 0.96 and tensor-execution ratio 1.09; at 1,536 samples, reuse is 9.4 but execution 0.75 on the primary machine (0.69–0.75 over three processors). Long-profile reuse is shared by a profile-wise rolling algorithm. | “Reverse accumulation reduced terminal-candidate work, with substantial timing benefits at unusually long profiles; this benefit did not depend on tensors.” |
| Fast and convenient tool | The R interface computes all reduced schedules in one call. Per-profile interface calls were about 31 times slower for Theoph, while tensor and profile-wise engines in the same call performed similarly. | “A batch interface avoided repeated interface overhead.” Do not call this a tensor speedup. |
| Incremental-update niche | Associative summaries support logarithmic point corrections, but the saving at 16 samples was 0.3 microseconds/update. | “An incremental-update capability was obtained, with small absolute savings at conventional profile lengths.” |
| Auditable | Explicit masks, policies, quality/provenance, separately implemented reference engine, stored external fixtures, test-oracle catalog, and reproducible benchmark scripts exist. The current validation report has 94 passing tests, 62 cataloged as covering reported calculations. | “The implementation exposes policy and provenance and provides reproducible validation artifacts.” Do not equate auditability with formal regulatory qualification. |
| Many functions/future hooks | The root project guide inventories exposure, terminal selection, steady-state/urine, censoring/imputation, associative summaries, BE/outliers, morphometry/design, regulatory PK extensions, CLI/R interfaces, tensor export. This is an implementation inventory, not equal evidence for every feature. | Group implemented core, implemented exploratory extensions, and proposed work; attach validation status to each. |
| Low human investment | AI-use subsection states models assisted coding, mathematics, text and displays under human direction/review, and tests also used model assistance. No person-hours, subscription/API/cloud spend, intervention counts, or manual-control project are reported. | “The author experienced the incremental effort as low” if that is an author-reported observation; quantified savings require records. |

Sources for table: [Methods](/Users/jprybylski/opnca/publication/sections/02_materials_and_methods.qmd), [Results](/Users/jprybylski/opnca/publication/sections/03_results.qmd), [Discussion](/Users/jprybylski/opnca/publication/sections/04_discussion.qmd), [single-source manuscript facts](/Users/jprybylski/opnca/publication/OUTPUTS/facts.csv), [root project instructions/capabilities](/Users/jprybylski/opnca/AGENTS.md), [validation README](/Users/jprybylski/opnca/publication/OUTPUTS/validation/README.md).

- The existing prior-art audit already recommends “specialization and synthesis of established ideas” and warns against claiming invention of array programming, scans, online moments, automated terminal selection, or matrix NCA. Its strongest candidate is NCA-specific policy-preserving factorization of suffix evaluation. That audit is a bounded search, not proof of priority. [Prior-art audit](/Users/jprybylski/opnca/publication/prior-art/opnca_prior_art_audit_2026-08-28.md).
- The newer exploration protocol explicitly separates a tensor benefit from better algorithms, language/runtime, additional threads, a more specialized kernel, and padding overhead. It fixes finite E2–E4 hypotheses and thresholds and logs deviations. [Tensor-benefit protocol](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md).
- E2: profiles-in-lanes C8 gives 1.146–1.151 times speed versus the best profile-wise baseline in the one-compartment model and 1.452 in two compartments at N=1,024/4,096 in default builds. Both miss its 1.5 threshold. Native two-compartment builds reverse the advantage, ratio about 0.670. An apparent 4.4–4.5-fold benefit versus scalar B shrinks once profile-wise perturbation lanes B2 are allowed. This is a particularly clear example of a promising benefit disappearing under a stronger control. [E2 ratios](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win/e2_fim_kernel_ratios.csv), [raw record](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win/raw-fim), [protocol](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md).
- E3: on 2,000 ordinary profiles, autograd versus analytic AUC concentration gradients differ by about 2.0e-9 relative, terminal gradients by about 5.8e-16. Near log-down ties the derivative discrepancy becomes large. The autograd route uses fewer counted lines, but the manually derived functions cover additional quantities and raw line counts are explicitly not matched effort. A lean same-work Rust baseline is about 4.19 times faster at 1,000 subjects and 2.35 times faster at 10,000; the first apparently favorable comparison used a library baseline doing extra work. [E3 results](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win/e3_gradients.json), [logged deviation](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md).
- E2 was untracked at the start of the coordinator's work but was committed concurrently during this review: local `git log` records commit `0c10265` on 21 October 2026 and `git ls-files` includes the CSVs, raw records, and analysis. No such files were changed by this researcher. This is fresh research evidence not yet integrated into the manuscript. E3 appears at `f9b6c0d`. These are provenance observations, not a new audit of every computation. [E2 files](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win), [E3 script](/Users/jprybylski/opnca/publication/scripts/tensor_win/e3_gradients.py).
- E4 is specified as a trial on the author's consumer GPU with CPU/threaded/GPU/precision baselines and a threefold acceptance threshold. No E4 result file was present in the inspected `scripts/tensor_win` or `OUTPUTS/tensor_win` tree. Thus “planned; no result located” is accurate; whether it was conducted elsewhere is unknown. [Protocol](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md).

### Inferences

- The intellectually useful narrative is the sequence of hypotheses and controls: plausible tensor formulation; conventional equivalence; apparently favorable comparisons; stronger baselines that attribute gains to reuse, interface calls, specialization, or padding; retained tool and specific residual capabilities. Agentic assistance is the mechanism enabling exploration as reported, not an independently estimated causal treatment.
- “Definitively no useful niche” exceeds finite experiments. “The search did not identify a practical niche within its tested scope” is both candid and stronger scientifically.
- “Cost-neutral” also overgeneralizes current findings: some tensor paths are slower, and the rare large speed ratio comes from the algorithm. The existing conclusion should be tightened accordingly.
- Novelty of backwards suffix statistics deserves the parallel specialist audit; existing local audit alone cannot establish absence of prior implementation.

### Gaps

- No measured AI productivity, human effort, cost, debugging burden, code-review duration, or manual-project control was found. Calendar span, commits, code volume, model-generated test counts, and shorter code are not substitutes.
- Independent replication remains limited: the separately implemented reference engine comes from the same group and AI-assisted tests can share assumptions with AI-assisted implementation. External tools and analytic oracles reduce but do not eliminate this concern.
- The software feature inventory requires a claim-to-test/status crosswalk before the revised manuscript can describe the whole breadth as validated.
- Observed timings do not prove reduced disappointment, lowered psychological commitment, general efficiency, or that a manual investigation would have pursued the idea longer. These can only be framed as reflective interpretation/counterfactual uncertainty.

## How can the manuscript be restructured within the same limits?

### Takeaway

Retain the empirical research format, shorten mathematical exposition, and make the search for a practical advantage the organizing question. Add a small, auditable development record and interpret it as a single case, while keeping NCA equivalence and fair performance comparisons central.

### Cited Findings

The current manuscript devotes roughly half its prose to Methods, including multiple matrices and an extended arithmetic example, while the final AI-use paragraph is the only explicit workflow account. Its four main result figures already provide correctness, algorithm-versus-execution attribution, and a convenience example. These give a reusable evidence core; the proposed reallocation below is an editorial plan grounded in [current Methods](/Users/jprybylski/opnca/publication/sections/02_materials_and_methods.qmd), [Results](/Users/jprybylski/opnca/publication/sections/03_results.qmd), [Discussion](/Users/jprybylski/opnca/publication/sections/04_discussion.qmd), and [new exploration protocol](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md).

### Inferences

#### Exact proposed working budget

| Component | Words | Content |
|---|---:|---|
| Abstract | 240 | Curiosity-driven question, agentic assistance, controls, bounded negative result, reusable outputs; no productivity claim without data |
| Introduction | 550 | NCA maturity, plausible tensor promise, lower-cost exploration motivation as a question, case-specific hypotheses |
| Materials and Methods | 1,450 | 450 formalism and reverse suffix statistics; 500 validation/fair comparisons; 300 bounded extension search; 200 workflow/effort ascertainment and software availability |
| Results | 1,200 | 250 equivalence/agreement; 450 core attribution; 300 extension-search outcomes; 200 resource/workflow and retained artifacts, only if supported |
| Discussion | 1,150 | 400 interpretation of no compelling niche; 300 agentic exploration case; 250 software value and generalizability; 200 limitations/cost counterfactual |
| Conclusion | 100 | 3–4 sentences: feasible equivalent formulation, bounded absence of practical benefit, useful artifacts, cautious lesson for exploration |
| Legends and brief table notes | 310 | Tight shared definitions, full technical details in supplements |
| Total | 5,000 | Conservative plan including abstract/legends; core text 4,450 |

#### Proposed displays: four figures and three tables (seven items; three slots spare)

1. **Figure 1: Formulation and research workflow.** One compact operator sketch retaining actual time, concentration, masks, outputs; one panel showing question, candidate benefit, matched control, decision. It should communicate scientific workflow, not an exhaustive chronology of chats.
2. **Figure 2: Agreement.** Adapt the current agreement figure, distinguishing aligned conventions from policy-dependent discrepancies. Keep full test catalog and individual fixtures in the supplement.
3. **Figure 3: What made computation faster?** Combine selected terminal/exposure panels; highlight mathematical reuse versus tensor execution with practical-length and long-profile regions. This replaces two existing figures rather than adding another.
4. **Figure 4: Bounded search beyond routine NCA.** A small set of comparable effect estimates for the available ML, FIM, and differentiability experiments, labeled by mechanism and baseline. Do not combine incompatible outcomes into an overall effect. E4 should appear only if completed and checked; otherwise its planned status belongs in a table/supplement.
5. **Table I: Search decisions and scope.** Question, proposed mechanism, matched baseline, finding, retained value, status. This is the narrative spine; fresh E2/E3 findings should remain exploratory and deviations explicit.
6. **Table II: Development and review record.** Dates/models/tasks, human decisions, independent checks, available effort/cost measures, missing measures. If objective records are too thin, replace the table with a short Methods paragraph and do not infer a productivity estimate.
7. **Table III: Software outputs and evidential status.** Validated conventional core; implemented exploratory tools; interfaces/provenance; future hooks. Restrict to a few grouped rows, not a feature catalog.

Move the five-participant arithmetic table and detailed matrix walk-through into Supplement 1. Move full sampling-schedule figure and timing table into Supplement 2, retaining one or two concrete numbers in Results. Preserve validation catalog as Supplement 3. Add development/cost provenance as Supplement 4 only if it materially supports the new thesis. Keep reference count comfortably below 100 rather than using all available space.

#### Rewrite actions by existing file

- `manuscript.qmd`: new title/abstract/keywords; change question from tensor feasibility alone to feasibility, practical niche, and outputs of an agent-assisted investigation. Do not claim causal efficiency.
- `01_introduction.qmd`: compress duplicated AUC walkthrough; introduce speculative motivation and domain-specific stakes; keep NCA in the first paragraph.
- `02_materials_and_methods.qmd`: replace stepwise matrices with two core equations and supplement cross-reference; retain suffix statistic derivation, policy controls, matched comparisons, and external validation; add retrospective workflow-data method and prespecification/deviation status.
- `03_results.qmd`: begin with what was implemented/verified, then core comparison, then finite search for niches and the artifacts retained. Report outcomes; reflection belongs in Discussion.
- `04_discussion.qmd`: distinguish valid abstraction from useful optimization, discuss why stronger controls weakened apparent gains, then what this single case says about exploring ideas with agents. State uncertainty of manual counterfactual and opportunity costs.
- `05_conclusion.qmd`: replace broad cost-neutrality with bounded results and artifact value.
- `WRITING_STYLE.md`: during a later authorized rewrite, revise only the two scope rules that forbid tool focus/development narrative; preserve prose voice. This proposal itself does not change the file.

#### Minimum new evidence before writing the stronger version

1. A factual chronology of the initial hypothesis, baseline revisions, failed extensions, and decisions, linked to commits/protocols. Label reconstructed dates and avoid retroactive preregistration claims.
2. An effort ledger separating human active time, unattended compute, API/subscription/cloud cost, review/debugging, and manuscript work. Record unknowns. No need to manufacture a manual comparison.
3. A capability-to-evidence crosswalk and exact version/archive identifiers for the software artifact.
4. A clear stop boundary: which plausible niches were tested, which were abandoned with reasons, and which remain open. E4 status must be resolved or explicitly left planned.
5. Verification of the particular reverse-statistic novelty claim, with algorithms/source versions searched rather than a generic novelty assertion.

### Gaps

- Without new effort records, the full title “Agentic coding as a means of fanciful exploration” is an interpretive case-study proposition, not the primary result of a tested productivity hypothesis. The paper can still use it if the abstract and conclusion make that distinction clear.
- The proposed seven displays are a design budget, not generated artifacts. Which extensions merit a main-text figure depends on final evidence review and completion status; no further experiments are implied by this sketch.


### Addendum responding to the author's steering: governance as a co-primary contribution

The user subsequently emphasized that the principles binding agentic work, the rigor of the evidence, and acceptance criteria are at least as interesting as the negative result. This improves the framing: the second contribution can be an examinable method of directing and constraining agentic research, without requiring an unmeasured productivity claim. The paper can ask both **what the tensor exploration found** and **how its governing rules prevented plausible-looking outputs from becoming unsupported claims**. This is an editorial inference, not evidence that the governance framework has been comparatively validated.

#### Cited governance record

| Principle | Concrete rule/artifact | Observable consequence or present evidence | Chronology qualification |
|---|---|---|---|
| Define the scientific estimand before optimizing | Actual times, mask taxonomy, explicit BLQ/missing-data policy, observed-only versus model-assisted outputs; fixed policy contracts | Comparator discrepancies are explained by AUMC convention, BLQ handling, or terminal-window policy instead of being hidden as numerical noise | Current specification and outputs establish the rule and cases; earlier adoption dates require history reconstruction |
| Require independently implemented checks | Tensor/reference engines must not share scientific algorithms; analytical oracles and external fixtures complement differential tests | Matched conventional outputs plus 94 passing validation tests and oracle catalog | Current architecture requirement; tests and implementations share authors/AI assistance, so independence is algorithmic, not organizational |
| Separate proposed mechanism from confounds | Same language/compiler/flags/threads/f64/policies; refit and rolling reference modes; PKNCA scientific comparator, not speed baseline | 9.4-fold long-profile reuse benefit survives, tensor-execution claim does not; batch-interface gain attributed to interface calls | Existing main benchmark design documents control structure; do not claim the full principle set was preregistered at project inception |
| State hypotheses and meaningful thresholds | ML 5% equivalence margin, 10% smallest meaningful improvement, matched architectures/information, identical tuning budget | Context benefit is interpreted as information; tensor form cannot claim accuracy merely from extra period data | ML protocol says finalized before full run after a pilot; this is pilot-informed, not wholly pre-data |
| Gate expensive exploration | ML pilot stops/reframes below 5% oracle headroom or when P1 is within about 5% of oracle floor; minimum 20 replicates if continued | Pilot reports 8.8%/8.9% headroom at chosen scenario and about16% distance from oracle floor, allowing full run | Recorded pilot gate applied; original timestamped gate version should be checked before claiming it preceded pilot |
| Add stronger baselines when initial comparison is unfair | E2 adds B2 profile-wise perturbation lanes before run; E3 adds lean same-work scalar loop after initial cost look; ML adds pre-padded records after initial efficiency run | E2 default benefit falls from about4.5x against scalar B to1.15x/1.45x against best profile-wise; E3 apparent autograd lead becomes slower than lean loop | Precisely distinguish pre-run changes (E2) from disclosed post-look controls (E3, ML) |
| Accept useful nulls and stop a branch | E2 requires >=1.5x at N1,024 and4,096 for both structures to justify full-fit follow-up; E4 proposes >=3x vs all-core CPU | E2 misses threshold and does not justify E2b under its protocol; E4 outcome unlocated | Thresholds are local prospectively recorded rules, not externally registered trials or universal practical standards |
| Keep unsuccessful research out of production defaults | Experimental neural variants and alternative tensor backends isolated in `opnca-ml-research`, feature gated; default production module has no external ML framework dependency | Architecture preserves exploratory code without making it a production requirement | Current project guide documents isolation; verify exact evolution if narrating why/when each separation occurred |
| Preserve evidence for audit and correction | Raw runs, processor/repeat details, test-oracle catalog, facts generated from sources, protocol deviations, claims audit E1 | Ratios can be traced to raw measurements; corrected claim attribution is documented | E1 is an explicit later audit and correction, not evidence no overclaim ever occurred |

Sources: [agent instructions](/Users/jprybylski/opnca/AGENTS.md), [authoritative scientific specification](/Users/jprybylski/opnca/docs/opnca_tensor_native_specification.md), [ML protocol including pilot and deviations](/Users/jprybylski/opnca/publication/scripts/ml_data_form/PROTOCOL.md), [tensor-benefit protocol and deviations](/Users/jprybylski/opnca/publication/scripts/tensor_win/PROTOCOL.md), [validation provenance](/Users/jprybylski/opnca/publication/OUTPUTS/validation/README.md), [E2 results](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win/e2_fim_kernel_ratios.csv), [E3 results](/Users/jprybylski/opnca/publication/OUTPUTS/tensor_win/e3_gradients.json).

#### Revision to the proposed architecture, without changing the total budget

Keep the 5,000-word plan, but redistribute Methods'1,450 words to: formulation350; validation/fairness400; governance/decision rules450; extension protocol250. Redistribute Results'1,200 to: conventional validity250; benchmark outcomes350; cases where a control changed the conclusion400; retained software200. Discussion'1,150 then covers NCA interpretation300; governance lessons450; artifact/future value200; limitations200. This makes acceptance criteria central rather than expanding the AI-use disclosure. A factual role/model statement remains in Methods, while a time/cost ledger becomes optional supplementary context.

Replace proposed Table II (“Development and review record”) with **“Rules, acceptance criteria, and decisions”**: rule; criterion; when established; evidence; resulting decision. Combine the software inventory and chronology into a short supplementary artifact inventory if space is tight. Figure1 should show the cycle **hypothesis → explicit contract → independent check → fair comparator → acceptance decision → revised claim or stopped branch**, annotated with actual examples. Figure4 should focus on the before/after-baseline E2/E3/ML cases, preserving their distinct units; it should not suggest a pooled efficiency effect.

The most persuasive illustrative cases are (1) mathematical reuse surviving while tensor execution fails to show value; (2) E2's apparent fourfold scalar-baseline advantage shrinking under a better profile-wise baseline and missing its continuation threshold; (3) E3's apparent library-baseline lead reversing under a lean same-work control; and (4) equality of information and model architecture as conditions for interpreting ML differences. Each demonstrates a rule changing the scientific conclusion, rather than merely describing good intentions.

#### Additional limits of the governance claim

- The evidence demonstrates that these rules were used in this project and identifies decisions they informed. It does not establish that they outperform other supervision methods or prevent all agent-generated errors.
- State criteria as project-specific operational choices, with rationale, not universal standards for valid science. A1.45x gain can be real but fail a1.5x continuation rule; report the estimate while explaining why the next branch was not justified.
- Separate initial constitutive rules, pilot-informed criteria, post-result corrections, and retrospective lessons with a provenance column. Do not describe the complete workflow as prospectively designed if it evolved.
- A later rewrite should use the author’s experience as evidence for feasibility of this governed exploration, while avoiding a manual productivity counterfactual. The governance contribution stands even if historical human-hour records are incomplete.
