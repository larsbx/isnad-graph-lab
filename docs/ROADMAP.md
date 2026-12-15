# Roadmap

What is built, what is known to be wrong or weak, and what comes next, in
priority order. Each open item has the evidence that motivates it and an
acceptance criterion: what must be true for it to be closed.

The priority levels are:

- **P0**: a published number may be wrong;
- **P1**: an assumption the model rests on is untested;
- **P2**: coverage, presentation, infrastructure.

All figures are from `data/graph` as built at the head of the branch that
introduced this file.

## Done

| milestone | PR | what it delivers |
|---|---|---|
| Annotated isnad graph | #1 | narrators, transmissions, chains (recorded + inferred), invariants |
| Corpus and external editions | #2 | Arabic texts, translations, 7 aligned editions with modern gradings, transmission modes |
| Assessment and CI | #4 | structural verdicts, defects, defect lift vs expert graders, CI |
| Common-link statistics | #5 | CMH score and exact p for defect lift |
| Visualization | #6 | vendored math-vizops core, typed-graph export, Isnad Atlas page |
| Grade provenance | #3 | cross-recension and edition identity on every grading row |
| Time and place | #7 | the parts listed below |
| Formal foundations | #8 | Lean theorems on the classical rules, conformance against the graph, Quint/Apalache model of transmission, pinned toolchains, session hooks ([PROCESS](PROCESS.md)) |
| Chain and report assessment, formalized | — | `Assess.lean`: `assess_chains` and `report_assessment` with their theorems, checked on 2,408 chains and 1,566 reports. Writing it found 42 chains (13 verdicts, 8 report verdicts, all ḥasan → ḍaʿīf) scored as if an unranked narrator were absent; corrected, with a regression test |

