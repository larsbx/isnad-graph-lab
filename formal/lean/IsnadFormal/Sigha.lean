import IsnadFormal.Tadlis

/-!
# The transmission formulas

`isnad_graph.sigha`, the part that reads one gap of text between two names:
the lexicon of formulas, `_lookup`, `_last_formula` and `read_gap` (on the
normalized tokens; `arabic.normalize` is an input), and the part that maps
readings onto a chain: `link_modes` and `borrowed_modes`. The rules that
combine the gaps of a whole isnad (`transmission_modes`, rules 1–5) are not
transcribed (roadmap P2.14).

Proved: every mode has one class, and the *ambiguous* class — what
`tadlisDefect` reads — is exactly ʿan, anna, qāla, dhakara and rawā
(`ambiguous_iff`); the lexicon is a function (no word under two modes,
`words_functional`) and stripping a proclitic wa- or fa- never changes a word's
mode (`proclitic_consistent`); a link mode read from the report itself is
never overwritten by a borrowed one, borrowing only fills unread links, and
the borrowed count is exactly the links it changed (`borrowed_spec`). The
conformance runner checks the lexicon against Python's, and the reader and
the mapping on seeded inputs.
-/

namespace Isnad.Sigha

/-- `sigha.Mode`, in its order. -/
inductive Mode where
  | unread | sama | tahdith | ikhbar | qiraa | liqa | kitaba | ijaza | wijada
  | an | anna | qala | dhakara | rawa
  deriving DecidableEq, Repr

namespace Mode

def all : List Mode :=
  [unread, sama, tahdith, ikhbar, qiraa, liqa, kitaba, ijaza, wijada, an, anna, qala, dhakara, rawa]

def code (m : Mode) : Nat := all.idxOf m

def ofCode (n : Nat) : Mode := all.getD n unread

/-- `sigha.mode_class`. -/
def cls : Mode → ModeClass
  | sama | tahdith | ikhbar | qiraa | liqa => .explicit
  | kitaba | ijaza | wijada => .written
  | an | anna | qala | dhakara | rawa => .ambiguous
  | unread => .unread

theorem ofCode_code (m : Mode) : ofCode m.code = m := by cases m <;> rfl

/-- **The ambiguous formulas** are exactly ʿan, anna, qāla, dhakara and rawā. -/
theorem ambiguous_iff (m : Mode) : m.cls = .ambiguous ↔ m ∈ [an, anna, qala, dhakara, rawa] := by
  cases m <;> decide

end Mode

/-! ## The lexicon (normalized forms) -/

def words : List (String × Mode) := [
  ("سمعت", .sama), ("سمع", .sama), ("سمعنا", .sama), ("سمعته", .sama), ("سمعا", .sama),
  ("املاء", .sama), ("املي", .sama), ("حدثنا", .tahdith), ("حدثني", .tahdith),
  ("حدثتني", .tahdith), ("حدثتنا", .tahdith), ("حدثناه", .tahdith), ("حدثنيه", .tahdith),
  ("ثنا", .tahdith), ("نا", .tahdith), ("ثني", .tahdith), ("قثنا", .tahdith), ("حدثهم", .tahdith),
  ("حدث", .tahdith), ("يحدثنا", .tahdith), ("اخبرنا", .ikhbar), ("اخبرني", .ikhbar),
  ("اخبرتني", .ikhbar), ("اخبرتنا", .ikhbar), ("اخبرناه", .ikhbar), ("انا", .ikhbar),
  ("ابنا", .ikhbar), ("انبا", .ikhbar), ("انبانا", .ikhbar), ("انباني", .ikhbar),
  ("نبانا", .ikhbar), ("نبا", .ikhbar), ("اخبرهم", .ikhbar), ("سالت", .liqa), ("رايت", .liqa),
  ("اتيت", .liqa), ("شهدت", .liqa), ("لقيت", .liqa), ("اجاز", .ijaza), ("اجازه", .ijaza),
  ("وجدت", .wijada), ("عن", .an), ("ان", .anna), ("انه", .anna), ("انها", .anna), ("انهم", .anna),
  ("انهما", .anna), ("قال", .qala), ("قالت", .qala), ("قالا", .qala), ("قالوا", .qala),
  ("يقول", .qala), ("تقول", .qala), ("ذكر", .dhakara), ("يذكر", .dhakara), ("ذكره", .dhakara),
  ("روي", .rawa), ("يروي", .rawa), ("رواه", .rawa), ("يرويه", .rawa)]

