import «Приёмка»

/-!
# Разбор текста записи и исходника в данные Lean (ADR-0041 §2.2, веха 5)

Здесь то, что стоит ВНЕ теоремы (ADR-0041 §2.3): чтение текста формулы в
`«Форм»`/`«ТермЧ»`/…, строк записи — в `«Запись»`, строк исходника — в
`«Функция»`. Читатель повторяет дисциплину сверщика (`checker.c`): те же
`терм`/`ужать`/`расставить`, тот же разрез «надвое по верхнему знаку» с
отказом при неоднозначности, те же ключевые слова. Где сверщик сличает текст,
здесь сличаются деревья — и потому этот файл ДОВЕРЕННЫЙ наравне с
`Model.lean`: ошибка чтения не ловится теоремой, её ловит сверка вердиктов
в `run.fscript`.

Сумма автора (ADR-0042 §2, задача 6432): `вариант «В» с «п» равным Т и …` —
выписанный конструктор, поле `С .«п»` (и `С.«п»`, как в теле) читается числом,
разбор суммы `разбор С случай вариант «В» с п как х и … то Ф случай …` — формулой
раньше всех разрезов: его ветви тянутся до следующего «случай». Имена полей и
варианта хранятся без ёлочек — как их сличает сверщик (`как_слово`). Довод вызова,
который весь — вызов с доводами, читается вызовом без сорта (`«Тело».«вызов»`):
его итог встаёт на место параметра целиком, какого бы сорта ни было это место.

Порядок разреза формулы (когда скобок нет, решает он): `если … то … иначе`,
`или`, `и притом`, `не`, `для всех`, `есть такой`, `пусто`, `: кон|цел`,
`помещается`, `не убывает`, сравнения, `содержит`, `начинается с`, вызов,
имя. У термов-чисел `если … то … иначе` и `свёртка … → Ш` стоят раньше
двуместных знаков: их хвост тянется до конца. Записи ядра скобки
расставляют, и порядок не спрашивается.

Имя вызова хранится так, как написано: у объявленной функции — в ёлочках
(`«Ф»`), у довода-функции — голым именем (`условие`). По ёлочкам приёмка отличает
вызов функции программы от вызова довода — плоскость тела у Разв2 (задача 8836),
как сверщик отличает их записью «» от ».

Строй блока `вывод` (цель первой и одна, конец последним и один, шагов от 1 до
64) читатель проверяет сам, как `проиграть_вывод`: приёмка получает уже
разобранный блок и о строках не знает. Не прочлось утверждение — отказ только
ему (`«утверждение»`), соседние читаются дальше.
-/

namespace «Разбор»

/-- Части верхнего уровня по знаку: разбить наивно и склеивать, пока скобки не сойдутся. -/
def «разделитьСверху» (t : String) («знак» : String) : List String :=
  let sep := " " ++ «знак» ++ " "
  let «сырые» := t.splitOn sep
  let «итог» := «сырые».foldl (fun (acc : List String × Option String) «ч» =>
    let «новое» := match acc.2 with | some «тек» => «тек» ++ sep ++ «ч» | none => «ч»
    if «скобкиСошлись» «новое» then (acc.1 ++ [«новое»], none) else (acc.1, some «новое»)) ([], none)
  «итог».1

/-- Ровно два куска верхнего уровня по знаку, обе стороны ужаты. -/
def «надвое» (t : String) («знак» : String) : Option (String × String) :=
  match «разделитьСверху» («ужать» t) «знак» with
  | [l, r] => some («ужать» l, «ужать» r)
  | _ => none

def «содержитСлово» (t : String) (w : String) : Bool :=
  ((" " ++ t ++ " ").splitOn (" " ++ w ++ " ")).length > 1

def «словаПосле» (s : String) (n : Nat) : String :=
  " ".intercalate ((s.splitOn " ").drop n)

def «литерал?» (t : String) : Option Nat :=
  let u := «ужать» t
  if u.isNat then u.toNat? else none

def «имя?» (t : String) : Bool :=
  let u := «ужать» t
  u ≠ "" && !(u.any (· = ' ')) && !(u.any (· = '(')) && («литерал?» u).isNone

/-- «если У то А иначе Б» — по одному верхнему « то » и « иначе ». -/
def «выбор» (t : String) : Option (String × String × String) :=
  let u := «ужать» t
  if !u.startsWith "если " then none else
  match «разделитьСверху» u "иначе" with
  | [«лево», «б»] =>
    match «разделитьСверху» («ужать» «лево») "то" with
    | [«у», «а»] => some ((«ужать» «у»).«сн» 5 |>.«обр», «ужать» «а», «ужать» «б»)
    | _ => none
  | _ => none

/-- Ярлык функции `функция «Ф»`: имя в ёлочках, как его пишет вызов (Term.lean,
    граница 10). -/
def «ярлык?» (s : String) : Option String :=
  let u := «ужать» s
  if u.startsWith "функция «" && u.endsWith "»" then
    let r := u.«сн» 8
    if «сколькоРаз» r '«' = 1 && «сколькоРаз» r '»' = 1 then some r else none
  else none

/-- Вызов: `«Ф» от А и Б`, `условие от эл`, `( функция «Ф» ) от А` (ярлык в скобках —
    так его ставит подстановка сверщика), либо голое `«Ф»`. -/