The time-and-place milestone (#7) consists of:

- lifespan intervals and edge feasibility (`lifespan.py`);
- al-Thurayya geocoding (`geo.py`) and per-century flows (`history.py`);
- the Isnad Chronicle page, with its map context (`basemap.py`) and narrator
  lifelines (`lives.py`);
- the literature survey (`docs/secondary-literature.md`).

## P0: correctness of published numbers

### P0.1 Diagnose the "impossible" links

The [occurrence-level chronology audit](chronology-audit.md) reproduces this
population. The [follow-up](chronology-followup.md) found thirteen more route
splices in the al-Hilālī cohort, reducing it below the published threshold.

**Evidence.** Of 14,194 links whose documented lifespans cannot meet:

- 95% have a student who ends some chain in the graph. The pair itself occurs
  at a chain end on 44% of edges.
- 51% include an inferred occurrence.
- 68% occur in only one chain.

The categories overlap. Source review has identified compiler boundaries,
inferred splices and documented date conflicts. These links raise the `CHRONOLOGY`
defect, which feeds the structural verdicts and the defect lift.

**Work.**

- Classify each impossible link by cause: compiler link, inferred link,
  identity collision (the next item), or a genuine date conflict.
- Treat a compiler link the source does not connect as a gap (taʿlīq), not a
  transmission.

**Done when** every impossible link has a cause class, the classes are in
the manifest, and the `CHRONOLOGY` defect counts only genuine conflicts. The
reproduction and defect-lift figures are then re-reported.

### P0.2 A second source for dates and places, and identity errors

**Evidence.** On 5,042 impossible edges, the graph's point death dates differ
by more than 150 years. The [biography pilot](chronology-followup.md#p02--second-source-linkage)
compares a pinned second catalog, identifies disagreements and provides a
200-pair precision review sample.

**Work.**

- Link the CC0 muslimscholars narrator set (Kaggle, about 24k narrators) by
  name, kunya, nisba, generation and death year, following Wirahman 2026.
- Report agreement rates for death year (exact, ±2, ±10) and residence.
- List the links whose endpoint identities disagree between the sources.

**Done when** there is a pinned, tested linkage table with precision measured
on a hand-checked sample of at least 200, and disagreement rates are in the
manifest.

### P0.3 Lifeline phases that discriminate

**Evidence.** In 86% of the 300 embedded lifelines, the "hearing and teaching
both possible" phase covers more than 70% of the life. Each phase is the union
of all link windows, so one long-lived peer stretches it across the life.

**Work.** Define each phase from the chain-weighted 10th–90th percentile of
link years, and keep the union only as a faint outer bound.

**Done when** the share of lifelines dominated by "both" is reported, and a
test shows a narrator with a late-starting teaching career getting a distinct
teaching-only stretch.

### P0.4 Show estimated births as estimates

**Evidence.** 121 of the 300 lifelines (40%) take their birth from the prior,
death minus 80. Their stop years and phase boundaries inherit that assumption,
but they are drawn exactly like recorded dates.

**Work.**

- Draw prior-based stretches hatched.
- Carry the window interval of each stop through to the page, not only its
  midpoint.
- Label the birth basis on every lifeline.

**Done when** no estimated quantity on the page is drawn the same way as a
recorded one.

## P1: assumptions to test

### P1.1 Where a hearing happened

**Evidence.** A stop sits at the other narrator's home (`iqama`), which is the
place the record says they lived, not where a given hearing happened.
Companions are placed where they settled after the conquests.

**Work.**

- Flag narrators with more than one recorded residence.
- Use the death place as a late-life anchor.
- Show a stop's alternative places.

**Done when** the multi-residence share is reported, and stops for such
narrators show their alternatives.

### P1.2 Sensitivity to the constants

**Evidence.**

- `A_TEACH = 20` is a modelling choice; 8.5% of lifeline links cannot be placed
  under it.
- `L_MAX = 120`, `TYPICAL_LIFE = 80` and the 95% tabaqa interval each move
  verdicts.

**Work.** Re-run with A_TEACH ∈ {15, 20, 30, 40}, L_MAX ∈ {100, 120, 140} and
coverage ∈ {0.9, 0.95, 0.99}, and tabulate the verdict counts and the
unplaced share.

**Done when** a sensitivity table is in `docs/` and the README cites which
conclusions are robust to it.

### P1.3 Check the tabaqa-imputed deaths

**Evidence.** About 27k narrators get a death interval from their tabaqa, and
the `implausible` verdict depends on it. Its coverage has not been measured.

**Work.** Hide each recorded death in turn, impute it from the tabaqa, and
measure how often the true year falls inside the interval, per tabaqa.

**Done when** empirical coverage is reported per tabaqa and is ≥ 0.9 for the
tabaqat in use. Otherwise the interval is widened.

### P1.4 Province-level places

**Evidence.** 7.5% of lifeline stops, and all province-only homes, sit at a
province centroid.

**Work.**

- Draw centroids distinctly on the map and on lifelines.
- Exclude them from distance and same-city figures, or report both with and
  without them.

**Done when** both are reported.

### P1.5 First-century distances

**Evidence.** The 1st-century chain-weighted median distance (344 km) places
companions at the homes they settled in after the conquests.

**Work.** Report it with and without Prophet → companion links.

## P2: coverage, presentation, infrastructure

| item | what is wrong now | how |
|---|---|---|
| P2.1 Lifelines for every placed narrator | only the 300 most-cited are embedded | per-narrator JSON published beside the page, loaded on demand |
| P2.2 Label layout on lifelines | stop labels collide in dense clusters | label placement by collision avoidance; leader lines |
| P2.3 Page reproducibility in CI | nothing checks that the Atlas and Chronicle rebuild from the committed graph | CI fetches the pinned basemap and builds both pages, checking their stamps |
| P2.4 Route-network distances | distances are great-circle | travel days over al-Thurayya `routes.json` (about 30 km per stage) |
| P2.5 Comparison with Sanadset | chains have one source | align Sanadset 650K (CC BY 4.0) chains to measure agreement of `chains` |
| P2.6 Quantitative comparison with the literature | comparison is qualitative (`docs/secondary-literature.md`) | reproduce Romanov's regional curves and Bulliet's age structure where the data allow |
| P2.7 Formalize what is still informal | the inference vectors are seeded, not drawn from the source's mentions, which the graph does not keep; the hypergeometric weights are not proved to sum to `C(t, r)` (Vandermonde), which the p does not need, as it is a ratio. Done: `common_link_on_chain`, `phases_partition`, `strand_single`, `commonLink_on_chain`, `infer_iff`, `tahwil_iff`, `pExact_swap`, `pExact_degenerate`, `score_swap_pooled`; vectors for phases, common links, inference and the defect-lift statistics | draw inference vectors from the source when it is fetched |
| P2.8 A second model checker | done: TLC searches every reachable state of `transmissionRegions`; `Model.Q.transmission_iff_regions` proves it equivalent to `transmission` for the transcribed relation, which the gate checks against Quint by replay and by state count. Open: the transcription is checked, not derived; the year-free invariants enter as an abstract predicate, so their Quint text is not transcribed; both checkers read the TLA+ that Quint's one translator emits | generate the Lean relation from the Quint IR (`quint compile --target json`) |
| P2.9 Bundle shapes against a null tree model | common links are found by a share threshold (≥ 0.8); nothing tests whether the bundle *shapes* differ from chance. Every bundle is a rooted tree (`prefixClosed`) | canonical rooted-tree codes and exact shape counts as in `larsbx/arborescent-tangle-research` (`rooted_presentation_key`, grammar series such as `F = m + x(F² + F³)`); compare the observed shape distribution of the 26,432 common-link bundles with random recursive and conditioned Galton–Watson trees, using the exact test of `Stratified.lean`. **Done when** the spider vs. common-link question has a reported p per size class. **Status** (2026-11-30): open, not started; the arborescent side records the interface it must keep stable |
| P2.10 Shared certificate kernel | `refuted_sound` / `unrefuted_complete` (Chronology) and inference abstention re-derive the pattern that `larsbx/arborescent-tangle-research` proves generically in `formal/lean/Arborescent/Certificate.lean` (replayed positive / sound refutation / unresolved), and that `larsbx/traffic-theory-research` uses in `Absorption.lean` | move `Certificate.lean` to `larsbx/finite-math-kernels`, vendor it by hash (`vendored.toml`), and restate `refuted_sound` as its instance. **Done when** all three repositories import the same pinned file. **Blocked** (2026-11-30): `finite-math-kernels` was not attachable from the authoring session; until then the generic file lives in arborescent-tangle-research |
| P2.11 Toolchain alignment | done: Quint 0.33.1 here and in `traffic-theory-research`, Lean 4.34.1 in all three repositories. Since 0.33.1 the REPL defaults to a Rust evaluator downloaded at run time, so `tools/verify.sh` now passes the pinned `--backend typescript` to the REPL as it already did to `test` and `run` | keep the pins equal when either repository moves |
| P2.12 Formalize chain normalization | done: `Normalize.lean` transcribes `chains.normalize` and proves one flag per link, kept plus collapsed narrators are all named ones, the path keeps their order, no marker's flag is lost (`gap_iff`: a gap iff a flagged marker), equal neighbours only across a gap, the head and tail gaps are the markers before the first and after the last narrator, a prophetic report has no head gap, and without markers only repeats are collapsed. Conformance: 3,000 seeded source chains against Python, 3,743 committed chains' shapes. Open: that each marker lands on the very link it stood in is implied (by the fold and the conservation and end-gap theorems), not stated positionally | state the positional form if a later item needs it |
| P2.13 Formalize the life bounds | done: `Lifespan.lean` transcribes `lifespans` and `estimate` from the parsed evidence. `documented_sound`: under the recorded evidence alone every true date lies within the documented bounds, so `impossible` is sound against the evidence (`impossible_sound_evidence`); `bounds_sound`: with the 120-year and ṭabaqa assumptions every bound holds, so `implausible` is sound under them (`refuted_sound_assumed`); `conflict_unsatisfiable`, `estimate_within`. Conformance: 7,744 committed narrators (every basis, both conflicts, every age with a recorded death). Open: `parse_years` (a regex) and the ṭabaqa quantiles are inputs, checked only through conformance; the age-tolerance clause of the conflict flag is a heuristic and is checked, not characterized | — |
| P2.14 Formalize the formula lexicon | done in part: `Sigha.lean` holds the lexicon as data (checked equal to Python's), proves the ambiguous class is exactly ʿan, anna, qāla, dhakara, rawā (`ambiguous_iff`), the lexicon a function (`words_functional`), a proclitic never changing a word's mode (`proclitic_consistent`), and own readings never overwritten by borrowed ones (`borrowed_spec`); `read_gap` (on normalized tokens), `link_modes` and `borrowed_modes` are transcribed and checked on 3,000 seeded gaps and 2,000 seeded chains. Open: `transmission_modes` rules 1–5 (post-posed verbs, co-narrators, taḥwīl regrouping, gap-marker inheritance) and `arabic.normalize` | transcribe `transmission_modes` and check it on seeded multi-mention isnads |