def phrases : List ((String × String) × Mode) := [
  (("قرات", "علي"), .qiraa), (("قرئ", "علي"), .qiraa), (("قراءه", "عليه"), .qiraa),
  (("بقراءتي", "عليه"), .qiraa), (("دخلت", "علي"), .liqa), (("كتب", "الي"), .kitaba),
  (("كتب", "الينا"), .kitaba), (("كتب", "اليه"), .kitaba)]

def postVerbs : List (String × Mode) := [
  ("حدثه", .tahdith), ("حدثها", .tahdith), ("حدثهم", .tahdith), ("اخبره", .ikhbar),
  ("اخبرها", .ikhbar), ("اخبرهم", .ikhbar), ("اخبرتهم", .ikhbar), ("انباه", .ikhbar)]

def kin : List String := [
  "ابيه", "ابيها", "اخته", "اخيه", "امه", "امها", "جدته", "جده", "جدها", "خاله", "عمته", "عمه",
  "مولاه"]

def conjunctions : List String := ["", "او", "و"]

def tahwilMark : String := "ح"

/-! ## Reading one gap -/

def lookupIn {α : Type} (l : List (String × α)) (t : String) : Option α :=
  (l.find? (·.1 == t)).map (·.2)

def lookupWord (t : String) : Option Mode := lookupIn words t

/-- The token without its first letter. -/
def dropFirst (t : String) : String := String.ofList (t.toList.drop 1)

/-- `_lookup`: the word, or the word after a proclitic wa- or fa-. -/
def lookup (t : String) : Option Mode :=
  match lookupWord t with
  | some m => some m
  | none => if (t.startsWith "و" || t.startsWith "ف") && t.length > 2 then lookupWord (dropFirst t) else none

/-- The formula at token `i`: a two-word phrase starting there, else a word. -/
def formulaAt (ts : List String) (i : Nat) : Option Mode :=
  let phrase := match ts[i]?, ts[i + 1]? with
    | some a, some b => (phrases.find? (·.1 == (a, b))).map (·.2)
    | _, _ => none
  match phrase with
  | some m => some m
  | none => ts[i]?.bind lookup

/-- `_last_formula`: the last formula in the gap, else unread. -/
def lastFormula (ts : List String) : Mode :=
  ((List.range ts.length).reverse.findSome? (formulaAt ts)).getD .unread

structure Gap where
  mode : Mode
  post : Option Mode
  tahwil : Bool
  conjunction : Bool
  kin : Option (Mode × Mode)
  deriving DecidableEq, Repr

/-- `read_gap`, on the normalized tokens. -/
def readGap (ts : List String) : Gap :=
  let stripped := ts.map fun t => if t.startsWith "حو" then dropFirst t else t
  { mode := lastFormula stripped
    post := stripped.head?.bind (lookupIn postVerbs)
    tahwil := ts.contains tahwilMark || ts.any fun t => t.startsWith "حو" && (lookup (dropFirst t)).isSome
    conjunction := conjunctions.contains (" ".intercalate ts)
    kin := (stripped.findIdx? kin.contains).map fun k =>
      (lastFormula (stripped.take k), lastFormula (stripped.drop (k + 1))) }

/-! ## The lexicon is a function -/

/-- **No word is listed under two modes.** -/
theorem words_functional : (words.map (·.1)).Nodup := by decide

/-- The words that begin with a proclitic letter (wa- or fa-) and are longer than
two letters, with that letter dropped. The conformance runner checks this is
exactly what `lookup` strips from the lexicon. -/
def procliticWords : List (String × String) := [("وجدت", "جدت")]

def procliticWordsComputed : List (String × String) :=
  (words.filter fun p => (p.1.startsWith "و" || p.1.startsWith "ف") && p.1.length > 2).map
    fun p => (p.1, dropFirst p.1)

/-- **A proclitic never changes a word's mode**: no proclitic-initial word, with
its letter dropped, is another word of a different mode. -/
theorem proclitic_consistent :
    ∀ p ∈ procliticWords, ∀ m, lookupIn words p.1 = some m →
      lookupWord p.2 = none ∨ lookupWord p.2 = some m := by decide

/-! ## Mapping readings onto a chain -/

/-- The compiler as a student (`sigha.COMPILER`). -/
def compiler : Int := -2

def lookupPair (pairs : List ((Int × Int) × Mode)) (k : Int × Int) : Option Mode :=
  (pairs.find? (·.1 == k)).map (·.2)

