import IsnadFormal.Grade
import IsnadFormal.Tadlis

/-!
# Assessing a chain and a report

`isnad_graph.assess.assess_chains` and `report_assessment`, transcribed.

**A chain.** Each narrator carries the source's rank, or none; the Prophet ﷺ
is not ranked, and any other narrator without a rank is *majhūl*, rank 9.
Each link carries four facts: a gap marker in the source (irsāl, inqiṭāʿ,
taʿlīq, an unnamed narrator), whether the student is known for tadlīs, the
class of the transmission formula, and whether the graph finds the two lives
impossible to overlap. They give the link's defects:

* `gap`: a marker on the link (or at the chain's head or tail);
* `tadlis` / `tadlisWeak`: an ambiguous formula from a mudallis
  (`tadlisDefect`), ranked 1–3 / 4 and below;
* `chronology`: the lives cannot overlap.

The chain's defects are those of its links; its weakest rank is the largest
rank of any narrator on it; its verdict is `structuralVerdict` of the two.

**A report.** Its best verdict is the best of its chains'. A defect is held
against it only if every acceptable (*ṣaḥīḥ* or *ḥasan*) route carries it:
one clean acceptable route clears it.

This file proves the chain verdict characterizations (*ṣaḥīḥ* exactly when
no gap and every narrator ranked 1–3; a *majhūl* narrator or a gap is never
acceptable; the weakest narrator bounds the verdict), what each defect flag
means, and the report rules (the best verdict is attained and minimal; a
defect is shared iff an acceptable route exists and all carry it; the order
of the routes does not matter). The conformance runner checks the Python on
the committed graph.
-/

namespace Isnad.Assess

/-! ## Defects -/

/-- `assess.Defect`, as four flags. -/
structure Defects where
  gap : Bool
  tadlis : Bool
  tadlisWeak : Bool
  chronology : Bool
  deriving DecidableEq, Repr

inductive Flag where
  | gap | tadlis | tadlisWeak | chronology
  deriving DecidableEq, Repr

namespace Defects

def none : Defects := ⟨false, false, false, false⟩

def has (d : Defects) : Flag → Bool
  | .gap => d.gap | .tadlis => d.tadlis | .tadlisWeak => d.tadlisWeak | .chronology => d.chronology

def or (a b : Defects) : Defects :=
  ⟨a.gap || b.gap, a.tadlis || b.tadlis, a.tadlisWeak || b.tadlisWeak, a.chronology || b.chronology⟩

def and (a b : Defects) : Defects :=
  ⟨a.gap && b.gap, a.tadlis && b.tadlis, a.tadlisWeak && b.tadlisWeak, a.chronology && b.chronology⟩

/-- The bitmask `assess.Defect` stores: GAP 1, TADLIS 2, TADLIS_WEAK 4, CHRONOLOGY 8. -/
def code (d : Defects) : Nat :=
  d.gap.toNat + 2 * d.tadlis.toNat + 4 * d.tadlisWeak.toNat + 8 * d.chronology.toNat

def ofCode (n : Nat) : Defects := ⟨n.testBit 0, n.testBit 1, n.testBit 2, n.testBit 3⟩

theorem ext' {a b : Defects} (h : ∀ f, a.has f = b.has f) : a = b := by
  have := h .gap; have := h .tadlis; have := h .tadlisWeak; have := h .chronology
  cases a; cases b; simp_all [has]

@[simp] theorem has_none (f : Flag) : none.has f = false := by cases f <;> rfl
@[simp] theorem has_or (a b : Defects) (f : Flag) : (a.or b).has f = (a.has f || b.has f) := by
  cases f <;> rfl
@[simp] theorem has_and (a b : Defects) (f : Flag) : (a.and b).has f = (a.has f && b.has f) := by
  cases f <;> rfl

theorem ofCode_code (d : Defects) : ofCode d.code = d := by
  obtain ⟨a, b, c, e⟩ := d
  cases a <;> cases b <;> cases c <;> cases e <;> decide

end Defects

/-! ## Chains -/

structure Narrator where
  rank : Option Nat
  prophet : Bool
  deriving Repr

/-- The rank that enters the weakest-rank maximum: none for the Prophet, and
*majhūl* (9) for anyone else the source does not rank. -/
def Narrator.score (n : Narrator) : Option Nat := if n.prophet then none else some (effRank n.rank)

structure Link where
  src : Narrator
  dst : Narrator
  gap : Bool
  mudallis : Bool
  mode : ModeClass
  impossible : Bool
  deriving Repr

def Link.defects (l : Link) : Defects :=
  let t := tadlisDefect l.mudallis l.mode
  ⟨l.gap, t && l.dst.score.any (· ≤ 3), t && l.dst.score.any (4 ≤ ·), l.impossible⟩

structure Chain where
  apex : Narrator
  links : List Link
  headGap : Bool
  tailGap : Bool
  deriving Repr

/-- The larger of two ranks, either possibly absent. -/
def maxOpt : Option Nat → Option Nat → Option Nat
  | some a, some b => some (max a b)
  | some a, none => some a
  | none, b => b

namespace Chain

/-- The largest rank on the links; the apex's for a chain without links. -/
def worst (c : Chain) : Option Nat :=
  match c.links.foldr (fun l acc => maxOpt (maxOpt l.src.score l.dst.score) acc) none with
  | none => c.apex.score
  | some w => some w

def defects (c : Chain) : Defects :=
  let d := c.links.foldr (fun l acc => l.defects.or acc) .none
  { d with gap := d.gap || c.headGap || c.tailGap }

def verdict (c : Chain) : Verdict := structuralVerdict c.worst c.defects.gap

/-- The narrators on the chain. -/
def narrators (c : Chain) : List Narrator :=
  match c.links with
  | [] => [c.apex]
  | ls => ls.flatMap fun l => [l.src, l.dst]

end Chain

/-! ### Defects of a chain -/

theorem foldr_or_has (ls : List Link) (f : Flag) :
    (ls.foldr (fun l acc => l.defects.or acc) Defects.none).has f = true ↔
      ∃ l ∈ ls, l.defects.has f = true := by
  induction ls with
  | nil => simp
  | cons l ls ih => simp [ih]

/-- **A chain carries a defect iff one of its links does** (a gap also at its ends). -/
theorem defects_has (c : Chain) (f : Flag) :
    c.defects.has f = true ↔ (f = .gap ∧ (c.headGap ∨ c.tailGap)) ∨ ∃ l ∈ c.links, l.defects.has f = true := by
  have h := foldr_or_has c.links f
  cases f <;> simp only [Chain.defects, Defects.has, Bool.or_eq_true, reduceCtorEq, true_and,
    false_and, false_or] at h ⊢ <;> rw [h]
  simp only [or_assoc, or_comm, or_left_comm]

/-- **The tadlīs flags are al-Shāfiʿī's defect, split by the student's rank.**
A link is flagged exactly when a ranked student known for tadlīs uses an
ambiguous formula; `tadlis` if he is ranked 1–3, `tadlisWeak` if 4 or below. -/
theorem tadlis_flags (l : Link) :
    (l.defects.tadlis = true ↔ tadlisDefect l.mudallis l.mode = true ∧ ∃ r, l.dst.score = some r ∧ r ≤ 3) ∧
    (l.defects.tadlisWeak = true ↔ tadlisDefect l.mudallis l.mode = true ∧ ∃ r, l.dst.score = some r ∧ 4 ≤ r) ∧
    ¬ (l.defects.tadlis = true ∧ l.defects.tadlisWeak = true) := by
  simp only [Link.defects, Bool.and_eq_true]
  cases h : l.dst.score <;> simp [Option.any] <;> omega

/-! ### The weakest rank -/

theorem maxOpt_le {a b : Option Nat} {k : Nat} :
    (∀ x, maxOpt a b = some x → x ≤ k) ↔ (∀ x, a = some x → x ≤ k) ∧ (∀ x, b = some x → x ≤ k) := by
  cases a <;> cases b <;> simp [maxOpt, Nat.max_le]

theorem le_maxOpt_left {a b : Option Nat} {x : Nat} (h : a = some x) : ∃ y, maxOpt a b = some y ∧ x ≤ y := by
  subst h; cases b <;> simp [maxOpt]; omega

theorem le_maxOpt_right {a b : Option Nat} {x : Nat} (h : b = some x) : ∃ y, maxOpt a b = some y ∧ x ≤ y := by
  subst h; cases a <;> simp [maxOpt]; omega

/-- The weakest rank bounds every narrator's on the chain. -/
theorem score_le_worst (c : Chain) {n : Narrator} (hn : n ∈ c.narrators) {r : Nat}
    (hr : n.score = some r) : ∃ w, c.worst = some w ∧ r ≤ w := by
  unfold Chain.narrators at hn
  unfold Chain.worst
  cases hl : c.links with
  | nil =>
    simp only [hl, List.mem_singleton] at hn; subst hn
    simp [hr]
  | cons l ls =>
    rw [hl] at hn
    have key : ∀ ls : List Link, ∀ n ∈ ls.flatMap (fun l => [l.src, l.dst]), ∀ r, n.score = some r →
        ∃ w, ls.foldr (fun l acc => maxOpt (maxOpt l.src.score l.dst.score) acc) none = some w ∧ r ≤ w := by
      intro ls
      induction ls with
      | nil => simp
      | cons m ms ih =>
        intro n hn r hr
        simp only [List.flatMap_cons, List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hn
        simp only [List.foldr_cons]
        rcases hn with (rfl | rfl) | hn
        · obtain ⟨y, hy, hxy⟩ := le_maxOpt_left (b := m.dst.score) hr
          obtain ⟨z, hz, hyz⟩ := le_maxOpt_left (b := ms.foldr _ none) hy
          exact ⟨z, hz, Nat.le_trans hxy hyz⟩
        · obtain ⟨y, hy, hxy⟩ := le_maxOpt_right (a := m.src.score) hr
          obtain ⟨z, hz, hyz⟩ := le_maxOpt_left (b := ms.foldr _ none) hy
          exact ⟨z, hz, Nat.le_trans hxy hyz⟩
        · obtain ⟨y, hy, hxy⟩ := ih n hn r hr
          obtain ⟨z, hz, hyz⟩ := le_maxOpt_right (a := maxOpt m.src.score m.dst.score) hy
          exact ⟨z, hz, Nat.le_trans hxy hyz⟩
    obtain ⟨w, hw, hrw⟩ := key (l :: ls) n hn r hr
    simp only [hw]; exact ⟨w, rfl, hrw⟩

/-! ### The verdict -/

/-- **The weakest narrator decides.** No narrator's own rank supports a better
verdict than the chain's. -/
theorem verdict_weakest (c : Chain) {n : Narrator} (hn : n ∈ c.narrators) {r : Nat}
    (hr : n.score = some r) : (rankVerdict r).code ≤ c.verdict.code := by
  obtain ⟨w, hw, hrw⟩ := score_le_worst c hn hr
  have := structuralVerdict_mono (g := false) (g' := c.defects.gap) hrw (by simp)
  simpa [Chain.verdict, structuralVerdict, effRank, hw] using this

/-- **A *majhūl* narrator is never acceptable.** If anyone on the chain but the
Prophet is unranked, the chain is at best *ḍaʿīf*. -/
theorem unranked_not_acceptable (c : Chain) {n : Narrator} (hn : n ∈ c.narrators)
    (hp : n.prophet = false) (hu : n.rank = none) : ¬ c.verdict.acceptable := by
  have := verdict_weakest c hn (r := majhulRank) (by simp [Narrator.score, hp, hu, effRank])
  have h2 : (rankVerdict majhulRank).code = 2 := rfl
  unfold Verdict.acceptable; omega

/-- **A gap is never acceptable.** -/
theorem gap_not_acceptable' (c : Chain) (h : c.defects.gap = true) : ¬ c.verdict.acceptable := by
  unfold Chain.verdict; rw [h]; exact gap_not_acceptable _

/-- **ṣaḥīḥ, exactly.** A chain is *ṣaḥīḥ* iff it has no gap and its weakest
rank is known and 1–3; so every narrator but the Prophet is ranked 1–3. -/
theorem verdict_sahih_iff (c : Chain) :
    c.verdict = .sahih ↔ c.defects.gap = false ∧ ∃ w, c.worst = some w ∧ w ≤ 3 := by
  unfold Chain.verdict structuralVerdict
  cases hg : c.defects.gap
  · cases hw : c.worst <;> simp [effRank, majhulRank, rankVerdict_sahih]
  · simp only [ite_true, Bool.true_eq_false, false_and, iff_false]
    intro h
    have := congrArg Verdict.code h
    rw [Verdict.worse_code] at this
    simp [Verdict.code] at this

/-! ## Reports -/

/-- What a report's assessment reads of one of its chains. -/
structure Route where
  verdict : Verdict
  defects : Defects
  deriving Repr

def Route.acceptable (r : Route) : Bool := decide (r.verdict.code ≤ 1)

/-- The best verdict among the routes. -/
def best : List Route → Option Verdict
  | [] => none
  | r :: rs => some (match best rs with
      | some v => if r.verdict.code ≤ v.code then r.verdict else v
      | none => r.verdict)

/-- The defects every acceptable route carries; none without an acceptable route. -/
def shared (rs : List Route) : Defects :=
  match rs.filter (·.acceptable) with
  | [] => .none
  | a :: as => as.foldr (fun r acc => r.defects.and acc) a.defects

/-- **The best verdict is attained, and no route is better.** -/
theorem best_spec : ∀ (rs : List Route) (v : Verdict), best rs = some v →
    (∃ r ∈ rs, r.verdict = v) ∧ ∀ r ∈ rs, v.code ≤ r.verdict.code
  | [], _, h => by simp [best] at h
  | r :: rs, v, h => by
    simp only [best, Option.some.injEq] at h
    split at h
    · rename_i w hw
      obtain ⟨⟨r', hr', e⟩, hmin⟩ := best_spec rs w hw
      split at h
      · subst h; exact ⟨⟨r, by simp, rfl⟩, fun q hq => by
          rcases List.mem_cons.1 hq with rfl | hq
          · exact Nat.le_refl _
          · have := hmin q hq; omega⟩
      · subst h; exact ⟨⟨r', by simp [hr'], e⟩, fun q hq => by
          rcases List.mem_cons.1 hq with rfl | hq
          · omega
          · exact hmin q hq⟩
    · rename_i hw
      subst h
      have : rs = [] := by cases rs with
        | nil => rfl
        | cons _ _ => simp [best] at hw
      subst this
      exact ⟨⟨r, by simp, rfl⟩, by simp⟩

theorem best_isSome {rs : List Route} (h : rs ≠ []) : (best rs).isSome := by
  cases rs with
  | nil => exact absurd rfl h
  | cons _ _ => simp [best]

/-- **A report is acceptable iff one of its routes is.** -/
theorem best_acceptable_iff (rs : List Route) :
    (∃ v, best rs = some v ∧ v.acceptable) ↔ ∃ r ∈ rs, r.acceptable = true := by
  constructor
  · rintro ⟨v, hv, ha⟩
    obtain ⟨⟨r, hr, rfl⟩, -⟩ := best_spec rs v hv
    exact ⟨r, hr, by simpa [Route.acceptable, Verdict.acceptable] using ha⟩
  · rintro ⟨r, hr, ha⟩
    obtain ⟨v, hv⟩ := Option.isSome_iff_exists.1 (best_isSome (List.ne_nil_of_mem hr))
    refine ⟨v, hv, ?_⟩
    have := (best_spec rs v hv).2 r hr
    simp [Route.acceptable, Verdict.acceptable] at ha ⊢; omega

theorem foldr_and_has (a : Defects) (as : List Route) (f : Flag) :
    (as.foldr (fun r acc => r.defects.and acc) a).has f = true ↔
      a.has f = true ∧ ∀ r ∈ as, r.defects.has f = true := by
  induction as with
  | nil => simp
  | cons r rs ih =>
    simp only [List.foldr_cons, Defects.has_and, Bool.and_eq_true, ih, List.mem_cons,
      forall_eq_or_imp]
    constructor
    · rintro ⟨h1, h2, h3⟩; exact ⟨h2, h1, h3⟩
    · rintro ⟨h1, h2, h3⟩; exact ⟨h2, h1, h3⟩

/-- **A defect is held against a report iff it has an acceptable route and
every acceptable route carries it.** -/
theorem shared_has (rs : List Route) (f : Flag) :
    (shared rs).has f = true ↔
      (∃ r ∈ rs, r.acceptable = true) ∧ ∀ r ∈ rs, r.acceptable = true → r.defects.has f = true := by
  unfold shared
  have hm : ∀ r, r ∈ rs.filter (·.acceptable) ↔ r ∈ rs ∧ r.acceptable = true := fun r => by simp
  generalize hL : rs.filter (·.acceptable) = L at hm
  cases L with
  | nil =>
    simp only [Defects.has_none, Bool.false_eq_true, false_iff]
    rintro ⟨⟨r, hr, ha⟩, -⟩; exact absurd ((hm r).2 ⟨hr, ha⟩) (by simp)
  | cons a as =>
    rw [foldr_and_has]
    constructor
    · rintro ⟨ha, has⟩
      refine ⟨⟨a, ((hm a).1 (by simp)).1, ((hm a).1 (by simp)).2⟩, fun r hr hacc => ?_⟩
      rcases List.mem_cons.1 ((hm r).2 ⟨hr, hacc⟩) with rfl | h
      · exact ha
      · exact has r h
    · rintro ⟨-, hall⟩
      have h1 := (hm a).1 (by simp)
      exact ⟨hall a h1.1 h1.2, fun r hr => let h2 := (hm r).1 (by simp [hr]); hall r h2.1 h2.2⟩

/-- **One clean acceptable route clears a defect.** -/
theorem clean_route_clears {rs : List Route} {f : Flag} {r : Route} (hr : r ∈ rs)
    (ha : r.acceptable = true) (hc : r.defects.has f = false) : (shared rs).has f = false := by
  cases h : (shared rs).has f
  · rfl
  · have := ((shared_has rs f).1 h).2 r hr ha; simp_all

theorem best_eq_none_iff {rs : List Route} : best rs = none ↔ rs = [] := by
  cases rs <;> simp [best]

/-- **The order of the routes does not matter.** -/
theorem report_perm {rs rs' : List Route} (h : rs.Perm rs') :
    (best rs).map (·.code) = (best rs').map (·.code) ∧ shared rs = shared rs' := by
  refine ⟨?_, Defects.ext' fun f => ?_⟩
  · by_cases e : rs = []
    · subst e; rw [← List.Perm.nil_eq h]
    · have e' : rs' ≠ [] := fun e' => e (List.Perm.eq_nil (e' ▸ h))
      obtain ⟨v, hv⟩ := Option.isSome_iff_exists.1 (best_isSome e)
      obtain ⟨v', hv'⟩ := Option.isSome_iff_exists.1 (best_isSome e')
      obtain ⟨⟨r, hr, rfl⟩, hmin⟩ := best_spec rs _ hv
      obtain ⟨⟨r', hr', rfl⟩, hmin'⟩ := best_spec rs' _ hv'
      have := hmin' r (h.subset hr)
      have := hmin r' (h.symm.subset hr')
      rw [hv, hv']; simp only [Option.map_some, Option.some.injEq]; omega
  · have hm : ∀ r, r ∈ rs ↔ r ∈ rs' := fun r => h.mem_iff
    apply Bool.eq_iff_iff.2
    rw [shared_has, shared_has]
    simp only [hm]

end Isnad.Assess
