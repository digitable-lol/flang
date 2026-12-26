import Semantics.Insertion
import Semantics.Json

namespace «Эталон».«Образ»
open «Д64»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

def stack : List «Зн» → «Зн»
  | [] => .«вариант» "Пусто" []
  | v :: vs => .«вариант» "Звено" [("голова",v),("хвост",stack vs)]

def stackMatch (x h t : String) (zero next : «Выр») : «Выр» :=
  .«разбор» (.«имя» x)
    [(.«вариант» "Пусто" [],zero),
     (.«вариант» "Звено" [("голова",h),("хвост",t)],next)]

def copyStack (name x h t : String) : «Выр» :=
  stackMatch x h t (.«конструктор» "Пусто" [])
    (.«конструктор» "Звено" [("голова",.«имя» h),("хвост",.«вызов» name [.«имя» t])])

theorem match_empty (P : «Программа») (m : Nat) (x h t : String) (ρ : «Среда») (zero next : «Выр») :
    «выч» P (m+2) ((x,stack [])::ρ) (stackMatch x h t zero next) =
      «выч» P (m+1) ((x,stack [])::ρ) zero := by
  simp [step, stackMatch, stack, «шаг», «найти», «разобрать», «подходит», «вставить», «связки»,
    bind, Except.bind, pure, Except.pure]

theorem match_head (P : «Программа») (m : Nat) (x h t : String) (ρ : «Среда») (zero next : «Выр»)
    (y : «Зн») (ys : List «Зн») :
    «выч» P (m+2) ((x,stack (y::ys))::ρ) (stackMatch x h t zero next) =
      «выч» P (m+1) ((h,y)::(t,stack ys)::(x,stack (y::ys))::ρ) next := by
  simp [step, stackMatch, stack, «шаг», «найти», «разобрать», «подходит», «вставить», «связки»,
    bind, Except.bind, pure, Except.pure]

theorem copyStack_ok (P : «Программа») (g : «Функция») (name x h t : String)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [x])
    (hb : g.«тело» = copyStack name x h t) (hht : h ≠ t)
    (xs : List «Зн») (m : Nat) (v : «Зн»)
    (hv : «выч» P m [(x,stack xs)] g.«тело» = .ok v) : v = stack xs := by
  induction xs generalizing m v with
  | nil =>
    have hv' := «топливо-моно» P (show m ≤ m+2 by omega) _ _ hv (by simp)
    rw [hb,copyStack,match_empty] at hv'
    cases hv'
    rfl
  | cons y ys ih =>
    let env : «Среда» := [(h,y),(t,stack ys),(x,stack (y::ys))]
    have hv' := «топливо-моно» P (show m ≤ m+4 by omega) _ _ hv (by simp)
    rw [hb,copyStack,match_head,step,«шаг»,«вычПоля»] at hv'
    have hh : «выч» P (m+2) env (.«имя» h) = .ok y := by simp [step, «шаг», env, «найти»]
    rw [hh] at hv'
    simp only [«вычПоля», bind, Except.bind] at hv'
    cases hc : «выч» P (m+2) env (.«вызов» name [.«имя» t]) with
    | error err => rw [hc] at hv'; cases hv'
    | ok w =>
      have ha : «вычВсе» («выч» P (m+1)) env [.«имя» t] = .ok [stack ys] := by
        simp [step, «шаг», «найти», env, hht, «вычВсе», bind, Except.bind, pure, Except.pure]
      have hr := call_result hg ha hc
      rw [hp] at hr
      have hw := ih _ w hr
      rw [hc,hw] at hv'
      cases hv'
      rfl
def floorArgs {α : Type} (d : String) (x : α) : List α := if d = "" then [] else [x]

def height (name x h t d : String) : «Выр» :=
  stackMatch x h t (if d = "" then num 0 else .«имя» d)
    (.«двучлен» "add" (.«вызов» name (.«имя» t :: floorArgs d (.«имя» d))) (num 1))

