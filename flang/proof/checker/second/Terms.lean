import Source

open «Разбор»

namespace «Второй»

def «обрезать» (s : String) : String :=
  let cs := s.toList
  let «пуст» := fun (c : Char) => c = ' ' || c = '\t' || c = '\r'
  String.ofList ((cs.dropWhile «пуст»).reverse.dropWhile «пуст»).reverse

def «одноЧисло» (a b : Float) : Bool :=
  (a == b && (a.toBits >>> 63) == (b.toBits >>> 63)) || (a.isNaN && b.isNaN)

def «заменить» (t a b : String) : String := if a = "" then t else b.intercalate (t.splitOn a)

def «сжать» (t : String) : String := " ".intercalate ((t.splitOn " ").filter (· ≠ ""))

def «развести» (t : String) : String := Id.run do
  let mut out : List Char := []
  let mut «закр» : Option Char := none
  let mut «экран» := false
  let mut «пробел» := true
  for c in t.toList do
    match «закр» with
    | some z =>
      out := c :: out
      if «экран» || c ≠ z then pure () else «закр» := none
      «экран» := !«экран» && c = '\\'
      «пробел» := false
    | none =>
      if c = ':' || c = '(' || c = ')' then
        if !«пробел» then out := ' ' :: out
        out := ' ' :: c :: out
        «пробел» := true
      else if c = ' ' then
        if !«пробел» then out := ' ' :: out; «пробел» := true
      else
        out := c :: out
        «закр» := if c = '"' then some '"' else if c = '\'' then some '\'' else if c = '«' then some '»' else none
        «экран» := false
        «пробел» := false
  let r := String.ofList out.reverse
  return if «пробел» && r ≠ "" then (r.dropEnd 1).toString else r

def «скобкиРавны» (t : String) : Bool := (t.splitOn "(").length = (t.splitOn ")").length

def «непровал» (t : String) : Bool :=
  (t.toList.foldl (fun (a : Int × Bool) c =>
    if c = '(' then (a.1 + 1, a.2) else if c = ')' then (a.1 - 1, a.2 || a.1 - 1 < 0) else a) (0, false)).2 == false

def «безКраёвТ» (t : String) : String := if t.length < 3 then "" else ((t.drop 1).dropEnd 1).toString

def «однаПараТ» (t : String) : Bool :=
  t.length ≥ 3 && t.startsWith "(" && t.endsWith ")" && «скобкиРавны» t && «непровал» («безКраёвТ» t)

def «снятьПару» (t : String) : String := if «однаПараТ» t then «обрезать» («безКраёвТ» t) else t

def «ужатьТ» (t : String) : String := «снятьПару» («снятьПару» («снятьПару» («снятьПару» («обрезать» t))))

def «т» (t : String) : String := «ужатьТ» («развести» t)

def «вСкобки» (t : String) : String := if !((t.splitOn " ").length > 1) || «однаПараТ» t then t else "( " ++ t ++ " )"

/-! ## Дерево терма по старшинству языка

Терм приходит текстом, а дерево у него одно — то, что строит разбор языка
(`docs/flang/SPEC.md`, «Приоритеты»): или < и притом < не < сравнения < плюс минус <
умножить делить остаток; сложение и умножение собираются влево, сравнение в выражении одно.
Всё, что режет терм по знаку, ищет в нём подтерм, меняет его или считает, идёт по дереву
`«Д»`: `10 минус 2 плюс 3` есть `(10 минус 2) плюс 3`, и `б плюс ц` в `а умножить на б
плюс ц` не подтерм. Формы, у которых последняя часть тянется до конца терма (`если`,
кванторы, `разбор`, `свёртка`…), знаков внутри себя наружу не отдают. Чего чтение не берёт
(две связки сравнения, чужое `не`, голые `то`, `иначе`, `случай`, несошедшиеся скобки) —
лист `«сырой»`: в нём ничего не ищется и не меняется. Чтение повторяет `корень_терма`
сверщика на C; что оно совпадает с разбором языка — сверка, не теорема. -/

/-- Знаки языка словами и их ярус. Длинное слово стоит раньше своего начала. -/
def «знакиЯзыка» : List (List String × Nat) :=
  [(["побитовое", "или"], 5), (["исключающее", "или"], 5), (["побитовое", "и"], 5),
   (["сдвиг", "влево", "на"], 5), (["сдвиг", "вправо", "на"], 5), (["поворот", "влево", "на"], 5),
   (["поворот", "вправо", "на"], 5),
   (["или"], 1), (["и", "притом"], 2),
   (["не", "равен"], 4), (["не", "равно"], 4), (["не", "равна"], 4), (["не", "больше"], 4), (["не", "меньше"], 4),
   (["не", "убывает"], 4),
   (["равен"], 4), (["равно"], 4), (["равна"], 4), (["больше"], 4), (["меньше"], 4),
   (["содержит"], 4), (["начинается", "с"], 4), (["как", "вариант"], 4),
   (["плюс"], 5), (["минус"], 5),
   (["умножить", "на"], 6), (["делить", "на"], 6), (["остаток", "от"], 6)]

