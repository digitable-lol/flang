import Semantics.Positions

namespace «Эталон».«Образ»
open «Д64»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

theorem call_result {P : «Программа»} {f : String} {g : «Функция»} {args : List «Выр»}
    {ρ : «Среда»} {vs : List «Зн»} {v : «Зн»} {m : Nat}
    (hg : «функцияПрограммы» P f = some g)
    (ha : «вычВсе» («выч» P m) ρ args = .ok vs)
    (hv : «выч» P (m+1) ρ (.«вызов» f args) = .ok v) :
    «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v := by
  obtain ⟨k,hk,_,hr⟩ := «вызов-тело» P (m+1) f vs v g hg
    («вызов-литералами» P m ρ f args vs ha hv)
  cases hk
  exact hr

def recSize (f x h t : String) : «Выр» :=
  .«разбор» (.«имя» x)
    [(.«пусто»,num 0),(.«звено» (some h) (some t),
      .«двучлен» "add" (num 1) (.«вызов» f [.«имя» t]))]

def prepending (a x : String) : «Выр» := .«форма» "приписать" [.«имя» a,.«имя» x]

def inserting (name push a x h t : String) (c : «Выр») : «Выр» :=
  .«разбор» (.«имя» x)
    [(.«пусто»,.«список» [.«имя» a]),
     (.«звено» (some h) (some t), .«если» c
      (.«вызов» push [.«имя» a,.«имя» x])
      (.«вызов» push [.«имя» h,.«вызов» name [.«имя» a,.«имя» t]]))]

def sizeBy (f x : String) : «Выр» := .«вызов» f [.«имя» x]
def grows (f r x : String) : «Выр» := .«двучлен» "eq" (sizeBy f r) (.«двучлен» "add" (sizeBy f x) (num 1))

theorem recSize_ok (P : «Программа») (g : «Функция») (f x h t : String)
    (hg : «функцияПрограммы» P f = some g) (hp : g.«параметры» = [x])
    (hb : g.«тело» = recSize f x h t) (hht : h ≠ t)
    (xs : List «Зн») (hx : xs.length ≤ 2^53) (m : Nat) (v : «Зн»)
    (hv : «выч» P m [(x,.«список» xs)] g.«тело» = .ok v) :
    v = .«число» («изЦелого» xs.length) := by
  induction xs generalizing m v with
  | nil =>
    have hv' := «топливо-моно» P (show m ≤ m+2 by omega) _ _ hv (by simp)
    simp [hb, recSize, step, «шаг», «найти», «разобрать», «подходит», «вставить»,
      num, bind, Except.bind] at hv'
    exact hv'.symm
  | cons y ys ih =>
    rw [List.length_cons] at hx ⊢
    let env : «Среда» := [(h,y),(t,.«список» ys),(x,.«список» (y::ys))]
    have hv' := «топливо-моно» P (show m ≤ m+4 by omega) _ _ hv (by simp)
    have hstep : «выч» P (m+3) env (.«двучлен» "add" (num 1) (.«вызов» f [.«имя» t])) = .ok v := by
      rw [hb,recSize,step,«шаг»] at hv'
      have hl : «выч» P (m+3) [(x,.«список» (y::ys))] (.«имя» x) =
          .ok (.«список» (y::ys)) := by simp [step, «шаг», «найти»]
      rw [hl] at hv'
      exact hv'
    have one : «выч» P (m+2) env (num 1) = .ok (.«число» («изЦелого» 1)) := rfl
    rw [step,«шаг»,one] at hstep
    cases hc : «выч» P (m+2) env (.«вызов» f [.«имя» t]) with
    | error err => rw [hc] at hstep; cases hstep
    | ok w =>
      have ha : «вычВсе» («выч» P (m+1)) env [.«имя» t] = .ok [.«список» ys] := by
        simp [step, «шаг», «найти», env, hht, «вычВсе», bind, Except.bind, pure, Except.pure]
      have hr := call_result hg ha hc
      rw [hp] at hr
      have hw := ih (by omega) _ w hr
      rw [hc,hw] at hstep
      have hadd := «сложение-чисел» 1 ys.length (by omega)
      have hh := (Except.ok.inj (hstep.symm.trans hadd))
      simpa [Int.add_comm] using hh

