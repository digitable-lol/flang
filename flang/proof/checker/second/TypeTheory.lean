/-
Сверка записи теории типов ядром Lean. Формат: docs/flang/type-theory-record.ru.md.
Программа только разбирает строки в Lean.Level / Lean.Expr / Lean.Declaration и отдаёт их
ядру (Lean.Kernel.Environment.addDeclCore) начиная с пустой среды. Уточнитель Lean, тактики
и библиотека Lean в проверке содержимого записи не участвуют.
-/
import Lean.Environment

open Lean

namespace «ТеорияТипов»

structure «Индуктив» where
  «имя» : Name
  «уровни» : List Name
  «параметров» : Nat
  «тип» : Expr
  «ждём» : Nat
  «конструкторы» : Array Constructor := #[]

structure «Состояние» where
  «имена» : Std.HashMap Nat Name := {}
  «уровни» : Std.HashMap Nat Level := {}
  «термы» : Std.HashMap Nat Expr := {}
  «среда» : Kernel.Environment
  «объявлений» : Nat := 0
  «открыт» : Option «Индуктив» := none
  «заголовок» : Bool := false
  «закрыта» : Bool := false

abbrev «Ход» := StateT «Состояние» (Except String)

def «разрешённыеАксиомы» : List Name := [`propext, `Quot.sound, `Classical.choice]

def «число» (s : String) : «Ход» Nat :=
  match s.toNat? with
  | some n => pure n
  | none => throw s!"ожидалось число, получено «{s}»"

def «имяПо» (s : String) : «Ход» Name := do
  let n ← «число» s
  match (← get).«имена»[n]? with
  | some x => pure x
  | none => throw s!"имя {n} не объявлено"

def «уровеньПо» (s : String) : «Ход» Level := do
  let n ← «число» s
  match (← get).«уровни»[n]? with
  | some x => pure x
  | none => throw s!"уровень {n} не объявлен"

def «термПо» (s : String) : «Ход» Expr := do
  let n ← «число» s
  match (← get).«термы»[n]? with
  | some x => pure x
  | none => throw s!"терм {n} не объявлен"

def «имяИзСтроки» (s : String) : Name :=
  (s.splitOn ".").foldl (fun n p => Name.mkStr n p) Name.anonymous

/-- «уровней K n₁ … n_K» в начале списка слов; возвращает имена и остаток. -/
def «списокУровней» : List String → «Ход» (List Name × List String)
  | "уровней" :: k :: «хвост» => do
    let k ← «число» k
    if «хвост».length < k then throw "список уровней короче заявленного"
    let «имена» ← («хвост».take k).mapM «имяПо»
    pure («имена», «хвост».drop k)
  | _ => throw "ожидалось «уровней K …»"

def «причина» : Kernel.Exception → String
  | .unknownConstant _ n => s!"unknownConstant: неизвестная константа {n}"
  | .alreadyDeclared _ n => s!"alreadyDeclared: имя {n} уже объявлено"
  | .declTypeMismatch _ _ t => s!"declTypeMismatch: тип значения {t} не совпал с заявленным"
  | .declHasMVars _ n _ => s!"declHasMVars: в {n} метапеременные"
  | .declHasFVars _ n _ => s!"declHasFVars: в {n} свободные переменные"
  | .funExpected _ _ e => s!"funExpected: применяется не функция: {e}"
  | .typeExpected _ _ e => s!"typeExpected: ожидался тип: {e}"
  | .letTypeMismatch _ _ n g e => s!"letTypeMismatch: {n}: дан {g}, ожидался {e}"
  | .exprTypeMismatch _ _ e t => s!"exprTypeMismatch: {e} не имеет типа {t}"
  | .appTypeMismatch _ _ a f x => s!"appTypeMismatch: {a}; тип функции {f}; тип аргумента {x}"
  | .invalidProj _ _ e => s!"invalidProj: {e}"
  | .thmTypeIsNotProp _ n t => s!"thmTypeIsNotProp: тип теоремы {n} не высказывание: {t}"
  | .other m => s!"other: {m}"
  | .deterministicTimeout => "deterministicTimeout"
  | .excessiveMemory => "excessiveMemory"
  | .deepRecursion => "deepRecursion"
  | .interrupted => "interrupted"

def «вЯдро» («кто» : String) (d : Declaration) : «Ход» Unit := do
  let s ← get
  match s.«среда».addDeclCore 0 4096 d none with
  | .ok «новая» => set { s with «среда» := «новая», «объявлений» := s.«объявлений» + 1 }
  | .error e => throw s!"{«кто»}: ядро Lean: {«причина» e}"

def «новыйТерм» (n : String) (e : Expr) : «Ход» Unit := do
  let n ← «число» n
  if (← get).«термы».contains n then throw s!"терм {n} объявлен дважды"
  modify fun s => { s with «термы» := s.«термы».insert n e }

def «новыйУровень» (n : String) (l : Level) : «Ход» Unit := do
  let n ← «число» n
  if (← get).«уровни».contains n then throw s!"уровень {n} объявлен дважды"
  modify fun s => { s with «уровни» := s.«уровни».insert n l }

def «строка» («слова» : List String) : «Ход» Unit := do
  let s ← get
  if s.«закрыта» then throw "строки после конца записи"
  if !s.«заголовок» then
    match «слова» with
    | ["запись", "теории", "типов", "1"] => set { s with «заголовок» := true }
    | _ => throw "первая строка должна быть «запись теории типов 1»"
    return
  if let some «инд» := s.«открыт» then
    match «слова» with
    | ["конструктор", n, "тип", t] =>
      let c : Constructor := { name := ← «имяПо» n, type := ← «термПо» t }
      set { s with «открыт» := some { «инд» with «конструкторы» := «инд».«конструкторы».push c } }
    | ["конец", "индуктива"] =>
      if «инд».«конструкторы».size != «инд».«ждём» then
        throw s!"индуктив {«инд».«имя»}: число конструкторов не совпало с заявленным"
      set { s with «открыт» := none }
      let «т» : InductiveType :=
        { name := «инд».«имя», type := «инд».«тип», ctors := «инд».«конструкторы».toList }
      «вЯдро» s!"индуктив {«инд».«имя»}" (.inductDecl «инд».«уровни» «инд».«параметров» [«т»] false)
    | _ => throw "внутри индуктива допустимы только «конструктор …» и «конец индуктива»"
    return
  match «слова» with
  | ["ожидается", _] => pure ()
  | "примечание" :: _ => pure ()
  | ["имя", n, «текст»] =>
    let n ← «число» n
    if s.«имена».contains n then throw s!"имя {n} объявлено дважды"
    set { s with «имена» := s.«имена».insert n («имяИзСтроки» «текст») }
  | ["уровень", n, "ноль"] => «новыйУровень» n .zero
  | ["уровень", n, "след", a] => do «новыйУровень» n (.succ (← «уровеньПо» a))
  | ["уровень", n, "макс", a, b] => do «новыйУровень» n (.max (← «уровеньПо» a) (← «уровеньПо» b))
  | ["уровень", n, "имакс", a, b] => do «новыйУровень» n (.imax (← «уровеньПо» a) (← «уровеньПо» b))
  | ["уровень", n, "параметр", x] => do «новыйУровень» n (.param (← «имяПо» x))
  | ["терм", n, "сорт", l] => do «новыйТерм» n (.sort (← «уровеньПо» l))
  | ["терм", n, "перем", i] => do «новыйТерм» n (.bvar (← «число» i))
  | "терм" :: n :: "конст" :: c :: «ур» => do
    «новыйТерм» n (.const (← «имяПо» c) (← «ур».mapM «уровеньПо»))
  | ["терм", n, "прил", f, a] => do «новыйТерм» n (.app (← «термПо» f) (← «термПо» a))
  | ["терм", n, "лямбда", x, t, b] => do
    «новыйТерм» n (.lam (← «имяПо» x) (← «термПо» t) (← «термПо» b) .default)
  | ["терм", n, "пи", x, t, b] => do
    «новыйТерм» n (.forallE (← «имяПо» x) (← «термПо» t) (← «термПо» b) .default)
  | ["терм", n, "проекция", x, i, t] => do
    «новыйТерм» n (.proj (← «имяПо» x) (← «число» i) (← «термПо» t))
  | ["терм", n, "пусть", x, t, v, b] => do
    «новыйТерм» n (.letE (← «имяПо» x) (← «термПо» t) (← «термПо» v) (← «термПо» b) false)
  | "определение" :: n :: «хвост» => do
    let «имя» ← «имяПо» n
    match ← «списокУровней» «хвост» with
    | («ур», ["тип", t, "значение", v]) =>
      «вЯдро» s!"определение {«имя»}" (.defnDecl
        { name := «имя», levelParams := «ур», type := ← «термПо» t, value := ← «термПо» v,
          hints := .abbrev, safety := .safe })
    | _ => throw "определение: ожидалось «тип T значение V»"
  | "теорема" :: n :: «хвост» => do
    let «имя» ← «имяПо» n
    match ← «списокУровней» «хвост» with
    | («ур», ["тип", t, "значение", v]) =>
      «вЯдро» s!"теорема {«имя»}" (.thmDecl
        { name := «имя», levelParams := «ур», type := ← «термПо» t, value := ← «термПо» v })
    | _ => throw "теорема: ожидалось «тип T значение V»"
  | "аксиома" :: n :: «хвост» => do
    let «имя» ← «имяПо» n
    if !«разрешённыеАксиомы».contains «имя» then
      throw s!"аксиома {«имя»}: не входит в три разрешённые (propext, Quot.sound, Classical.choice)"
    match ← «списокУровней» «хвост» with
    | («ур», ["тип", t]) =>
      «вЯдро» s!"аксиома {«имя»}" (.axiomDecl
        { name := «имя», levelParams := «ур», type := ← «термПо» t, isUnsafe := false })
    | _ => throw "аксиома: ожидалось «тип T»"
  | "индуктив" :: n :: «хвост» => do
    let «имя» ← «имяПо» n
    match ← «списокУровней» «хвост» with
    | («ур», ["параметров", p, "тип", t, "конструкторов", k]) =>
      let «инд» : «Индуктив» :=
        { «имя», «уровни» := «ур», «параметров» := ← «число» p, «тип» := ← «термПо» t, «ждём» := ← «число» k }
      modify fun s => { s with «открыт» := some «инд» }
    | _ => throw "индуктив: ожидалось «параметров P тип T конструкторов K»"
  | ["квот"] => «вЯдро» "квот" .quotDecl
  | ["конец", "записи", "объявлений", k] => do
    let k ← «число» k
    if k != s.«объявлений» then
      throw s!"в конце записи заявлено объявлений {k}, ядро приняло {s.«объявлений»}"
    set { s with «закрыта» := true }
  | _ => throw "строка не распознана"

/-- Печать терма ядра в записи генератора проб: `(lam (x T) B)`, `(pi (x T) B)`, `(F A …)`. -/
partial def «показатьТерм» («связки» : List String) : Expr → String
  | .bvar i => match «связки»[i]? with
    | some x => x
    | none => s!"(bvar {i})"
  | .sort .zero => "Prop"
  | .sort l => s!"(Sort {l})"
  | .const n [] => toString n
  | .const n ls => s!"(const {n} {" ".intercalate (ls.map toString)})"
  | e@(.app ..) =>
    let «части» := (e.getAppFn :: e.getAppArgs.toList).map («показатьТерм» «связки»)
    s!"({" ".intercalate «части»})"
  | .lam x t b _ => «связка» "lam" «связки» x t b
  | .forallE x t b _ => «связка» "pi" «связки» x t b
  | .letE x t v b _ =>
    let x := «свежее» «связки» x
    s!"(let ({x} {«показатьТерм» «связки» t} {«показатьТерм» «связки» v}) {«показатьТерм» (x :: «связки») b})"
  | .proj s i e => s!"(proj {s} {i} {«показатьТерм» «связки» e})"
  | e => s!"?{e}"
where
  «свежее» («связки» : List String) (x : Name) : String :=
    let s := toString x
    if «связки».contains s then s!"{s}~{«связки».length}" else s
  «связка» («слово» : String) («связки» : List String) (x : Name) (t b : Expr) : String :=
    let x := «свежее» «связки» x
    s!"({«слово»} ({x} {«показатьТерм» «связки» t}) {«показатьТерм» (x :: «связки») b})"

def «показатьКонстанту» (c : ConstantInfo) : List String :=
  let «ур» := " ".intercalate (c.levelParams.map toString)
  let «шапка» («вид» : String) := s!"{«вид»} {c.name} уровни ({«ур»})"
  let «тип» := s!"  тип {«показатьТерм» [] c.type}"
  match c with
  | .axiomInfo _ => [«шапка» "аксиома", «тип»]
  | .defnInfo v => [«шапка» "определение", «тип», s!"  значение {«показатьТерм» [] v.value}"]
  | .thmInfo _ => [«шапка» "теорема", «тип»]
  | .opaqueInfo _ => [«шапка» "непрозрачное", «тип»]
  | .quotInfo _ => [«шапка» "квот", «тип»]
  | .inductInfo v =>
    [«шапка» "индуктив", «тип»,
     s!"  параметров {v.numParams} индексов {v.numIndices} рекурсивен {v.isRec} конструкторы {v.ctors}"]
  | .ctorInfo v =>
    [«шапка» "конструктор", «тип»,
     s!"  тип-владелец {v.induct} номер {v.cidx} параметров {v.numParams} полей {v.numFields}"]
  | .recInfo v =>
    [«шапка» "рекурсор", «тип»,
     s!"  параметров {v.numParams} индексов {v.numIndices} мотивов {v.numMotives} посылок {v.numMinors} правило-K {v.k}"]
    ++ v.rules.map fun r =>
      s!"  правило {r.ctor} полей {r.nfields} правая-часть {«показатьТерм» [] r.rhs}"

def «показатьСреду» («среда» : Kernel.Environment) : List String :=
  let «все» := «среда».constants.fold (fun acc _ c => c :: acc) ([] : List ConstantInfo)
  let «по» := «все».toArray.qsort (fun a b => toString a.name < toString b.name)
  «по».toList.flatMap «показатьКонстанту»

def «сверить» («текст» : String) («среда» : Kernel.Environment) : Except String (Nat × Kernel.Environment) := do
  let mut s : «Состояние» := { «среда» }
  let mut «номер» := 0
  for «стр» in «текст».splitOn "\n" do
    «номер» := «номер» + 1
    let «слова» := («стр».split Char.isWhitespace).toList.map toString |>.filter (· != "")
    if «слова».isEmpty then continue
    match («строка» «слова»).run s with
    | .ok (_, «новое») => s := «новое»
    | .error e => throw s!"строка {«номер»}: {e}"
  if !s.«закрыта» then throw "нет строки «конец записи объявлений N»"
  pure (s.«объявлений», s.«среда»)

end «ТеорияТипов»

def main (args : List String) : IO UInt32 := do
  let «показ» := args.contains "--показать"
  match args.filter (· != "--показать") with
  | [«путь»] =>
    let «текст» ← IO.FS.readFile «путь»
    let «среда» ← Lean.mkEmptyEnvironment
    match «ТеорияТипов».«сверить» «текст» «среда».toKernelEnv with
    | .ok (n, «итог») =>
      IO.println s!"ПРОВЕРЕНО — объявлений {n}"
      if «показ» then
        for «стр» in «ТеорияТипов».«показатьСреду» «итог» do IO.println «стр»
      pure 0
    | .error e => IO.println s!"ОТКАЗ — {e}"; pure 1
  | _ => IO.eprintln "вызов: сверка-теории-типов <запись.ttr> [--показать]"; pure 2