/-- Ярус знака языка; 0 — слово не знак (`то`, `иначе`, `и`, `с`…). -/
def «ярусЗнака» (op : String) : Nat :=
  match «знакиЯзыка».find? (fun z => " ".intercalate z.1 = op) with
  | some z => z.2
  | none => 0

/-- Формы, чья последняя часть тянется до конца терма. -/
def «хваты» : List (List String) :=
  [["если"], ["для", "всех"], ["есть", "такой"], ["существует"], ["разбор"], ["пусть"],
   ["свёртка"], ["отобразить"], ["отфильтровать"], ["список", "из"]]

structure «Лекс» where
  «слова» : List (Nat × String) := []
  «тек» : List Char := []
  «нач» : Nat := 0
  «гл» : Nat := 0
  «ёл» : Nat := 0
  «кав» : Bool := false
  «экр» : Bool := false
  «беда» : Bool := false
  «поз» : Nat := 0

/-- Шаг нарезки на слова верхнего уровня: скобки обоих видов, строка в кавычках и имя в
    «ёлочках» — одно слово, какие бы пробелы внутри ни стояли (`конец_слова` на C). -/
def «шагЛекса» (s : «Лекс») (c : Char) : «Лекс» :=
  let «взять» := fun (x : «Лекс») =>
    { x with «тек» := c :: s.«тек», «нач» := if s.«тек».isEmpty then s.«поз» else s.«нач», «поз» := s.«поз» + 1 }
  if s.«беда» then s
  else if s.«кав» then
    if s.«экр» then «взять» { s with «экр» := false }
    else if c = '\\' then «взять» { s with «экр» := true }
    else if c = '"' then «взять» { s with «кав» := false }
    else «взять» s
  else if c = '"' then «взять» { s with «кав» := true }
  else if c = '«' then «взять» { s with «ёл» := s.«ёл» + 1 }
  else if c = '»' then «взять» { s with «ёл» := s.«ёл» - 1 }
  else if s.«ёл» > 0 then «взять» s
  else if c = '(' || c = '[' then «взять» { s with «гл» := s.«гл» + 1 }
  else if c = ')' || c = ']' then
    if s.«гл» = 0 then { s with «беда» := true } else «взять» { s with «гл» := s.«гл» - 1 }
  else if c = ' ' && s.«гл» = 0 then
    if s.«тек».isEmpty then { s with «поз» := s.«поз» + 1 }
    else { s with «слова» := (s.«нач», String.ofList s.«тек».reverse) :: s.«слова», «тек» := [], «поз» := s.«поз» + 1 }
  else «взять» s

/-- Слова верхнего уровня с местом первого знака; `none` — скобки либо кавычки не сошлись. -/
def «словаСМестами» (t : String) : Option (List (Nat × String)) :=
  let s := t.toList.foldl «шагЛекса» {}
  if s.«беда» || s.«кав» || s.«гл» ≠ 0 || s.«ёл» ≠ 0 then none
  else some ((if s.«тек».isEmpty then s.«слова» else (s.«нач», String.ofList s.«тек».reverse) :: s.«слова»).reverse)

def «словаВерха» (t : String) : Option (List String) := («словаСМестами» t).map (·.map (·.2))

/-- Корень терма: лист (ряд слов без знака), знак языка на месте `i` длиной `len` слов,
    отрицание, форма до конца терма либо терм, которого чтение не берёт. -/
inductive «Корень» where
  | «лист»
  | «знак» (i len : Nat) (op : String) («ярус» : Nat)
  | «не»
  | «хват»
  | «нечитаем»

structure «Скан» where
  «посл» : List (Nat × Nat × Nat × String) := []
  «сравнений» : Nat := 0
  «первоеНе» : Bool := false
  «чужоеНе» : Bool := false
  «нечитаем» : Bool := false

/-- Проход по словам терма слева направо (`корень_терма` на C): последний знак каждого
    яруса, счёт сравнений, место слова `не`. `none` — терм начат формой до конца терма. -/
def «сканКорня» : Nat → List String → Nat → Nat → Bool → «Скан» → Option «Скан»
  | 0, _, _, _, _, st => some st
  | _ + 1, [], _, _, _, st => some st
  | n + 1, w :: r, i, «слов», «нач», st =>
    if «хваты».any (·.isPrefixOf (w :: r)) || («слов» > 0 && w = "равным") then
      if «слов» = 0 then none else some st
    else
      let st := if w = "то" || w = "иначе" || w = "случай" then { st with «нечитаем» := true } else st
      match (if «слов» > 0 && !«нач» then «знакиЯзыка».find? (·.1.isPrefixOf (w :: r)) else none) with
      | some (z, «я») =>
        «сканКорня» n ((w :: r).drop z.length) (i + z.length) («слов» + 1) (decide («я» ≤ 2))
          { st with «посл» := («я», i, z.length, " ".intercalate z) :: st.«посл»,
                    «сравнений» := st.«сравнений» + (if «я» = 4 then 1 else 0) }
      | none =>
        if w = "не" then
          «сканКорня» n r (i + 1) («слов» + 1) «нач»
            (if !«нач» then { st with «чужоеНе» := true } else if «слов» = 0 then { st with «первоеНе» := true } else st)
        else «сканКорня» n r (i + 1) («слов» + 1) false st