theorem prepending_ok (P : «Программа») (g : «Функция») (a x : String)
    (hp : g.«параметры» = [a,x]) (hb : g.«тело» = prepending a x) (hax : a ≠ x)
    (u : «Зн») (xs : List «Зн») (m : Nat) (v : «Зн»)
    (hv : «выч» P m («привязать» g.«параметры» [u,.«список» xs]) g.«тело» = .ok v) :
    v = .«список» (u :: xs) := by
  have hv' := «топливо-моно» P (show m ≤ m+2 by omega) _ _ hv (by simp)
  simp [hp, hb, prepending, step, «шаг», «найти», hax, «вычВсе», «привязать», «форма»,
    bind, Except.bind, pure, Except.pure] at hv'
  exact hv'.symm
theorem inserting_ok (P : «Программа») (g k : «Функция») (name push a x h t b y : String) (c : «Выр»)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [a,x])
    (hb : g.«тело» = inserting name push a x h t c) (hax : a ≠ x) (hha : h ≠ a) (hta : t ≠ a)
    (hhx : h ≠ x) (htx : t ≠ x) (hht : h ≠ t)
    (hk : «функцияПрограммы» P push = some k) (hkP : k.«параметры» = [b,y])
    (hkB : k.«тело» = prepending b y) (hby : b ≠ y)
    (u : «Зн») (xs : List «Зн») (m : Nat) (v : «Зн»)
    (hv : «выч» P m [(a,u),(x,.«список» xs)] g.«тело» = .ok v) :
    ∃ ys : List «Зн», v = .«список» ys ∧ ys.length = xs.length + 1 := by
  induction xs generalizing m v with
  | nil =>
    have hv' := «топливо-моно» P (show m ≤ m+3 by omega) _ _ hv (by simp)
    simp [hb, inserting, step, «шаг», «найти», hax, «разобрать», «подходит», «вставить»,
      «вычВсе», bind, Except.bind, pure, Except.pure] at hv'
    exact ⟨_,hv'.symm,rfl⟩
  | cons z zs ih =>
    let env : «Среда» := [(h,z),(t,.«список» zs),(a,u),(x,.«список» (z::zs))]
    have hv' := «топливо-моно» P (show m ≤ m+5 by omega) _ _ hv (by simp)
    let recCall := «Выр».«вызов» name [.«имя» a,.«имя» t]
    have hstep : «выч» P (m+4) env (.«если» c (.«вызов» push [.«имя» a,.«имя» x])
        (.«вызов» push [.«имя» h, recCall])) = .ok v := by
      rw [hb,inserting,step,«шаг»] at hv'
      have hl : «выч» P (m+4) [(a,u),(x,.«список» (z::zs))] (.«имя» x) =
          .ok (.«список» (z::zs)) := by simp [step, «шаг», «найти», hax]
      rw [hl] at hv'
      exact hv'
    rw [step,«шаг»] at hstep
    cases hc : «выч» P (m+3) env c with
    | error err => rw [hc] at hstep; cases hstep
    | ok w =>
      rw [hc] at hstep
      cases w with
      | «признак» flag =>
        cases flag <;> simp only [bind, Except.bind] at hstep
        · have hh : «выч» P (m+2) env (.«имя» h) = .ok z := by simp [step, «шаг», env, «найти»]
          cases hr : «выч» P (m+2) env recCall with
          | error err =>
            rw [step, «шаг», «вычВсе», hh] at hstep
            simp only [«вычВсе», hr, bind, Except.bind] at hstep
            cases hstep
          | ok w =>
            have ha : «вычВсе» («выч» P (m+1)) env [.«имя» a,.«имя» t] = .ok [u,.«список» zs] := by
              simp [step, «шаг», env, «найти», hha, hta, hht, «вычВсе», bind, Except.bind, pure, Except.pure]
            have hrec := call_result hg ha hr
            rw [hp] at hrec
            obtain ⟨ys,hy,hlen⟩ := ih _ w hrec
            subst w
            have hl : «вычВсе» («выч» P (m+2)) env [.«имя» h,recCall] = .ok [z,.«список» ys] := by
              simp only [«вычВсе», hh, hr, bind, Except.bind, pure, Except.pure]
            have hvv := prepending_ok P k b y hkP hkB hby z ys _ v (call_result hk hl hstep)
            exact ⟨_,hvv,by simp [hlen]⟩
        · have ha : «вычВсе» («выч» P (m+2)) env [.«имя» a,.«имя» x] = .ok [u,.«список» (z::zs)] := by
            simp [step, «шаг», env, «найти», hha, hta, hhx, htx, hax, «вычВсе», bind, Except.bind, pure, Except.pure]
          have hvv := prepending_ok P k b y hkP hkB hby u (z::zs) _ v (call_result hk ha hstep)
          exact ⟨_,hvv,rfl⟩
      | _ => cases hstep

