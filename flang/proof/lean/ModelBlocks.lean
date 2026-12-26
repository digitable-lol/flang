import «Verdicts»
import Semantics.Json
import Semantics.Termination
import Semantics.Recursion
import Semantics.Tables
import Semantics.Examples
import Semantics.Nonnegative
import Semantics.Ceiling
import Semantics.Cases
import Semantics.Lengths
import Semantics.Forms
import Semantics.Stack
import Semantics.Traversal
import Semantics.Neighbor
import Semantics.Recorded
import Semantics.Carrier
import Semantics.Closed
import Semantics.Requirement
import Semantics.Lists
import Semantics.Index
import Semantics.Prefix
import Reading
import Premises
import Interpretation
import Lean.Util.CollectAxioms
import Lean.Elab.Command

/-!
# Перепись блоков записи: что из неё читает модель, что стоит вне модели

Прибор к условию 3 дороги до 1.0 («блоков „вне модели“ нет»). Читает список
`метка<TAB>исходник<TAB>запись` и печатает по каждому блоку записи строку

`метка<TAB>вид<TAB>имя<TAB>модель<TAB>вердикт<TAB>причина`

- `вид` — чем блок является в тексте записи: `утверждение-вывод` (под ним блок
  `вывод`), `утверждение-ходы` (ходы теоремы), `утверждение-посылки` (посылки
  индукции, ходы под каждой), `утверждение-посылки-без-ходов` (хотя бы под одной посылкой
  ходов нет: её закрывают узлы по телу, крюки либо шаги автора),`утверждение-на-слове` (вердикт «доказано» без блока: место на слове
  ядра либо на крюках по телу у второго сверщика), `утверждение-без-доказательства`
  (вердикт не «доказано»), `снятие`, `тотальность`, `категорная`, `таблица`, прочие —
  первым словом заголовка;
- `модель` — `ЧИТАЕТ`, когда блок судит приёмка `Acceptance.lean` (блоки `вывод`,
  которые сверщик проигрывает, — `«проигрывается»`) либо правило композиции
  `Semantics/Termination.lean` (блоки тотальности), иначе `НЕ ЧИТАЕТ`;
- `вердикт` и `причина` — у читаемых: `ПРИНЯЛ`, `ОТВЕРГ`, `ВНЕ` (шаг вне модели:
  тело не собрано в терм, реестр доказанных постусловий), `НЕ ПРОЧЁЛ`
  (`VerdictCheck.lean`); у прочих — пусто.

По каждой записи — ещё строка формы `метка<TAB>#форма<TAB>…`: сколько утверждений
объявляет шапка (`утверждений N`), сколько блоков утверждений нарезал читатель,
сколько шагов `вывод N …` стоит в тексте читаемых блоков и сколько прочитано. Это
сверка читателя с печатью на корпусе — не теорема (ADR-0041 §2.3), а прогон,
который краснеет, когда читатель отстаёт от формата.

Запись без исходника в дереве — строка `метка<TAB>#нет-исходника`: судить нечего.
-/

open «Разбор»

namespace «Перепись»

/-- Строки шапки записи — верхние строки, не открывающие блока. -/
def «шапка?» (l : String) : Bool :=
  ["запись ", "исходник ", "строк ", "знаков ", "отпечаток ", "ядро ", "утверждений ",
   "отпечаток256 ", "тотальностей ", "таблиц ", "законов ", "конец "].any (l.startsWith ·) ||
  l = "тотальностей" || l = "конец записи"

/-- Первое слово строки. -/
def «слово1» (l : String) : String := (l.splitOn " ").headD ""

/-- Имя в первых ёлочках заголовка. -/
def «имяБлока» (l : String) : String := «вЁлочках» l 1

/-- Блоки записи, кроме утверждений: вид (первое слово заголовка), имя, строки под
    заголовком (обрезанные) до следующего верхнего заголовка. Утверждения режет
    читатель (`«утвержденияТекстом»`), и здесь они пропускаются, чтобы счёт блоков
    утверждений был тот же, что у приёмки. Таблица — строка `  таблица «Ф» …` под
    `таблиц N`: блок в одну строку. -/
def «прочиеБлоки» («строки» : List String) : List (String × String × List String) :=
  let «шаг» := fun (acc : List (String × String × List String) × Option (String × String × List String)) (l : String) =>
    let «верх» := l ≠ "" && !(l.startsWith " ") && !(l.startsWith "\t")
    if l.startsWith "  таблица «" then
      let «закрыть» := match acc.2 with | some t => acc.1 ++ [t] | none => acc.1
      («закрыть» ++ [("таблица", «имяБлока» l, [l.«обр»])], none)
    else if «верх» then
      let «закрыть» := match acc.2 with
        | some (k, n, b) => acc.1 ++ [(k, n, if l = "конец снятия" && k = "снятие" then b ++ [l] else b)]
        | none => acc.1
      if «шапка?» l then («закрыть», none)
      else if l.startsWith "утверждение «" then («закрыть», none)
      else («закрыть», some («слово1» l, «имяБлока» l, [l]))
    else match acc.2 with
      | some (k, n, b) => (acc.1, some (k, n, b ++ [l.«обр»]))
      | none => acc
  let r := «строки».foldl «шаг» ([], none)
  match r.2 with | some t => r.1 ++ [t] | none => r.1

/-- Вид блока утверждения по его строкам. -/
def «видУтверждения» (b : List String) : String :=
  let «вердикт» := match b.find? (·.startsWith "вердикт") with | some l => l | none => ""
  let «верхний» := b.find? (fun l => l.startsWith "посылка " || l = "ход цель")
  if b.any (·.startsWith "вывод ") then "утверждение-вывод"
  else match «верхний» with
    | some l => if l = "ход цель" then "утверждение-ходы" else "утверждение-посылки"
    | none =>
      if b.any (·.startsWith "ход ") then "утверждение-ходы"
      else if «вердикт» = "вердикт доказано" then "утверждение-на-слове"
      else "утверждение-без-доказательства"

/-- Шаги `вывод N …` в тексте блока: без «вывод цель» и «вывод конец». -/
def «шаговВТексте» (b : List String) : Nat :=
  (b.filter (fun l => l.startsWith "вывод " && !(l.startsWith "вывод цель") && l ≠ "вывод конец")).length

def «числоШапки» («строки» : List String) («метка» : String) : Nat :=
  match «строки».find? (·.startsWith «метка») with
  | some l => ((l.«сн» «метка».length).«обр».toNat?).getD 0
  | none => 0

def «известныеФормы» : List String :=
  ["длина", "пусто", "голова", "хвост", "добавить", "приписать", "элемент", "символ", "символы",
   "код символа", "символ по коду", "подстрока", "соединить", "разделить", "содержит",
   "начинается с", "к строке", "к числу", "остаток от"]

def «внеЭталона» (P : «Эталон».«Программа») (g : «Эталон».«Функция») : List String :=
  («Эталон».«узлыФункции» g).filterMap (fun e =>
    match e with
    | .«применить» _ _ => some "применение значения-функции"
    | .«форма» n _ =>
      if n.startsWith "#отказ " || «известныеФормы».contains n then none else some s!"форма вне эталона: {n}"
    | .«вызов» f _ =>
      if («Эталон».«функцияПрограммы» P f).isSome then none else some s!"зов вне программы: {f}"
    | _ => none)

def «достижимые» (P : «Эталон».«Программа») : Nat → List String → List String
  | 0, S => S
  | k + 1, S =>
    let «новые» := (S.flatMap (fun f =>
      match «Эталон».«функцияПрограммы» P f with
      | some g => «Эталон».«зовыФункции» g
      | none => [])).filter (fun c => !S.contains c)
    if «новые».isEmpty then S else «достижимые» P k (S ++ «новые».eraseDups)

def «судТотальности» (P : Option «Эталон».«Программа») («имя» : String) (b : List String) : String × String × String :=
  let «строки» := (b.drop 1).filter (· ≠ "")
  let «чужие» := «строки».filter (fun l =>
    !(l = "вид composition" || l = "самовызова нет" || l = "конец тотальности" ||
      l.startsWith "зовёт примитив «" || (l.startsWith "зовёт «" && l.endsWith " тотальна")))
  let «названы» := ((«строки».filter (·.startsWith "зовёт «")).map (fun l => «вЁлочках» l 1)).eraseDups
  if !«строки».contains "вид composition" then ("тотальность-вне-модели", "", "вид блока не композиция")
  else match «чужие» with
  | l :: _ => ("тотальность-вне-модели", "", s!"строка блока вне модели: {l}")
  | [] =>
  match P with
  | none => ("тотальность-вне-модели", "", "дерева программы нет")
  | some P =>
  match «Эталон».«функцияПрограммы» P «имя» with
  | none => ("тотальность-вне-модели", "", "функции нет в дереве программы")
  | some g =>
  let «круг» := «достижимые» P (P.length + 1) [«имя»]
  let «вне» := «круг».flatMap (fun f =>
    match «Эталон».«функцияПрограммы» P f with
    | some h => «внеЭталона» P h
    | none => [])
  match «вне» with
  | w :: _ =>
    if «Эталон».Traversal.accepts P «имя» «названы» &&
        P.all (fun fn => («внеЭталона» P fn).all (· == "применение значения-функции")) then
      ("тотальность", "ПРИНЯЛ", "обход списка, для каждой цели вызова проверено убывание по данным и захватам")
    else ("тотальность-вне-модели", "", w)
  | [] =>
  let «все» := («Эталон».«зовыФункции» g).eraseDups
  let «изТела» := «достижимые» P (P.length + 1) («Эталон».«зовыТела» g).eraseDups
  let «изВсего» := «достижимые» P (P.length + 1) «все»
  let «рекурсивные» := «изВсего».filter (fun c =>
    match «Эталон».«функцияПрограммы» P c with
    | some h => («достижимые» P (P.length + 1) («Эталон».«зовыФункции» h).eraseDups).contains c
    | none => false)
  let «постусловий» := «все».filter (fun c => !«названы».contains c)
  if «Эталон».«принятьКомпозицию» P «имя» «названы» then
    ("тотальность", "ПРИНЯЛ",
      if «постусловий».isEmpty then "" else s!"зовы постусловий в блоке не названы: {«постусловий»}")
  else if «изТела».contains «имя» then ("тотальность", "ОТВЕРГ", "круг зовов через тело функции")
  else if «изВсего».contains «имя» then ("тотальность", "ОТВЕРГ", "круг зовов через постусловие функции")
  else if «Эталон».«принятьНадРекурсией» P «имя» «названы» then
    ("тотальность", "ПРИНЯЛ", s!"над рекурсией по части довода: {«рекурсивные»}")
  else if !(«Эталон».«конечные» P (P.length + 1)).contains «имя» then
    ("тотальность-вне-модели", "", s!"зовёт рекурсивную функцию: {«рекурсивные»}")
  else
    let «зовы» := («Эталон».«зовыТела» g).eraseDups
    let «лишние» := «названы».filter (fun c => !«зовы».contains c)
    let «неназванные» := «зовы».filter (fun c => !«названы».contains c)
    ("тотальность", "ОТВЕРГ",
      s!"зовы блока и тела разошлись: в блоке, но не в теле — {«лишние»}; в теле, но не в блоке — {«неназванные»}")