def «корень» (ws : List String) : «Корень» :=
  match «сканКорня» (ws.length + 1) ws 0 0 true {} with
  | none => .«хват»
  | some st =>
    let «знакЯруса» := fun (k : Nat) => (st.«посл».find? (·.1 = k)).map (fun (x : Nat × Nat × Nat × String) => «Корень».«знак» x.2.1 x.2.2.1 x.2.2.2 x.1)
    if st.«нечитаем» then .«нечитаем»
    else match «знакЯруса» 1 with
    | some k => k
    | none => match «знакЯруса» 2 with
    | some k => k
    | none =>
      if st.«чужоеНе» then .«нечитаем»
      else if st.«первоеНе» then .«не»
      else if st.«сравнений» > 1 then .«нечитаем»
      else match «знакЯруса» 4 with
      | some k => k
      | none => match «знакЯруса» 5 with
      | some k => k
      | none => match «знакЯруса» 6 with
      | some k => k
      | none => .«лист»

/-- Места слов `то` и `иначе` верхнего уровня у `если У то А иначе Б` (`места_выбора` на C):
    наше `иначе` — то, перед которым все вложенные `если` закрыты своими. -/
def «местаВыбора» (ws : List String) : Option (Nat × Nat) :=
  if ws.head? ≠ some "если" then none else
  let r := (ws.drop 1).foldl (fun (a : Nat × Nat × Option Nat × Option Nat) w =>
    let (i, «откр», «то», «иначе») := a
    if «иначе».isSome then a
    else if w = "если" then (i + 1, «откр» + 1, «то», «иначе»)
    else if w = "то" && «то».isNone then (i + 1, «откр», some i, «иначе»)
    else if w = "иначе" then (if «откр» > 0 then (i + 1, «откр» - 1, «то», «иначе») else (i + 1, «откр», «то», some i))
    else (i + 1, «откр», «то», «иначе»)) (1, 0, none, none)
  match r.2.2.1, r.2.2.2 with
  | some «то», some «иначе» => if «то» > 1 && «иначе» > «то» + 1 && «иначе» + 1 < ws.length then some («то», «иначе») else none
  | _, _ => none

/-- Вид ряда слов: лист (вызов, встроенная форма, имя), форма до конца терма (связыватель)
    либо раздвинутый выписанный список `[ а , б ]`. -/
inductive «ВидРяда» where
  | «лист»
  | «хват»
  | «список»
  deriving DecidableEq, Repr

/-- Дерево терма. `«скобки»` и слова хранятся как написаны: текст дерева — его слова через
    пробел. Ряд слов — цепь звеньев `«звено»` до `«конец»`. -/
inductive «Д» where
  | «слово» (w : String)
  | «скобки» (d : «Д»)
  | «знак» (op : String) («л» «п» : «Д»)
  | «не» (d : «Д»)
  | «если» («у» «а» «б» : «Д»)
  | «ряд» («вид» : «ВидРяда») (es : «Д»)
  | «звено» (d : «Д») («дальше» : «Д»)
  | «конец»
  | «сырой» (ws : List String)
  deriving DecidableEq, Repr

/-- Цепь звеньев из списка деревьев. -/
def «цепь» : List «Д» → «Д»
  | [] => .«конец»
  | d :: ds => .«звено» d («цепь» ds)

def «внутриСкобок» (w : String) : String := «обрезать» («безКраёвТ» w)

/-- Хвост формы до конца терма: слова головы поодиночке, а после первого `→`, `:` либо
    `что` — тело одним термом. -/
def «частиХвата» («читать» : List String → «Д») : List String → List «Д»
  | [] => []
  | w :: r =>
    if (w = "→" || w = ":" || w = "что") && !r.isEmpty then [«Д».«слово» w, «читать» r]
    else «читать» [w] :: «частиХвата» «читать» r