def «вызов?» (t : String) : Option (String × List String) :=
  let u := «ужать» t
  match «разделитьСверху» u "от" with
  | [f, args] =>
    let f' := «ужать» f
    if «имя?» f' || (f'.startsWith "«" && f'.endsWith "»") ||
       (f.«обр».startsWith "(" && («ярлык?» f').isSome) then
      some (f', («разделитьСверху» («ужать» args) "и").map «ужать»)
    else none
  | _ => if u.startsWith "«" && u.endsWith "»" && !(u.any (· = ' ')) then some (u, []) else none

def «имяВЁлочках?» (t : String) : Option String :=
  let u := «ужать» t
  if u.startsWith "«" && u.endsWith "»" && u.any (· = ' ') && «сколькоРаз» u '«' = 1 && «сколькоРаз» u '»' = 1
  then some («безКраёв» u) else none

/-- Голое имя из ёлочек. -/
def «голо» (s : String) : String :=
  let t := s.«обр»
  if t.startsWith "«" && t.endsWith "»" then («безКраёв» t) else t

/-- Поле `С .«п»` (либо `С.«п»`): кусок до ПОСЛЕДНЕГО «.«» и имя поля без ёлочек. -/
def «проекция?» (s : String) : Option (String × String) :=
  if !s.endsWith "»" then none else
  match (s.splitOn ".«").reverse with
  | «хв» :: «пред» :: «ещё» =>
    let «поле» := «хв».«снК» 1
    let «до» := «ужать» (".«".intercalate ((«пред» :: «ещё»).reverse))
    if «поле» = "" || «поле».any (fun c => c = '«' || c = '»') || «до» = "" || !(«скобкиСошлись» «до») then none
    else some («до», «поле»)
  | _ => none

/-- `вариант «В» …`: имя варианта без ёлочек и хвост после него. -/
def «вариант?» (s : String) : Option (String × String) :=
  if !s.startsWith "вариант «" then none else
  match s.splitOn "»" with
  | a :: «ост» => some (a.«сн» 9, ("»".intercalate «ост»).«обр»)
  | [] => none

/-- Накопитель списочной свёртки — список: на месте довода шага-вызова голое имя
    накопителя читается списком, а не числом (М2 по реестру, задача 4572): довод
    «акк» в «свёртка … как акк и эл → «Г» от акк» есть сам накопитель. -/
def «доводыСНакопителем» (a : String) : «Доводы» → «Доводы»
  | .«нет» => .«нет»
  | .«ещё» (.«число» (.«имя» x)) r =>
    .«ещё» (if x = a then .«список» (.«имяС» x) else .«число» (.«имя» x)) («доводыСНакопителем» a r)
  | .«ещё» t r => .«ещё» t («доводыСНакопителем» a r)

def «накопительСписком» (a : String) : «ТермС» → «ТермС»
  | .«вызовС» g d => .«вызовС» g («доводыСНакопителем» a d)
  | t => t

/-! ## Формулы и термы -/

abbrev «Чтение» (α : Type) := Except Bool α

def «либо» {α β : Type} (x : «Чтение» α) (f : α → «Чтение» β) (k : «Чтение» β) : «Чтение» β :=
  match x with
  | .ok a => f a
  | .error true => .error true
  | .error false => k

def «Чтение».«прочтено» {α : Type} : «Чтение» α → Option α
  | .ok a => some a
  | .error _ => none

def «шагЧисла» («форм» : String → «Чтение» «Форм») («число» : String → «Чтение» «ТермЧ»)
    («список» : String → «Чтение» «ТермС») («текст» : String → «Чтение» «ТермТ»)
    («доводы» : List String → «Чтение» «Доводы») («сумма» : String → «Чтение» «ТермСм»)
    (s0 : String) : «Чтение» «ТермЧ» :=
  let s := «ужать» s0
  if let some (u, a, b) := «выбор» s then
    do let u' ← «форм» u; let a' ← «число» a; let b' ← «число» b; pure (.«если» u' a' b')
  else if s.startsWith "свёртка " then
    match «разделитьСверху» s "→" with
    | [«лево», «ш»] =>
      match «разделитьСверху» («ужать» «лево») "как" with
      | [«лево2», «имена»] =>
        match «разделитьСверху» («ужать» «лево2») "начиная с" with
        | [«сп», «н»] =>
          match «разделитьСверху» («ужать» «имена») "и" with
          | [a, e] =>
            if «имя?» a && «имя?» e then
              do pure (.«свёртка» (← «список» («словаПосле» («ужать» «сп») 1)) (← «число» «н»)
                        («ужать» a) («ужать» e) (← «число» «ш»))
            else .error false
          | _ => .error false
        | _ => .error false
      | _ => .error false
    | _ => .error false
  else if let some (l, r) := «надвое» s "плюс" then do pure (.«плюс» (← «число» l) (← «число» r))
  else if let some (l, r) := «надвое» s "минус" then do pure (.«минус» (← «число» l) (← «число» r))
  else if let some (l, r) := «надвое» s "умножить на" then do pure (.«умножить» (← «число» l) (← «число» r))
  else if let some (l, r) := «надвое» s "остаток от" then do pure (.«остаток» (← «число» l) (← «число» r))
  else if s.startsWith "длина " then do pure (.«длина» (← «список» (s.«сн» 6)))
  else if s.startsWith "код символа " then do pure (.«кодСимвола» (← «текст» (s.«сн» 12)))
  -- число слова (Сл1, Сл2): «к числу Т»
  else if s.startsWith "к числу " then do pure (.«кЧислу» (← «число» (s.«сн» 8)))
  else if let some (f, args) := «вызов?» s then do pure (.«вызов» f (← «доводы» args))
  else if let some (c, p) := «проекция?» s then do pure (.«поле» (← «сумма» c) p)
  else if let some f := «ярлык?» s then pure (.«ярлык» f)
  else if let some n := «литерал?» s then pure (.«лит» n)
  else if «имя?» s then pure (.«имя» s)
  else if let some x := «имяВЁлочках?» s then pure (.«имя» x)
  else .error false

def «шагСписка» («форм» : String → «Чтение» «Форм») («число» : String → «Чтение» «ТермЧ»)
    («список» : String → «Чтение» «ТермС») («доводы» : List String → «Чтение» «Доводы»)
    («члены» : List String → «Чтение» «Члены») (s0 : String) : «Чтение» «ТермС» :=
  let s := «ужать» s0
  if s = "пустой список" then pure .«пустой»
  -- списочная свёртка (М2, ADR-0042 §2): начало и шаг — списки
  else if s.startsWith "свёртка " then
    match «разделитьСверху» s "→" with
    | [«лево», «ш»] =>
      match «разделитьСверху» («ужать» «лево») "как" with
      | [«лево2», «имена»] =>
        match «разделитьСверху» («ужать» «лево2») "начиная с" with
        | [«сп», «н»] =>
          match «разделитьСверху» («ужать» «имена») "и" with
          | [a, e] =>
            if «имя?» a && «имя?» e then
              do pure (.«свёрткаС» (← «список» («словаПосле» («ужать» «сп») 1)) (← «список» «н»)
                        («ужать» a) («ужать» e) («накопительСписком» («ужать» a) (← «список» «ш»)))
            else .error false
          | _ => .error false
        | _ => .error false
      | _ => .error false
    | _ => .error false
  else if s.startsWith "[" && s.endsWith "]" then
    let «вн» := («безКраёв» s).«обр»
    if «вн».any (· = '[') || «вн».any (· = ']') then .error false
    -- `[]` — тот же пустой список, что слово «пустой список»: Э1 судит `.«пустой»`,
    -- а печать ядра пишет хвост выписанного списка `[]` (мера длины формулы, 4058).
    else if «вн» = "" then pure .«пустой»
    else do pure (.«выписан» (← «члены» ((«вн».splitOn ",").map «ужать»)))
  else if let some (u, a, b) := «выбор» s then
    do pure (.«еслиС» (← «форм» u) (← «список» a) (← «список» b))
  else if s.startsWith "приписать " then
    match «разделитьСверху» s "к" with
    | [«л», «хв»] => do pure (.«приписать» (← «число» («словаПосле» («ужать» «л») 1)) (← «список» «хв»))
    | _ => .error false
  else if s.startsWith "добавить " then
    match «разделитьСверху» s "к" with
    | [«л», «хв»] => do pure (.«добавить» (← «число» («словаПосле» («ужать» «л») 1)) (← «список» «хв»))
    | _ => .error false
  else if s.startsWith "отфильтровать " then
    match «надвое» (s.«сн» 14) "где" with
    | some («над», «хв») =>
      let «разрез» := match «надвое» «хв» "→" with | some p => some p | none => «надвое» «хв» ":"
      match «разрез» with
      | some (x, «у») => if «имя?» x then do pure (.«отбор» (← «список» «над») («ужать» x) (← «форм» «у»)) else .error false
      | none => .error false
    | none => .error false
  -- отображение (Э6, задача 4058): прообраз, имя элемента, образ-число
  else if s.startsWith "отобразить " then
    match «надвое» (s.«сн» 11) "как" with
    | some («над», «хв») =>
      match «надвое» «хв» "→" with
      | some (x, «ф») => if «имя?» x then do pure (.«отобразить» (← «список» «над») («ужать» x) (← «число» «ф»)) else .error false
      | none => .error false
    | none => .error false
  else if let some (f, args) := «вызов?» s then do pure (.«вызовС» f (← «доводы» args))
  else if «имя?» s then pure (.«имяС» s)
  else if let some x := «имяВЁлочках?» s then pure (.«имяС» x)
  else .error false

def «шагТекста» («форм» : String → «Чтение» «Форм») («число» : String → «Чтение» «ТермЧ»)
    («текст» : String → «Чтение» «ТермТ») («доводы» : List String → «Чтение» «Доводы»)
    (s0 : String) : «Чтение» «ТермТ» :=
  let s := «ужать» s0
  if s.length ≥ 2 && s.front = '"' && s.back = '"' then pure (.«литТ» («безКраёв» s))
  else if let some (u, a, b) := «выбор» s then
    do pure (.«еслиТ» (← «форм» u) (← «текст» a) (← «текст» b))
  else if s.startsWith "соединить " then
    match «разделитьСверху» s "с" with
    | [«л», «р»] => do pure (.«склейка» (← «текст» («словаПосле» («ужать» «л») 1)) (← «текст» «р»))
    | _ => .error false
  -- число текстом (Ч5): «к строке Ч»
  else if s.startsWith "к строке " then do pure (.«кСтроке» (← «число» (s.«сн» 9)))
  else if let some (f, args) := «вызов?» s then do pure (.«вызовТ» f (← «доводы» args))
  else if «имя?» s then pure (.«имяТ» s)
  else if let some x := «имяВЁлочках?» s then pure (.«имяТ» x)
  else .error false

def «шагСравнения» («число» : String → «Чтение» «ТермЧ») («список» : String → «Чтение» «ТермС»)
    («текст» : String → «Чтение» «ТермТ») («доводы» : List String → «Чтение» «Доводы»)
    (s : String) : «Чтение» «Форм» :=
  if let some (l, r) := «надвое» s ":" then
    if r = "кон" then do pure (.«кон» (← «число» l))
    else if r = "цел" then do pure (.«цел» (← «число» l))
    else .error false
  else if s.endsWith " помещается" then do pure (.«помещается» (← «число» (s.«снК» 11)))
  else if s.endsWith " не убывает" then do pure (.«неУбывает» (← «список» (s.«снК» 11)))
  else if let some (l, r) := «надвое» s "не больше" then do pure (.«неБольше» (← «число» l) (← «число» r))
  else if let some (l, r) := «надвое» s "не меньше" then do pure (.«неМеньше» (← «число» l) (← «число» r))
  else if «содержитСлово» s "не меньше" || «содержитСлово» s "не больше" then .error false
  else if let some (l, r) := «надвое» s "меньше" then do pure (.«меньше» (← «число» l) (← «число» r))
  else if let some (l, r) := «надвое» s "больше" then do pure (.«больше» (← «число» l) (← «число» r))
  else if let some (l, r) := (match «надвое» s "равен" with | some p => some p | none => «надвое» s "равно") then
    let «текстом» : «Чтение» «Форм» := do pure (.«равенТ» (← «текст» l) (← «текст» r))
    let «списком» : «Чтение» «Форм» :=
      «либо» («список» l) (fun a => «либо» («список» r) (fun b => pure (.«равенС» a b)) «текстом»)
        («либо» («список» r) (fun _ => «текстом») «текстом»)
    «либо» («число» l) (fun a => «либо» («число» r) (fun b => pure (.«равен» a b)) «списком»)
      («либо» («число» r) (fun _ => «списком») «списком»)
  else if let some (l, r) := «надвое» s "содержит" then do pure (.«содержит» (← «список» l) (← «число» r))
  else if let some (l, r) := «надвое» s "начинается с" then do pure (.«начинается» (← «текст» l) (← «текст» r))
  else if let some (f, args) := «вызов?» s then do pure (.«вызовФ» f (← «доводы» args))
  else if «имя?» s then pure (.«имяФ» s)
  else .error false

def «шагФормулы» («форм» : String → «Чтение» «Форм») («число» : String → «Чтение» «ТермЧ»)
    («список» : String → «Чтение» «ТермС») («текст» : String → «Чтение» «ТермТ»)
    («доводы» : List String → «Чтение» «Доводы») («сумма» : String → «Чтение» «ТермСм»)
    («случаи» : List String → «Чтение» «Случаи») (s0 : String) : «Чтение» «Форм» :=
  let s := «ужать» s0
  if s = "да" then pure .«да»
  else if s = "нет" then pure .«нет»
  else if s.startsWith "разбор " then
    match «разделитьСверху» s "случай" with
    | «гол» :: «сл» =>
      if «сл».isEmpty then .error false else do
        pure (.«разборСм» (← «сумма» ((«ужать» «гол»).«сн» 7)) (← «случаи» «сл»))
    | [] => .error false
  else if let some (u, a, b) := «выбор» s then
    do pure (.«еслиФ» (← «форм» u) (← «форм» a) (← «форм» b))
  else if let some (l, r) := «надвое» s "или" then do pure (.«или» (← «форм» l) (← «форм» r))
  else if let some (l, r) := «надвое» s "и притом" then do pure (.«и» (← «форм» l) (← «форм» r))
  else if s.startsWith "не " then do pure (.«не» (← «форм» (s.«сн» 3)))
  else if s.startsWith "для всех " then
    match «разделитьСверху» s ":" with
    | «лево» :: «хвост» =>
      if «хвост».isEmpty then .error false else
      let «у» := «ужать» (" : ".intercalate «хвост»)
      match «надвое» ((«ужать» «лево»).«сн» 9) "из" with
      | some («п», «л») => if «имя?» «п» then do pure (.«всех» («ужать» «п») (← «список» «л») (← «форм» «у»)) else .error false
      | none => .error false
    | [] => .error false
  else if s.startsWith "есть такой " then
    match (s.«сн» 11).splitOn ", а именно " with
    | [«м», «хв»] =>
      match «хв».splitOn ", что " with
      | [«т», «у»] => if «имя?» «м» then do pure (.«есть» («м».«обр») (← «число» «т») (← «форм» «у»)) else .error false
      | _ => .error false
    | _ => .error false
  else if s.startsWith "пусто " then
    «либо» («список» (s.«сн» 6)) (fun l => pure (.«пусто» l)) (do pure (.«пустоТ» (← «текст» (s.«сн» 6))))
  else «шагСравнения» «число» «список» «текст» «доводы» s

/-- Довод вызова: выписанный конструктор — суммой; вызов с доводами — вызовом
    без сорта; иначе число, список, текст, признак, сумма — что прочтётся первым. -/
def «шагТела» («форм» : String → «Чтение» «Форм») («число» : String → «Чтение» «ТермЧ»)
    («список» : String → «Чтение» «ТермС») («текст» : String → «Чтение» «ТермТ»)
    («сумма» : String → «Чтение» «ТермСм») (s : String) : «Чтение» «Тело» :=
  if («ужать» s).startsWith "вариант «" then «либо» («сумма» s) (fun c => pure (.«сумма» c)) (.error false)
  else «либо» («число» s) (fun t => match t with
      | .«вызов» f d => if d matches .«нет» then pure (.«число» (.«вызов» f d)) else pure (.«вызов» f d)
      | t => pure (.«число» t))
    («либо» («список» s) (fun l => pure (.«список» l))
      («либо» («текст» s) (fun t => pure (.«текст» t))
        («либо» («форм» s) (fun u => pure (.«признак» u))
          («либо» («сумма» s) (fun c => pure (.«сумма» c)) (.error false)))))

/-- Терм-сумма: выписанный конструктор, вызов, имя. -/
def «шагСуммы» («доводы» : List String → «Чтение» «Доводы») («поля» : List String → «Чтение» «Поля»)
    (s0 : String) : «Чтение» «ТермСм» :=
  let s := «ужать» s0
  match «вариант?» s with
  | some (k, r) =>
    if r = "" then pure (.«вариант» k .«нет»)
    else if r.startsWith "с " then do pure (.«вариант» k (← «поля» («разделитьСверху» (r.«сн» 2) "и")))
    else .error false
  | none =>
    if let some (f, args) := «вызов?» s then do pure (.«вызовСм» f (← «доводы» args))
    else if «имя?» s then pure (.«имяСм» s)
    else .error false

/-- Поля конструктора: `«п» равным Т`. -/
def «шагПолей» («тело» : String → «Чтение» «Тело») («поля» : List String → «Чтение» «Поля») :
    List String → «Чтение» «Поля»
  | [] => pure .«нет»
  | x :: r =>
    match «надвое» x "равным" with
    | some (p, t) => do pure (.«ещё» («голо» p) (← «тело» t) (← «поля» r))
    | none => .error false

/-- Ветви разбора суммы: `вариант «В» с п как х и … то Ф`; разрез — по первому «то». -/
def «шагСлучаев» («форм» : String → «Чтение» «Форм») («случаи» : List String → «Чтение» «Случаи») :
    List String → «Чтение» «Случаи»
  | [] => pure .«нет»
  | x :: r =>
    match «разделитьСверху» («ужать» x) "то" with
    | «обр» :: «т» :: «ещё» =>
      match «вариант?» («ужать» «обр») with
      | some (k, rr) =>
        let bs? : Option (List (String × String)) :=
          if rr = "" then some []
          else if rr.startsWith "с " then
            («разделитьСверху» (rr.«сн» 2) "и").mapM (fun b => (fun (p, y) => («голо» p, y)) <$> «надвое» b "как")
          else none
        match bs? with
        | some bs => do
          let u ← «форм» (" то ".intercalate («т» :: «ещё»))
          pure (.«ещё» k bs u (← «случаи» r))
        | none => .error false
      | none => .error false
    | _ => .error false

def «шагДоводов» («тело» : String → «Чтение» «Тело») («доводы» : List String → «Чтение» «Доводы») :
    List String → «Чтение» «Доводы»
  | [] => pure .«нет»
  | a :: r => do pure (.«ещё» (← «тело» a) (← «доводы» r))

def «шагЧленов» («число» : String → «Чтение» «ТермЧ») («члены» : List String → «Чтение» «Члены») :
    List String → «Чтение» «Члены»
  | [] => pure .«нет»
  | a :: r => do pure (.«ещё» (← «число» a) (← «члены» r))

mutual
def «числоЗ» : Nat → String → «Чтение» «ТермЧ»
  | 0, _ => .error true
  | n + 1, s => «шагЧисла» («формЗ» n) («числоЗ» n) («списокЗ» n) («текстЗ» n) («доводыЗ» n) («суммаЗ» n) s
def «списокЗ» : Nat → String → «Чтение» «ТермС»
  | 0, _ => .error true
  | n + 1, s => «шагСписка» («формЗ» n) («числоЗ» n) («списокЗ» n) («доводыЗ» n) («членыЗ» n) s
def «текстЗ» : Nat → String → «Чтение» «ТермТ»
  | 0, _ => .error true
  | n + 1, s => «шагТекста» («формЗ» n) («числоЗ» n) («текстЗ» n) («доводыЗ» n) s
def «формЗ» : Nat → String → «Чтение» «Форм»
  | 0, _ => .error true
  | n + 1, s =>
    «шагФормулы» («формЗ» n) («числоЗ» n) («списокЗ» n) («текстЗ» n) («доводыЗ» n) («суммаЗ» n) («случаиЗ» n) s
def «телоЗ» : Nat → String → «Чтение» «Тело»
  | 0, _ => .error true
  | n + 1, s => «шагТела» («формЗ» n) («числоЗ» n) («списокЗ» n) («текстЗ» n) («суммаЗ» n) s
def «суммаЗ» : Nat → String → «Чтение» «ТермСм»
  | 0, _ => .error true
  | n + 1, s => «шагСуммы» («доводыЗ» n) («поляЗ» n) s
def «поляЗ» : Nat → List String → «Чтение» «Поля»
  | 0, _ => .error true
  | n + 1, l => «шагПолей» («телоЗ» n) («поляЗ» n) l
def «случаиЗ» : Nat → List String → «Чтение» «Случаи»
  | 0, _ => .error true
  | n + 1, l => «шагСлучаев» («формЗ» n) («случаиЗ» n) l
def «доводыЗ» : Nat → List String → «Чтение» «Доводы»
  | 0, _ => .error true
  | n + 1, l => «шагДоводов» («телоЗ» n) («доводыЗ» n) l
def «членыЗ» : Nat → List String → «Чтение» «Члены»
  | 0, _ => .error true
  | n + 1, l => «шагЧленов» («числоЗ» n) («членыЗ» n) l
end

def «запасЧтения» (s : String) : Nat := 8 * s.length + 64

def «число» (s : String) : Option «ТермЧ» := («числоЗ» («запасЧтения» s) s).«прочтено»

def «список» (s : String) : Option «ТермС» := («списокЗ» («запасЧтения» s) s).«прочтено»

def «текст» (s : String) : Option «ТермТ» := («текстЗ» («запасЧтения» s) s).«прочтено»

def «форм» (s : String) : Option «Форм» := («формЗ» («запасЧтения» s) s).«прочтено»

def «тело» (s : String) : Option «Тело» := («телоЗ» («запасЧтения» s) s).«прочтено»

/-- Тело функции по объявленному типу возврата. -/
def «телоПоТипу» («тип» : String) (s : String) : Option «Тело» :=
  let t := «голо» («сжатьПробелы» «тип»)
  if t = "признак" then (fun u => .«признак» u) <$> «форм» s
  else if t = "строка" then (fun u => .«текст» u) <$> «текст» s
  else if t.startsWith "список" then (fun u => .«список» u) <$> «список» s
  else if t = "число" || t = "нат" || t = "натуральное" || t = "неотрицательное" || t = "целое" then
    (fun u => .«число» u) <$> «число» s
  else «тело» s

/-! ## Исходник -/

/-- Строка без хвостового примечания `//`: внутри литерала — `"…"`, `'…'`, `«…»` с
    экраном `\\` — две косые не примечание. -/
def «безПримечания» (s : String) : String :=
  let rec «идти» : List Char → Option Char → Bool → List Char → List Char
    | [], _, _, acc => acc.reverse
    | c :: r, none, _, acc =>
      if c = '/' && r.head? = some '/' then acc.reverse
      else
        let z := if c = '"' then some '"' else if c = '\'' then some '\'' else if c = '«' then some '»' else none
        «идти» r z false (c :: acc)
    | c :: r, some z, e, acc =>
      «идти» r (if !e && c = z then none else some z) (!e && c = '\\') (c :: acc)
  String.ofList («идти» s.toList none false [])

/-- Строка так, как её читает язык. -/
def «какЧитаетЯзык» (s : String) : String :=
  «сжатьПробелы» ((«безПримечания» s).replace "\t" " ")

def «имяФункции» (s : String) : String :=
  let b := «безПримечания» s
  if b.startsWith "функция «" || b.startsWith "тотальная функция «" then
    match (b.splitOn "«")[1]? with
    | some «хв» => («хв».splitOn "»").headD ""
    | none => ""
  else ""

def «натуральноеИмя» (t : String) : Bool :=
  t = "неотрицательное" || t = "нат" || t = "натуральное" || t = "nat" || t = "naturo" || t = "自然数"

/-- Имя типа из объявленного текста: в ёлочках целиком, голым словом — первое слово. -/
def «имяТипа» (s : String) : String :=
  let t := s.«обр»
  if t.startsWith "«" then «голо» ((t.splitOn "»").headD t ++ "»") else (t.splitOn " ").headD ""

/-- Разворот псевдонима `тип «А» это Б` по цепочке (глубина 8). -/
def «основаТипа» («строки» : List String) («имя» : String) : String :=
  let «шаг» := fun («т» : String) =>
    match «строки».find? (fun l => («какЧитаетЯзык» l).«обр».startsWith ("тип «" ++ «т» ++ "» это ")) with
    | some l => «имяТипа» ((«какЧитаетЯзык» l).«обр».«сн» ("тип «" ++ «т» ++ "» это ").length)
    | none => «т»
  (List.range 8).foldl (fun «т» _ => «шаг» «т») «имя»

/-- Ширина беззнакового слова по имени типа, как его пишет объявление (сверщик:
    `верх_беззнакового_слова` от `имя_типа`, без разворота псевдонимов); иначе 0. -/
def «ширинаСлова» («т» : String) : Nat :=
  if «т» = "u8" then 8 else if «т» = "u16" then 16 else if «т» = "u32" then 32
  else if «т» = "u64" then 64 else 0

def «доводСтроки» («строки» : List String) («кусок» : String) : Option «Довод» :=
  match «кусок».splitOn ":" with
  | [«и», «т»] =>
    let «имя» := «голо» «и».«обр»
    let «т'» := «основаТипа» «строки» («имяТипа» «т»)
    if «имя» = "" then none else
    some ⟨«имя», «натуральноеИмя» «т'» || «т'» = "вес", «натуральноеИмя» «т'» || «т'» = "сотых" || «т'» = "тысячных",
      «ширинаСлова» («имяТипа» «т»)⟩
  | _ => none

def «объявление?» (l : String) : Bool :=
  ["принимает ", "возвращает ", "обеспечивает ", "требует ", "для всех ", "пример «", "дано ",
   "ожидается ", "теорема «", "использует "].any (fun p => l.startsWith p)

def «текстовыйДовод» («строки» : List String) («блок» : List String) («имя» : String) : Bool :=
  «блок».any fun l =>
    let l' := («какЧитаетЯзык» l).«обр»
    l'.startsWith "принимает " && ((l'.«сн» 10).splitOn ",").any fun k =>
      match k.splitOn ":" with
      | [i, t] => «голо» i.«обр» = «имя» && «основаТипа» «строки» («имяТипа» t) = "строка"
      | _ => false