structure SizeWitness (P : «Программа») (f : String) where
  g : «Функция»
  x : String
  h : String
  t : String
  hg : «функцияПрограммы» P f = some g
  hp : g.«параметры» = [x]
  hb : g.«тело» = recSize f x h t
  hht : h ≠ t

theorem sizeBy_ok (P : «Программа») (f x : String) (s : SizeWitness P f) (ρ : «Среда») (xs : List «Зн»)
    (hx : «найти» x ρ = some (.«список» xs)) (hlen : xs.length ≤ 2^53) (m : Nat) (v : «Зн»)
    (hv : «выч» P (m+2) ρ (sizeBy f x) = .ok v) : v = .«число» («изЦелого» xs.length) := by
  have ha : «вычВсе» («выч» P (m+1)) ρ [.«имя» x] = .ok [.«список» xs] := by
    simp [step, «шаг», «вычВсе», hx, bind, Except.bind, pure, Except.pure]
  have hr := call_result s.hg ha hv
  rw [s.hp] at hr
  exact recSize_ok P s.g f s.x s.h s.t s.hg s.hp s.hb s.hht xs hlen _ _ hr

theorem grows_ok (P : «Программа») (f r x : String) (s : SizeWitness P f) (ρ : «Среда»)
    (xs ys : List «Зн») (h : «найти» x ρ = some (.«список» xs)) (hr : r ≠ x)
    (hlen : ys.length = xs.length + 1) (hx : xs.length < 2^53) (m : Nat) (w : «Зн»)
    (hw : «выч» P m ((r,.«список» ys)::ρ) (grows f r x) = .ok w) : w = .«признак» true := by
  let env : «Среда» := (r,.«список» ys)::ρ
  have hw' := «топливо-моно» P (show m ≤ m+4 by omega) _ _ hw (by simp)
  rw [grows,step,«шаг»] at hw'
  cases hy : «выч» P (m+3) env (sizeBy f r) with
  | error err => rw [hy] at hw'; cases hw'
  | ok v =>
    rw [hy] at hw'
    have hsy := sizeBy_ok P f r s env ys (by simp [env, «найти»]) (by omega) (m+1) v hy
    simp only [bind, Except.bind] at hw'
    rw [step,«шаг»] at hw'
    cases hz : «выч» P (m+2) env (sizeBy f x) with
    | error err => rw [hz] at hw'; cases hw'
    | ok z =>
      have hsz := sizeBy_ok P f x s env xs (by simp [env, «найти», hr, h]) (by omega) m z hz
      have one : «выч» P (m+2) env (num 1) = .ok (.«число» («изЦелого» 1)) := rfl
      rw [hz,one,hsz,hsy,hlen] at hw'
      simp only [bind, Except.bind] at hw'
      have hadd : «двучлен» "add" (.«число» («изЦелого» xs.length)) (.«число» («изЦелого» 1)) =
          .ok (.«число» («изЦелого» (xs.length+1 : Nat))) := «сложение-чисел» xs.length 1 (by omega)
      rw [hadd] at hw'
      simp [«двучлен», «равны», «равен64»] at hw'
      exact hw'.symm