/-- Дерево слов терма; запас — глубина вложения, его хватает длины текста. -/
def «деревоСлов» : Nat → List String → «Д»
  | 0, ws => .«сырой» ws
  | _ + 1, [] => .«сырой» []
  | n + 1, [w] =>
    if «однаПараТ» w then
      match «словаВерха» («внутриСкобок» w) with
      | some (x :: xs) => .«скобки» («деревоСлов» n (x :: xs))
      | _ => .«слово» w
    else if w.startsWith "[ " && w.endsWith " ]" then
      match «словаВерха» («внутриСкобок» w) with
      | some xs => .«ряд» .«список» («цепь» ([«Д».«слово» "["] ++ xs.map (fun x => «деревоСлов» n [x]) ++ [«Д».«слово» "]"]))
      | none => .«слово» w
    else .«слово» w
  | n + 1, ws =>
    match «корень» ws with
    | .«знак» i len op _ =>
      if i = 0 || i + len ≥ ws.length then .«сырой» ws
      else .«знак» op («деревоСлов» n (ws.take i)) («деревоСлов» n (ws.drop (i + len)))
    | .«не» => .«не» («деревоСлов» n (ws.drop 1))
    | .«хват» =>
      match «местаВыбора» ws with
      | some («то», «иначе») =>
        .«если» («деревоСлов» n ((ws.take «то»).drop 1)) («деревоСлов» n ((ws.take «иначе»).drop («то» + 1)))
          («деревоСлов» n (ws.drop («иначе» + 1)))
      | none =>
        if ws.head? = some "если" then .«сырой» ws
        else .«ряд» .«хват» («цепь» («частиХвата» («деревоСлов» n) ws))
    | .«лист» => .«ряд» .«лист» («цепь» (ws.map (fun x => «деревоСлов» n [x])))
    | .«нечитаем» => .«сырой» ws

/-- Дерево терма-текста. -/
def «дерево» (t : String) : «Д» :=
  match «словаВерха» t with
  | some ws => «деревоСлов» (t.length + 2) ws
  | none => .«сырой» [t]

/-- Слова дерева по порядку: текст дерева — они же через пробел. -/
def «Д».«слова» : «Д» → List String
  | .«слово» w => [w]
  | .«скобки» d => "(" :: (d.«слова» ++ [")"])
  | .«знак» op l r => l.«слова» ++ op :: r.«слова»
  | .«не» d => "не" :: d.«слова»
  | .«если» u a b => "если" :: (u.«слова» ++ "то" :: (a.«слова» ++ "иначе" :: b.«слова»))
  | .«ряд» _ es => es.«слова»
  | .«звено» d r => d.«слова» ++ r.«слова»
  | .«конец» => []
  | .«сырой» ws => ws

def «Д».«текст» (d : «Д») : String := " ".intercalate d.«слова»

/-- Терм без внешних скобок. -/
def «Д».«ядро» : «Д» → «Д»
  | .«скобки» d => d.«ядро»
  | d => d

/-- Подстановка в дереве: каждый узел-терм, равный `ч` (сам либо в своих скобках), становится
    `н`. Меняется только целый операнд — узел дерева. В листе `«сырой»` не меняется ничего. -/
def «Д».«подст» (d : «Д») («ч» «н» : «Д») : «Д» :=
  match d with
  | .«слово» w => if .«слово» w = «ч» then «н» else .«слово» w
  | .«скобки» x => if .«скобки» x = «ч» then «н» else if x = «ч» then «н» else .«скобки» (x.«подст» «ч» «н»)
  | .«знак» op l r => if .«знак» op l r = «ч» then «н» else .«знак» op (l.«подст» «ч» «н») (r.«подст» «ч» «н»)
  | .«не» x => if .«не» x = «ч» then «н» else .«не» (x.«подст» «ч» «н»)
  | .«если» u a b =>
    if .«если» u a b = «ч» then «н» else .«если» (u.«подст» «ч» «н») (a.«подст» «ч» «н») (b.«подст» «ч» «н»)
  | .«ряд» v es => if .«ряд» v es = «ч» then «н» else .«ряд» v (es.«подст» «ч» «н»)
  | .«звено» x r => .«звено» (x.«подст» «ч» «н») (r.«подст» «ч» «н»)
  | .«конец» => .«конец»
  | .«сырой» ws => .«сырой» ws

/-- В дереве есть форма до конца терма — связыватель. -/
def «Д».«связывает» : «Д» → Bool
  | .«слово» _ => false
  | .«скобки» d => d.«связывает»
  | .«знак» _ l r => l.«связывает» || r.«связывает»
  | .«не» d => d.«связывает»
  | .«если» u a b => u.«связывает» || a.«связывает» || b.«связывает»
  | .«ряд» v es => v = .«хват» || es.«связывает»
  | .«звено» d r => d.«связывает» || r.«связывает»
  | .«конец» => false
  | .«сырой» _ => false

/-- Замена терма `что` на `на` в терме `где` — подстановка в дереве (`«Д».«подст»`): меняется
    только целый операнд. Новый текст читается заново и сличается с деревом подстановки; не
    сошлось — терм остаётся как был, и ход, который на замену рассчитывал, не сходится. -/
def «вместо» («где» «что» «на» : String) : String :=
  let r := («дерево» «где»).«подст» («дерево» «что»).«ядро» («дерево» («вСкобки» «на»))
  if «дерево» r.«текст» = r then r.«текст» else «где»