def «судСнятия» («исх» «зап» : String) («блок» : List String) : String × String × String :=
  if !(«блок».any (·.startsWith "вывод ")) then ("снятие-ходами", "", "блока вывода нет")
  else if («зап».splitOn "\n").any (·.startsWith "законов ") then ("снятие-вне-модели", "", "запись с развёрткой законов")
  else
    let «строки» := «Второй».«строкиПоРусски» («исх».splitOn "\n")
    let «опр» := «определения» «строки» («строкиРазв3» «зап»)
    let s : «Второй».«Исх» := ({ «Второй».«исходник» «исх» with «сырые» := «строки».toArray } : «Второй».«Исх»).«сМногострочными»
    let h := s.«хозяева»
    let c := «Второй».«прочестьСнятие» «блок»
    let q := «Второй».«судитьСнятие» s h «строки» «опр» «Второй».«правилаЯдра» [] [] «блок»
    match «Второй».«цельСнятия» s c with
    | none => ("снятие", "ОТВЕРГ", "цель снятия по исходнику не строится")
    | some «цель» =>
      match «Второй».«выводСнятия» s c «цель» «строки» «опр» («Второй».«звеньяВызоваЗв» s h c.«функция» c.«строка») with
      | .ok none =>
        match q.«беды», q.«непонято», q.«наСлово» with
        | [], [], [] => ("снятие", "ПРИНЯЛ", "")
        | e :: _, _, _ => ("снятие", "ОТВЕРГ", e)
        | _, e :: _, _ => ("снятие-вне-модели", "", e)
        | _, _, e :: _ => ("снятие-вне-модели", "", e)
      | .ok (some e) => ("снятие", "ОТВЕРГ", e)
      | .error e => ("снятие-вне-модели", "", e)

def «судТаблицы» (P : Option «Эталон».«Программа») («исх» : String) («имя» : String) (b : List String) :
    String × String × String :=
  let l := b.headD ""
  let o := «Второй».«номерПосле» l "открыта "
  let c := «Второй».«номерПосле» l "закрыта "
  let n := «Второй».«номерПосле» l "звеньев "
  let «строки» := «исх».splitOn "\n"
  match P with
  | none => ("таблица-вне-модели", "", "дерева программы нет")
  | some P =>
    if «Эталон».«принятьТаблицу» P «строки» «имя» o c n then ("таблица", "ПРИНЯЛ", "")
    else if !«Эталон».«местоТаблицы» «строки» «имя» o c n then
      ("таблица", "ОТВЕРГ", "строки исходника не те, что названы в оглавлении")
    else ("таблица", "ОТВЕРГ", "тело функции в дереве программы — не список постоянных без доводов")

def «вУголках» (l : String) : List String :=
  ((l.splitOn "⟨").drop 1).map (fun p => (p.splitOn "⟩").headD "")

def «ходыБлока» (b : List String) : String :=
  let «ходы» := b.filter (fun l => l.startsWith "ход " && l ≠ "ход цель" && l ≠ "ход конец")
  let «роды» := («ходы».map (fun l => (l.splitOn " ").getD 2 "")).eraseDups
  let «формулы» := «ходы».flatMap «вУголках»
  let «читается» := «формулы».filter (fun t => («форм» («терм» t)).isSome)
  s!"роды: {" ".intercalate «роды»}; текстов в уголках {«формулы».length}, формулой читается {«читается».length}"

def «посылкиБезХодов» (b : List String) : List «Второй».«Посылка» :=
  let «шаг» := fun (acc : List «Второй».«Посылка» × Option («Второй».«Посылка» × Bool)) (l : String) =>
    if l.startsWith "посылка " then
      (match acc.2 with
       | some (p, false) => acc.1 ++ [p]
       | _ => acc.1, some («Второй».«прочестьПосылку» l, false))
    else if l.startsWith "ход " && l ≠ "ход цель" && l ≠ "ход конец" then
      (acc.1, acc.2.map (fun t => (t.1, true)))
    else acc
  let r := b.foldl «шаг» ([], none)
  match r.2 with
  | some (p, false) => r.1 ++ [p]
  | _ => r.1

def «запасПримера» : Nat := 256

def «чемЗакрыто» (b : List String) : String :=
  let «шаги» := b.filter (·.startsWith "шаг ")
  let «слова» := ["по примеру", "по свойству", "по предположению", "по закону"].filter (fun w =>
    «шаги».any (fun l => (l.splitOn s!" {w}").length > 1))
  if !(b.any (·.startsWith "теорема «")) then "теоремы нет"
  else if «слова».isEmpty then "шаги без обоснования" else ", ".intercalate «слова»

def «судПримера» (P : Option «Эталон».«Программа») («строки» : List String) (h : String) (b : List String) :
    String × String × String :=
  let «чем» := «чемЗакрыто» b
  let f := «вЁлочках» h 2
  let «имя» := «вЁлочках» h 1
  let «строка» := «Второй».«номерПосле» h "строка "
  if «чем» ≠ "по примеру" || b.any (·.startsWith "индукция по ") then ("утверждение-на-слове", "", «чем»)
  else match P with
  | none => ("утверждение-на-слове", "", "по примеру; дерева программы нет")
  | some P =>
    match «Эталон».«функцияПрограммы» P f with
    | none => ("утверждение-на-слове", "", "по примеру; функции нет в дереве программы")
    | some g =>
      if !g.«параметры».isEmpty then ("утверждение-на-слове", "", "по примеру у функции с доводами")
      else if «Эталон».«принятьПример» P «строки» f «имя» «строка» «запасПримера» then
        ("утверждение-примером", "ПРИНЯЛ", "")
      else match «Эталон».«вызватьТело» («Эталон».«выч» P «запасПримера») g [] with
        | .ok _ => ("утверждение-примером", "ОТВЕРГ", "строка исходника — не постусловие этой функции с этим именем")
        | .error (.«беда» k) => ("утверждение-примером", "ОТВЕРГ", s!"вызов в эталоне отказал: {k}")
        | .error (.«вне» k) => ("утверждение-на-слове", "", s!"по примеру; вне эталона: {k}")
        | .error .«топливо» => ("утверждение-на-слове", "", "по примеру; запаса глубины не хватило")

def «деревоJson» («деревья» «метка» : String) : IO (Option Lean.Json) := do
  if «деревья» = "" then return none
  let «путь» := s!"{«деревья»}/{«метка»}.json"
  if !(← System.FilePath.pathExists «путь») then return none
  match Lean.Json.parse (← IO.FS.readFile «путь») with
  | .ok j => return some j
  | .error _ => return none

def «дерево» («деревья» «метка» : String) : IO (Option «Эталон».«Программа») := do
  return (← «деревоJson» «деревья» «метка»).map «Эталон».«программаJson»

def «натИмена» : List String := ["неотрицательное", "нат", "натуральное", "nat", "naturo", "自然数"]

def «литералСДном?» (j : Lean.Json) : Bool :=
  «Эталон».«строка?» j "kind" = "literal" &&
    match «Эталон».«поле?» j "value" with
    | some (.num n) => decide (0 ≤ n.mantissa)
    | _ => false

def «доводыОтрезком» (g : Lean.Json) : List String :=
  («Эталон».«массив» g "params").filterMap (fun p =>
    match «Эталон».«поле?» p "type" with
    | some t =>
      if «Эталон».«строка?» t "kind" = "named" && «натИмена».contains («Эталон».«строка?» t "name") then
        some («Эталон».«строка?» p "name") else none
    | none => none)

def «конечныеДоводы» (j : Lean.Json) (f : String) : List String :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g => («доводыОтрезком» g).eraseDups

def «доводыСДном» (j : Lean.Json) (f : String) : List String :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g =>
    let «типом» := «доводыОтрезком» g
    let «требованием» := («Эталон».«массив» g "preconditions").filterMap (fun c =>
      match «Эталон».«поле?» c "expr" with
      | some e =>
        match «Эталон».«поле?» e "left", «Эталон».«поле?» e "right" with
        | some l, some r =>
          if «Эталон».«строка?» e "kind" = "binary" && ["gte", "gt"].contains («Эталон».«строка?» e "op") &&
              «Эталон».«строка?» l "kind" = "var" && «литералСДном?» r then some («Эталон».«строка?» l "name")
          else none
        | _, _ => none
      | none => none)
    («типом» ++ «требованием»).eraseDups

def «неотрицательныеПрограммы» (P : «Эталон».«Программа») (j : Lean.Json) : List String :=
  «Эталон».«неотрицательныеВместе» P («доводыСДном» j) («конечныеДоводы» j) (P.length + 1)
    ((P.filter (fun g => «Эталон».«постНН-функции?» P g.«имя»)).map (·.«имя»))

def «правилоПостроения» : String := "неотрицательность по построению"

def «правилоПотолка» : String := "ограниченность точным потолком по построению"

def «строковыеДоводы» (j : Lean.Json) (f : String) : List String :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g =>
    («Эталон».«массив» g "params").filterMap (fun p =>
      match «Эталон».«поле?» p "type" with
      | some t => if «Эталон».«строка?» t "kind" = "string" then some («Эталон».«строка?» p "name") else none
      | none => none)

def «наПравиле?» («правило» : String) (b : List String) : Bool :=
  let «шаги» := b.filter (·.startsWith "шаг ")
  let «своё» := s!"правило «{«правило»}»"
  let «голые» := «посылкиБезХодов» b
  b.contains "вид postcondition" &&
    (if !(b.any (·.startsWith "посылка ")) then
      (if «шаги».isEmpty then b.contains «своё» else «шаги».all (fun l => (l.splitOn «своё»).length > 1))
    else !«голые».isEmpty && «голые».all (·.«правило» = «правило»))

def «правилоПорядка» : String := "порядок по построению"

def «правилоРазбора» : String := "разбор цели по условию"

def «наРазборе?» (b : List String) : Bool :=
  let «голые» := «посылкиБезХодов» b
  let «шаги» := b.filter (·.startsWith "шаг ")
  «наПравиле?» «правилоРазбора» b ||
    (b.contains "вид postcondition" && !«голые».isEmpty &&
      «голые».all (fun p => p.«правило» = «правилоРазбора» || p.«правило» = "") &&
      «голые».any (·.«правило» = «правилоРазбора») &&
      «шаги».all (fun l => (l.splitOn " закрывающий по примеру «").length > 1 ||
        l.endsWith " закрывающий по предположению" || (l.splitOn s!"правило «{«правилоРазбора»}»").length > 1))

def «правилоТождества» : String := "тождество после переписки допущением"

def «правилоНачала» : String := "начало по построению"

def «наДлинах?» (b : List String) : Bool :=
  let «голые» := «посылкиБезХодов» b
  «наПравиле?» «правилоТождества» b ||
    (b.contains "вид postcondition" && !(b.any (·.startsWith "шаг ")) && !«голые».isEmpty &&
      «голые».all (fun p => p.«правило» = «правилоТождества» || p.«правило» = «правилоРазбора») &&
      «голые».any (·.«правило» = «правилоТождества»))