theorem height_ok (P : «Программа») (g : «Функция») (name x h t d : String)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = x::floorArgs d d)
    (hb : g.«тело» = height name x h t d) (hht : h ≠ t)
    (hhd : h ≠ d) (htd : t ≠ d) (hxd : x ≠ d)
    (a : «Д64») (ha : «неБольше64» (.«кон» false 0) a = true)
    (xs : List «Зн») (m : Nat) (v : «Зн»)
    (hv : «выч» P m ((x,stack xs)::floorArgs d (d,.«число» a)) g.«тело» = .ok v) :
    ∃ b, v = .«число» b ∧ «неБольше64» (.«кон» false 0) b = true := by
  have hz : «изЦелого» 0 = .«кон» false 0 := by simpa using «изЦелого-нат» 0 (by decide)
  induction xs generalizing m v with
  | nil =>
    have hv' := «топливо-моно» P (show m ≤ m+2 by omega) _ _ hv (by simp)
    rw [hb,height,match_empty] at hv'
    by_cases hd : d = ""
    · simp [hd, step, num, «шаг», hz] at hv'
      exact ⟨_,hv'.symm,rfl⟩
    · simp [hd, step, «шаг», «найти», floorArgs, hxd] at hv'
      exact ⟨_,hv'.symm,ha⟩
  | cons y ys ih =>
    let env : «Среда» := (h,y)::(t,stack ys)::(x,stack (y::ys))::floorArgs d (d,.«число» a)
    let args : List «Выр» := .«имя» t :: floorArgs d (.«имя» d)
    have hv' := «топливо-моно» P (show m ≤ m+4 by omega) _ _ hv (by simp)
    rw [hb,height,match_head,step,«шаг»] at hv'
    cases hc : «выч» P (m+2) env (.«вызов» name args) with
    | error err => rw [hc] at hv'; cases hv'
    | ok w =>
      have hargs : «вычВсе» («выч» P (m+1)) env args = .ok (stack ys::floorArgs d (.«число» a)) := by
        by_cases hd : d = "" <;>
          simp [step, «шаг», «найти», env, args, hht, hhd, htd, hxd, «вычВсе», floorArgs, hd,
            bind, Except.bind, pure, Except.pure]
      have hr := call_result hg hargs hc
      rw [hp] at hr
      have hpr : «привязать» (x::floorArgs d d) (stack ys::floorArgs d (.«число» a)) =
          ((x,stack ys)::floorArgs d (d,.«число» a)) := by
        by_cases hd : d = "" <;> simp [floorArgs, hd, «привязать»]
      rw [hpr] at hr
      obtain ⟨b,hw,hn⟩ := ih _ w hr
      have one : «выч» P (m+2) env (num 1) = .ok (.«число» («изЦелого» 1)) := rfl
      rw [hc,hw,one] at hv'
      simp only [bind, Except.bind, «двучлен-плюс»] at hv'
      cases hv'
      exact ⟨_,rfl,«нн-плюс» hn (by rw [← hz]; exact «целые-моно» (Nat.zero_le 1))⟩

def readsCopy (f x : String) : «Выр» → Bool
  | .«разбор» (.«имя» a)
    [(.«вариант» "Пусто" [],.«конструктор» "Пусто" []),
     (.«вариант» "Звено" [("голова",h),("хвост",t)],
       .«конструктор» "Звено" [("голова",.«имя» h'),("хвост",.«вызов» name [.«имя» t'])])] =>
    decide (x = a ∧ h = h' ∧ t = t' ∧ f = name ∧ h ≠ t)
  | _ => false

theorem readsCopy_ok (f x : String) (b : «Выр») (hc : readsCopy f x b) :
    ∃ h t, b = copyStack f x h t ∧ h ≠ t := by
  unfold readsCopy at hc
  split at hc
  · simp only [decide_eq_true_eq] at hc
    obtain ⟨rfl,rfl,rfl,rfl,hht⟩ := hc
    exact ⟨_,_,rfl,hht⟩
  · cases hc