/-- `link_modes`: each link's mode, teacher → student, apex first; a link over an
unnamed relative takes the two modes read around him (rule 6). -/
def linkModes (path : List Int) (pairs : List ((Int × Int) × Mode))
    (hops : List ((Int × Int) × (Mode × Mode))) : List Mode :=
  let last := path.getLast?
  let get (s t : Int) : Option Mode :=
    match lookupPair pairs (s, t) with
    | some m => some m
    | none => if some s = last then lookupPair pairs (compiler, t) else none
  let direct := (path.zip path.tail).map fun (t, s) => get s t
  let modes := (List.range direct.length).foldl (fun ms j =>
    if j = 0 then ms else
    match (hops.find? (·.1 == (path.getD (j + 1) 0, path.getD (j - 1) 0))).map (·.2) with
    | some (a, b) =>
      if (direct.getD j none).isNone && (direct.getD (j - 1) none).isNone
      then (ms.set j (some a)).set (j - 1) (some b) else ms
    | none => ms) direct
  modes.map (·.getD .unread)

/-- `borrowed_modes`: the report's own modes, unread links filled from the
neighbours in turn; and how many links were filled. -/
def borrowed (own : List Mode) (others : List (List Mode)) : List Mode × Nat :=
  let filled := others.foldl (fun f o => List.zipWith (fun m x => if m = .unread then x else m) f o) own
  (filled, ((own.zip filled).filter fun (a, b) => a ≠ b).length)

theorem zipWith_fill_getElem? {f o : List Mode} {i : Nat} (h : f.length = o.length) :
    (List.zipWith (fun m x => if m = Mode.unread then x else m) f o)[i]? =
      (f[i]?).bind fun m => if m = Mode.unread then o[i]? else some m := by
  induction f generalizing o i with
  | nil => cases o <;> simp_all
  | cons a f ih =>
    cases o with
    | nil => simp at h
    | cons b o =>
      cases i with
      | zero => by_cases ha : a = Mode.unread <;> simp [ha]
      | succ i => simp only [List.zipWith_cons_cons, List.getElem?_cons_succ]; exact ih (by simpa using h)

/-- **What the report itself reads is never overwritten, and borrowing only
fills unread links.** -/
theorem borrowed_spec (own : List Mode) (others : List (List Mode))
    (hl : ∀ o ∈ others, o.length = own.length) :
    (borrowed own others).1.length = own.length ∧
    (∀ (i : Nat) m, own[i]? = some m → m ≠ Mode.unread → (borrowed own others).1[i]? = some m) ∧
    (∀ i : Nat, own[i]? ≠ (borrowed own others).1[i]? → own[i]? = some Mode.unread) := by
  suffices ∀ (os : List (List Mode)) (f : List Mode), (∀ o ∈ os, o.length = own.length) →
      f.length = own.length → (∀ (i : Nat) m, own[i]? = some m → m ≠ Mode.unread → f[i]? = some m) →
      (∀ i : Nat, own[i]? ≠ f[i]? → own[i]? = some Mode.unread) →
      let g := os.foldl (fun f o => List.zipWith (fun m x => if m = Mode.unread then x else m) f o) f
      g.length = own.length ∧ (∀ (i : Nat) m, own[i]? = some m → m ≠ Mode.unread → g[i]? = some m) ∧
        (∀ i : Nat, own[i]? ≠ g[i]? → own[i]? = some Mode.unread) from
    this others own hl rfl (fun _ _ h _ => h) (fun _ h => absurd rfl h)
  intro os
  induction os with
  | nil => intro f _ hf h1 h2; exact ⟨hf, h1, h2⟩
  | cons o os ih =>
    intro f ho hf h1 h2
    have hlen : f.length = o.length := by rw [hf, ho o (by simp)]
    apply ih _ (fun o' h => ho o' (by simp [h]))
    · simp [List.length_zipWith, hf, ← hlen]
    · intro i m hm hu
      rw [zipWith_fill_getElem? hlen, h1 i m hm hu]; simp [hu]
    · intro i hne
      rw [zipWith_fill_getElem? hlen] at hne
      by_cases hfi : own[i]? = f[i]?
      · cases hf' : f[i]? with
        | none =>
          simp [hf'] at hne
          have : i < f.length := hf ▸ hne
          simp [List.getElem?_eq_getElem this] at hf'
        | some m =>
          by_cases hu : m = Mode.unread
          · rw [hfi, hf', hu]
          · exact (hne (by rw [hfi, hf']; simp [hu])).elim
      · exact h2 i hfi

end Isnad.Sigha