def «ветвиПоПорядку» : List String → List (String × List String) → List (String × List String)
  | [], acc => acc
  | l :: r, acc =>
    if l.startsWith "случай " then «ветвиПоПорядку» r (acc ++ [(l.«сн» 7, [])])
    else match acc.getLast? with
      | some (h, b) => «ветвиПоПорядку» r (acc.dropLast ++ [(h, b ++ [l])])
      | none => «ветвиПоПорядку» r acc

def «телоВетви» : List String → Option String
  | [l] => some (if l.startsWith "то " then l.«сн» 3 else l)
  | _ => none

def «звеноВетви» (h : String) : Option (String × String) :=
  match h.splitOn " " with
  | [g, "и", x] => if «имя?» g && «имя?» x then some (g, x) else none
  | _ => none

def «многострочное» («строки» «блок» : List String) («тип» : String) : List String → Option «Тело»
  | l0 :: r =>
    if l0.startsWith "разбор " then
      let «что» := «ужать» («терм» (l0.«сн» 7))
      if «текстовыйДовод» «строки» «блок» «что» then none else do
        let «ветви» := «ветвиПоПорядку» r []
        let (_, bp) ← «ветви».find? (fun q => q.1 = "пусто")
        let (gx, bz) ← «ветви».find? (fun q => («звеноВетви» q.1).isSome)
        let (g, x) ← «звеноВетви» gx
        let tp ← «телоВетви» bp
        let tz ← «телоВетви» bz
        let l ← «список» «что»
        let t := «голо» («сжатьПробелы» «тип»)
        if t.startsWith "список" then
          pure (.«список» (.«разборС» l (← «список» («терм» tp)) g x (← «список» («терм» tz))))
        else if t = "число" || t = "нат" || t = "натуральное" || t = "неотрицательное" || t = "целое" then
          pure (.«число» (.«разбор» l (← «число» («терм» tp)) g x (← «число» («терм» tz))))
        else none
    else if l0.startsWith "свёртка " && !(r.any fun l => ["разбор ", "пусть ", "случай ", "то ", "иначе ", "если "].any (l.startsWith ·)) then
      let «хв» := " ".intercalate r
      let «весь» := if (l0.splitOn "→").length = 1 && («хв».splitOn "→").length = 1 then l0 ++ " → " ++ «хв» else l0 ++ " " ++ «хв»
      «телоПоТипу» «тип» («терм» «весь»)
    else none
  | [] => none

