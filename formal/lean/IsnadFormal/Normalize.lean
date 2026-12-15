/-!
# Normalizing a source chain

`isnad_graph.chains.normalize`, transcribed. A source chain lists, apex first
(after reversal; the Prophet ﷺ prepended for a prophetic report), the
narrators it names and the *gap markers* standing between them (irsāl 1,
inqiṭāʿ 2, taʿlīq 4, an unnamed narrator 8). Normalizing reads it left to
right:

* a marker adds its flag to the gap pending since the last narrator;
* a narrator equal to the last kept one, with no gap pending, is a repeat
  and is collapsed;
* any other narrator is kept, and the pending gap becomes the flag of the
  link into it (or the chain's head gap, for the first narrator).

What is left pending at the end is the tail gap.

This file proves the contract `Assess` relies on:

* `links_length`: one flag per link;
* `count`: the kept narrators and the collapsed repeats are all the
  narrators named;
* `path_sublist`: the path keeps the narrators in their order;
* `markers_conserved`: no gap marker is lost — the head gap, the links and
  the tail gap together carry every marker's flag; so the chain has a gap
  iff the source has a marker with a flag (`gap_iff`);
* `wellFormed`: two equal neighbours on the path always have a gap between
  them;
* `head_gap`, `tail_gap`: the head gap is the markers before the first
  narrator, the tail gap those after the last;
* `no_markers`: a source without markers gives direct links, no end gaps,
  and its narrators with consecutive repeats collapsed.
-/

namespace Isnad.Normalize

inductive Item where
  | narr (id : Int)
  | marker (flag : Nat)
  deriving DecidableEq, Repr

structure NChain where
  path : List Int
  links : List Nat
  headGap : Nat
  repeats : Nat
  deriving DecidableEq, Repr

def step : NChain × Nat → Item → NChain × Nat
  | (c, p), .marker f => (c, p ||| f)
  | (c, p), .narr r =>
    match c.path.getLast? with
    | none => ({ c with path := [r], headGap := p }, 0)
    | some l =>
      if l = r ∧ p = 0 then ({ c with repeats := c.repeats + 1 }, p)
      else ({ c with path := c.path ++ [r], links := c.links ++ [p] }, 0)

def empty : NChain := ⟨[], [], 0, 0⟩

/-- The normalized chain and its tail gap. -/
def run (items : List Item) : NChain × Nat := items.foldl step (empty, 0)

/-- `normalize`'s input: the compiler-first source chain, reversed, after the
Prophet for a prophetic report. -/
def source (src : List Item) (prophetic : Bool) : List Item :=
  (if prophetic then [.narr (-1)] else []) ++ src.reverse

def narrs (items : List Item) : List Int := items.filterMap fun | .narr r => some r | _ => none
def markers (items : List Item) : List Nat := items.filterMap fun | .marker f => some f | _ => none
def ors (l : List Nat) : Nat := l.foldr (· ||| ·) 0

/-- The flags of the markers after the last narrator. -/
def trail (items : List Item) : Nat :=
  items.foldl (fun t i => match i with | .marker f => t ||| f | .narr _ => 0) 0

/-- The narrators with consecutive repeats collapsed. -/
def collapse (rs : List Int) : List Int :=
  rs.foldl (fun acc r => if acc.getLast? = some r then acc else acc ++ [r]) []

/-- Equal neighbours on the path have a gap between them. -/
def WF : List Int → List Nat → Prop
  | a :: b :: r, l :: ls => (a = b → l ≠ 0) ∧ WF (b :: r) ls
  | _, _ => True

/-! ## Lemmas -/

theorem ors_append (a b : List Nat) : ors (a ++ b) = ors a ||| ors b := by
  induction a with
  | nil => simp [ors]
  | cons x xs ih => simp only [ors, List.cons_append, List.foldr_cons] at *; rw [ih, Nat.or_assoc]

@[simp] theorem narrs_snoc (xs : List Item) (i : Item) :
    narrs (xs ++ [i]) = narrs xs ++ (match i with | .narr r => [r] | .marker _ => []) := by
  cases i <;> simp [narrs, List.filterMap_append]

@[simp] theorem markers_snoc (xs : List Item) (i : Item) :
    markers (xs ++ [i]) = markers xs ++ (match i with | .marker f => [f] | .narr _ => []) := by
  cases i <;> simp [markers, List.filterMap_append]

theorem trail_snoc (xs : List Item) (i : Item) :
    trail (xs ++ [i]) = (match i with | .marker f => trail xs ||| f | .narr _ => 0) := by
  simp only [trail, List.foldl_append, List.foldl_cons, List.foldl_nil]

theorem WF_snoc : ∀ {path : List Int} {links : List Nat} {r : Int} {p : Nat},
    links.length + 1 = path.length → WF path links → (path.getLast? = some r → p ≠ 0) →
    WF (path ++ [r]) (links ++ [p])
  | [], _, _, _, h, _, _ => by simp at h
  | [a], [], r, p, _, _, hl => by simpa [WF] using hl
  | [_], _ :: _, _, _, h, _, _ => by simp at h
  | a :: b :: rest, l :: ls, r, p, h, ⟨h1, h2⟩, hl => by
    have := WF_snoc (path := b :: rest) (links := ls) (by simpa using h) h2
      (by simpa [List.getLast?_cons_cons] using hl)
    exact ⟨h1, by simpa using this⟩
  | _ :: _ :: _, [], _, _, h, _, _ => by simp at h

/-! ## The invariant -/

structure Inv (s : NChain × Nat) (xs : List Item) : Prop where
  empty : s.1.path = [] → s.1.links = [] ∧ s.1.headGap = 0 ∧ s.1.repeats = 0 ∧ narrs xs = []
  links : s.1.path ≠ [] → s.1.links.length + 1 = s.1.path.length
  count : s.1.path.length + s.1.repeats = (narrs xs).length
  conserved : s.1.headGap ||| ors s.1.links ||| s.2 = ors (markers xs)
  sublist : s.1.path.Sublist (narrs xs)
  wf : WF s.1.path s.1.links
  trail : s.2 = trail xs

theorem inv_nil : Inv (empty, 0) [] :=
  ⟨fun _ => ⟨rfl, rfl, rfl, rfl⟩, fun h => absurd rfl h, rfl, rfl, List.Sublist.slnil, trivial, rfl⟩

theorem ors_eq_zero_iff (l : List Nat) : ors l = 0 ↔ ∀ x ∈ l, x = 0 := by
  induction l with
  | nil => simp [ors]
  | cons x xs ih => simp only [ors, List.foldr_cons] at *; rw [Nat.or_eq_zero_iff, ih]; simp

theorem ors_singleton (f : Nat) : ors [f] = f := by simp [ors]
theorem ors_nil : ors [] = 0 := rfl

theorem step_marker (c : NChain) (p f : Nat) : step (c, p) (.marker f) = (c, p ||| f) := rfl

theorem step_first {c : NChain} {p : Nat} {r : Int} (h : c.path.getLast? = none) :
    step (c, p) (.narr r) = ({ c with path := [r], headGap := p }, 0) := by simp [step, h]

theorem step_repeat {c : NChain} {r : Int} (h : c.path.getLast? = some r) :
    step (c, 0) (.narr r) = ({ c with repeats := c.repeats + 1 }, 0) := by simp [step, h]

theorem step_keep {c : NChain} {p : Nat} {l r : Int} (h : c.path.getLast? = some l)
    (hn : ¬ (l = r ∧ p = 0)) :
    step (c, p) (.narr r) = ({ c with path := c.path ++ [r], links := c.links ++ [p] }, 0) := by
  simp only [step, h]; split
  · rename_i h'; exact absurd h' hn
  · rfl

theorem inv_step {s : NChain × Nat} {xs : List Item} (h : Inv s xs) (i : Item) :
    Inv (step s i) (xs ++ [i]) := by
  obtain ⟨c, p⟩ := s
  obtain ⟨hE, hL, hC, hK, hS, hW, hT⟩ := h
  dsimp only at hE hL hC hK hS hW hT
  cases i with
  | marker f =>
    rw [step_marker]
    refine ⟨fun hp => ?_, hL, by simpa using hC, ?_, by simpa using hS, hW, ?_⟩
    · obtain ⟨a, b, d, e⟩ := hE hp; exact ⟨a, b, d, by simpa using e⟩
    · dsimp only; rw [markers_snoc, ors_append, ors_singleton, ← hK]; simp only [Nat.or_assoc]
    · dsimp only; rw [trail_snoc, hT]
  | narr r =>
    cases hl : c.path.getLast? with
    | none =>
      rw [step_first hl]
      have hp : c.path = [] := List.getLast?_eq_none_iff.1 hl
      obtain ⟨hlk, hh, hr, hn⟩ := hE hp
      rw [hlk, hh, ors_nil, Nat.zero_or, Nat.zero_or] at hK
      refine ⟨fun h' => by simp at h', fun _ => by simp [hlk], ?_, ?_, ?_, ?_, ?_⟩
      · simp [hn, hr]
      · dsimp only; rw [hlk, ors_nil, markers_snoc, List.append_nil]; simp only [Nat.or_zero]
        exact hK
      · simp [hn]
      · dsimp only; rw [hlk]; trivial
      · simp [trail_snoc]
    | some l =>
      have hne : c.path ≠ [] := fun e => by simp [e] at hl
      by_cases hrep : l = r ∧ p = 0
      · obtain ⟨rfl, rfl⟩ := hrep
        rw [step_repeat hl]
        refine ⟨fun e => absurd e hne, hL, ?_, ?_, ?_, hW, ?_⟩
        · simp only [narrs_snoc, List.length_append, List.length_singleton]; omega
        · dsimp only; rw [markers_snoc, List.append_nil]; exact hK
        · simpa using hS.trans (List.sublist_append_left _ _)
        · rw [trail_snoc]
      · rw [step_keep hl hrep]
        have hlen := hL hne
        refine ⟨fun e => by simp at e, fun _ => by simp [hlen], ?_, ?_, ?_, ?_, by simp [trail_snoc]⟩
        · simp only [List.length_append, List.length_singleton, narrs_snoc]; omega
        · dsimp only
          rw [ors_append, ors_singleton, markers_snoc, List.append_nil, ← hK, Nat.or_zero]
          simp only [Nat.or_assoc]
        · simpa using hS.append (List.Sublist.refl [r])
        · exact WF_snoc hlen hW fun e => by
            rw [hl] at e; cases e; intro hp; exact hrep ⟨rfl, hp⟩

theorem inv_foldl : ∀ (ys : List Item) (s : NChain × Nat) (xs : List Item), Inv s xs →
    Inv (ys.foldl step s) (xs ++ ys)
  | [], _, xs, h => by simpa using h
  | y :: ys, s, xs, h => by
    have := inv_foldl ys (step s y) (xs ++ [y]) (inv_step h y)
    simpa using this

theorem inv_run (items : List Item) : Inv (run items) items := by
  unfold run; simpa using inv_foldl items (empty, 0) [] inv_nil

/-! ## The contract -/

variable (items : List Item)

theorem links_length : (run items).1.path ≠ [] → (run items).1.links.length + 1 = (run items).1.path.length :=
  (inv_run items).links

theorem count : (run items).1.path.length + (run items).1.repeats = (narrs items).length :=
  (inv_run items).count

theorem path_sublist : (run items).1.path.Sublist (narrs items) := (inv_run items).sublist

theorem markers_conserved :
    (run items).1.headGap ||| ors (run items).1.links ||| (run items).2 = ors (markers items) :=
  (inv_run items).conserved

theorem wellFormed : WF (run items).1.path (run items).1.links := (inv_run items).wf

theorem tail_gap : (run items).2 = trail items := (inv_run items).trail

/-- **The chain has a gap iff the source has a marker with a flag.** -/
theorem gap_iff : ((run items).1.headGap ≠ 0 ∨ (∃ l ∈ (run items).1.links, l ≠ 0) ∨ (run items).2 ≠ 0) ↔
    ∃ f ∈ markers items, f ≠ 0 := by
  have hz : ∀ l : List Nat, ors l = 0 ↔ ∀ x ∈ l, x = 0 := fun l => by
    induction l with
    | nil => simp [ors]
    | cons x xs ih => simp only [ors, List.foldr_cons] at *; rw [Nat.or_eq_zero_iff, ih]; simp
  have := markers_conserved items
  constructor
  · intro h
    apply Classical.byContradiction; intro hn
    have h0 : ors (markers items) = 0 := (hz _).2 fun x hx => Classical.byContradiction fun e => hn ⟨x, hx, e⟩
    rw [h0, Nat.or_eq_zero_iff, Nat.or_eq_zero_iff] at this
    obtain ⟨⟨a, b⟩, c⟩ := this
    rcases h with h | ⟨l, hl, e⟩ | h
    · exact h a
    · exact e ((hz _).1 b l hl)
    · exact h c
  · rintro ⟨f, hf, e⟩
    apply Classical.byContradiction; intro hn
    have a : (run items).1.headGap = 0 := Classical.byContradiction fun h => hn (.inl h)
    have b : ∀ l ∈ (run items).1.links, l = 0 :=
      fun l hl => Classical.byContradiction fun h => hn (.inr (.inl ⟨l, hl, h⟩))
    have c : (run items).2 = 0 := Classical.byContradiction fun h => hn (.inr (.inr h))
    have hl0 : ors (run items).1.links = 0 := (hz _).2 b
    rw [a, hl0, c] at this
    simp only [Nat.or_zero] at this
    exact e ((hz _).1 this.symm f hf)

theorem foldl_markers : ∀ (pre : List Item) (p : Nat), (∀ i ∈ pre, ∃ f, i = .marker f) →
    pre.foldl step (empty, p) = (empty, p ||| ors (markers pre))
  | [], p, _ => by simp [ors, markers]
  | i :: pre, p, h => by
    obtain ⟨f, rfl⟩ := h i (by simp)
    simp only [List.foldl_cons, step_marker]
    rw [foldl_markers pre _ fun j hj => h j (by simp [hj])]
    simp only [markers, List.filterMap_cons, ors, List.foldr_cons, Nat.or_assoc]

theorem headGap_stable : ∀ (ys : List Item) (s : NChain × Nat), s.1.path ≠ [] →
    (ys.foldl step s).1.headGap = s.1.headGap
  | [], _, _ => rfl
  | y :: ys, ⟨c, p⟩, h => by
    have hs : (step (c, p) y).1.path ≠ [] ∧ (step (c, p) y).1.headGap = c.headGap := by
      cases y with
      | marker f => exact ⟨h, rfl⟩
      | narr r =>
        cases hl : c.path.getLast? with
        | none => exact absurd (List.getLast?_eq_none_iff.1 hl) h
        | some l =>
          by_cases hrep : l = r ∧ p = 0
          · obtain ⟨rfl, rfl⟩ := hrep; rw [step_repeat hl]; exact ⟨h, rfl⟩
          · rw [step_keep hl hrep]; exact ⟨by simp, rfl⟩
    simp only [List.foldl_cons]
    rw [headGap_stable ys _ hs.1, hs.2]

/-- **The head gap is the markers before the first narrator.** -/
theorem head_gap {pre post : List Item} {r : Int} (h : ∀ i ∈ pre, ∃ f, i = .marker f) :
    (run (pre ++ .narr r :: post)).1.headGap = ors (markers pre) := by
  unfold run
  rw [List.foldl_append, foldl_markers pre 0 h, List.foldl_cons, step_first (by rfl),
    headGap_stable post _ (by simp)]
  simp

theorem collapse_snoc (rs : List Int) (r : Int) :
    collapse (rs ++ [r]) = if (collapse rs).getLast? = some r then collapse rs else collapse rs ++ [r] := by
  unfold collapse; rw [List.foldl_append]; rfl

/-- **Without markers, normalizing collapses consecutive repeats and nothing else.** -/
theorem no_markers (h : markers items = []) :
    (run items).1.path = collapse (narrs items) ∧ (run items).1.headGap = 0 ∧
      (∀ l ∈ (run items).1.links, l = 0) ∧ (run items).2 = 0 := by
  have hk := markers_conserved items
  rw [h, ors_nil, Nat.or_eq_zero_iff, Nat.or_eq_zero_iff, ors_eq_zero_iff] at hk
  obtain ⟨⟨a, b⟩, c⟩ := hk
  refine ⟨?_, a, b, c⟩
  have key : ∀ (ys : List Item) (cs : NChain) (xs : List Item), markers ys = [] →
      cs.path = collapse (narrs xs) → (ys.foldl step (cs, 0)).1.path = collapse (narrs (xs ++ ys)) := by
    intro ys
    induction ys with
    | nil => intro cs xs _ hp; simpa using hp
    | cons y ys ih =>
      intro cs xs hm hp
      cases y with
      | marker f => simp [markers] at hm
      | narr r =>
        have hm' : markers ys = [] := by simpa [markers] using hm
        simp only [List.foldl_cons]
        have e : xs ++ Item.narr r :: ys = (xs ++ [.narr r]) ++ ys := by simp
        rw [e]
        cases hl : cs.path.getLast? with
        | none =>
          rw [step_first hl]
          refine ih _ _ hm' ?_
          rw [narrs_snoc, collapse_snoc, ← hp, hl]
          simp [List.getLast?_eq_none_iff.1 hl]
        | some l =>
          by_cases hlr : l = r
          · subst hlr; rw [step_repeat hl]
            refine ih _ _ hm' ?_
            rw [narrs_snoc, collapse_snoc, ← hp, hl]; simp
          · rw [step_keep hl (fun ⟨e, _⟩ => hlr e)]
            refine ih _ _ hm' ?_
            rw [narrs_snoc, collapse_snoc, ← hp, hl]; simp [hlr]
  simpa [run, narrs, collapse] using key items empty [] h rfl

/-- **A prophetic report has no head gap**: the Prophet heads it, and a marker
above the first named narrator falls on the link from the Prophet (*irsāl*). -/
theorem prophetic_head (src : List Item) : (run (source src true)).1.headGap = 0 := by
  simpa [source, ors_nil, markers] using head_gap (pre := []) (r := -1) (post := src.reverse)
    (by simp)

/-- Equal neighbours with a gap between them, decided. -/
def wfB : List Int → List Nat → Bool
  | a :: b :: r, l :: ls => (a != b || l != 0) && wfB (b :: r) ls
  | _, _ => true

theorem wfB_iff : ∀ path links, wfB path links = true ↔ WF path links
  | a :: b :: r, l :: ls => by
    simp only [wfB, WF, Bool.and_eq_true, Bool.or_eq_true, bne_iff_ne, ne_eq, wfB_iff (b :: r) ls]
    constructor
    · rintro ⟨h | h, w⟩ <;> exact ⟨fun e => by simp_all, w⟩
    · rintro ⟨h, w⟩; exact ⟨by by_cases e : a = b <;> simp_all, w⟩
  | [], _ => by simp [wfB, WF]
  | [_], _ => by simp [wfB, WF]
  | _ :: _ :: _, [] => by simp [wfB, WF]

end Isnad.Normalize