def readsSize (f : String) : List String → «Выр» → Bool
  | [x], .«разбор» (.«имя» a)
      [(.«пусто»,zero),(.«звено» (some h) (some t),
        .«двучлен» "add" one (.«вызов» name [.«имя» z]))] =>
    decide (x = a ∧ f = name ∧ t = z ∧ h ≠ t) && matchesExpr zero (num 0) && matchesExpr one (num 1)
  | _, _ => false

theorem size_witness (P : «Программа») (f : String) (g : «Функция»)
    (hg : «функцияПрограммы» P f = some g) (hs : readsSize f g.«параметры» g.«тело» = true) :
    Nonempty (SizeWitness P f) := by
  unfold readsSize at hs
  split at hs
  · rename_i x a zero h t one name z hp hb
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hs
    obtain ⟨⟨⟨rfl,rfl,rfl,hht⟩,hz⟩,ho⟩ := hs
    rw [same hz,same ho] at hb
    exact ⟨⟨g,x,h,t,hg,hp,hb,hht⟩⟩
  · cases hs

def readGoal (r x : String) : «Выр» → Option String
  | .«двучлен» "eq" (.«вызов» f [.«имя» y])
      (.«двучлен» "add" (.«вызов» g [.«имя» z]) one) =>
    if decide (r = y ∧ x = z ∧ f = g ∧ r ≠ x) && matchesExpr one (num 1) then some f else none
  | _ => none

theorem readGoal_ok (r x f : String) (q : «Выр») (h : readGoal r x q = some f) :
    q = grows f r x ∧ r ≠ x := by
  unfold readGoal at h
  split at h
  · split at h
    · rename_i ok
      cases h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at ok
      obtain ⟨⟨rfl,rfl,rfl,hx⟩,ho⟩ := ok
      rw [same ho]
      exact ⟨rfl,hx⟩
    · cases h
  · cases h

def prepends : List String → «Выр» → Bool
  | [a,x], body => decide (a ≠ x) && matchesExpr body (prepending a x)
  | _, _ => false

theorem prepends_ok (g : «Функция») (hp : prepends g.«параметры» g.«тело» = true) :
    ∃ a x, g.«параметры» = [a,x] ∧ g.«тело» = prepending a x ∧ a ≠ x := by
  unfold prepends at hp
  split at hp
  · rename_i a x he
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hp
    exact ⟨a,x,he,same hp.2,hp.1⟩
  · cases hp