/-- Принятая замена прочитана: текст после замены читается деревом подстановки, либо
    терм не тронут. -/
theorem «вместо-по-дереву» («где» «что» «на» : String) :
    «дерево» («вместо» «где» «что» «на») = («дерево» «где»).«подст» («дерево» «что»).«ядро» («дерево» («вСкобки» «на»)) ∨
      «вместо» «где» «что» «на» = «где» := by
  unfold «вместо»
  dsimp only
  split
  · left; assumption
  · right; rfl

/-- Отношение на деревьях согласовано со строением терма: равное подставляется вместо
    равного. Так устроено и «равны при любых значениях имён», и «равны при текущих значениях
    имён»; второе не проходит под форму до конца терма (связыватель меняет значения имён) —
    об этом `«подСвязыватель»`. Скобки значения не меняют. Это законы языка о дереве терма, а
    не о тексте: они верны у всякой семантики, где значение терма складывается из значений
    его частей. -/
structure «Конгруэнция» (R : «Д» → «Д» → Prop) («подСвязыватель» : Bool) : Prop where
  «себе» : ∀ d, R d d
  «цепью» : ∀ a b c, R a b → R b c → R a c
  «скобки» : ∀ d, R (.«скобки» d) d
  «вСкобках» : ∀ a b, R a b → R (.«скобки» a) (.«скобки» b)
  «знак» : ∀ op a b c d, R a b → R c d → R (.«знак» op a c) (.«знак» op b d)
  «не» : ∀ a b, R a b → R (.«не» a) (.«не» b)
  «если» : ∀ a b c d e f, R a b → R c d → R e f → R (.«если» a c e) (.«если» b d f)
  «ряд» : ∀ v a b, («подСвязыватель» = true ∨ v ≠ .«хват») → R a b → R (.«ряд» v a) (.«ряд» v b)
  «звено» : ∀ a b c d, R a b → R c d → R (.«звено» a c) (.«звено» b d)

/-- **Подстановка в дереве сохраняет значение.** Если `ч` и `н` связаны согласованным
    отношением, то дерево и оно же после подстановки `н` вместо `ч` связаны им же; у отношения,
    которое не проходит под связыватель, — когда в дереве связывателя нет. -/