def «наПорядке?» (b : List String) : Bool :=
  let «голые» := «посылкиБезХодов» b
  b.contains "вид postcondition" && !(b.any (·.startsWith "шаг ")) && !«голые».isEmpty &&
    «голые».all (fun p => p.«правило» = «правилоПорядка» || p.«правило» = «правилоПотолка») &&
    «голые».any (·.«правило» = «правилоПорядка»)

def «строкаБлока» (b : List String) («начало» : String) : String :=
  (b.find? (·.startsWith «начало»)).getD ""

def «значениеВарианта» (b : List String) (p : «Второй».«Посылка») : Option «Эталон».«Зн» :=
  let «принцип» := «строкаБлока» b "принцип "
  let «объявление» := «строкаБлока» b "объявление "
  if p.«вид» ≠ "base" then none
  else if «принцип».startsWith "принцип тип «список» " && p.«вариант» = "пусто" then some (.«список» [])
  else if «принцип».startsWith "принцип тип «строка» " && p.«вариант» = "пусто" then some (.«строка» "")
  else if («принцип».splitOn " носитель segment ").length > 1 && («объявление».splitOn " дно 0 ").length > 1 &&
      p.«вариант» = "" then some (.«число» (.«кон» false 0))
  else if «объявление».startsWith "объявление сумма " && p.«вариант» ≠ "" &&
      ((«объявление».splitOn s!"«{p.«вариант»}» 0 ").length > 1 || «объявление».endsWith s!"«{p.«вариант»}» 0") then
    some (.«вариант» p.«вариант» [])
  else none

def «наВариантах?» (b : List String) : Bool :=
  let «голые» := «посылкиБезХодов» b
  let «объявление» := «строкаБлока» b "объявление "
  b.contains "вид postcondition" && «объявление».startsWith "объявление сумма " && !«голые».isEmpty &&
    «голые».length = («Второй».«посылкиБлока» b).length &&
    «голые».length + 2 = («объявление».splitOn "«").length &&
    («голые».map (·.«вариант»)).eraseDups.length = «голые».length &&
    «голые».all (fun p => («значениеВарианта» b p).isSome) &&
    (b.filter (·.startsWith "шаг ")).all (fun l => (l.splitOn " закрывающий по примеру «").length > 1)

def «вариантыВычислены» (P : «Эталон».«Программа») (f : String) (b : List String) : Bool :=
  let x := «вЁлочках» («строкаБлока» b "принцип ") 2
  («посылкиБезХодов» b).all (fun p =>
    match «значениеВарианта» b p with
    | some u => «Эталон».«вычислимоНа» P f [(x, u)] «запасПримера»
    | none => false)

def «наПримереВарианта?» (b : List String) : Bool :=
  let «голые» := «посылкиБезХодов» b
  let «шаги» := b.filter (·.startsWith "шаг ")
  b.contains "вид postcondition" && !«голые».isEmpty &&
    «голые».all (fun p => p.«правило» = «правилоПостроения» || (p.«правило» = "" && («значениеВарианта» b p).isSome)) &&
    «голые».any (·.«правило» = "") &&
    «шаги».all (fun l => (l.splitOn " закрывающий по примеру «").length > 1 ||
      l.endsWith " закрывающий по предположению")

def «базаНаПути» (P : «Эталон».«Программа») (f x : String) (u : «Эталон».«Зн») : Bool :=
  «Эталон».«пустой» u &&
    match «Эталон».«функцияПрограммы» P f with
    | some g => g.«параметры».contains x && (g.«постусловия».filter «Эталон».«постНН?»).all («Эталон».«базаПоПути?» P g x)
    | none => false

def «примерыВариантов» (P : «Эталон».«Программа») (f : String) (b : List String) : Bool :=
  let x := «вЁлочках» («строкаБлока» b "принцип ") 2
  («посылкиБезХодов» b).all (fun p =>
    p.«правило» ≠ "" || match «значениеВарианта» b p with
      | some u => «Эталон».«вычислимоНа» P f [(x, u)] «запасПримера» || «базаНаПути» P f x u
      | none => false)

def «вариантыВычислимы» (P : «Эталон».«Программа») (f : String) (b : List String) : Bool :=
  let x := «вЁлочках» («строкаБлока» b "принцип ") 2
  («посылкиБезХодов» b).all (fun p =>
    p.«правило» ≠ "" || match «значениеВарианта» b p with
      | some u => «Эталон».«вычислимоНа» P f [(x, u)] «запасПримера»
      | none => false)

def «судПостроения» (D : Option (Lean.Json)) («сырые» : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let P := «Эталон».«программаJson» j
    let f := «вЁлочках» h 2
    let «имя» := «вЁлочках» h 1
    let «строка» := «Второй».«номерПосле» h "строка "
    let «примером» := «наПримереВарианта?» b
    if «наВариантах?» b then
      if «вариантыВычислены» P f b then
        some ("утверждение-примером", "ПРИНЯЛ", "каждый вариант без полей вычислен на своем значении")
      else none
    else if «наПравиле?» «правилоПостроения» b || «примером» then
      let K := «доводыСДном» j f
      let F := «конечныеДоводы» j f
      let S := «неотрицательныеПрограммы» P j
      if S.contains f && «Эталон».«принятьНеотрицательность» P «сырые» S f «имя» «строка» K F &&
          (!«примером» || «примерыВариантов» P f b) then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоПостроения»}; доводы с дном: {K}; конечные: {F}{if !«примером» then "" else if «вариантыВычислимы» P f b then "; посылка шагом автора вычислена на значении варианта" else "; посылка шагом автора держится на пути варианта при любых прочих доводах"}")
      else none
    else if «наПорядке?» b then
      let T := «строковыеДоводы» j f
      match T.find? («Эталон».«принятьПорядок» P «сырые» f «имя» «строка» T) with
      | some t => some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоПорядка»} и {«правилоПотолка»}; длина результата не больше длины довода {t}")
      | none => none
    else if «наПравиле?» «правилоПотолка» b then
      let T := «строковыеДоводы» j f
      if «Эталон».«принятьПотолок» P «сырые» f «имя» «строка» T then
        some ("утверждение-по-построению", "ПРИНЯЛ", s!"{«правилоПотолка»}; строковые доводы: {T}")
      else none
    else if «наРазборе?» b then
      if «Эталон».«принятьРазборЦели» P «сырые» f «имя» «строка» then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоРазбора»}; каждое постусловие держится на каждом пути дерева тела")
      else none
    else if «наПравиле?» «правилоНачала» b then
      if «Эталон».«принятьНачало» P «сырые» f «имя» «строка» «запасПримера» then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоНачала»}; тело начинается известной строкой, и приставка постусловия — её начало")
      else none
    else if «наДлинах?» b then
      if «Эталон».«принятьДлины» P false «сырые» f «имя» «строка» then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоТождества»}; длины равны на каждом пути дерева тела, постусловия вызовов не нужны")
      else if «Эталон».«принятьДлины» P true «сырые» f «имя» «строка» then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{«правилоТождества»}; длины равны на каждом пути дерева тела, длина вызова взята из его постусловия")
      else none
    else none

def «номерПостусловия» (j : Lean.Json) (f «имя» : String) : Option Nat :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => none
  | some g => («Эталон».«массив» g "postconditions").findIdx? (fun q => «Эталон».«строка?» q "name" = «имя»)

/-- Номер постусловия функции по имени утверждения, когда имя у функции одно: по номеру судят
    приёмщики «принятьТелом», «принятьМеру», «принятьЭлемент», «принятьПоследний»,
    «принятьСписок», «принятьИндекс» и «опровергнутьНа». Два постусловия под одним именем они не различили бы. -/
def «номерУтверждения» (j : Lean.Json) (f «имя» : String) : Option Nat :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => none
  | some g =>
    if ((«Эталон».«массив» g "postconditions").filter (fun q => «Эталон».«строка?» q "name" = «имя»)).length = 1 then
      «номерПостусловия» j f «имя»
    else none

/-- Постусловие без ходов проверяется по дереву функции. Имя должно указывать
    ровно на одно постусловие. Теорема «индекс-доказан» обосновывает ответ. -/
def «судИндекса» (D : Option Lean.Json) (h : String) (b : List String) :
    Option (String × String × String) := do
  guard (b.contains "вид postcondition" && «наДлинах?» b)
  let j ← D
  let f := «вЁлочках» h 2
  let i ← «номерУтверждения» j f («вЁлочках» h 1)
  guard («Эталон».«принятьИндекс» («Эталон».«программаJson» j) f i)
  return ("утверждение-по-построению", "ПРИНЯЛ", "чтение элемента из локального списка по номеру или длине")

def «правилоВнутреннегоРазбора» : String := "разбор случаев по внутреннему условию цели"

/-- Правила ядра, под которыми блок ходов судит приёмщик по построению. -/
def «правилаХодов» : List String :=
  [«правилоПостроения», «правилоПотолка», «правилоРазбора», «правилоВнутреннегоРазбора», «правилоНачала»,
    «правилоТождества»]

/-- Правило ядра, названное строкой `правило «…»` блока. -/
def «правилоБлока» (b : List String) : String := «вЁлочках» («строкаБлока» b "правило «") 1

/-- Приёмщик модели под правилом ядра: тот же, что судит блок без ходов под этим правилом. Разбор
    случаев по внутреннему условию цели судит приёмщик разбора цели по условию: его теорема говорит о
    каждом постусловии на каждом пути дерева тела, какой бы связкой цель ни была собрана. Под
    тождеством после переписки стоят приёмщики: равенство длин, постусловие «результат равен
    телу» («принятьТелом»), длина, сохранённая отображением либо разложением на символы
    («принятьМеру»), и элемент на выписанном либо на последнем месте построенного списка
    («принятьЭлемент», «принятьПоследний»), сборка списка («принятьСписок»). -/
def «приёмщикПравила» (j : Lean.Json) («сырые» : List String) (f «имя» : String) («строка» : Nat) (R : String) :
    Bool :=
  let P := «Эталон».«программаJson» j
  if R = «правилоПостроения» then
    («неотрицательныеПрограммы» P j).contains f &&
      «Эталон».«принятьНеотрицательность» P «сырые» («неотрицательныеПрограммы» P j) f «имя» «строка»
        («доводыСДном» j f) («конечныеДоводы» j f)
  else if R = «правилоПотолка» then
    «Эталон».«принятьПотолок» P «сырые» f «имя» «строка» («строковыеДоводы» j f)
  else if R = «правилоРазбора» ∨ R = «правилоВнутреннегоРазбора» then
    «Эталон».«принятьРазборЦели» P «сырые» f «имя» «строка»
  else if R = «правилоНачала» then «Эталон».«принятьНачало» P «сырые» f «имя» «строка» «запасПримера»
  else if R = «правилоТождества» then
    «Эталон».«принятьДлины» P false «сырые» f «имя» «строка» || «Эталон».«принятьДлины» P true «сырые» f «имя» «строка» ||
      match «номерУтверждения» j f «имя» with
      | some i =>
        «Эталон».«принятьТелом» P f i || «Эталон».«принятьМеру» P f i || «Эталон».«принятьЭлемент» P f i ||
          «Эталон».«принятьПоследний» P f i || «Эталон».«принятьСписок» P f i
      | none => false
  else false