def inserts (P : «Программа») (name a x : String) : «Выр» → Bool
  | .«разбор» (.«имя» z)
      [(.«пусто»,.«список» [.«имя» aa]),
       (.«звено» (some h) (some t), .«если» _
        (.«вызов» p [.«имя» ab,.«имя» y])
        (.«вызов» p' [.«имя» h',.«вызов» f [.«имя» ac,.«имя» t']]))] =>
    decide (z = x ∧ aa = a ∧ ab = a ∧ y = x ∧ p' = p ∧ h' = h ∧ f = name ∧ ac = a ∧ t' = t ∧
      a ≠ x ∧ h ≠ a ∧ t ≠ a ∧ h ≠ x ∧ t ≠ x ∧ h ≠ t) &&
      match «функцияПрограммы» P p with
      | some k => prepends k.«параметры» k.«тело»
      | none => false
  | _ => false

theorem addsOne (P : «Программа») (name a x : String) (g : «Функция»)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [a,x])
    (h : prepends g.«параметры» g.«тело» || inserts P name a x g.«тело»)
    (u : «Зн») (xs : List «Зн») (m : Nat) (v : «Зн»)
    (hv : «выч» P m [(a,u),(x,.«список» xs)] g.«тело» = .ok v) :
    ∃ ys : List «Зн», v = .«список» ys ∧ ys.length = xs.length + 1 := by
  rcases Bool.or_eq_true _ _ |>.mp h with h | h
  · obtain ⟨b,y,he,hb,hby⟩ := prepends_ok g h
    have hh := hp.symm.trans he
    cases hh
    exact ⟨_,prepending_ok P g a x hp hb hby u xs m v (by rw [hp]; exact hv),rfl⟩
  · unfold inserts at h
    split at h
    · simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,hax,hha,hta,hhx,htx,hht⟩,hk⟩ := h
      split at hk
      · rename_i k he
        obtain ⟨b,y,hkP,hkB,hby⟩ := prepends_ok k hk
        exact inserting_ok P g k _ _ _ _ _ _ b y _ hg hp (by assumption)
          hax hha hta hhx htx hht he hkP hkB hby u xs m v hv
      · cases hk
    · cases h

def acceptsGrowth (P : «Программа») (name : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P name with
  | none => false
  | some g =>
    match g.«параметры»,g.«постусловия»[i]? with
    | [a,x], some q =>
      match readGoal q.«связка» x q.«выражение» with
      | none => false
      | some f =>
        match «функцияПрограммы» P f with
        | none => false
        | some k =>
          decide (a ≠ x) && readsSize f k.«параметры» k.«тело» &&
            (prepends g.«параметры» g.«тело» || inserts P name a x g.«тело»)
    | _, _ => false

theorem growthChecked (P : «Программа») (name : String) (i : Nat)
    (h : acceptsGrowth P name i = true) :
    ∃ g q a x, «функцияПрограммы» P name = some g ∧ g.«постусловия»[i]? = some q ∧
       g.«параметры» = [a,x] ∧ ∀ u xs, List.length xs < 2^53 → ∀ m n v w,
       «выч» P m [(a,u),(x,.«список» xs)] g.«тело» = .ok v →
       «выч» P n [(q.«связка»,v),(a,u),(x,.«список» xs)] q.«выражение» = .ok w →
       w = .«признак» true := by
  unfold acceptsGrowth at h
  split at h
  · cases h
  · rename_i g hg
    split at h
    · rename_i a x q hp hq
      split at h
      · cases h
      · rename_i f hf
        split at h
        · cases h
        · rename_i k hk
          simp only [Bool.and_eq_true, decide_eq_true_eq] at h
          obtain ⟨⟨hax,hs⟩,hbody⟩ := h
          obtain ⟨s⟩ := size_witness P f k hk hs
          obtain ⟨he,hr⟩ := readGoal_ok _ _ _ _ hf
          refine ⟨g,q,a,x,hg,hq,hp,?_⟩
          intro u xs hx m n v w hv hw
          obtain ⟨ys,hy,hlen⟩ := addsOne P name a x g hg hp hbody u xs m v hv
          rw [he,hy] at hw
          exact grows_ok P f q.«связка» x s [(a,u),(x,.«список» xs)] xs ys
            (by simp [«найти», hax]) hr hlen hx n w hw
    · cases h

#guard readsSize "len" ["xs"] (recSize "len" "xs" "h" "t")
#guard !readsSize "len" ["xs"] (recSize "other" "xs" "h" "t")
#guard !readsSize "len" ["xs"] (recSize "len" "xs" "h" "h")
#guard readGoal "r" "xs" (grows "len" "r" "xs") == some "len"
#guard (readGoal "r" "xs" (grows "len" "xs" "r")).isNone
#guard !inserts [] "f" "a" "xs" (inserting "f" "push" "a" "xs" "head" "tail" (flag true))
#guard prepends ["a","xs"] (prepending "a" "xs")
#guard !prepends ["a","xs"] (prepending "xs" "a")
end «Эталон».«Образ»