theorem «подст-конгруэнтна» {R : «Д» → «Д» → Prop} {c : Bool} (K : «Конгруэнция» R c) («ч» «н» : «Д»)
    (h : R «ч» «н») : ∀ d : «Д», (c = true ∨ d.«связывает» = false) → R d (d.«подст» «ч» «н») := by
  intro d
  induction d with
  | «слово» w =>
    intro _
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · exact K.«себе» _
  | «скобки» x ih =>
    intro hb
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · split
      · rename_i e; rw [e]; exact K.«цепью» _ _ _ (K.«скобки» _) h
      · exact K.«вСкобках» _ _ (ih (by simpa [«Д».«связывает»] using hb))
  | «знак» op l r ihl ihr =>
    intro hb
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · have hb' : c = true ∨ (l.«связывает» = false ∧ r.«связывает» = false) := by
        simpa [«Д».«связывает»] using hb
      exact K.«знак» _ _ _ _ _ (ihl (hb'.imp id (·.1))) (ihr (hb'.imp id (·.2)))
  | «не» x ih =>
    intro hb
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · exact K.«не» _ _ (ih (by simpa [«Д».«связывает»] using hb))
  | «если» u a b ihu iha ihb =>
    intro hb
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · have hb' : c = true ∨ ((u.«связывает» = false ∧ a.«связывает» = false) ∧ b.«связывает» = false) := by
        simpa [«Д».«связывает»] using hb
      exact K.«если» _ _ _ _ _ _ (ihu (hb'.imp id (·.1.1))) (iha (hb'.imp id (·.1.2))) (ihb (hb'.imp id (·.2)))
  | «ряд» v es ih =>
    intro hb
    simp only [«Д».«подст»]
    split
    · rename_i e; rw [e]; exact h
    · have hb' : c = true ∨ (v ≠ .«хват» ∧ es.«связывает» = false) := by
        simpa [«Д».«связывает»] using hb
      exact K.«ряд» _ _ _ (hb'.imp id (·.1)) (ih (hb'.imp id (·.2)))
  | «звено» x r ihx ihr =>
    intro hb
    simp only [«Д».«подст»]
    have hb' : c = true ∨ (x.«связывает» = false ∧ r.«связывает» = false) := by
      simpa [«Д».«связывает»] using hb
    exact K.«звено» _ _ _ _ (ihx (hb'.imp id (·.1))) (ihr (hb'.imp id (·.2)))
  | «конец» => intro _; simp only [«Д».«подст»]; exact K.«себе» _
  | «сырой» ws => intro _; simp only [«Д».«подст»]; exact K.«себе» _

-- Чтение терма деревом ядро Lean при проверке теорем не разворачивает: теоремы говорят о
-- дереве через `«вместо-по-дереву»`, а не счётом на строках.
attribute [irreducible] «словаСМестами» «корень» «деревоСлов» «дерево» «ярусЗнака» «вместо»

/-- Имя довода стоит голым либо в «ёлочках» (`принимает «итог»: …`): оба написания —
    одно имя, подставляются оба, как `вставить_вместо_имени` сверщика на C. -/
def «вместоИмени» («где» «имя» «на» : String) : String :=
  «вместо» («вместо» «где» s!"«{«имя»}»" «на») «имя» «на»

/-- Слова `что` стоят в `где` подряд по пробельным краям: вопрос о тексте, а не о терме. -/
def «естьТ» («где» «что» : String) : Bool := ((" " ++ «где» ++ " ").splitOn (" " ++ «что» ++ " ")).length > 1

/-- Терм `что` есть в `где` подтермом: одно слово — по пробельным краям; терм из нескольких
    слов — только целым операндом дерева (`есть_подтерм` на C). -/
def «естьПодтерм» («где» «что» : String) : Bool :=
  if !((«что».splitOn " ").length > 1) then «естьТ» «где» «что»
  else («дерево» «где»).«подст» («дерево» «что»).«ядро» (.«слово» "⦃⦄") ≠ «дерево» «где»

def «ёлочкиРавны» (t : String) : Bool :=
  let r := t.toList.foldl (fun (a : Int × Bool × Bool) c =>
    let (d, «в», «экран») := a
    if «в» then (if «экран» then (d, true, false) else if c = '\\' then (d, true, true) else if c = '"' then (d, false, false) else (d, true, false))
    else if c = '"' then (d, true, false) else if c = '«' then (d + 1, false, false) else if c = '»' then (d - 1, false, false) else (d, false, false)) (0, false, false)
  r.1 == 0

def «сверхуТекстом» (t «знак» : String) : List String :=
  let sep := " " ++ «знак» ++ " "
  let r := (t.splitOn sep).foldl (fun (acc : List String × Option String) «ч» =>
    let «н» := match acc.2 with | some c => c ++ sep ++ «ч» | none => «ч»
    if «скобкиРавны» «н» && «ёлочкиРавны» «н» then (acc.1 ++ [«н»], none) else (acc.1, some «н»)) ([], none)
  r.1

/-- Звенья цепочки знака `op` у корня терма слева направо: `а минус б минус в` — три звена,
    и читаются они `(а минус б) минус в`. Знак не в корне терм не режет. -/
def «звеньяЗнака» : Nat → List String → String → List (List String)
  | 0, ws, _ => [ws]
  | n + 1, ws, op =>
    match «корень» ws with
    | .«знак» i len o _ =>
      if o = op && i > 0 && i + len < ws.length then «звеньяЗнака» n (ws.take i) op ++ [ws.drop (i + len)] else [ws]
    | _ => [ws]

/-- Части терма по знаку сверху. Знак языка режет терм, только когда он корень терма
    (`разделить_сверху` на C); прочие слова (`то`, `иначе`, `и`, `с`…) и терм с несошедшимися
    скобками режутся текстом. -/
def «сверху» (t «знак» : String) : List String :=
  if «ярусЗнака» «знак» = 0 then «сверхуТекстом» t «знак» else
  match «словаВерха» t with
  | none => «сверхуТекстом» t «знак»
  | some ws => («звеньяЗнака» ws.length ws «знак»).map (" ".intercalate ·)

structure «Разрез» where
  «есть» : Bool := false
  «лево» : String := ""
  «право» : String := ""

/-- Место слова `то` либо `иначе`, которое делит выбор `если У то А иначе Б` на части:
    вложенные `если` закрываются своими `то` и `иначе` (`места_выбора` на C). У терма,
    начатого словом `если`, оно само открывает наш выбор. -/
def «местоСловаВыбора» (ws : List String) («слово» : String) : Option Nat :=
  let «наш» := if ws.head? = some "если" then 1 else 0
  let r := ws.foldl (fun (a : Nat × Nat × Option Nat) w =>
    let (i, «откр», «где») := a
    if «где».isSome then a
    else if w = "если" then (i + 1, «откр» + 1, none)
    else if w = "иначе" then
      (if «слово» = "иначе" && «откр» = «наш» then (i + 1, «откр», some i) else (i + 1, «откр» - 1, none))
    else if w = "то" && «слово» = "то" && «откр» ≤ 1 then (i + 1, «откр», some i)
    else (i + 1, «откр», none)) (0, 0, none)
  r.2.2

/-- Разрез терма по знаку сверху. Сложение и умножение язык собирает влево: у цепочки
    корень — последний знак, и правая сторона — последнее звено, а не хвост (`разрез_по` на C).
    Слова выбора `то` и `иначе` режут по своему месту, а не по первому встреченному. -/
def «разрез» (t «знак» : String) : «Разрез» :=
  match (if «знак» = "то" || «знак» = "иначе" then «словаВерха» («ужатьТ» t) else none) with
  | some ws =>
    match «местоСловаВыбора» ws «знак» with
    | some i =>
      if i = 0 || i + 1 ≥ ws.length then {}
      else ⟨true, " ".intercalate (ws.take i), " ".intercalate (ws.drop (i + 1))⟩
    | none => {}
  | none =>
  match «сверху» («ужатьТ» t) «знак» with
  | a :: b :: r =>
    if «ярусЗнака» «знак» ≥ 5 then
      ⟨true, «обрезать» ((" " ++ «знак» ++ " ").intercalate (a :: (b :: r).dropLast)), «обрезать» ((b :: r).getLastD "")⟩
    else ⟨true, «обрезать» a, «обрезать» ((" " ++ «знак» ++ " ").intercalate (b :: r))⟩
  | _ => {}

def «стороны» («цель» : String) : «Разрез» :=
  let r := «разрез» «цель» "равно"
  if r.«есть» then r else «разрез» «цель» "равен"

def «найтиСверхуТекстом» (t «слово» : String) : Nat := Id.run do
  let cs := t.toList.toArray
  let w := «слово».toList
  let mut «гл» : Int := 0
  let mut «кав» := false
  let mut «экр» := false
  for i in [0:cs.size] do
    let c := cs[i]!
    if «кав» then
      if «экр» then «экр» := false
      else if c = '\\' then «экр» := true
      else if c = '"' then «кав» := false
    else if c = '"' then «кав» := true
    else if c = '(' then «гл» := «гл» + 1
    else if c = ')' then «гл» := «гл» - 1
    else if «гл» = 0 && c = ' ' && (cs.extract i (i + w.length)).toList = w then return i + 1
  return 0

/-- Место слова на верхнем уровне терма (номер знака с единицы; 0 — слова нет). Знак языка
    находится, только когда он корень терма, и тогда место — корень, у цепочки последний её
    знак; прочие слова ищутся текстом (`найти_сверху` на C). -/
def «найтиСверху» (t «слово» : String) : Nat :=
  let op := «обрезать» «слово»
  if «ярусЗнака» op = 0 then «найтиСверхуТекстом» t «слово» else
  match «словаСМестами» t with
  | none => «найтиСверхуТекстом» t «слово»
  | some ws =>
    match «корень» (ws.map (·.2)) with
    | .«знак» i len o _ => if o = op && i > 0 && i + len < ws.length then (ws.getD i (0, "")).1 else 0
    | _ => 0

def «разрезСловом» (t «слово» : String) : «Разрез» :=
  let «где» := «найтиСверху» t «слово»
  if «где» = 0 then {} else
  let cs := t.toList
  let «л» := «обрезать» (String.ofList (cs.take («где» - 1)))
  let «п» := «обрезать» (String.ofList (cs.drop («где» - 1 + «слово».length)))
  if «л» = "" || «п» = "" || «найтиСверху» «п» «слово» > 0 then {} else ⟨true, «л», «п»⟩

def «членыСписка» (t : String) : List String := Id.run do
  if t.length < 3 || !t.startsWith "[" || !t.endsWith "]" then return []
  let mut «кр» : Int := 0
  let mut «кв» : Int := 0
  let mut «кав» := false
  let mut «экр» := false
  let mut «тек» : List Char := []
  let mut «чл» : List String := []
  for c in («безКраёвТ» t).toList do
    if «кав» then
      «тек» := c :: «тек»
      if «экр» then «экр» := false else
        «кав» := c ≠ '"'
        «экр» := c = '\\'
    else if c = '"' then «кав» := true; «тек» := c :: «тек»
    else if c = ',' && «кр» = 0 && «кв» = 0 then «чл» := «чл» ++ [«обрезать» (String.ofList «тек».reverse)]; «тек» := []
    else
      if c = '(' then «кр» := «кр» + 1
      if c = ')' then «кр» := «кр» - 1
      if c = '[' then «кв» := «кв» + 1
      if c = ']' then «кв» := «кв» - 1
      «тек» := c :: «тек»
  return «чл» ++ [«обрезать» (String.ofList «тек».reverse)]

def «уголок» (s : String) (n : Nat) : String :=
  match (s.splitOn "⟨")[n]? with
  | some x => (x.splitOn "⟩").headD ""
  | none => ""

def «ёлочка» (s : String) (n : Nat) : String :=
  match (s.splitOn "«")[n]? with
  | some x => (x.splitOn "»").headD ""
  | none => ""

def «словаС» (s : String) (n : Nat) : String := " ".intercalate ((s.splitOn " ").drop n)

def «слово» (s : String) (n : Nat) : String := (s.splitOn " ").getD (n - 1) ""

def «после» (s m : String) : String :=
  match s.splitOn m with
  | _ :: b :: _ => «обрезать» b
  | _ => ""

def «простойТ» (t : String) : Bool :=
  let u := «обрезать» t
  !((u.splitOn " ").length > 1) || «однаПараТ» u

def «литералЧисла?» (s : String) : Option Float :=
  let u := «обрезать» s
  let («зн», r) := if u.startsWith "-" then (-1.0, u.drop 1 |>.toString) else (1.0, u)
  match r.splitOn "." with
  | [a] => if a ≠ "" && a.all Char.isDigit then some («зн» * a.toNat!.toFloat) else none
  | [a, b] =>
    if a ≠ "" && b ≠ "" && a.all Char.isDigit && b.all Char.isDigit then
      some («зн» * (a.toNat!.toFloat + b.toNat!.toFloat / (10.0 ^ b.length.toFloat)))
    else none
  | _ => none

/-- У терма нет знака в корне: он ряд слов листа (имя, литерал, вызов, скобки). -/
def «безЗнакаСверху» (t : String) : Bool :=
  match «словаВерха» t with
  | some ws => (match «корень» ws with | .«лист» => true | _ => false)
  | none => false

def «доводыВызова» (t : String) : List String := Id.run do
  let mut acc : List String := []
  let mut cur : List Char := []
  let mut d : Nat := 0
  let mut q := false
  let mut e := false
  let mut cs := t.toList
  let mut fuel := cs.length + 1
  while fuel > 0 do
    fuel := fuel - 1
    match cs with
    | [] => fuel := 0
    | c :: r =>
      cs := r
      if q then
        cur := c :: cur
        if !e && c = '"' then q := false
        e := !e && c = '\\'
      else if c = '"' then q := true; cur := c :: cur
      else if c = '(' then d := d + 1; cur := c :: cur
      else if c = ')' then
        if d = 0 then fuel := 0; cs := [] else d := d - 1; cur := c :: cur
      else if d = 0 && c = ' ' && (String.ofList r).startsWith "и притом " then return []
      else if d = 0 && c = ' ' && (String.ofList r).startsWith "и " then
        acc := acc ++ [String.ofList cur.reverse]; cur := []; cs := r.drop 2
      else cur := c :: cur
  acc := acc ++ [String.ofList cur.reverse]
  let r := (acc.map String.«обр»).filter (· ≠ "")
  -- Довод вызова — операнд без знака сверху: у `«Ф» от а делить на -1` язык делит значение
  -- вызова, а не довод, и хвост со знаком списком доводов не читается (задача 1013).
  return if r.all «безЗнакаСверху» then r else []

/-- Терм есть вызов целиком: `«Ф» от д1 и … и дN`, и после доводов ничего не стоит
    (`вызов_целиком` на C). -/
def «вызовЦеликом» (t : String) : Bool :=
  let f := «ёлочка» t 1
  f ≠ "" && t.startsWith s!"«{f}» от " && !(«доводыВызова» (t.drop s!"«{f}» от ".length).toString).isEmpty

/-- Дерево без скобок: скобки группируют и в дереве уже учтены. -/
def «Д».«голое» : «Д» → «Д»
  | .«слово» w => .«слово» w
  | .«скобки» d => d.«голое»
  | .«знак» op l r => .«знак» op l.«голое» r.«голое»
  | .«не» d => .«не» d.«голое»
  | .«если» u a b => .«если» u.«голое» a.«голое» b.«голое»
  | .«ряд» v es => .«ряд» v es.«голое»
  | .«звено» d r => .«звено» d.«голое» r.«голое»
  | .«конец» => .«конец»
  | .«сырой» ws => .«сырой» ws

/-- Связывание `имя: тип`. Имя в «ёлочках» несёт любые знаки, двоеточие тоже
    (`«причина: все x: …»: признак`), и режет связывание то двоеточие, что стоит после
    закрывающей ёлочки; у голого имени — единственное (`пара_связывания` на C). -/
def «параСвязывания» («одно» : String) : Option (String × String) :=
  let cs := («обрезать» «одно»).toList
  if cs.head? = some '«' then
    let r := cs.foldl (fun (a : Nat × Nat × Option Nat) c =>
      let (i, «гл», «кон») := a
      if «кон».isSome then (i + 1, «гл», «кон»)
      else if c = '«' then (i + 1, «гл» + 1, none)
      else if c = '»' then (if «гл» = 1 then (i + 1, 0, some (i + 1)) else (i + 1, «гл» - 1, none))
      else (i + 1, «гл», none)) (0, 0, none)
    match r.2.2 with
    | none => none
    | some k =>
      let «хвост» := (cs.drop k).dropWhile (· = ' ')
      if «хвост».head? = some ':' && !(«хвост».drop 1).contains ':' then
        some («обрезать» (String.ofList (cs.take k)), «обрезать» (String.ofList («хвост».drop 1)))
      else none
  else match («обрезать» «одно»).splitOn ":" with
    | [a, b] => some («обрезать» a, «обрезать» b)
    | _ => none

attribute [irreducible] «безЗнакаСверху» «вызовЦеликом»

end «Второй»