def readsHeight (f x d : String) : «Выр» → Bool
  | .«разбор» (.«имя» a)
    [(.«вариант» "Пусто" [],z),
     (.«вариант» "Звено" [("голова",h),("хвост",t)],
       .«двучлен» "add" (.«вызов» name (.«имя» t'::args)) one)] =>
    decide (x = a ∧ f = name ∧ t = t' ∧ h ≠ t ∧ h ≠ d ∧ t ≠ d ∧ x ≠ d) &&
    matchesExpr one (num 1) &&
    (if d = "" then args.isEmpty && matchesExpr z (num 0)
     else match args with
     | [.«имя» y] => decide (d = y) && matchesExpr z (.«имя» d)
     | _ => false)
  | _ => false

theorem readsHeight_ok (f x d : String) (b : «Выр») (hc : readsHeight f x d b) :
    ∃ h t, b = height f x h t d ∧ h ≠ t ∧ h ≠ d ∧ t ≠ d ∧ x ≠ d := by
  unfold readsHeight at hc
  split at hc
  · simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
    obtain ⟨⟨⟨rfl,rfl,rfl,hht,hhd,htd,hxd⟩,ho⟩,ha⟩ := hc
    rw [same ho]
    refine ⟨_,_,?_,hht,hhd,htd,hxd⟩
    split at ha
    · rename_i hd
      simp only [Bool.and_eq_true, List.isEmpty_iff] at ha
      rw [ha.1,same ha.2]
      simp [height, stackMatch, floorArgs, hd]
    · rename_i hd
      split at ha
      · simp only [Bool.and_eq_true, decide_eq_true_eq] at ha
        obtain ⟨rfl,hz⟩ := ha
        rw [same hz]
        simp [height, stackMatch, floorArgs, hd]
      · cases ha
  · cases hc

def copyGoal (n r x : String) : «Выр» := .«двучлен» "eq" (sizeBy n r) (sizeBy n x)

theorem copyGoal_ok (P : «Программа») (g : «Функция») (name x y h t r : String)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [y])
    (hb : g.«тело» = height name y h t "") (hht : h ≠ t) (hhd : h ≠ "") (htd : t ≠ "") (hyd : y ≠ "")
    (hr : r ≠ x) (xs : List «Зн») (m : Nat) (w : «Зн»)
    (hw : «выч» P m [(r,stack xs),(x,stack xs)] (copyGoal name r x) = .ok w) : w = .«признак» true := by
  let env : «Среда» := [(r,stack xs),(x,stack xs)]
  have hw' := «топливо-моно» P (show m ≤ m+3 by omega) _ _ hw (by simp)
  have he : «выч» P (m+2) env (sizeBy name x) = «выч» P (m+2) env (sizeBy name r) := by
    simp [step, sizeBy, «шаг», «найти», hr, env, «вычВсе», bind, Except.bind, pure, Except.pure]
  rw [copyGoal,step,«шаг»,he] at hw'
  cases hc : «выч» P (m+2) env (sizeBy name r) with
  | error err => rw [hc] at hw'; cases hw'
  | ok v =>
    have ha : «вычВсе» («выч» P (m+1)) env [.«имя» r] = .ok [stack xs] := by
      simp [step, «шаг», «найти», env, «вычВсе», bind, Except.bind, pure, Except.pure]
    have hv := call_result hg ha hc
    rw [hp] at hv
    obtain ⟨b,hv',_⟩ := height_ok P g name y h t "" hg hp hb hht hhd htd hyd (.«кон» false 0) rfl xs _ v hv
    rw [hc,hv'] at hw'
    simp [«двучлен», «равны», «равен64», bind, Except.bind] at hw'
    exact hw'.symm

def checkCopy (P : «Программа») (name x r : String) (b : «Выр») : «Выр» → Bool
  | .«двучлен» "eq" (.«вызов» f [.«имя» v]) (.«вызов» g [.«имя» z]) =>
    decide (v = r ∧ f = g ∧ z = x ∧ r ≠ x) && readsCopy name x b &&
    match «функцияПрограммы» P f with
    | some k =>
      match k.«параметры» with
      | [a] => readsHeight f a "" k.«тело»
      | _ => false
    | none => false
  | _ => false

def checkStack (P : «Программа») (name : String) (i : Nat) (pre : Option «Выр») : Bool :=
  match «функцияПрограммы» P name with
  | none => false
  | some g =>
    match g.«параметры»,g.«постусловия»[i]?,pre with
    | [x], some q, none => checkCopy P name x q.«связка» g.«тело» q.«выражение»
    | [x,d], some q, some p =>
      decide (d ≠ "") && matchesExpr p (atLeastZero (.«имя» d)) && readsHeight name x d g.«тело» &&
        matchesExpr q.«выражение» (atLeastZero (.«имя» q.«связка»))
    | _, _, _ => false

def stackValid (P : «Программа») (g : «Функция») (q : «Постусловие») (ρ : «Среда») : Prop :=
  ∀ m n v w, «выч» P m ρ g.«тело» = .ok v →
    «выч» P n ((q.«связка»,v)::ρ) q.«выражение» = .ok w → w = .«признак» true

theorem stackChecked (P : «Программа») (name : String) (i : Nat) (pre : Option «Выр»)
    (h : checkStack P name i pre = true) :
    ∃ g q x, «функцияПрограммы» P name = some g ∧ g.«постусловия»[i]? = some q ∧
      ((g.«параметры» = [x] ∧ ∀ xs, stackValid P g q [(x,stack xs)]) ∨
       (∃ d, g.«параметры» = [x,d] ∧ pre = some (atLeastZero (.«имя» d)) ∧
          ∀ xs a, «неБольше64» (.«кон» false 0) a = true → stackValid P g q [(x,stack xs),(d,.«число» a)])) := by
  unfold checkStack at h
  split at h
  · cases h
  · rename_i g hg
    split at h
    · rename_i x q hp hq
      refine ⟨g,q,x,hg,hq,Or.inl ⟨hp,?_⟩⟩
      unfold checkCopy at h
      split at h
      · rename_i f v k z hgoal
        simp only [Bool.and_eq_true, decide_eq_true_eq] at h
        obtain ⟨⟨⟨rfl,rfl,rfl,hr⟩,hc⟩,hh⟩ := h
        obtain ⟨u,t,hb,hut⟩ := readsCopy_ok _ _ _ hc
        split at hh
        · rename_i fn hfn
          split at hh
          · rename_i y hy
            obtain ⟨u',t',hb',hut',hu',ht',hxy⟩ := readsHeight_ok _ _ _ _ hh
            intro xs m n v w hv hw
            have hv' := copyStack_ok P g name _ u t hg hp hb hut xs m v hv
            rw [hv',hgoal] at hw
            exact copyGoal_ok P fn _ _ _ _ _ _ hfn hy hb' hut' hu' ht' hxy hr xs n w hw
          · cases hh
        · cases hh
      · cases h
    · rename_i x d q p hp hq
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨⟨⟨hd,hp'⟩,hh⟩,hg'⟩ := h
      obtain ⟨u,t,hb,hut,hu,ht,hx⟩ := readsHeight_ok _ _ _ _ hh
      refine ⟨g,q,x,hg,hq,Or.inr ⟨d,hp,congrArg some (same hp'),?_⟩⟩
      intro xs a ha m n v w hv hw
      have hh' := height_ok P g name x u t d hg (by simp [floorArgs,hd,hp]) hb hut hu ht hx a ha xs m v
        (by simpa [floorArgs,hd] using hv)
      obtain ⟨b,hv',hn⟩ := hh'
      have hz : «изЦелого» 0 = .«кон» false 0 := by simpa using «изЦелого-нат» 0 (by decide)
      have hw' := «топливо-моно» P (show n ≤ n+2 by omega) _ _ hw (by simp)
      rw [same hg',hv'] at hw'
      simp [step, «шаг», «найти», atLeastZero, num, bind, Except.bind, «двучлен», «дробь?»,
        «точно?», «разряды?», «порядок64», hz, hn] at hw'
      exact hw'.symm
    · cases h

#guard readsCopy "c" "x" (copyStack "c" "x" "h" "t")
#guard !readsCopy "c" "x" (copyStack "c" "x" "h" "h")
#guard !readsCopy "c" "x" (copyStack "f" "x" "h" "t")
#guard readsHeight "height" "x" "d" (height "height" "x" "h" "t" "d")
#guard !readsHeight "height" "x" "d" (height "height" "x" "h" "t" "z")
#guard !readsHeight "height" "x" "d" (height "height" "x" "h" "d" "d")
end «Эталон».«Образ»