/-- Функция исходника по имени: строки от заголовка до следующего заголовка, тело. -/
def «функция» («строки» : List String) («чья» : String) : Option «Функция» :=
  let «нум» := «строки».zipIdx 1
  match «нум».find? (fun p => «имяФункции» p.1 = «чья») with
  | none => none
  | some (_, a) =>
    let «после» := «нум».filter (fun p => p.2 > a)
    let «своё» := «после».takeWhile (fun p => «имяФункции» p.1 = "")
    -- блок функции по сверщику: до первой строки с левого края
    let «блок» := «своё».takeWhile (fun p =>
      let z := p.1
      z = "" || z.startsWith " " || z.startsWith "\t" || z.startsWith "\r" || z.startsWith "//")
    let «читать» := fun (p : String × Nat) =>
      let l := («какЧитаетЯзык» p.1).«обр»
      if l.startsWith "требует " then
        match (l.splitOn "» ") with
        | _ :: «хв» => match «форм» («терм» ("» ".intercalate «хв»)) with
          | some f => (p.2, «Строка».«требует» f)
          | none => (p.2, «Строка».«иная»)
        | [] => (p.2, «Строка».«иная»)
      else if l.startsWith "принимает " then
        (p.2, «Строка».«принимает» (((l.«сн» 10).splitOn ",").filterMap («доводСтроки» «строки»)))
      else (p.2, «Строка».«иная»)
    let «тип» := match «блок».find? (fun p => («какЧитаетЯзык» p.1).«обр».startsWith "возвращает ") with
      | some p => («какЧитаетЯзык» p.1).«обр».«сн» 11
      | none => ""
    let «телоСтроки» := («блок».foldl (fun (acc : List (String × Nat) × Bool) p =>
      let l := («какЧитаетЯзык» p.1).«обр»
      if l = "" then acc
      else if acc.2 && p.1.startsWith "   " then acc
      else (if «объявление?» l then acc.1 else acc.1 ++ [p], l.startsWith "обеспечивает ")) ([], false)).1
    let «тело» := match «телоСтроки» with
      | [p] => («телоПоТипу» «тип» («терм» («какЧитаетЯзык» p.1))).map (fun t => (p.2, t))
      | p :: r => («многострочное» «строки» («блок».map (·.1)) «тип» ((p :: r).map fun q => («какЧитаетЯзык» q.1).«обр»)).map (fun t => (p.2, t))
      | [] => none
    some ⟨«чья», «своё».map «читать» ++ [(a, .«иная»)], «тело»⟩