/-- Блок ходов без посылок индукции под правилом ядра из «правилаХодов». Ходы блока модель не
    проигрывает: цель выводится заново из дерева функции приёмщиком по построению. Приёмщик читает
    функцию, имя утверждения и строку исходника из заголовка блока, а строк блока не читает, поэтому
    его теорема говорит о самом утверждении, чем бы блок ни был закрыт («принятые-ходы»). Первым
    спрашивается приёмщик правила блока, за ним прочие: утверждение, верное по теореме другого
    приёмщика, верно в эталоне так же, и причина называет оба правила. -/
def «судХодов» (D : Option (Lean.Json)) («сырые» : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let «правило» := «правилоБлока» b
    if !b.contains "вид postcondition" || b.any (·.startsWith "посылка ") || !«правилаХодов».contains «правило» then
      none
    else
      match («правило» :: «правилаХодов»).find?
          («приёмщикПравила» j «сырые» («вЁлочках» h 2) («вЁлочках» h 1) («Второй».«номерПосле» h "строка ")) with
      | some R => some ("утверждение-по-построению", "ПРИНЯЛ",
          s!"{R}{if R = «правило» then "" else s!" при правиле блока «{«правило»}»"}; ходы блока не проиграны, цель выведена из дерева функции")
      | none => none

def «обстСоседей» (src : List String) (h : String) (b : List String) : «Второй».«Обст» :=
  let f := «вЁлочках» h 2
  let name := «вЁлочках» h 1
  let n := «Второй».«номерПосле» h "строка "
  let line := «Эталон».«строкаИсходника» src n
  let goal := ((line.splitOn ("обеспечивает «" ++ name ++ "» ")).getD 1 "")
  let raw := «Второй».«строкиПоРусски» src
  let s : «Второй».«Исх» := ({ «Второй».«исходник» (String.intercalate "\n" src)
    with «сырые» := raw.toArray } : «Второй».«Исх»).«сМногострочными»
  let args := s.«доводы» f
  { «исх» := s, «свои» := b, «цель» := «Второй».«т» goal, «функция» := f, «по» := args.«имена».headD "",
    «хвост» := args.«хвост», «обяз» := name }

/-- Checking a postcondition of one total function is independent of
    rejecting a different function's termination proof in the same file.
    Demand a fresh replay from the source with no external facts, plus
    the existing semantic proof of this goal. Never relabel the record. -/
def «самостоятельныеХоды» (src : List String) (h : String) (b : List String) : Bool :=
  let p := «Второй».«проигратьБлок» («обстСоседей» src h b)
  let steps := b.filter (·.startsWith "ход ")
  decide (p.«беды» = [] ∧ p.«неВзялся» = [] ∧ p.«безПривязки» = 0 ∧ p.«оборван» = false ∧
    p.«проиграно» = 1 ∧ p.«ходов» > 0 ∧ steps.length = p.«ходов» + 2 ∧
    steps.head? = some "ход цель" ∧ steps.getLast? = some "ход конец")

def «блокОтдельно» (D : Option Lean.Json) (src lines : List String)
    (h : String) (b : List String) (verdict : String) : Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let name := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    let P := some («Эталон».«программаJson» j)
    let blocks := («прочиеБлоки» lines).filter (·.1 == "тотальность")
    let own := blocks.filter (·.2.1 == f)
    if verdict.startsWith "НЕ СОШЛОСЬ" &&
        (blocks.any (fun (_,g,t) => g != f &&
          («судТотальности» P g t).2.2 == "круг зовов через постусловие функции")) &&
        own.length == 1 && own.all (fun (_,g,t) => («судТотальности» P g t).2.1 == "ПРИНЯЛ") &&
        b.contains "вердикт доказано" && («номерУтверждения» j f name).isSome &&
        «Эталон».«хозяинСтроки» src n == some f &&
        («Эталон».«строкаИсходника» src n).startsWith ("обеспечивает «" ++ name ++ "» ") &&
        «самостоятельныеХоды» src h b && («судХодов» D src h b).isSome then
      some ("утверждение-по-построению", "ПРИНЯЛ",
        "цель доказана в эталоне, ходы проверены отдельно, тотальность другой функции отвергнута")
    else none

theorem «отдельно-проверено» (D : Option Lean.Json) (src lines : List String)
    (h : String) (b : List String) (verdict : String) (r : String × String × String)
    (ok : «блокОтдельно» D src lines h b verdict = some r) :
    let p := «Второй».«проигратьБлок» («обстСоседей» src h b)
    («судХодов» D src h b).isSome = true ∧ p.«беды» = [] ∧ p.«неВзялся» = [] ∧
      p.«безПривязки» = 0 ∧ p.«оборван» = false ∧ p.«проиграно» = 1 ∧
      (b.filter (·.startsWith "ход ")).length = p.«ходов» + 2 := by
  cases D with
  | none => cases ok
  | some j =>
    simp only [«блокОтдельно»] at ok
    split at ok
    · rename_i valid
      obtain ⟨prior,judged⟩ := (Bool.and_eq_true _ _).mp valid
      have replay := ((Bool.and_eq_true _ _).mp prior).2
      simp only [«самостоятельныеХоды»,decide_eq_true_eq] at replay
      obtain ⟨h1,h2,h3,h4,h5,_,h6,_⟩ := replay
      exact ⟨judged,h1,h2,h3,h4,h5,h6⟩
    · cases ok

def «судСоседей» (D : Option Lean.Json) (src : List String) (h : String) (b : List String) (verdict : String) :
    Option (String × String × String) :=
  if verdict.startsWith "НЕ СОШЛОСЬ" && «Второй».Neighbor.rejects b &&
      («судХодов» D src h b).isSome &&
      b.any (fun l => «Второй».Neighbor.invalid l &&
        («Второй».«проигратьБлок» («обстСоседей» src h b)).«беды».contains («Второй».Neighbor.message l)) then
    some ("утверждение-отказ-на-пути", "ОТВЕРГ",
      "шаг «соседи» требует двух слагаемых или множителей на верхнем уровне выражения")
  else none

theorem «отказ-соседей» (D : Option Lean.Json) (src : List String) (h : String) (b : List String)
    (verdict : String) (r : String × String × String) (hr : «судСоседей» D src h b verdict = some r) :
    r.2.1 = "ОТВЕРГ" ∧ («судХодов» D src h b).isSome = true ∧
    ∃ l ∈ b, «Второй».Neighbor.message l ∈ («Второй».«проигратьБлок» («обстСоседей» src h b)).«беды» ∧
      ∀ (p : «Второй».«Прогон») (o : «Второй».«Обст»), p.«идёт» = true →
        («Второй».«ходШага» p l o).«оборван» = true ∧ («Второй».«ходШага» p l o).«беды» ≠ [] := by
  unfold «судСоседей» at hr
  split at hr
  · rename_i ok
    cases hr
    simp only [Bool.and_eq_true,List.any_eq_true,List.contains_iff_mem] at ok
    obtain ⟨⟨_,hs⟩,l,hl,hi,hb⟩ := ok
    exact ⟨rfl,hs,l,hl,hb,«Второй».Neighbor.fails l hi⟩
  · cases hr

def «видыДоводов» (j : Lean.Json) (f : String) : List String :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g =>
    («Эталон».«массив» g "params").map fun p =>
      «Эталон».«строка?» ((«Эталон».«поле?» p "type").getD .null) "kind"

/-- A registry entry is available only after the length invariant was
    checked on the actual function and on this exact source declaration. -/
def «длинаИзНачала» (j : Lean.Json) (src : List String) (hb : String × List String) : Bool :=
  let (h,b) := hb
  let f := «вЁлочках» h 2
  let name := «вЁлочках» h 1
  let n := «Второй».«номерПосле» h "строка "
  b.contains "вердикт доказано" && b.contains "вид postcondition" &&
    («номерУтверждения» j f name).isSome &&
    «Эталон».«принятьДлины» («Эталон».«программаJson» j) true src f name n

def «заверенныеДлины» (j : Lean.Json) (src : List String) (record h : String) : List «Постусловие» :=
  let prior := («утвержденияТекстом» record).takeWhile (·.1 != h)
  (prior.filter («длинаИзНачала» j src)).filterMap fun p =>
    match «утверждение» p.1 p.2 src [] with
    | .ok u => some («постусловиеИз» u)
    | .error _ => none

theorem «длина-из-начала» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (ok : «длинаИзНачала» j src (h,b) = true) :
    «Эталон».«принятьДлины» («Эталон».«программаJson» j) true src («вЁлочках» h 2)
      («вЁлочках» h 1) («Второй».«номерПосле» h "строка ") = true := by
  exact ((Bool.and_eq_true _ _).mp ok).2

def «повторитьВывод» (j : Lean.Json) (src : List String) (record h : String) (b : List String) :
    Except String «Утверждение» :=
  «утверждение» h b src («определения» src («строкиРазв3» record)) («заверенныеДлины» j src record h)

def «проверитьМеру» (j : Lean.Json) (src : List String) (record h : String) (b : List String) : Bool :=
  match «повторитьВывод» j src record h b with
  | .ok u => «принят?» u
  | .error _ => false

theorem «мера-на-пути» (j : Lean.Json) (src : List String) (record h : String) (b : List String)
    (ok : «проверитьМеру» j src record h b = true) :
    ∃ u, «повторитьВывод» j src record h b = .ok u ∧ «Принят» u := by
  unfold «проверитьМеру» at ok
  split at ok
  · exact ⟨_,by assumption,«принят?-верно» _ ok⟩
  · cases ok

/-- A proof by cases on a string is accepted only with the same guard,
    branch and scope as the postcondition. No arbitrary fourth step is skipped. -/
def «строкиРазбора» (x a : String) (m : Nat) (builtin : Bool) : List String :=
  let cond := if builtin then "пусто " ++ x else "( длина " ++ x ++ " ) равен 0"
  let eq := "результат равен " ++ a
  let target := "если " ++ cond ++ " то " ++ eq ++ " иначе да"
  ["вывод цель ⟨" ++ target ++ "⟩",
   "вывод 1 ГипО ⟨" ++ cond ++ "⟩ сам",
   "вывод 2 Р5 ⟨" ++ eq ++ "⟩ из 1 строка " ++ toString m,
   "вывод 3 Р1 ⟨" ++ target ++ "⟩ из 1 2",
   "вывод конец"]

#guard «строкиРазбора» "x" "a" 5 true != «строкиРазбора» "x" "a" 5 false
#guard «строкиРазбора» "x" "a" 5 true != «строкиРазбора» "x" "a" 6 true

def «шагПоСтроке» (P : «Эталон».«Программа») (src : List String) (f : String) (i : Nat)
    (b : List String) : Bool :=
  match «Эталон».«функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«параметры», g.«постусловия»[i]? with
    | [x,a], some q =>
      let m := «Второй».«номерПосле» («строкаБлока» b "вывод 2 Р5 ") "строка "
      let lines := b.filter (·.startsWith "вывод ")
      «Эталон».«хозяинСтроки» src m == some f && «Эталон».«строкаИсходника» src m == "разбор " ++ x &&
        [true,false].any (fun builtin => lines == «строкиРазбора» x a m builtin &&
          «Эталон».«Образ».matchesExpr q.«выражение» («Эталон».Recorded.goal x a q.«связка» builtin))
    | _,_ => false

def «проверитьСтроку» (j : Lean.Json) (src : List String) (h : String) (b : List String) : Bool :=
  let f := «вЁлочках» h 2
  let name := «вЁлочках» h 1
  let n := «Второй».«номерПосле» h "строка "
  match «номерУтверждения» j f name with
  | none => false
  | some i =>
    b.contains "вид postcondition" && b.contains "вердикт доказано" &&
      «Эталон».«хозяинСтроки» src n == some f &&
      («Эталон».«строкаИсходника» src n).contains ("обеспечивает «" ++ name ++ "»") &&
      «видыДоводов» j f == ["string","number"] &&
      «шагПоСтроке» («Эталон».«программаJson» j) src f i b &&
      «Эталон».Recorded.accepts («Эталон».«программаJson» j) f i

theorem «строка-на-пути» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (ok : «проверитьСтроку» j src h b = true) :
    ∃ i, «номерУтверждения» j («вЁлочках» h 2) («вЁлочках» h 1) = some i ∧
      «Эталон».Recorded.accepts («Эталон».«программаJson» j) («вЁлочках» h 2) i = true := by
  simp only [«проверитьСтроку»] at ok
  split at ok
  · cases ok
  · exact ⟨_,by assumption,((Bool.and_eq_true _ _).mp ok).2⟩

def «расширенноеСуждение» (s : «Суждение») (D : Option Lean.Json) (src : List String)
    (record h : String) (b : List String) (replayed : Bool) : String × String :=
  if s.«вердикт» = "ВНЕ" && replayed then
    match D with
    | some j =>
      if s.«почему» = "Р5" && «проверитьСтроку» j src h b then
        ("ПРИНЯЛ", "Р5 по строке: цель доказана в эталонной семантике")
      else if s.«почему» = "М2" && «проверитьМеру» j src record h b then
        ("ПРИНЯЛ", "М2: вывод перепроверен с доказанным постусловием функции шага")
      else (s.«вердикт»,s.«почему»)
    | none => (s.«вердикт»,s.«почему»)
  else (s.«вердикт»,s.«почему»)

theorem «новое-суждение» (s : «Суждение») (D : Option Lean.Json) (src : List String)
    (record h : String) (b : List String) (replayed : Bool)
    (old : s.«вердикт» = "ВНЕ")
    (ok : («расширенноеСуждение» s D src record h b replayed).1 = "ПРИНЯЛ") :
    replayed = true ∧ ∃ j, D = some j ∧
      ((s.«почему» = "Р5" ∧ «проверитьСтроку» j src h b = true) ∨
       (s.«почему» = "М2" ∧ «проверитьМеру» j src record h b = true)) := by
  cases replayed with
  | false => simp [«расширенноеСуждение»,old] at ok
  | true =>
    cases D with
    | none => simp [«расширенноеСуждение»,old] at ok
    | some j =>
      refine ⟨rfl,j,rfl,?_⟩
      simp only [«расширенноеСуждение»,old,decide_true,Bool.and_true,ite_true] at ok
      split at ok
      · rename_i hr; left; simpa only [Bool.and_eq_true,decide_eq_true_eq] using hr
      split at ok
      · rename_i hm; right; simpa only [Bool.and_eq_true,decide_eq_true_eq] using hm
      · simp at ok

def «судУсловия» (D : Option Lean.Json) (src : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let name := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    match «номерУтверждения» j f name with
    | none => none
    | some i =>
      if b.contains "вид postcondition" && b.contains "вердикт доказано" &&
          !(b.any (·.startsWith "посылка ")) && «Эталон».«хозяинСтроки» src n == some f &&
          («Эталон».«строкаИсходника» src n).contains ("обеспечивает «" ++ name ++ "»") &&
          «Эталон».«Образ».applies («Эталон».«программаJson» j) («видыДоводов» j f) f i then
        some ("утверждение-форма-на-пути", "ПРИНЯЛ", "постусловие доказано в эталоне на всех входах объявленных типов")
      else none

theorem «принятое-условие» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судУсловия» (some j) src h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧ ∃ i,
      «номерУтверждения» j («вЁлочках» h 2) («вЁлочках» h 1) = some i ∧
      «Эталон».«Образ».applies («Эталон».«программаJson» j)
        («видыДоводов» j («вЁлочках» h 2)) («вЁлочках» h 2) i = true := by
  simp only [«судУсловия»] at hr
  split at hr
  · cases hr
  · rename_i i hi
    split at hr
    · rename_i ok
      cases hr
      exact ⟨rfl,i,hi,(Bool.and_eq_true _ _).mp ok |>.2⟩
    · cases hr

def «судНосителя» (D : Option Lean.Json) (src : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let name := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    let pr := «строкаБлока» b "принцип "
    if b.contains "вид postcondition" && b.contains "вердикт доказано" &&
        (b.filter (·.startsWith "принцип ")).length == 1 &&
        («номерУтверждения» j f name).isSome && «Эталон».«хозяинСтроки» src n == some f &&
        («Эталон».«строкаИсходника» src n).contains ("обеспечивает «" ++ name ++ "»") &&
        «Эталон».Carrier.reject j f («вЁлочках» pr 1) («вЁлочках» pr 2) pr then
      some ("утверждение-по-построению", "ОТВЕРГ",
        "индукция от нуля с шагом один пропускает допустимый вход −1, истинность самого постусловия не оценивалась")
    else none

theorem «отказ-по-носителю» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судНосителя» (some j) src h b = some r) :
    r.2.1 = "ОТВЕРГ" ∧
    let pr := «строкаБлока» b "принцип "
    ¬«Эталон».Carrier.covers j («вЁлочках» h 2) («вЁлочках» pr 1) («вЁлочках» pr 2) := by
  simp only [«судНосителя»] at hr
  split at hr
  · rename_i ok
    cases hr
    exact ⟨rfl,(«Эталон».Carrier.rejected _ _ _ _ _ ((Bool.and_eq_true _ _).mp ok).2).2.2⟩
  · cases hr

def «видыСписка» (j : Lean.Json) (f : String) : List String :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g =>
    («Эталон».«массив» g "params").map fun p =>
      let t := («Эталон».«поле?» p "type").getD .null
      let kind := «Эталон».«строка?» t "kind"
      if kind = "list" && «Эталон».«строка?» ((«Эталон».«поле?» t "of").getD .null) "kind" = "number" then
        "list-number"
      else if kind = "fn" then "fn" else ""

def «принимаетСписок» (P : «Эталон».«Программа») (types : List String) (f : String) (i : Nat) : Bool :=
  «Эталон».«Образ».foldApplies P types f i || «Эталон».«Образ».posApplies P types f i ||
    «Эталон».«Образ».acceptsGrowth P f i

def «судПутиСписка» (D : Option Lean.Json) (src : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let name := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    match «номерУтверждения» j f name with
    | none => none
    | some i =>
      if b.contains "вид postcondition" && b.contains "вердикт доказано" &&
          «Эталон».«хозяинСтроки» src n == some f &&
          («Эталон».«строкаИсходника» src n).contains ("обеспечивает «" ++ name ++ "»") &&
          «принимаетСписок» («Эталон».«программаJson» j) («видыСписка» j f) f i then
        some ("утверждение-по-построению", "ПРИНЯЛ",
          "индукция по списку при длинах входа и результата не более 2^53")
      else none

theorem «принятый-путь-списка» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судПутиСписка» (some j) src h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧ ∃ i,
      «номерУтверждения» j («вЁлочках» h 2) («вЁлочках» h 1) = some i ∧
      «принимаетСписок» («Эталон».«программаJson» j)
        («видыСписка» j («вЁлочках» h 2)) («вЁлочках» h 2) i = true := by
  simp only [«судПутиСписка»] at hr
  split at hr
  · cases hr
  · rename_i i hi
    split at hr
    · rename_i ok
      cases hr
      exact ⟨rfl,i,hi,(Bool.and_eq_true _ _).mp ok |>.2⟩
    · cases hr

/-- The caller first checks the complete record with the second checker.
    The second derivation reads the source and recomputes all goals from the AST. -/
def «судФормыНаПути» (D : Option Lean.Json) («сырые» : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let «имя» := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    if b.contains "вид postcondition" && b.contains "вердикт доказано" &&
        («правилоБлока» b == «правилоРазбора» || «правилоБлока» b == «правилоНачала») && !(b.any (·.startsWith "посылка ")) &&
        («номерУтверждения» j f «имя»).isSome &&
        «Эталон».«принятьФормуНаПути» («Эталон».«программаJson» j) «сырые» f «имя» n then
      some ("утверждение-форма-на-пути", "ПРИНЯЛ", "повторное вычисление по дереву формы на каждой ветви")
    else none

theorem «принятая-форма-на-пути» (j : Lean.Json) («сырые» : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судФормыНаПути» (some j) «сырые» h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧
    «Эталон».«принятьФормуНаПути» («Эталон».«программаJson» j) «сырые» («вЁлочках» h 2)
      («вЁлочках» h 1) («Второй».«номерПосле» h "строка ") = true := by
  simp only [«судФормыНаПути»] at hr
  split at hr
  · rename_i ok
    cases hr
    simp only [Bool.and_eq_true] at ok
    exact ⟨rfl, ok.2⟩
  · cases hr

/-- Правило ядра, названное строкой `сведение «…»` блока посылок индукции. -/
def «сведениеБлока» (b : List String) : String := «вЁлочках» («строкаБлока» b "сведение «") 1

/-- То же, что «наВариантах?», для блока, где ходы стоят под каждой посылкой: объявлена сумма,
    посылок столько, сколько вариантов, все разные, у каждого варианта нет полей, шаги — «по примеру». -/
def «наВариантахХодами?» (b : List String) : Bool :=
  let «все» := «Второй».«посылкиБлока» b
  let «объявление» := «строкаБлока» b "объявление "
  b.contains "вид postcondition" && «объявление».startsWith "объявление сумма " && !«все».isEmpty &&
    («посылкиБезХодов» b).isEmpty &&
    «все».length + 2 = («объявление».splitOn "«").length &&
    («все».map (·.«вариант»)).eraseDups.length = «все».length &&
    «все».all (fun p => («значениеВарианта» b p).isSome) &&
    (b.filter (·.startsWith "шаг ")).all (fun l => (l.splitOn " закрывающий по примеру «").length > 1)

def «вариантыВычисленыВсе» (P : «Эталон».«Программа») (f : String) (b : List String) : Bool :=
  let x := «вЁлочках» («строкаБлока» b "принцип ") 2
  («Второй».«посылкиБлока» b).all (fun p =>
    match «значениеВарианта» b p with
    | some u => «Эталон».«вычислимоНа» P f [(x, u)] «запасПримера»
    | none => false)

/-- Блок посылок индукции, под каждой посылкой которого стоят ходы. Ходы под посылками модель не
    проигрывает. Когда посылки — варианты суммы без полей, функция вычисляется в эталоне на значении
    каждого варианта, как у блока без ходов («пример-на-значении»). Когда сведение названо правилом
    ядра из «правилаХодов», приёмщик этого правила выводит само утверждение из дерева функции при
    любых доводах, и его теорема от посылок не зависит («принятые-посылки-ходами»). Блок с посылкой
    без ходов судит «судПостроения». -/
def «судПосылокХодами» (D : Option (Lean.Json)) («сырые» : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let R := «сведениеБлока» b
    if «наВариантахХодами?» b then
      if «вариантыВычисленыВсе» («Эталон».«программаJson» j) («вЁлочках» h 2) b then
        some ("утверждение-примером", "ПРИНЯЛ",
          "каждый вариант без полей вычислен на своем значении; ходы под посылками не проиграны")
      else none
    else if !b.contains "вид postcondition" || !b.any (·.startsWith "посылка ") || !(«посылкиБезХодов» b).isEmpty ||
        !«правилаХодов».contains R then none
    else if «приёмщикПравила» j «сырые» («вЁлочках» h 2) («вЁлочках» h 1) («Второй».«номерПосле» h "строка ") R then
      some ("утверждение-по-построению", "ПРИНЯЛ",
        s!"{R}; ходы под посылками не проиграны, утверждение выведено из дерева функции")
    else none

def «родыСчёта» : List String := ["вычислить", "закрыть"]

def «ходамиСчёта?» (b : List String) : Bool :=
  let «ходы» := b.filter (fun l => l.startsWith "ход " && l ≠ "ход цель" && l ≠ "ход конец")
  !«ходы».isEmpty && «ходы».all (fun l => «родыСчёта».contains ((l.splitOn " ").getD 2 ""))

def «судСчёта» (D : Option (Lean.Json)) (h : String) (b : List String) : Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    match «номерПостусловия» j f («вЁлочках» h 1) with
    | none => none
    | some i =>
      if «ходамиСчёта?» b && «Эталон».«принятьЗамкнутое» («Эталон».«программаJson» j) f i «запасПримера» then
        some ("утверждение-счётом", "ПРИНЯЛ", "цель без свободных имён вычислена в эталоне: «да» на любой среде")
      else none

def «ходамиТребования?» (b : List String) : Bool :=
  let «ходы» := b.filter (fun l => l.startsWith "ход " && l ≠ "ход цель" && l ≠ "ход конец")
  !«ходы».isEmpty && «ходы».all (fun l => (l.splitOn " закрыть требованием «").length > 1)

def «выражениеJson» (j : Lean.Json) : «Эталон».«Выр» :=
  «Эталон».«вырJson» ((«Эталон».«поле?» j "expr").getD .null)

def «стопкаJson» (j g : Lean.Json) : Bool :=
  let ty := fun (field : Lean.Json) => («Эталон».«поле?» field "type").getD .null
  let k := fun (t : Lean.Json) => «Эталон».«строка?» t "kind"
  let n := fun (t : Lean.Json) => «Эталон».«строка?» t "name"
  let p := «Эталон».«массив» g "params"
  let a := ty (p.headD .null)
  k a == "named" && (p.drop 1).all (fun u => k (ty u) == "number") &&
    match («Эталон».«массив» j "types").filter (fun t => n t == n a) with
    | [t] =>
      k t == "sum" &&
      match «Эталон».«массив» t "variants" with
      | [z,s] =>
        n z == "Пусто" && («Эталон».«массив» z "fields").isEmpty && n s == "Звено" &&
        match «Эталон».«массив» s "fields" with
        | [u,v] => n u == "голова" && n v == "хвост" && k (ty v) == "named" && n (ty v) == n a
        | _ => false
      | _ => false
    | _ => false

def «судСтопки» (D : Option Lean.Json) (src : List String) (h : String) (b : List String) :
    Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    let name := «вЁлочках» h 1
    let n := «Второй».«номерПосле» h "строка "
    match («Эталон».«массив» j "functions").filter (fun g => «Эталон».«строка?» g "name" = f),
        «номерУтверждения» j f name with
    | [g], some i =>
      let pre := («Эталон».«массив» g "preconditions").map «выражениеJson»
      if b.contains "вид postcondition" && b.contains "вердикт доказано" &&
          !((«Второй».«посылкиБлока» b).isEmpty) && («посылкиБезХодов» b).isEmpty &&
          «Эталон».«хозяинСтроки» src n == some f &&
          («Эталон».«строкаИсходника» src n).contains ("обеспечивает «" ++ name ++ "»") &&
          «стопкаJson» j g && decide (pre.length ≤ 1) &&
          «Эталон».«Образ».checkStack («Эталон».«программаJson» j) f i pre.head? then
        some ("утверждение-индукция-на-пути", "ПРИНЯЛ", "индукция по числу звеньев при объявленном предусловии")
      else none
    | _, _ => none

theorem «принятая-стопка» (j : Lean.Json) (src : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судСтопки» (some j) src h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧ ∃ i g,
      «номерУтверждения» j («вЁлочках» h 2) («вЁлочках» h 1) = some i ∧
      «стопкаJson» j g = true ∧
      «Эталон».«Образ».checkStack («Эталон».«программаJson» j) («вЁлочках» h 2) i
        ((«Эталон».«массив» g "preconditions").map «выражениеJson»).head? = true := by
  simp only [«судСтопки»] at hr
  split at hr
  · rename_i g i hg hi
    split at hr
    · rename_i ok
      cases hr
      simp only [Bool.and_eq_true] at ok
      exact ⟨rfl,i,g,hi,ok.1.1.2,ok.2⟩
    · cases hr
  · cases hr

def «посылкиИЦель» (j : Lean.Json) (h : String) : Option (String × List «Эталон».«Выр» × «Эталон».«Выр») :=
  let «имя» := «вЁлочках» h 1
  let f := «вЁлочках» h 2
  let «по» := fun (k : String) (x : Lean.Json) => «Эталон».«строка?» x k
  if f = "" then
    match («Эталон».«массив» j "statements").find? (fun s => «по» "name" s = «имя») with
    | none => none
    | some s => some ("результат", («Эталон».«массив» s "such").map «выражениеJson», «выражениеJson» s)
  else
    match («Эталон».«массив» j "functions").find? (fun g => «по» "name" g = f) with
    | none => none
    | some g =>
      match («Эталон».«массив» g "postconditions").find? (fun q => «по» "name" q = «имя») with
      | none => none
      | some q =>
        let «такие» := match «Эталон».«поле?» q "such" with
          | some (.obj o) => [«Эталон».«вырJson» (.obj o)]
          | _ => []
        let «связка» := match «Эталон».«поле?» q "bind" with
          | some (.str t) => t
          | _ => "результат"
        some («связка», («Эталон».«массив» g "preconditions").map «выражениеJson» ++ «такие», «выражениеJson» q)

def «судПосылкой» (D : Option (Lean.Json)) (h : String) : Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    match «посылкиИЦель» j h with
    | none => none
    | some (x, ps, g) =>
      if «Эталон».«принятьПосылкой» x ps g then
        some ("утверждение-посылкой", "ПРИНЯЛ", s!"цель — посылка утверждения; посылок {ps.length}")
      else
        some ("утверждение-посылкой", "ОТВЕРГ", s!"цели нет среди посылок утверждения; посылок {ps.length}")

/-- Значения, которыми перепись пробует довод объявленного типа: число — 0 и 1, строка — пустая и
    «а», признак — оба, список — пустой и из одного такого значения. У довода иного типа значений
    нет, и утверждение о такой функции перепись не опровергает. -/
def «значенияТипа» (t : Lean.Json) : List «Эталон».«Зн» :=
  let «простые» := fun (u : Lean.Json) =>
    let k := «Эталон».«строка?» u "kind"
    if k = "number" || (k = "named" && «натИмена».contains («Эталон».«строка?» u "name")) then
      [«Эталон».«Зн».«число» («изЦелого» 0), .«число» («изЦелого» 1)]
    else if k = "string" then [.«строка» "", .«строка» "а"]
    else if k = "flag" then [.«признак» true, .«признак» false]
    else []
  if «Эталон».«строка?» t "kind" = "list" then
    .«список» [] :: ((«простые» ((«Эталон».«поле?» t "of").getD .null)).map (fun v => .«список» [v]))
  else «простые» t

/-- Среды для опровержения: каждому доводу функции — каждое значение его типа. -/
def «средыОпровержения» (j : Lean.Json) (f : String) : List «Эталон».«Среда» :=
  match («Эталон».«массив» j "functions").find? (fun g => «Эталон».«строка?» g "name" = f) with
  | none => []
  | some g =>
    («Эталон».«массив» g "params").foldr (fun p «среды» =>
      («значенияТипа» ((«Эталон».«поле?» p "type").getD .null)).flatMap (fun v =>
        «среды».map (fun ρ => («Эталон».«строка?» p "name", v) :: ρ))) [[]]

def «показатьЗн» : «Эталон».«Зн» → String
  | .«число» d => «Эталон».«строкаЧисла» d
  | .«строка» s => "\"" ++ s ++ "\""
  | .«признак» b => if b then "да" else "нет"
  | .«список» [] => "[]"
  | .«список» [.«число» d] => "[" ++ «Эталон».«строкаЧисла» d ++ "]"
  | .«список» [.«строка» s] => "[\"" ++ s ++ "\"]"
  | .«список» [.«признак» b] => if b then "[да]" else "[нет]"
  | _ => "…"

/-- Блок утверждения о функции, которое ложно в эталоне: на среде из значений типов доводов
    требования функции и «такие что» утверждения дают «да», тело вычислено, а постусловие даёт «нет»
    («опровергнутые-ходы»). Запись с таким блоком ложна, чем бы блок ни был закрыт. -/
def «судОпровержения» (D : Option (Lean.Json)) (h : String) (b : List String) : Option (String × String × String) :=
  match D with
  | none => none
  | some j =>
    let f := «вЁлочках» h 2
    if !b.contains "вид postcondition" then none
    else match «номерУтверждения» j f («вЁлочках» h 1), «посылкиИЦель» j h with
      | some i, some (_, ps, _) =>
        match («средыОпровержения» j f).find?
            («Эталон».«опровергнутьНа» («Эталон».«программаJson» j) f i «запасПримера» ps) with
        | some ρ => some ("утверждение-по-построению", "ОТВЕРГ",
            s!"ложно в эталоне: при {if ρ.isEmpty then "вызове без доводов" else ", ".intercalate (ρ.map (fun p => s!"{p.1} = {«показатьЗн» p.2}"))} постусловие даёт «нет»")
        | none => none
      | _, _ => none

def «одна» («деревья» «метка» «исх» «зап» : String) : IO Unit := do
  if «исх» = "-" then
    IO.println s!"{«метка»}\t#нет-исходника"
    return
  let «исходник» := «историиФункциями» ((← IO.FS.readFile «исх»).splitOn "\n")
  let «текст» ← IO.FS.readFile «зап»
  let «строки» := «текст».splitOn "\n"
  let «суды» := «суждения» «исходник» «текст»
  let «утв» := «утвержденияТекстом» «текст»
  let mut «вТексте» := 0
  let mut «прочитано» := 0
  let mut «неПрочёл» := 0
  let D ← «деревоJson» «деревья» «метка»
  let P := D.map «Эталон».«программаJson»
  let «сырые» := (← IO.FS.readFile «исх»).splitOn "\n"
  let «путьВердикта» := s!"{«деревья»}/{«метка»}.verdict"
  let «вердиктЗаписи» ← if «деревья» ≠ "" && (← System.FilePath.pathExists «путьВердикта») then
      pure (((← IO.FS.readFile «путьВердикта»).splitOn "\n").headD "")
    else pure ""
  -- Ходы блока модель не проигрывает, их проигрывает второй сверщик. Блок ходов модель принимает
  -- только в записи, которую второй сверщик принял целиком: тогда ходы проиграны путём с теоремой
  -- («проигратьБлок»), а утверждение выведено приёмщиком модели. Отказ по опровержению от этого не
  -- зависит.
  let «проверена» := «вердиктЗаписи».startsWith "ПРОВЕРЕНО"
  for (h, b) in «утв» do
    let «имя» := «вЁлочках» h 1
    let «вид» := «видУтверждения» b
    let «построение» := if «вид» = "утверждение-посылки" || «вид» = "утверждение-на-слове" then
      («судПостроения» D «сырые» h b).orElse (fun _ =>
        if «вид» = "утверждение-на-слове" && «чемЗакрыто» b = "по предположению" then «судПосылкой» D h
        else if «вид» = "утверждение-на-слове" then «судИндекса» D h b
        else if «вид» = "утверждение-посылки" && «проверена» then «судПосылокХодами» D «сырые» h b else none)
        |>.orElse (fun _ => if «проверена» then «судПутиСписка» D «сырые» h b else none)
        |>.orElse (fun _ => if «проверена» && «вид» = "утверждение-посылки" then «судСтопки» D «сырые» h b else none)
        |>.orElse (fun _ => if «вид» = "утверждение-посылки" then «судНосителя» D «сырые» h b else none)
      else if «вид» = "утверждение-ходы" then
        ((«судСчёта» D h b).orElse (fun _ => if «ходамиТребования?» b then «судПосылкой» D h else none)).orElse
          (fun _ => (if «проверена» then
              («судХодов» D «сырые» h b).orElse (fun _ =>
                («судФормыНаПути» D «сырые» h b).orElse (fun _ => «судУсловия» D «сырые» h b))
            else «блокОтдельно» D «сырые» «строки» h b «вердиктЗаписи»).orElse
            (fun _ => («судОпровержения» D h b).orElse (fun _ => «судСоседей» D «сырые» h b «вердиктЗаписи»)))
      else none
    if let some («видП», «вердикт», «причина») := «построение» then
      IO.println s!"{«метка»}\t{«видП»}\t{«имя»}\tЧИТАЕТ\t{«вердикт»}\t{«причина»}"
    else if «вид» = "утверждение-вывод" && «проигрывается» b then
      match «суды».find? (·.«имя» = «имя») with
      | some s =>
        «вТексте» := «вТексте» + «шаговВТексте» b
        «прочитано» := «прочитано» + s.«шагов»
        if s.«вердикт» = "НЕ ПРОЧЁЛ" then «неПрочёл» := «неПрочёл» + 1
        let (v,reason) := «расширенноеСуждение» s D «исходник» «текст» h b «проверена»
        IO.println s!"{«метка»}\t{«вид»}\t{«имя»}\tЧИТАЕТ\t{v}\t{reason}"
      | none => IO.println s!"{«метка»}\t{«вид»}\t{«имя»}\tЧИТАЕТ\tНЕ ПРОЧЁЛ\tприёмка блока не нашла"
    else if «вид» = "утверждение-вывод" then
      IO.println s!"{«метка»}\tутверждение-вывод-не-проигрывается\t{«имя»}\tНЕ ЧИТАЕТ\t\t"
    else if «вид» = "утверждение-посылки" then
      let «сТеоремой» := b.any (·.startsWith "теорема «")
      let «голые» := «посылкиБезХодов» b
      let «видП» := if «голые».isEmpty then «вид» else "утверждение-посылки-без-ходов"
      let «чем» := if «голые».isEmpty then "" else
        s!"посылок без ходов {«голые».length} из {(«Второй».«посылкиБлока» b).length}, {if «сТеоремой» then "теорема есть" else "теоремы нет"}, закрыты: {", ".intercalate («голые».map (fun p => s!"{p.«закрыта»} «{p.«правило»}»")).eraseDups}; "
      IO.println s!"{«метка»}\t{«видП»}\t{«имя»}\tНЕ ЧИТАЕТ\t\t{«чем»}{«ходыБлока» b}"
    else if «вид» = "утверждение-ходы" then
      let «безСверщика» := if !«проверена» && («судХодов» D «сырые» h b).isSome then
          "; утверждение приёмщик модели выводит, но запись второй сверщик не принял: ходы блока не подтверждены"
        else ""
      IO.println s!"{«метка»}\t{«вид»}\t{«имя»}\tНЕ ЧИТАЕТ\t\t{«ходыБлока» b}{«безСверщика»}"
    else if «вид» = "утверждение-на-слове" then
      let («видС», «вердикт», «причина») := «судПримера» P «сырые» h b
      let «модель» := if «видС» = "утверждение-примером" then "ЧИТАЕТ" else "НЕ ЧИТАЕТ"
      IO.println s!"{«метка»}\t{«видС»}\t{«имя»}\t{«модель»}\t{«вердикт»}\t{«причина»}"
    else
      IO.println s!"{«метка»}\t{«вид»}\t{«имя»}\tНЕ ЧИТАЕТ\t\t"
  for (k, n, b) in «прочиеБлоки» «строки» do
    if k = "тотальность" then
      let («вид», «вердикт», «причина») := «судТотальности» P n b
      let «модель» := if «вид» = "тотальность" then "ЧИТАЕТ" else "НЕ ЧИТАЕТ"
      IO.println s!"{«метка»}\t{«вид»}\t{n}\t{«модель»}\t{«вердикт»}\t{«причина»}"
    else if k = "таблица" then
      let («вид», «вердикт», «причина») := «судТаблицы» P (← IO.FS.readFile «исх») n b
      let «модель» := if «вид» = "таблица" then "ЧИТАЕТ" else "НЕ ЧИТАЕТ"
      IO.println s!"{«метка»}\t{«вид»}\t{n}\t{«модель»}\t{«вердикт»}\t{«причина»}"
    else if k = "снятие" then
      let («вид», «вердикт», «причина») := «судСнятия» (← IO.FS.readFile «исх») «текст» b
      let «модель» := if «вид» = "снятие" then "ЧИТАЕТ" else "НЕ ЧИТАЕТ"
      IO.println s!"{«метка»}\t{«вид»}\t{n}\t{«модель»}\t{«вердикт»}\t{«причина»}"
    else
      IO.println s!"{«метка»}\t{k}\t{n}\tНЕ ЧИТАЕТ\t\t"
  if «вердиктЗаписи» ≠ "" then IO.println s!"{«метка»}\t#вердикт\t{«вердиктЗаписи»}"
  IO.println s!"{«метка»}\t#форма\tутверждений-по-шапке {«числоШапки» «строки» "утверждений "}\tблоков-утверждений {«утв».length}\tшагов-в-тексте {«вТексте»}\tшагов-прочитано {«прочитано»}\tне-прочёл {«неПрочёл»}"

theorem «принятый-блок-тотальности» (P : «Эталон».«Программа») (f : String) («названы» : List String)
    (h : «Эталон».«принятьКомпозицию» P f «названы» = true) :
    ∃ g, «Эталон».«функцияПрограммы» P f = some g ∧
      (∀ c, c ∈ «названы» ↔ c ∈ «Эталон».«зовыТела» g) ∧
      ∃ N, ∀ ρ, ∃ r, r ≠ .error .«топливо» ∧
        ∀ m, N ≤ m → «Эталон».«вызватьТело» («Эталон».«выч» P m) g ρ = r :=
  «Эталон».«композиция-завершается» P f «названы» h

theorem «принятый-блок-над-рекурсией» (P : «Эталон».«Программа») (f : String) («названы» : List String)
    (h : «Эталон».«принятьНадРекурсией» P f «названы» = true) :
    ∃ g, «Эталон».«функцияПрограммы» P f = some g ∧
      (∀ c, c ∈ «названы» ↔ c ∈ «Эталон».«зовыТела» g) ∧ f ∉ «Эталон».«зовыТела» g ∧
      ∀ ρ, ∃ N r, r ≠ .error .«топливо» ∧
        ∀ m, N ≤ m → «Эталон».«вызватьТело» («Эталон».«выч» P m) g ρ = r :=
  «Эталон».«композиция-над-рекурсией-завершается» P f «названы» h

theorem «принятый-пример» (P : «Эталон».«Программа») («строки» : List String) (f «имя» : String) («строка» N : Nat)
    (h : «Эталон».«принятьПример» P «строки» f «имя» «строка» N = true) :
    ∃ g v, «Эталон».«функцияПрограммы» P f = some g ∧ g.«параметры» = [] ∧
      «Эталон».«хозяинСтроки» «строки» «строка» = some f ∧
      («Эталон».«строкаИсходника» «строки» «строка»).startsWith ("обеспечивает «" ++ «имя» ++ "»") = true ∧
      ∀ m, N ≤ m →
        «Эталон».«вызватьТело» («Эталон».«выч» P m) g [] = .ok v ∧ «Эталон».«выч» P m [] g.«тело» = .ok v ∧
          ∀ q ∈ g.«постусловия», «Эталон».«выч» P m [(q.«связка», v)] q.«выражение» = .ok (.«признак» true) :=
  «Эталон».«пример-исчерпывает» P «строки» f «имя» «строка» N h

theorem «принятый-счёт» (P : «Эталон».«Программа») (f : String) (i N : Nat)
    (h : «Эталон».«принятьЗамкнутое» P f i N = true) :
    ∃ g q, «Эталон».«функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ m, N ≤ m → ∀ ρ, «Эталон».«выч» P m ρ q.«выражение» = .ok (.«признак» true) := by
  obtain ⟨g, q, hg, hq, _, hv⟩ := «Эталон».«замкнутое-верно» P f i N h
  exact ⟨g, q, hg, hq, hv⟩

/-- За принятым правилом стоит приёмщик с теоремой над эталонным вычислителем:
    «неотрицательность-по-построению», «ограниченность-по-построению», «разбор-цели-по-условию»,
    «начало-по-построению», «тождество-длин-в-эталоне», «тело-есть-результат», «мера-сохранена»,
    «элемент-на-месте», «последний-на-месте» либо «список-доказан». -/
theorem «приёмщик-правила-с-теоремой» (j : Lean.Json) («сырые» : List String) (f «имя» : String) («строка» : Nat)
    (R : String) (h : «приёмщикПравила» j «сырые» f «имя» «строка» R = true) :
    «Эталон».«принятьНеотрицательность» («Эталон».«программаJson» j) «сырые»
        («неотрицательныеПрограммы» («Эталон».«программаJson» j) j) f «имя» «строка» («доводыСДном» j f)
        («конечныеДоводы» j f) = true ∨
      «Эталон».«принятьПотолок» («Эталон».«программаJson» j) «сырые» f «имя» «строка» («строковыеДоводы» j f) = true ∨
      «Эталон».«принятьРазборЦели» («Эталон».«программаJson» j) «сырые» f «имя» «строка» = true ∨
      «Эталон».«принятьНачало» («Эталон».«программаJson» j) «сырые» f «имя» «строка» «запасПримера» = true ∨
      «Эталон».«принятьДлины» («Эталон».«программаJson» j) false «сырые» f «имя» «строка» = true ∨
      «Эталон».«принятьДлины» («Эталон».«программаJson» j) true «сырые» f «имя» «строка» = true ∨
      ∃ i, «номерУтверждения» j f «имя» = some i ∧
        («Эталон».«принятьТелом» («Эталон».«программаJson» j) f i = true ∨
          «Эталон».«принятьМеру» («Эталон».«программаJson» j) f i = true ∨
          «Эталон».«принятьЭлемент» («Эталон».«программаJson» j) f i = true ∨
          «Эталон».«принятьПоследний» («Эталон».«программаJson» j) f i = true ∨
          «Эталон».«принятьСписок» («Эталон».«программаJson» j) f i = true) := by
  simp only [«приёмщикПравила»] at h
  split at h
  · simp only [Bool.and_eq_true] at h
    exact .inl h.2
  · split at h
    · exact .inr (.inl h)
    · split at h
      · exact .inr (.inr (.inl h))
      · split at h
        · exact .inr (.inr (.inr (.inl h)))
        · split at h
          · simp only [Bool.or_eq_true] at h
            rcases h with (h | h) | h
            · exact .inr (.inr (.inr (.inr (.inl h))))
            · exact .inr (.inr (.inr (.inr (.inr (.inl h)))))
            · split at h
              · rename_i i hi
                simp only [Bool.or_eq_true, or_assoc] at h
                exact .inr (.inr (.inr (.inr (.inr (.inr ⟨i, hi, h⟩)))))
              · cases h
          · cases h

/-- Вердикт «судХодов» — всегда «ПРИНЯЛ», и утверждение из заголовка блока принял приёмщик с теоремой
    над эталонным вычислителем. Строки блока в условие приёмщика не входят: принятое утверждение верно
    в эталоне, какими бы ни были ходы. -/
theorem «принятые-ходы» (j : Lean.Json) («сырые» : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судХодов» (some j) «сырые» h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧ ∃ R, «приёмщикПравила» j «сырые» («вЁлочках» h 2) («вЁлочках» h 1)
      («Второй».«номерПосле» h "строка ") R = true := by
  simp only [«судХодов»] at hr
  split at hr
  · cases hr
  · split at hr
    · rename_i R hf
      cases hr
      exact ⟨rfl, R, List.find?_some hf⟩
    · cases hr

/-- Вердикт «судОпровержения» — всегда «ОТВЕРГ», и за ним стоит среда, на которой утверждение ложно
    в эталоне по теореме «опровергнуто-на-значениях». -/
theorem «опровергнутые-ходы» (j : Lean.Json) (h : String) (b : List String) (r : String × String × String)
    (hr : «судОпровержения» (some j) h b = some r) :
    r.2.1 = "ОТВЕРГ" ∧ ∃ i ps ρ, «номерУтверждения» j («вЁлочках» h 2) («вЁлочках» h 1) = some i ∧
      «Эталон».«опровергнутьНа» («Эталон».«программаJson» j) («вЁлочках» h 2) i «запасПримера» ps ρ = true := by
  simp only [«судОпровержения»] at hr
  split at hr
  · cases hr
  · split at hr
    · rename_i i x ps g hi hp
      split at hr
      · rename_i ρ hf
        cases hr
        exact ⟨rfl, i, ps, ρ, hi, List.find?_some hf⟩
      · cases hr
    · cases hr

/-- Вердикт «судПосылокХодами» — всегда «ПРИНЯЛ». За ним стоит одно из двух: функция вычислена в
    эталоне на значении варианта каждой посылки («пример-на-значении» говорит, что вызов на этом
    значении кончается и каждое постусловие даёт «да»), либо утверждение из заголовка блока принял
    приёмщик правила, названного сведением блока («приёмщик-правила-с-теоремой»). -/
theorem «принятые-посылки-ходами» (j : Lean.Json) («сырые» : List String) (h : String) (b : List String)
    (r : String × String × String) (hr : «судПосылокХодами» (some j) «сырые» h b = some r) :
    r.2.1 = "ПРИНЯЛ" ∧
      ((∀ p ∈ «Второй».«посылкиБлока» b, ∃ u, «значениеВарианта» b p = some u ∧
          «Эталон».«вычислимоНа» («Эталон».«программаJson» j) («вЁлочках» h 2)
            [(«вЁлочках» («строкаБлока» b "принцип ") 2, u)] «запасПримера» = true) ∨
        «приёмщикПравила» j «сырые» («вЁлочках» h 2) («вЁлочках» h 1)
          («Второй».«номерПосле» h "строка ") («сведениеБлока» b) = true) := by
  simp only [«судПосылокХодами»] at hr
  split at hr
  · split at hr
    · rename_i hc
      cases hr
      refine ⟨rfl, .inl (fun p hp => ?_)⟩
      simp only [«вариантыВычисленыВсе», List.all_eq_true] at hc
      have hp' := hc p hp
      split at hp'
      · rename_i u hu
        exact ⟨u, hu, hp'⟩
      · cases hp'
    · cases hr
  · split at hr
    · cases hr
    · split at hr
      · rename_i hc
        cases hr
        exact ⟨rfl, .inr hc⟩
      · cases hr

theorem «принятая-посылка» («связка» : String) («посылки» : List «Эталон».«Выр») («цель» : «Эталон».«Выр»)
    (h : «Эталон».«принятьПосылкой» «связка» «посылки» «цель» = true) :
    ∀ P m ρ v, (∀ p ∈ «посылки», «Эталон».«выч» P m ρ p = .ok (.«признак» true)) →
      «Эталон».«выч» P m ((«связка», v) :: ρ) «цель» = .ok (.«признак» true) :=
  fun P m ρ v hpre => «Эталон».«посылкой-верно» «связка» «посылки» «цель» h P m ρ v hpre

theorem «принятое-снятие» (s : «Второй».«Исх») (c : «Второй».«Снятие») («цель» : String) («строки» : List String)
    («опр» : List «Определение») («звенья» : List «Звено»)
    (h : «Второй».«выводСнятия» s c «цель» «строки» «опр» «звенья» = .ok none) :
    ∃ u f, «форм» («терм» «цель») = some f ∧
      u.«цель» = «поСорту» («сортаИмён» «строки» c.«функция»).1 («сортаИмён» «строки» c.«функция»).2 f ∧
      «Принят» u ∧ «Судим» («окружение» u) («Факт-из» u.«цель») :=
  «Второй».«выводСнятия-по-модели» s c «цель» «строки» «опр» «звенья» h

theorem «принятая-таблица» (P : «Эталон».«Программа») («строки» : List String) (f : String) (o c n : Nat)
    (h : «Эталон».«принятьТаблицу» P «строки» f o c n = true) :
    (∃ g vs, «Эталон».«функцияПрограммы» P f = some g ∧ g.«параметры» = [] ∧
      ∃ N, ∀ m, N ≤ m → ∀ ρ, «Эталон».«выч» P m ρ g.«тело» = .ok (.«список» vs)) ∧
    c = o + n + 1 ∧ «Эталон».«строкаИсходника» «строки» o = "[" ∧ «Эталон».«строкаИсходника» «строки» c = "]" ∧
    «Эталон».«хозяинСтроки» «строки» o = some f ∧ «Эталон».«хозяинСтроки» «строки» c = some f :=
  «Эталон».«таблица-постоянна» P «строки» f o c n h

open Lean Elab Command in
run_cmd do
  for «имя» in [``«Перепись».«принятый-блок-тотальности», ``«Перепись».«принятый-блок-над-рекурсией»,
      ``«Перепись».«отдельно-проверено», ``«Перепись».«новое-суждение», ``«принят?-верно»,
      ``«Эталон».Recorded.checked, ``«Перепись».«строка-на-пути», ``«Перепись».«мера-на-пути»,
      ``«Перепись».«длина-из-начала», ``«Эталон».Traversal.checked, ``«Перепись».«отказ-соседей», ``«Второй».Neighbor.rejected,
      ``«Перепись».«принятый-пример», ``«Перепись».«принятое-снятие», ``«Разбор».«ступень»,
      ``«Разбор».«формула-не-зависит-от-запаса»,
      ``«Перепись».«принятая-таблица», ``«Эталон».«неотрицательность-по-построению»,
      ``«Эталон».«ограниченность-по-построению», ``«Эталон».«пример-на-значении»,
      ``«Эталон».«порядок-по-построению», ``«Эталон».«разбор-цели-по-условию»,
      ``«Эталон».«тождество-длин», ``«Эталон».«тождество-длин-в-эталоне», ``«Эталон».«база-по-пути-верна»,
      ``«Перепись».«принятая-стопка», ``«Эталон».«Образ».stackChecked, ``«Эталон».«Образ».growthChecked,
      ``«Перепись».«отказ-по-носителю», ``«Эталон».Carrier.rejected,
      ``«Перепись».«принятый-путь-списка», ``«Эталон».«Образ».foldChecked, ``«Эталон».«Образ».posChecked,
      ``«Перепись».«принятое-условие», ``«Эталон».«Образ».checked, ``«Эталон».«Образ».valid_at_any_fuel,
      ``«Перепись».«принятая-форма-на-пути», ``«Эталон».«форма-на-пути-верна»,
      ``«Перепись».«принятый-счёт», ``«Перепись».«принятая-посылка», ``«Перепись».«принятые-ходы»,
      ``«Перепись».«приёмщик-правила-с-теоремой», ``«Перепись».«принятые-посылки-ходами», ``«Перепись».«опровергнутые-ходы»,
      ``«Эталон».«тело-есть-результат», ``«Эталон».«мера-сохранена», ``«Эталон».«элемент-на-месте», ``«Эталон».«последний-на-месте»,
      ``«Эталон».«индекс-доказан», ``«Эталон».«список-доказан»,
      ``«Эталон».«опровергнуто-на-значениях», ``«Эталон».«начало-по-построению»,
      ``«Второй».«здесь-симм-М», ``«Второй».«метка-пуста-М», ``«Второй».«да-верно-М»] do
    let «аксиомы» ← liftCoreM (Lean.collectAxioms «имя»)
    let «лишние» := «аксиомы».filter (fun a => !(a == ``propext || a == ``Classical.choice || a == ``Quot.sound))
    unless «лишние».isEmpty do
      throwError "теорема {«имя»} стоит на аксиомах сверх трёх стандартных: {«лишние»}"

end «Перепись»

def main (args : List String) : IO UInt32 := do
  match args with
  | «список» :: «прочее» =>
    let «деревья» := «прочее».headD ""
    for l in ← IO.FS.lines «список» do
      match l.splitOn "\t" with
      | [«метка», «исх», «зап»] => «Перепись».«одна» «деревья» «метка» «исх» «зап»
      | _ => pure ()
    pure 0
  | _ =>
    IO.eprintln "перепись: нужен файл списка «метка<TAB>исходник<TAB>запись» и, вторым доводом, каталог деревьев программ"
    pure 2
