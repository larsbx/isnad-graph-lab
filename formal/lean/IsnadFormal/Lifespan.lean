import IsnadFormal.Classify

/-!
# A narrator's life as bounds, and why they are sound

`isnad_graph.lifespan.lifespans` and `estimate`, transcribed. The evidence for
one narrator is what the source records — a death year or range, a birth year
or range, an age at death — and, for a narrator without a recorded death, the
death interval of his ṭabaqa (the central 95% of its recorded deaths, when it
has enough). The parsing of the source's strings and the ṭabaqa quantiles are
inputs here, checked by conformance.

The bounds are:

* death: the recorded range, else the ṭabaqa's interval;
* birth: the recorded range; else, with a recorded death and an age, the
  death range shifted back by the age; else `[death_lo − 120, death_hi]`
  (nobody lived longer than 120 years).

This file proves them sound in two strengths:

* `documented_sound`: under the recorded evidence alone, every true birth and
  death lies within the *documented* bounds (a birth by record or age, a
  recorded death); so `Classify.chronology`'s `impossible` is sound against
  the evidence itself (`impossible_sound_evidence`);
* `bounds_sound`: under the evidence and the two stated assumptions (a life
  of at most 120 years; an unrecorded death within its ṭabaqa's interval),
  every bound holds; so `implausible` too rules out every life the evidence
  and the assumptions allow (`refuted_sound_assumed`).

Also: a birth recorded after the recorded death fits no life at all
(`conflict_unsatisfiable`), and the point estimates lie within the bounds
(`estimate_within`).
-/

namespace Isnad.Lifespan

def lMax : Int := 120
def ageTol : Int := 2
def typicalLife : Int := 80

/-- What the source records of one narrator, and his ṭabaqa's death interval. -/
structure Evidence where
  death : Option (Int × Int)
  birth : Option (Int × Int)
  age : Option Int
  tabaqa : Option (Int × Int)
  deriving Repr

inductive BirthBasis where
  | recorded | age | prior | none
  deriving DecidableEq, Repr

inductive DeathBasis where
  | recorded | tabaqa | none
  deriving DecidableEq, Repr

structure Span where
  birthLo : Option Int
  birthHi : Option Int
  deathLo : Option Int
  deathHi : Option Int
  birthBasis : BirthBasis
  deathBasis : DeathBasis
  conflict : Bool
  deriving Repr

namespace Evidence

/-- The death interval used: recorded, else the ṭabaqa's. -/
def deathRange (e : Evidence) : Option (Int × Int) :=
  match e.death with
  | some p => some p
  | none => e.tabaqa

/-- An age with a recorded death dates the birth. -/
def aged (e : Evidence) : Option (Int × (Int × Int)) :=
  match e.age, e.death with
  | some a, some d => some (a, d)
  | _, _ => none

def span (e : Evidence) : Span where
  birthLo := match e.birth, e.aged, e.deathRange with
    | some (lo, _), _, _ => some lo
    | none, some (a, (lo, _)), _ => some (lo - a)
    | none, none, some (lo, _) => some (lo - lMax)
    | none, none, none => none
  birthHi := match e.birth, e.aged, e.deathRange with
    | some (_, hi), _, _ => some hi
    | none, some (a, (_, hi)), _ => some (hi - a)
    | none, none, some (_, hi) => some hi
    | none, none, none => none
  deathLo := e.deathRange.map (·.1)
  deathHi := e.deathRange.map (·.2)
  birthBasis := match e.birth, e.aged, e.deathRange with
    | some _, _, _ => .recorded
    | none, some _, _ => .age
    | none, none, some _ => .prior
    | none, none, none => .none
  deathBasis := match e.death, e.tabaqa with
    | some _, _ => .recorded
    | none, some _ => .tabaqa
    | none, none => .none
  conflict := match e.birth, e.death with
    | some (blo, bhi), some (dlo, dhi) =>
      decide (blo > dhi) || match e.age with
        | some a => decide ((dlo + dhi - (blo + bhi) - 2 * a).natAbs > 2 * ageTol)
        | none => false
    | _, _ => false

/-- True dates `b`, `d` the recorded evidence allows. -/
def allows (e : Evidence) (b d : Int) : Prop :=
  (∀ lo hi, e.death = some (lo, hi) → lo ≤ d ∧ d ≤ hi) ∧
  (∀ lo hi, e.birth = some (lo, hi) → lo ≤ b ∧ b ≤ hi) ∧
  (∀ a, e.age = some a → d - b = a)

/-- The two assumptions beyond the evidence. -/
def assumed (e : Evidence) (b d : Int) : Prop :=
  b ≤ d ∧ d - b ≤ lMax ∧ (e.death = none → ∀ lo hi, e.tabaqa = some (lo, hi) → lo ≤ d ∧ d ≤ hi)

/-- Every recorded or ṭabaqa interval is ordered (`parse_years` gives `(min, max)`). -/
def ordered (e : Evidence) : Prop :=
  (∀ lo hi, e.death = some (lo, hi) → lo ≤ hi) ∧ (∀ lo hi, e.birth = some (lo, hi) → lo ≤ hi) ∧
  (∀ lo hi, e.tabaqa = some (lo, hi) → lo ≤ hi)

end Evidence

/-- A bound holds of a value. -/
def Within (lo hi : Option Int) (x : Int) : Prop := (∀ v, lo = some v → v ≤ x) ∧ (∀ v, hi = some v → x ≤ v)

def Span.documentedBirth (s : Span) : Bool := s.birthBasis == .recorded || s.birthBasis == .age

/-! ## Soundness -/

open Evidence

/-- **Under the recorded evidence alone, the documented bounds hold.** -/
theorem documented_sound {e : Evidence} {b d : Int} (h : e.allows b d) :
    (e.span.documentedBirth = true → Within e.span.birthLo e.span.birthHi b) ∧
    (e.span.deathBasis = .recorded → Within e.span.deathLo e.span.deathHi d) := by
  obtain ⟨hd, hb, ha⟩ := h
  constructor
  · intro hdoc
    cases hbr : e.birth with
    | some p =>
      obtain ⟨lo, hi⟩ := p
      have := hb lo hi hbr
      simp only [span, hbr]; refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
    | none =>
      cases hag : e.aged with
      | some q =>
        obtain ⟨a, dlo, dhi⟩ := q
        have hq : e.age = some a ∧ e.death = some (dlo, dhi) := by
          unfold aged at hag; split at hag <;> simp_all
        have := hd dlo dhi hq.2; have := ha a hq.1
        simp only [span, hbr, hag]; refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
      | none =>
        simp [span, hbr, hag, Span.documentedBirth] at hdoc
        split at hdoc <;> simp_all
  · intro hrec
    cases hdr : e.death with
    | some p =>
      obtain ⟨lo, hi⟩ := p
      have := hd lo hi hdr
      simp only [span, deathRange, hdr, Option.map_some]
      refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
    | none => simp [span, hdr] at hrec; split at hrec <;> simp_all

/-- **Under the evidence and the two assumptions, every bound holds.** -/
theorem bounds_sound {e : Evidence} {b d : Int} (h : e.allows b d) (hA : e.assumed b d) :
    Within e.span.birthLo e.span.birthHi b ∧ Within e.span.deathLo e.span.deathHi d := by
  obtain ⟨hbd, hl, ht⟩ := hA
  have hdeath : Within e.span.deathLo e.span.deathHi d := by
    cases hdr : e.death with
    | some p =>
      obtain ⟨lo, hi⟩ := p
      have := h.1 lo hi hdr
      simp only [span, deathRange, hdr, Option.map_some]
      refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
    | none =>
      cases htr : e.tabaqa with
      | some p =>
        obtain ⟨lo, hi⟩ := p
        have := ht hdr lo hi htr
        simp only [span, deathRange, hdr, htr, Option.map_some]
        refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
      | none => simp [span, deathRange, hdr, htr, Within]
  refine ⟨?_, hdeath⟩
  cases hbr : e.birth with
  | some p => exact (documented_sound h).1 (by simp [span, hbr, Span.documentedBirth])
  | none =>
    cases hag : e.aged with
    | some q => exact (documented_sound h).1 (by simp [span, hbr, hag, Span.documentedBirth])
    | none =>
      cases hdr : e.deathRange with
      | none => simp [span, hbr, hag, hdr, Within]
      | some p =>
        obtain ⟨lo, hi⟩ := p
        have hw : Within (some lo) (some hi) d := by
          simpa [span, hdr] using hdeath
        have := hw.1 lo rfl; have := hw.2 hi rfl
        simp only [span, hbr, hag, hdr]
        refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> unfold lMax at * <;> omega

/-! ## The chronology verdicts, sound against the evidence -/

/-- The graph's view of a span, as `Classify` reads it. -/
def Span.life (s : Span) : Life :=
  { bLo := s.birthLo, dLo := s.deathLo, dHi := s.deathHi, bDoc := s.documentedBirth,
    dRec := s.deathBasis == .recorded, conflict := s.conflict }

theorem documents_of_allows {e : Evidence} {b d : Int} (h : e.allows b d) : e.span.life.documents b d := by
  have hs := documented_sound h
  refine ⟨fun v hd hv => (hs.1 hd).1 v hv, fun v hr hv => (hs.2 (by simpa [Span.life] using hr)).2 v hv⟩

/-- **`impossible` is sound against the recorded evidence.** If the graph calls
a link impossible, no dates the two biographies' records allow make the two
contemporaries. -/
theorem impossible_sound_evidence {et es : Evidence}
    (h : chronology et.span.life es.span.life = .impossible) {bt dt bs ds : Int}
    (ht : et.allows bt dt) (hs : es.allows bs ds) : ¬ muasara bt dt bs ds :=
  impossible_sound h (documents_of_allows ht) (documents_of_allows hs)

/-- **`implausible` and `impossible` are sound under the assumptions.** If the
bounds with the 120-year prior and the ṭabaqa refute a link, no lives that the
evidence and the assumptions allow make the two contemporaries. -/
theorem refuted_sound_assumed {et es : Evidence} (h : refutes false et.span.life es.span.life = true)
    {bt dt bs ds : Int} (ht : et.allows bt dt) (hta : et.assumed bt dt) (hs : es.allows bs ds)
    (hsa : es.assumed bs ds) : ¬ muasara bt dt bs ds := by
  have wt := bounds_sound ht hta
  have ws := bounds_sound hs hsa
  unfold refutes Life.birth Life.death at h
  simp only [Bool.false_and, ite_false, Bool.false_eq_true] at h
  unfold muasara
  rcases Bool.or_eq_true _ _ ▸ h with h1 | h1
  · obtain ⟨x, y, hx, hy, hxy⟩ := gtOpt_true h1
    have := ws.1.1 x hx; have := wt.2.2 y hy; omega
  · obtain ⟨x, y, hx, hy, hxy⟩ := gtOpt_true h1
    have := wt.1.1 x hx; have := ws.2.2 y hy; omega

/-- **A birth recorded after the recorded death fits no life.** -/
theorem conflict_unsatisfiable {e : Evidence} {blo bhi dlo dhi : Int} (hb : e.birth = some (blo, bhi))
    (hd : e.death = some (dlo, dhi)) (hgt : blo > dhi) : ¬ ∃ b d, e.allows b d ∧ b ≤ d := by
  rintro ⟨b, d, ⟨h1, h2, -⟩, hbd⟩
  have := h1 dlo dhi hd; have := h2 blo bhi hb; omega

/-! ## Point estimates -/

/-- Twice the point estimates (`estimate`), so that they stay integral: the
documented birth's midpoint, else the death's midpoint less `typicalLife`. -/
def Span.birthEst2 (s : Span) : Option Int :=
  if s.documentedBirth then (s.birthLo.bind fun lo => s.birthHi.map fun hi => lo + hi)
  else (s.deathLo.bind fun lo => s.deathHi.map fun hi => lo + hi - 2 * typicalLife)

def Span.deathEst2 (s : Span) : Option Int := s.deathLo.bind fun lo => s.deathHi.map fun hi => lo + hi

/-- **The point estimates lie within the bounds.** -/
theorem estimate_within {e : Evidence} (ho : e.ordered) :
    (∀ x, e.span.deathEst2 = some x → Within (e.span.deathLo.map (2 * ·)) (e.span.deathHi.map (2 * ·)) x) ∧
    (∀ x, e.span.birthEst2 = some x → Within (e.span.birthLo.map (2 * ·)) (e.span.birthHi.map (2 * ·)) x) := by
  obtain ⟨hod, hob, hot⟩ := ho
  have hdr : ∀ lo hi, e.deathRange = some (lo, hi) → lo ≤ hi := fun lo hi h => by
    unfold deathRange at h
    cases hd : e.death with
    | some p => rw [hd] at h; simp at h; exact hod lo hi (h ▸ hd)
    | none => rw [hd] at h; simp at h; exact hot lo hi h
  constructor
  · intro x hx
    simp only [Span.deathEst2, span] at hx
    cases h : e.deathRange with
    | none => simp [h] at hx
    | some p =>
      obtain ⟨lo, hi⟩ := p
      have := hdr lo hi h
      simp only [h, Option.map_some, Option.bind_some, Option.some.injEq] at hx; subst hx
      simp only [span, h, Option.map_some]
      refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
  · intro x hx
    cases hbr : e.birth with
    | some p =>
      obtain ⟨lo, hi⟩ := p
      have := hob lo hi hbr
      simp only [Span.birthEst2, span, hbr, Span.documentedBirth, beq_self_eq_true, Bool.true_or,
        ite_true, Option.map_some, Option.bind_some, Option.some.injEq] at hx
      subst hx
      simp only [span, hbr, Option.map_some]
      refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
    | none =>
      cases hag : e.aged with
      | some q =>
        obtain ⟨a, dlo, dhi⟩ := q
        have hd : e.death = some (dlo, dhi) := by unfold aged at hag; split at hag <;> simp_all
        have := hod dlo dhi hd
        simp only [Span.birthEst2, span, hbr, hag, Span.documentedBirth] at hx
        simp at hx; subst hx
        simp only [span, hbr, hag, Option.map_some]
        refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> omega
      | none =>
        cases h : e.deathRange with
        | none => simp [Span.birthEst2, span, hbr, hag, h, Span.documentedBirth] at hx
        | some p =>
          obtain ⟨lo, hi⟩ := p
          have := hdr lo hi h
          simp [Span.birthEst2, span, hbr, hag, h, Span.documentedBirth] at hx; subst hx
          simp only [span, hbr, hag, h, Option.map_some]
          refine ⟨fun v hv => ?_, fun v hv => ?_⟩ <;> simp at hv <;> unfold lMax typicalLife at * <;>
            omega

end Isnad.Lifespan