def «сортаИмён» («строки» : List String) («чья» : String) : List String × List String :=
  let «нум» := «строки».zipIdx 1
  match «нум».find? (fun p => «имяФункции» p.1 = «чья») with
  | none => ([], [])
  | some (_, a) =>
    let «блок» := ((«нум».filter (fun p => p.2 > a)).takeWhile (fun p => «имяФункции» p.1 = "")).map
      (fun p => («какЧитаетЯзык» p.1).«обр»)
    let «сорт» := fun (t : String) => «основаТипа» «строки» («имяТипа» t)
    let «доводы» := «блок».flatMap fun l =>
      if l.startsWith "принимает " then
        ((l.«сн» 10).splitOn ",").filterMap fun k =>
          match k.splitOn ":" with
          | [i, t] => some («голо» i.«обр», «сорт» t)
          | _ => none
      else if l.startsWith "возвращает " then [("результат", «сорт» (l.«сн» 11))]
      else []
    ((«доводы».filter (·.2 = "список")).map (·.1), («доводы».filter (·.2 = "строка")).map (·.1))

def «поСорту» («сп» «тк» : List String) : «Форм» → «Форм»
  | .«равен» (.«имя» a) (.«имя» b) =>
    if a ∈ «сп» ∨ b ∈ «сп» then .«равенС» (.«имяС» a) (.«имяС» b)
    else if a ∈ «тк» ∨ b ∈ «тк» then .«равенТ» (.«имяТ» a) (.«имяТ» b)
    else .«равен» (.«имя» a) (.«имя» b)
  | .«не» f => .«не» («поСорту» «сп» «тк» f)
  | .«и» f g => .«и» («поСорту» «сп» «тк» f) («поСорту» «сп» «тк» g)
  | .«или» f g => .«или» («поСорту» «сп» «тк» f) («поСорту» «сп» «тк» g)
  | .«еслиФ» u f g => .«еслиФ» («поСорту» «сп» «тк» u) («поСорту» «сп» «тк» f) («поСорту» «сп» «тк» g)
  | f => f

def «починитьСорт» («сп» «тк» : List String) (u : «Утверждение») : «Утверждение» :=
  let c := «поСорту» «сп» «тк»
  { u with
    «цель» := c u.«цель»
    «вывод» := u.«вывод».map fun v =>
      { v with «цель» := c v.«цель», «шаги» := v.«шаги».map fun sh => { sh with «формула» := c sh.«формула» } }
    «функция» := { u.«функция» with «строки» := u.«функция».«строки».map fun q =>
      (q.1, match q.2 with | .«требует» f => .«требует» (c f) | r => r) }
    «обязательства» := u.«обязательства».map fun o => { o with «формула» := c o.«формула» } }

/-- Цель постусловия: хвост строки N после `обеспечивает «имя» `. -/
def «цельСтроки» («строки» : List String) (n : Nat) («имя» : String) : Option «Форм» :=
  match «строки»[n - 1]? with
  | none => none
  | some l =>
    let «хв» := ((«строки».drop n).takeWhile (fun z => z.startsWith "   " && («какЧитаетЯзык» z).«обр» ≠ "")).map
      (fun z => («какЧитаетЯзык» z).«обр»)
    let l' := " ".intercalate («какЧитаетЯзык» l :: «хв»)
    match l'.splitOn ("обеспечивает «" ++ «имя» ++ "» ") with
    | [_, «хв»] => «форм» («терм» «хв».«обр»)
    | _ => none

/-! ## Запись -/

def «вУголках» (s : String) : String :=
  match (s.splitOn "⟨")[1]? with
  | some «хв» => («хв».splitOn "⟩").headD ""
  | none => ""

def «вЁлочках» (s : String) (n : Nat) : String :=
  match (s.splitOn "«")[n]? with
  | some «хв» => («хв».splitOn "»").headD ""
  | none => ""

private def «формаПослеПри» (s : String) : String :=
  if s.length < 4 || s.contains ' ' || s.endsWith "мя" then s
  else if s.endsWith "а" || s.endsWith "я" || s.endsWith "о" then
    String.ofList s.toList.dropLast ++ (if s.endsWith "ия" then "и" else "е")
  else s

/-- 8192: блок «история» читается тем, во что его превращает разбор (SPEC.md, раздел об
    истории), строка в строку, как `истории_функциями` в checker.c; зовут её второй сверщик
    и сверка вердиктов. Заголовок — тотальная функция, «как» и «при» — предусловия,
    «хочу» — постусловие, тело встаёт на строку «чтобы», «тогда» — пустая строка.
    Нумерация не сдвигается: запись ссылается на строки самой истории. Тело строится из
    «хочу», на слово записи не берётся. -/
def «историиФункциями» («строки» : List String) : List String := Id.run do
  let mut r : Array String := #[]
  let mut «внутри» := false
  let mut «в» := ""
  let mut «ц» := ""
  let mut «гр» := ""
  for «сырая» in «строки» do
    let l := («какЧитаетЯзык» «сырая»).«обр»
    if «сырая».startsWith "история «" then
      «внутри» := true
      r := r.push s!"тотальная функция «{«вЁлочках» «сырая» 1}»"
    else if !«внутри» || !(«сырая».startsWith " " || «сырая».startsWith "\t" || l = "") then
      «внутри» := false
      r := r.push «сырая»
    else if l.startsWith "как «" then
      r := r.push s!"  требует «как {«вЁлочках» l 1}» «кто».«{«вЁлочках» l 1}»"
    else if l.startsWith "хочу «" then
      «в» := «вЁлочках» l 1
      «ц» := ((l.splitOn s!"«{«в»}» ")[1]?.getD "").«обр»
      «гр» := ((«ц».splitOn (if «ц».startsWith "не меньше " then "не меньше " else "не больше "))[1]?.getD "").«обр»
      r := r.push s!"  обеспечивает «хочу: {«в»} {«ц»}» результат {«ц»}"
    else if l.startsWith "чтобы " then
      r := r.push s!"  если «{«в»}» {«ц»} то «{«в»}» иначе {«гр»}"
    else if l.startsWith "при " then
      let «слово» := (l.splitOn " ")[1]?.getD ""
      let «пв» := if l.startsWith "при «" then «вЁлочках» l 1
        else if «слово» = «формаПослеПри» «в» then «в» else «слово»
      let «пг» := ((l.splitOn " не меньше ")[1]?.getD "").«обр»
      r := r.push s!"  требует «при: {«пв»} не меньше {«пг»}» «{«пв»}» не меньше {«пг»}"
    else
      r := r.push (if l.startsWith "тогда " then "" else «сырая»)
  return r.toList

/-- Число после ПОСЛЕДНЕЙ метки: имя утверждения само может содержать «строка ». -/
def «числоПосле» (s : String) («метка» : String) : Option Nat :=
  match (s.splitOn «метка»).reverse with
  | «хв» :: _ :: _ => ((«хв».«обр».splitOn " ").headD "").toNat?
  | _ => none

/-- Строки тел, на которые ссылаются шаги Разв3 записи (`… Разв3 ⟨Ф⟩ из N строка M`). -/
def «строкиРазв3» («текст» : String) : List Nat :=
  («текст».splitOn "\n").filterMap fun l =>
    let l' := l.«обр»
    if l'.startsWith "вывод " && («слово» l' 2) == "Разв3" then «числоПосле» ((l'.splitOn "⟩").getD 1 "") "строка "
    else none
where «слово» (s : String) (n : Nat) : String := (s.splitOn " ").getD n ""

/-- Функции с телом одной строкой — для Разв3: только те, чью строку тела называет
    шаг Разв3 записи; хозяин строки — ближайший заголовок функции выше, как у
    сверщика (`хозяин_строки`). Имя — в ёлочках, параметры из `принимает`, тело
    по объявленному типу. Тела прочих функций читатель не трогает. -/
def «определения» («строки» : List String) («нужные» : List Nat) : List «Определение» :=
  «нужные».eraseDups.filterMap fun m => do
    let «и» ← ((«строки».take m).reverse.map «имяФункции»).find? (· ≠ "")
    let f ← «функция» «строки» «и»
    let (m', t) ← f.«тело»
    if m' ≠ m then none else
    let ps := f.«строки».flatMap (fun p => match p.2 with | .«принимает» d => d.map (·.«имя») | _ => [])
    pure ⟨"«" ++ «и» ++ "»", ps, m, t⟩

/-- Заглушка формулы шага по правилу ВНЕ приёмки, которую читатель не знает
    (у Ч5 — «к строке»): вызов с именем, которого в языке быть не может. Такой
    шаг приёмка не берёт по имени правила (`«шаг?»` — `none`), и проверка на нём
    останавливается с вердиктом «ВНЕ»; до его формулы не доходит ни одно
    сличение. Шаг по правилу приёмки с непрочтённой формулой — по-прежнему
    «НЕ ПРОЧЁЛ». -/
def «непрочтено» : «Форм» := .«вызовФ» "⟨формула вне приёмки не прочтена⟩" .«нет»

/-- Шаг `вывод N ИМЯ ⟨Ф⟩ ОСНОВАНИЕ`. -/
def «шаг» (l : String) («вне» : Bool := false) : Except String «Шаг» := do
  let «слова» := l.«обр».splitOn " "
  let «номер» ← match («слова»[1]?).bind String.toNat? with
    | some n => pure n | none => throw s!"строка «{l}»: номер шага не число"
  let «правило» := «слова».getD 2 ""
  let «хвост» := (match (l.splitOn "⟩")[1]? with | some x => x.«обр» | none => "")
  let «осн» ← if «хвост» = "сам" then pure «Основание».«сам»
    else if «хвост».startsWith "строка " then
      match («хвост».«сн» 7).«обр».toNat? with
      | some n => pure (.«строка» n) | none => throw s!"строка «{l}»: номер строки не число"
    else if «хвост».startsWith "из " then
      match ((«хвост».«сн» 3).«обр».splitOn " ") with
      | [n] => match n.toNat? with | some n => pure (.«из» n) | none => throw s!"строка «{l}»: основание «из»"
      | [n, "строка", m] => match n.toNat?, m.toNat? with
        | some n, some m => pure (.«изСтрока» n m) | _, _ => throw s!"строка «{l}»: основание «из … строка»"
      | [n, m] => match n.toNat?, m.toNat? with
        | some n, some m => pure (.«из2» n m) | _, _ => throw s!"строка «{l}»: основание «из N M»"
      | [n, m, k] => match n.toNat?, m.toNat?, k.toNat? with
        | some n, some m, some k => pure (.«из3» n m k) | _, _, _ => throw s!"строка «{l}»: основание «из N M K»"
      | _ => throw s!"строка «{l}»: основание «из» разобрано быть не может"
    else throw s!"строка «{l}»: основание не названо"
  let «ф» ← match «форм» («терм» («вУголках» l)) with
    | some f => pure f
    | none =>
      if «вне» || «внеПриёмки» «правило» «осн» then pure «непрочтено»
      else throw s!"строка «{l}»: формула не читается"
  pure ⟨«номер», «правило», «ф», «осн», «терм» («вУголках» l)⟩

/-- Запись, разрезанная на утверждения: заголовок и обрезанные строки под ним. -/
def «собрать» : List String → Option (String × List String) → List (String × List String) →
    List (String × List String)
  | [], «тек», «итог» => match «тек» with | some t => «итог» ++ [t] | none => «итог»
  | l :: r, «тек», «итог» =>
    let «закрыть» := match «тек» with | some t => «итог» ++ [t] | none => «итог»
    if l.startsWith "утверждение «" then «собрать» r (some (l, [])) «закрыть»
    else if l.«обр» = "конец утверждения" then «собрать» r none «закрыть»
    else match «тек» with
      | some (h, b) => «собрать» r (some (h, b ++ [l.«обр»])) «итог»
      | none => «собрать» r none «итог»

def «утвержденияТекстом» («текст» : String) : List (String × List String) :=
  «собрать» («текст».splitOn "\n") none []

/-- Блок утверждения, который сверщик проигрывает: вердикт «доказано», есть
    строки `вывод`, и либо над ним теорема (`сверить_теорему`), либо нет ни
    посылок, ни ходов (`без_теоремы`). -/
def «проигрывается» (b : List String) : Bool :=
  b.any (· = "вердикт доказано") && b.any (·.startsWith "вывод ") &&
  (b.any (·.startsWith "теорема «") || !(b.any (fun l => l.startsWith "посылка " || l.startsWith "ход ")))

/-- Строй блока — как его требует `проиграть_вывод`: «вывод цель» одна и
    первой, «вывод конец» одна и последней, шагов от одного до шестидесяти
    четырёх. Отказ здесь — отказ сверщика в том же месте. -/
def «стройБлока» («строки» : List String) : Except String Unit := do
  unless ((«строки».head?).map (·.startsWith "вывод цель")).getD false do
    throw "шаг стоит до «вывод цель»"
  unless («строки».filter (·.startsWith "вывод цель")).length = 1 do
    throw "строка «вывод цель» стоит дважды"
  unless («строки».filter (· = "вывод конец")).length ≤ 1 do
    throw "строка «вывод конец» стоит дважды"
  unless «строки».getLast? = some "вывод конец" do
    throw "блок вывода не закрыт строкой «вывод конец»"
  unless «строки».length ≥ 3 do throw "в блоке вывода нет ни одного шага"
  unless «строки».length ≤ 66 do
    throw "шагов вывода больше шестидесяти четырёх — столько сверщик не берёт"

/-- В Н3 однословное имя в кавычках сначала выглядит как вызов без доводов.
    Разрешаем его по явному параметру этой функции. Совпадение с именем
    функции и повторное объявление оставляют вызов без изменений. -/
private def «именаН3» (ls : List String) (f : «Функция») : List String :=
  f.«строки».flatMap fun (n,l) =>
    match l with
    | .«принимает» ds =>
      let raw := («какЧитаетЯзык» (ls.getD (n-1) "")).«обр»
      ((raw.«сн» 10).splitOn ",").filterMap fun k => do
        let [q,_] := k.splitOn ":" | none
        let x := «голо» q.«обр»
        guard (q.«обр» == "«" ++ x ++ "»" && «имя?» x && x != "результат")
        guard (x.toList.all fun c => c.isAlphanum || c == '_' || ('А' ≤ c && c ≤ 'я') || c == 'ё' || c == 'Ё')
        guard (ds.any fun d => d.«имя» == x && d.«сДном»)
        guard (f.«параметры».count x == 1 && !(ls.any fun s => «имяФункции» s == x))
        pure x
    | _ => []

/-- Уточнение касается только числовых выражений без локального связывания. -/
private def «термН3» (xs : List String) : «ТермЧ» → «ТермЧ»
  | .«вызов» f .«нет» =>
    if xs.any (fun x => f == "«" ++ x ++ "»") then .«имя» f else .«вызов» f .«нет»
  | .«плюс» a b => .«плюс» («термН3» xs a) («термН3» xs b)
  | .«минус» a b => .«минус» («термН3» xs a) («термН3» xs b)
  | .«умножить» a b => .«умножить» («термН3» xs a) («термН3» xs b)
  | t => t

private def «уточнитьН3» (ls : List String) (u : «Утверждение») : «Утверждение» := Id.run do
  let some v := u.«вывод» | return u
  if !v.«шаги».any (fun sh => sh.«правило» == "Н3") then return u
  let xs := «именаН3» ls u.«функция»
  if xs.isEmpty then return u
  let t := «термН3» xs
  let c : «Форм» → «Форм» := fun
    | .«неМеньше» a b => .«неМеньше» (t a) (t b)
    | p => p
  let some (n, .«число» body) := u.«функция».«тело» | return u
  -- Кавычки остаются частью имени в объявлении и в терме. Иначе подмена
  -- «S» на S в записи могла бы получить тот же довод.
  let arg := fun (d : «Довод») =>
    if xs.contains d.«имя» then { d with «имя» := "«" ++ d.«имя» ++ "»" } else d
  let lines := u.«функция».«строки».map fun (i,s) =>
    (i, match s with | .«принимает» ds => .«принимает» (ds.map arg) | z => z)
  let f := { u.«функция» with «строки» := lines, «тело» := some (n, .«число» (t body)) }
  let steps := v.«шаги».map fun sh => { sh with «формула» := c sh.«формула» }
  return { u with
    «функция» := f
    «цель» := c u.«цель»
    «вывод» := some { v with «цель» := c v.«цель», «шаги» := steps } }

#guard «число» "«S»" = some (.«вызов» "«S»" .«нет»)
#guard «термН3» ["S"] (.«вызов» "«S»" .«нет») = .«имя» "«S»"
#guard «термН3» [] (.«вызов» "«S»" .«нет») = .«вызов» "«S»" .«нет»
#guard «термН3» ["S"] (.«вызов» "«T»" .«нет») = .«вызов» "«T»" .«нет»
#guard «термН3» ["S"] (.«имя» "S") = .«имя» "S"
#guard «термН3» ["S"] (.«вызов» "«S»" (.«ещё» (.«число» (.«лит» 3)) .«нет»)) =
  .«вызов» "«S»" (.«ещё» (.«число» (.«лит» 3)) .«нет»)

private def «пробаН3» (ls : List String) : List String := Id.run do
  let src := "тотальная функция «F»" :: ls
  let some f := «функция» src "F" | return []
  return «именаН3» src f

#guard «пробаН3» ["  принимает «S»: нат"] = ["S"]
#guard «пробаН3» ["  принимает S: нат"] = []
#guard «пробаН3» ["  принимает «S»: число"] = []
#guard «пробаН3» ["  принимает «S»: нат, S: число"] = []
#guard «пробаН3» ["  принимает «S»: нат", "тотальная функция «S»"] = []

/-- Одно утверждение: заголовок, строки под ним, строки исходника. -/
def «утверждение» (h : String) (b : List String) («исходник» : List String)
    («опр» : List «Определение») («реестр» : List «Постусловие» := []) : Except String «Утверждение» := do
  let «имя» := «вЁлочках» h 1
  let «чья» := «вЁлочках» h 2
  let n := («числоПосле» h "строка ").getD 0
  let «вердикт» := match b.find? (·.startsWith "вердикт ") with | some l => l.«сн» 8 | none => ""
  let «естьПХ» := b.any (fun l => l.startsWith "посылка " || l.startsWith "ход ")
  let «обяз» := b.filterMap (fun l =>
    if l.startsWith "обязательство вход «" then
      match «форм» («терм» («вУголках» l)), «числоПосле» ((l.splitOn "⟩").getD 1 "") "строка " with
      | some f, some k => some (⟨«вЁлочках» l 1, f, k⟩ : «Обязательство»)
      | _, _ => none
    else none)
  let «выводСтроки» := b.filter (·.startsWith "вывод ")
  let «вывод» ← if «выводСтроки».isEmpty then pure none else do
    «стройБлока» «выводСтроки»
    let «цель» ← match «выводСтроки».find? (·.startsWith "вывод цель") with
      | some l => match «форм» («терм» («вУголках» l)) with
        | some f => pure f
        -- цель-разбор суммы (задача 6432) модель не читает: блок с заглушкой-целью
        -- принят быть не может — цель сличается, лишь когда приняты все шаги
        | none => pure «непрочтено»
      | none => throw "блок без строки «вывод цель»"
    -- после первого шага по правилу вне приёмки прогон не идёт: формулы дальше
    -- нечитаемыми бывают (цель-разбор суммы, 6432) и получают заглушку
    let («шаги», _) ← («выводСтроки».filter (fun l => !(l.startsWith "вывод цель") && l ≠ "вывод конец")).foldlM
      (fun (acc : List «Шаг» × Bool) l => do
        let «ш» ← «шаг» l acc.2
        pure (acc.1 ++ [«ш»], acc.2 || «внеПриёмки» «ш».«правило» «ш».«основание»)) ([], false)
    pure (some ⟨«цель», «шаги»⟩)
  let «ф» ← match «функция» «исходник» «чья» with
    | some f => pure f
    | none => throw s!"функции «{«чья»}» в исходнике нет"
  let «цель» ← match «цельСтроки» «исходник» n «имя» with
    | some c => pure c
    | none => pure «непрочтено»
  let (sp, tk) := «сортаИмён» «исходник» «чья»
  let u := «починитьСорт» sp tk ⟨«имя», «ф», «цель», «вердикт», «естьПХ», «обяз», «вывод», «опр», [], «реестр»⟩
  pure («уточнитьН3» «исходник» u)

/-- Строка реестра из принятого утверждения: функция в ёлочках, её параметры, цель. -/
def «постусловиеИз» (u : «Утверждение») : «Постусловие» :=
  ⟨"«" ++ u.«функция».«имя» ++ "»", u.«функция».«параметры», u.«цель», ""⟩

/-- Строки реестра по именам постусловий, проверенных раньше (второй сверщик ведёт
    их список именами, как `доказанные_свойства` сверщика): у каждого имени — строка
    `обеспечивает «имя» Ф` исходника, хозяин — ближайший заголовок функции выше. Имя,
    которого в исходнике нет или чья формула не читается, строки не даёт. -/
def «постусловия» («строки» : List String) («имена» : List String) : List «Постусловие» :=
  «имена».eraseDups.filterMap fun «и» => do
    let «нум» := «строки».zipIdx 1
    let (_, n) ← «нум».find? (fun p => ((«какЧитаетЯзык» p.1).«обр»).startsWith ("обеспечивает «" ++ «и» ++ "» "))
    let «чья» ← ((«строки».take n).reverse.map «имяФункции»).find? (· ≠ "")
    let f ← «функция» «строки» «чья»
    let «ф» ← «цельСтроки» «строки» n «и»
    let (sp, tk) := «сортаИмён» «строки» «чья»
    pure ⟨"«" ++ «чья» ++ "»", f.«параметры», «поСорту» sp tk «ф», ""⟩

/-- Разбор записи: все утверждения; не прочлось одно — не прочлась запись. -/
def «запись» («текст» : String) («исходник» : List String) : Except String «Запись» := do
  let «путь» := match («текст».splitOn "\n").find? (·.startsWith "исходник ") with
    | some l => l.«сн» 9
    | none => ""
  let «опр» := «определения» «исходник» («строкиРазв3» «текст»)
  -- реестр растёт по ходу записи: принятое приёмкой утверждение входит в реестр следующих
  let («утв», _) ← («утвержденияТекстом» «текст»).foldlM (fun (acc : List «Утверждение» × List «Постусловие») (h, b) =>
    match «утверждение» h b «исходник» «опр» acc.2 with
    | .ok u => pure (acc.1 ++ [u], if «принят?» u then acc.2 ++ [«постусловиеИз» u] else acc.2)
    | .error e => throw s!"утверждение «{«вЁлочках» h 1}»: {e}") ([], [])
  pure ⟨«путь», «утв»⟩

/- ПРОБА ЧИТАТЕЛЯ (задача 4058): `[]` и «пустой список» читаются одним термом,
   непустой выписанный список — по-прежнему выписанным, член за членом. -/
#guard «список» "[]" = some .«пустой»
#guard «список» "пустой список" = some .«пустой»
#guard «список» "[1, 2]" = some (.«выписан» (.«ещё» (.«лит» 1) (.«ещё» (.«лит» 2) .«нет»)))

/- ПРОБА ЧИТАТЕЛЯ (Т2, Э5, Э6 в приёмке): отображение, ярлык функции членом списка
   и ярлык на месте вызова в скобках — так их пишет подстановка сверщика. -/
#guard «список» "отобразить функции как ф → ф от 1" =
  some (.«отобразить» (.«имяС» "функции") "ф" (.«вызов» "ф" (.«ещё» (.«число» (.«лит» 1)) .«нет»)))
#guard «число» "функция «Удвоить»" = some (.«ярлык» "«Удвоить»")
#guard «список» "[функция «Удвоить», функция «Квадрат»]" =
  some (.«выписан» (.«ещё» (.«ярлык» "«Удвоить»") (.«ещё» (.«ярлык» "«Квадрат»") .«нет»)))
#guard «число» "( функция «Удвоить» ) от 1" =
  some (.«вызов» "функция «Удвоить»" (.«ещё» (.«число» (.«лит» 1)) .«нет»))
#guard «число» "функция «Удвоить» от 1" = none

/- ПРОБА ЧИТАТЕЛЯ (Ч5 в приёмке): «к строке» от длины выписанного списка. -/
#guard «текст» "( к строке ( длина [первый, второй] ) )" =
  some (.«кСтроке» (.«длина» (.«выписан» (.«ещё» (.«имя» "первый") (.«ещё» (.«имя» "второй") .«нет»)))))

/- ПРОБА ЧИТАТЕЛЯ (Сл1, Сл2): «к числу» над именем и ширина слова довода. -/
#guard «число» "( к числу х )" = some (.«кЧислу» (.«имя» "х"))
#guard («доводСтроки» [] " х: u8").map (·.«слово») = some 8
#guard («доводСтроки» [] " х: u64").map (·.«слово») = some 64
#guard («доводСтроки» [] " х: i8").map (·.«слово») = some 0

end «Разбор»

