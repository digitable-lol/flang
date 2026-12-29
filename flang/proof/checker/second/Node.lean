import Body

open «Разбор»

namespace «Второй»

inductive «Узел» where
  | «проигран» («булев» : Bool)
  | «мимо»
  | «не» («почему» : String)
  | «ложь» («беды» : List String)

def «правилоПосылки» (l : String) : String := «ёлочка» l 3
def «вариантПосылки» (l : String) : String := «ёлочка» l 2

def «образецКакТерм» («хвост» «тип» : String) : String :=
  let str := «тип» = "строка"
  if «хвост» = "пусто" then (if str then "\"\"" else "пустой список")
  else if «хвост».startsWith "голова" then
    match «сверху» «хвост» "и" with
    | [x0, x1] =>
      let g := if «обрезать» x0 = "голова" then "голова" else «обрезать» («после» («обрезать» x0) "голова ")
      let x := if «обрезать» x1 = "хвост" then "хвост" else «обрезать» («после» («обрезать» x1) "хвост ")
      if g = "" || x = "" then "" else if str then s!"соединить {g} с {x}" else s!"приписать {g} к {x}"
    | _ => ""
  else if «хвост».startsWith "вариант «" then
    let n := «ёлочка» «хвост» 1
    if n = "" then "" else
    let r := («разрез» «хвост» "с").«право»
    if r = "" then s!"вариант «{n}»" else
    let parts := («сверху» r "и").map fun k =>
      let f := match k.splitOn " как " with | a :: _ :: _ => «обрезать» a | _ => ""
      let nm := «обрезать» («разрез» k "как").«право»
      if f = "" || nm = "" then none else some s!"{f} равным {nm}"
    if parts.all Option.isSome then s!"вариант «{n}» с {" и ".intercalate (parts.filterMap id)}" else ""
  else ""

def «Исх».«допущенияИндукции» (s : «Исх») («чья» «по» : String) («связ» : List String) : List String :=
  let nms := s.«именаДоводовФункции» «чья»
  «связ».flatMap fun sv =>
    [«ужатьТ» («т» s!"«{«чья»}» от {sv}")] ++
    (if sv = "хвост" then [«ужатьТ» («т» s!"«{«чья»}» от хвоста")] else []) ++
    (if nms.length < 2 || «по» = "" || !nms.contains «по» then [] else
      [«ужатьТ» («т» s!"«{«чья»}» от {" и ".intercalate (nms.map fun n => if n = «по» then sv else n)}")])

def «Исх».«дноПоля» (s : «Исх») («вариант» «поле» : String) : Bool :=
  let ls := s.«номера».filter (fun i => (s.«строка» i).startsWith s!"вариант «{«вариант»}» содержит ")
  match ls.getLast? with
  | none => false
  | some i =>
    let t := s.«типДоводаВСтроке» ("принимает " ++ «после» (s.«строка» i) " содержит ") «поле»
    ls.length = 1 && t ≠ "" && s.«видТипа» («имяТипа» t) == .«отрезок»

def «Исх».«сДномПоОбъявлению» (s : «Исх») («связ» : List String) («чья» : String) (a b : Nat) («вариант» «обр» : String) : List String :=
  let sv := «связанныеСлучая» «обр»
  let ds := (s.«именаДоводовФункции» «чья»).filter (fun d => !sv.contains d && s.«доводСДном» a b d)
  let fs := if («обр».splitOn "» с ").length > 1 then
      match «поляС» «обр» " как " with
      | some (nms, tms) => (nms.zip tms).filterMap (fun (n, t) => if s.«дноПоля» «вариант» n then some t else none)
      | none => []
    else []
  «связ» ++ ds ++ fs

partial def «Исх».«неНижеДна» (s : «Исх») («т0» : String) («дно» : Float) («чья» : String) («связ» : List String) : Bool :=
  let t := «ужатьТ» «т0»
  match «числоТочно» t with
  | some v => v ≥ «дно»
  | none =>
    if «связ».contains t then true else
    let r := «разрез» t "плюс"
    r.«есть» && ((s.«неНижеДна» r.«лево» «дно» «чья» «связ» && «неотр?» s r.«право» «чья» «связ») ||
                 (s.«неНижеДна» r.«право» «дно» «чья» «связ» && «неотр?» s r.«лево» «чья» «связ»))

structure «Порядок» where
  «исх» : «Исх»
  «чья» : String := ""
  «голова» : String := ""

partial def «свестиПорядком» (o : «Порядок») (t : String) («гл» : Nat) : String :=
  let s := «свести» t 8
  if s.startsWith "длина " then
    let pod := «ужатьТ» («обрезать» (s.«сн» 6))
    if pod = "\"\"" || pod = "пустой список" then "0"
    else
      let ms := «членыСписка» pod
      if !ms.isEmpty then toString ms.length
      else if o.«голова» ≠ "" && pod = o.«голова» then "1" else s
  else if «гл» = 0 then s
  else match «знакиТерма».findSome? (fun w => («одинУзел» s w).map (fun p => (w, p))) with
  | none => s
  | some (w, (a, b)) =>
    let l := «свестиПорядком» o a («гл» - 1)
    let p := «свестиПорядком» o b («гл» - 1)
    let sums := match («числоТочно» l).bind «целоеЧ?», («числоТочно» p).bind «целоеЧ?» with
      | some x, some y => some (x + y)
      | _, _ => none
    match w, sums with
    | " плюс ", some v => toString v
    | _, _ => «обрезать» (s!"{«вСкобки» l}{w}{«вСкобки» p}")

def «прибавкаСнизу» (t : String) : Bool :=
  let u := «ужатьТ» t
  match «числоТочно» u with | some v => v ≥ 0 | none => u.startsWith "длина "

def «прибавкаКонечна» (t : String) : Bool :=
  let u := «ужатьТ» t
  («числоТочно» u).isSome || u.startsWith "длина "

partial def «неБольшеПравилами» (o : «Порядок») («сл» «сп» : String) («ихл» «ихп» : List String) («гл» : Nat) : Bool :=
  let L := «свестиПорядком» o «сл» 6
  let P := «свестиПорядком» o «сп» 6
  if «гл» = 0 then false
  else if L = P then true
  else if (List.range (min «ихл».length «ихп».length)).any (fun i => L = «ихл».getD i "" && P = «ихп».getD i "") then true
  else
    let num := match «числоТочно» L with
      | some vl => match «числоТочно» P with
        | some vp => some (decide (vl ≤ vp))
        | none => if vl ≤ 0 && «неотр?» o.«исх» P o.«чья» [] then some true else none
      | none => none
    match num with
    | some v => v
    | none =>
    match «разрезЦепочкой» L with
    | some (_, a, b) => «неБольшеПравилами» o a P «ихл» «ихп» («гл» - 1) && «неБольшеПравилами» o b P «ихл» «ихп» («гл» - 1)
    | none =>
      let o5 := match «одинУзел» L " плюс ", «одинУзел» P " плюс " with
        | some (a1, a2), some (b1, b2) =>
          [(a1, b1, a2, b2), (a2, b2, a1, b1), (a1, b2, a2, b1), (a2, b1, a1, b2)].any fun (la, ra, lb, rb) =>
            let g := «свестиПорядком» o lb 6
            g = «свестиПорядком» o rb 6 && «прибавкаКонечна» g && «неБольшеПравилами» o la ra «ихл» «ихп» («гл» - 1)
        | _, _ => false
      if o5 then true else
      match «одинУзел» P " плюс " with
      | some (b1, b2) => (L = «свестиПорядком» o b1 6 && «прибавкаСнизу» b2) || (L = «свестиПорядком» o b2 6 && «прибавкаСнизу» b1)
      | none => false

def «Исх».«развернутьПлоское» (s : «Исх») (t «чья» : String) : String :=
  let n := «ёлочка» t 1
  if n = "" || n = «чья» || !t.startsWith s!"«{n}» от " then t else
  let tail := «обрезать» («после» t s!"«{n}» от ")
  let body := s.«плоскоеТело» n
  let ds := s.«именаДоводовФункции» n
  let fs := «сверху» tail "и"
  if body = "" || ds.isEmpty || ds.length ≠ fs.length then t
  else (ds.zip fs).foldl (fun acc (d, f) => «вместо» acc d («т» («обрезать» f))) body

def «свестиДопущением» (o : «Порядок») (t : String) («лево» «право» : List String) : String := Id.run do
  let mut r := «свестиПорядком» o (o.«исх».«развернутьВезде» t o.«чья») 6
  for (l, p) in «лево».zip «право» do
    if l ≠ "" && l ≠ p && «естьТ» r l then r := «свестиПорядком» o («вместо» r l p) 6
  return r

def «выборВнутри» (t : String) : Option (String × String × String) := Id.run do
  let cs := t.toList.toArray
  let pat := "( если ".toList
  let mut p := 0
  while p < cs.size do
    if «стоитНа» cs p pat then
      match «закрывающая» cs p with
      | none => return none
      | some q =>
        let inner := «обрезать» (String.ofList (cs.extract (p + 1) q).toList)
        if let some (_, a, b) := «разрезЦепочкой» inner then return some (inner, a, b)
    p := p + 1
  return none

partial def «равенствоПравилами» (o : «Порядок») («сл» «сп» : String) («ихл» «ихп» : List String) («гл» : Nat) : Bool :=
  let L := «свестиДопущением» o «сл» «ихл» «ихп»
  let P := «свестиДопущением» o «сп» «ихл» «ихп»
  if L = P || «тождественны» { «исх» := o.«исх» } L P 4 then true
  else if «гл» = 0 then false
  else match «разрезЦепочкой» L with
  | some (_, a, b) => «равенствоПравилами» o a P «ихл» «ихп» («гл» - 1) && «равенствоПравилами» o b P «ихл» «ихп» («гл» - 1)
  | none => match «разрезЦепочкой» P with
    | some (_, a, b) => «равенствоПравилами» o L a «ихл» «ихп» («гл» - 1) && «равенствоПравилами» o L b «ихл» «ихп» («гл» - 1)
    | none => match «выборВнутри» L with
      | some (w, a, b) => «равенствоПравилами» o («вместо» L w a) P «ихл» «ихп» («гл» - 1) && «равенствоПравилами» o («вместо» L w b) P «ихл» «ихп» («гл» - 1)
      | none => match «выборВнутри» P with
        | some (w, a, b) => «равенствоПравилами» o L («вместо» P w a) «ихл» «ихп» («гл» - 1) && «равенствоПравилами» o L («вместо» P w b) «ихл» «ихп» («гл» - 1)
        | none => false

def «сРезультатом» («цель» «тело» : String) : String :=
  let ws := («т» «цель»).splitOn " "
  let u := «ужатьТ» «тело»
  let pf := if u.startsWith "запись «" || u.startsWith "вариант «" then «поляС» u " равным " else none
  let ws := match pf with
    | none => ws
    | some (nms, tms) => ws.map fun w =>
      if !w.startsWith "результат." then w else
      let f0 := w.«сн» 10
      let f := if «ёлочка» f0 1 ≠ "" then «ёлочка» f0 1 else f0
      match ((nms.zip tms).reverse).find? (·.1 = f) with
      | some (_, v) => «вСкобки» v
      | none => w
  «вместо» (" ".intercalate ws) "результат" «тело»

def «Исх».«связанноеРекурсивно» (s : «Исх») («тип» «хвост» «имя» : String) : Bool :=
  let sv := «связанныеСлучая» «хвост»
  if !«хвост».startsWith "вариант «" then sv.length = 2 && sv.getD 1 "" = «имя» else
  match «поляС» («заменить» «хвост» " как " " равным ") " равным " with
  | none => false
  | some (nms, tms) =>
    match (nms.zip tms).find? (·.2 = «имя») with
    | none => false
    | some (n, _) =>
      let decl := (s.«строкаВарианта» «тип» («ёлочка» «хвост» 1)).getD ""
      match ((«разрез» decl "содержит").«право».splitOn ",").find? (fun x => «обрезать» ((x.splitOn ":").headD "") = n) with
      | some x => «обрезать» ((x.splitOn ":").getD 1 "") = s!"«{«тип»}»"
      | none => false

def «допущенияРавенства» (o : «Порядок») (ihs : List String) : List String × List String :=
  ihs.foldl (fun (l, r) ih => match «разрезРавенства» ih with
    | some (a, b) => (l ++ [«свестиПорядком» o a 6], r ++ [«свестиПорядком» o b 6])
    | none => (l, r)) ([], [])

def «Исх».«тождествоСлучая» (s : «Исх») («чья» «цель» «тип» «по» «тело» «образец» «хвост» : String) («связ» : List String) : Except String Unit := do
  let o : «Порядок» := { «исх» := s, «чья» := «чья» }
  let mut g := «сРезультатом» «цель» (s.«развернутьПлоское» («т» «тело») «чья»)
  match «поляС» «образец» " равным " with
  | some (nms, tms) =>
    for (n, v) in nms.zip tms do
      g := «вместо» («вместо» g s!"{«по»}.{n}" v) s!"{«по»}.«{n}»" v
  | none => pure ()
  g := «вместоИмени» g «по» «образец»
  let some (L, P) := «разрезРавенства» g | throw s!"цель ветви «{g}» — не равенство"
  let ihs := «связ».flatMap fun sv =>
    if !s.«связанноеРекурсивно» «тип» «хвост» sv then [] else
    (s.«допущенияИндукции» «чья» «по» [sv]).map fun call => «вместо» («сРезультатом» «цель» call) «по» sv
  let (l, r) := «допущенияРавенства» o ihs
  if «равенствоПравилами» o L P l r 4 then pure ()
  else if «тождественны» { «исх» := s } («свестиДопущением» o L l r) («свестиДопущением» o P l r) 4 then pure ()
  else throw s!"стороны «{«свестиДопущением» o L l r}» и «{«свестиДопущением» o P l r}» не сошлись знак в знак"

def «Исх».«порядокСлучая» (s : «Исх») («чья» «цель» «тип» «по» «тело» «образец» «хвост» : String) («связ» : List String) : Except String Unit := do
  let head := if «тип» = "строка" && «хвост».startsWith "голова" then
      match «сверху» «хвост» "и" with
      | [x0, _] => if «обрезать» x0 = "голова" then "голова" else «обрезать» («после» («обрезать» x0) "голова ")
      | _ => ""
    else ""
  let o : «Порядок» := { «исх» := s, «чья» := «чья», «голова» := head }
  let g := «вместо» («вместо» («т» «цель») "результат" (s.«развернутьПлоское» («т» «тело») «чья»)) «по» «образец»
  let some (L, P) := «разрезСл» g " не больше " | throw s!"цель ветви «{g}» — не «не больше»"
  let ihs := «связ».flatMap fun sv =>
    (s.«допущенияИндукции» «чья» «по» [sv]).map fun call => «вместо» («вместо» («т» «цель») "результат" call) «по» sv
  let (l, r) := ihs.foldl (fun (l, r) ih => match «разрезСл» ih " не больше " with
    | some (a, b) => (l ++ [«свестиПорядком» o a 6], r ++ [«свестиПорядком» o b 6])
    | none => (l, r)) ([], [])
  if «неБольшеПравилами» o L P l r 8 then pure ()
  else throw s!"«{«свестиПорядком» o L 6}» не больше «{«свестиПорядком» o P 6}» — правилами ядра не выводится"

def «Исх».«охранойСлучая» (s : «Исх») (c : «Счёт») («чья» «цель» «по» «тело» «образец» : String) : Except String Unit := do
  let g := «т» («вместо» («вместо» («т» «цель») "результат" («т» «тело»)) «по» «образец»)
  let some (u, vt, vi) := «разрезЦепочкой» g | throw s!"цель ветви «{g}» — не охрана «если У то Ц иначе да»"
  if «ужатьТ» vi ≠ "да" then throw s!"у охраны «{g}» ветвь «иначе» не литерал «да»"
  if «ужатьТ» vt = "да" then return ()
  let razv := «т» (s.«развернутьВариантом» («ужатьТ» u) «чья»)
  if («сверху» razv "и притом").any (fun x => «т» x = «т» vt) then return ()
  let vt' := s!" {«т» vt} "
  let uu := «т» u
  let pod := «обрезать» («заменить» («заменить» vt' s!" если ( {uu} ) то " " если да то ") s!" если {uu} то " " если да то ")
  if pod ≠ «обрезать» vt' && !«естьСвязыватель» pod && «закрыта» c pod then return ()
  throw s!"среди конъюнктов охраны «{razv}» нет обещанного «{«т» vt}»"

def «Исх».«тождествоСвёртки» (s : «Исх») («чья» «цель» «тип» «по» «начало» «накоп» «элем» «виток» : String) («шаг» : Bool) : Except String Unit := do
  let pr := "пройденное"
  let o : «Порядок» := { «исх» := s, «чья» := «чья» }
  if «тип» ≠ "список" then throw s!"носитель свёртки «{«тип»}» тождеству сверщику незнаком"
  if «естьТ» («т» «цель») pr || «естьТ» («т» «виток») pr || «естьТ» («т» «начало») pr then throw "имя пройденного куска занято исходником"
  let (g, l, r) :=
    if !«шаг» then («вместо» («вместо» («т» «цель») "результат" («т» «начало»)) «по» "пустой список", [], [])
    else
      let g := «вместо» («вместо» («т» «цель») "результат" («т» «виток»)) «по» s!"добавить {«элем»} к {pr}"
      let ih := «вместо» («вместо» («т» «цель») "результат" «накоп») «по» pr
      match «разрезРавенства» ih with
      | some (a, b) => (g, [«свестиПорядком» o a 6], [«свестиПорядком» o b 6])
      | none => (g, [], [])
  let some (L, P) := «разрезРавенства» g | throw s!"цель половины «{g}» — не равенство"
  if «равенствоПравилами» o L P l r 4 then pure ()
  else throw s!"стороны «{«свестиДопущением» o L l r}» и «{«свестиДопущением» o P l r}» не сошлись знак в знак"

structure «Домен» where
  «неотр» : Bool := false
  «тожд» : Bool := false
  «пор» : Bool := false
  «охр» : Bool := false
  «дно» : Float := 0

def «всеПосылкиПравилом» («посылки» : List String) (a : String) (b : Option String) : Bool :=
  «посылки».all fun l => let p := «правилоПосылки» l; p = "" || p = a || b == some p

def «доменЦели» («цель» : String) («посылки» : List String) : «Домен» :=
  if «цель» = "результат не меньше 0" then { «неотр» := true } else
  let floor := match «разрезСл» («т» «цель») " не меньше " with
    | some (l, p) => if «ужатьТ» l = "результат" then
        (match «числоТочно» («ужатьТ» p) with
         | some v => if v > 0 && v ≤ 9007199254740991.0 && «всеПосылкиПравилом» «посылки» "ограниченность точным потолком по построению" (some "порядок по построению") then some v else none
         | none => none) else none
    | none => none
  match floor with
  | some v => { «дно» := v }
  | none =>
  if («разрезРавенства» («т» «цель»)).isSome && «всеПосылкиПравилом» «посылки» "тождество после переписки допущением" (some "разбор цели по условию") then { «тожд» := true }
  else if («разрезСл» («т» «цель») " не больше ").isSome && «всеПосылкиПравилом» «посылки» "ограниченность точным потолком по построению" (some "порядок по построению") then { «пор» := true }
  else if (match «разрезЦепочкой» («т» «цель») with | some (_, _, i) => «ужатьТ» i = "да" | none => false) &&
          «всеПосылкиПравилом» «посылки» "разбор цели по условию" none then { «охр» := true }
  else {}

def «правилоВнеДомена» (d : «Домен») (p : String) : Bool :=
  let boolRules := ["вычисление замкнутой цели", "разбор случаев по внутреннему условию цели", "цель-выбор с истинной ветвью",
                 "равенство, решённое счётом замкнутых частей"]
  if p = "" then false
  else if d.«дно» > 0 then p ≠ "ограниченность точным потолком по построению" && p ≠ "порядок по построению"
  else if d.«неотр» then p ≠ "неотрицательность по построению" && p ≠ "цель есть допущение"
  else if d.«тожд» then p ≠ "тождество после переписки допущением" && p ≠ "разбор цели по условию"
  else if d.«пор» then p ≠ "ограниченность точным потолком по построению" && p ≠ "порядок по построению"
  else if d.«охр» then p ≠ "разбор цели по условию"
  else !boolRules.contains p && p ≠ "разбор цели по условию" && p ≠ "тождество после переписки допущением"

def «Исх».«вариантыТипа» (s : «Исх») («тип» : String) : List String :=
  match s.«видТипа» «тип» with
  | .«сумма» v => v
  | _ => []

def «Исх».«образецЛюбого» (s : «Исх») («тип» «вариант» «цель» «чья» : String) : String :=
  let decl := ((s.«строкиВариантов» «тип»).find? (fun l => «имяВарианта» l = «вариант»)).getD ""
  if decl = "" then "" else
  if (decl.splitOn " содержит ").length ≤ 1 then s!"вариант «{«вариант»}»" else
  let pars := s.«именаДоводовФункции» «чья»
  let fs := ((«после» decl " содержит ").splitOn ",").map fun x =>
    match x.splitOn ":" with
    | f :: _ :: _ => «голо» («обрезать» f)
    | _ => ""
  let bad := (List.range fs.length).any fun i =>
    let f := fs.getD i ""
    f = "" || (f.splitOn " ").length > 1 || «естьТ» («т» «цель») f || pars.contains f || (fs.take i).contains f
  if bad then "" else s!"вариант «{«вариант»}» с {" и ".intercalate (fs.map fun f => s!"{f} как {f}")}"

def «Исх».«узелАлгебры» (s : «Исх») (c : «Счёт») («чья» «цель» «принцип» : String) («посылки» : List String) : «Узел» := Id.run do
  let tip := «ёлочка» «принцип» 1
  let po := «ёлочка» «принцип» 2
  let vs := s.«вариантыТипа» tip
  if vs.isEmpty || «посылки».length ≠ vs.length then return .«мимо»
  let d := «доменЦели» «цель» «посылки»
  if «посылки».any (fun l => «правилоВнеДомена» d («правилоПосылки» l)) then return .«мимо»
  let some (a, b) := s.«блокС» «чья» | return .«мимо»
  let mut n := 0
  for l in «посылки» do
    if «правилоПосылки» l = "" then continue
    n := n + 1
    let v := «вариантПосылки» l
    -- ADR-0133: своей ветви нет — ветвь «любое» того же разбора; вариант при этом обязан быть объявлен и без полей.
    let (ci, «любое») ← match s.«случайТела» «чья» a b po v with
      | some ci => pure (ci, false)
      | none => match s.«найтиЛюбое» a b po with
        | some ci => pure (ci, true)
        | none => return .«не» s!"случай варианта «{v}» не найден в разборе «{po}», которым тело функции «{«чья»}» начинается"
    let hsA := if «любое» then s.«образецЛюбого» tip v «цель» «чья» else ""
    if «любое» && hsA = "" then
      return .«не» s!"вариант «{v}» идёт в ветвь «любое», а объявления нет либо имя его поля занято целью или доводом"
    let body := s.«телоСлучая» ci b
    if body = "" then return .«не» s!"тело случая «{v}» не читается одним термом"
    -- краткая запись образца «Имя» читается как `вариант «Имя»` (задача 9337), как в сверщике на C
    let hs0 := if «любое» then hsA else «словаС» (s.«строка» ci) 1
    let hs := if hs0.startsWith "«" then "вариант " ++ hs0 else hs0
    if d.«неотр» || d.«дно» > 0 then
      let bnd := s.«допущенияИндукции» «чья» po («связанныеСлучая» hs)
      let bnd := if d.«неотр» then s.«сДномПоОбъявлению» bnd «чья» a b v hs else bnd
      let ok := if d.«дно» > 0 then s.«неНижеДна» body d.«дно» «чья» bnd else «неотр?» s body «чья» bnd
      if !ok then return .«не» s!"случай «{v}»: знак не держится по построению"
    else if d.«тожд» || d.«пор» || d.«охр» then
      let obr := «образецКакТерм» hs tip
      if obr = "" then return .«не» s!"образец случая «{v}» сверщику незнаком"
      let res := if d.«тожд» then s.«тождествоСлучая» «чья» «цель» tip po body obr hs («связанныеСлучая» hs)
        else if d.«пор» then s.«порядокСлучая» «чья» «цель» tip po body obr hs («связанныеСлучая» hs)
        else s.«охранойСлучая» c «чья» «цель» po body obr
      match res with
      | .error e => return .«не» s!"случай «{v}»: {e}"
      | .ok _ => pure ()
    else
      let mut g := «вместо» («т» «цель») "результат" body
      let obr := «образецКакТерм» hs tip
      let clean := obr ≠ "" && po ≠ "" && !((«связанныеСлучая» hs).any («естьТ» («т» «цель») ·))
      if clean then g := «вместо» g po obr
      if «естьСвязыватель» g || !«закрыта» c g then return .«не» s!"случай «{v}»: булева цель «{g}» не замкнулась"
  if n = 0 then return .«мимо»
  return .«проигран» (!d.«неотр» && !d.«тожд» && !d.«пор» && !d.«охр» && !(d.«дно» > 0))

def «Исх».«узелСвёртки» (s : «Исх») («чья» «цель» «принцип» : String) («посылки» : List String) : «Узел» := Id.run do
  let po := «ёлочка» «принцип» 2
  if «посылки».length ≠ 2 || po = "" then return .«мимо»
  let nonneg := «цель» = "результат не меньше 0"
  let tozh := !nonneg && («разрезРавенства» («т» «цель»)).isSome
  for l in «посылки» do
    let p := «правилоПосылки» l
    if p ≠ "" && (if nonneg then p ≠ "неотрицательность по построению" else if tozh then p ≠ "тождество после переписки допущением" else true) then
      return .«мимо»
  if !nonneg && !tozh then return .«мимо»
  let some (a, b) := s.«блокС» «чья» | return .«мимо»
  let body := s.«телоТекстом» a b
  if !body.startsWith "свёртка " then return .«мимо»
  let some (head, vit) := «разрезСл» body " → " | return .«не» "заголовок свёртки не читается четырьмя кусками"
  let some (chto, ost) := «разрезСл» («обрезать» (head.«сн» 8)) " начиная с " | return .«не» "заголовок свёртки не читается четырьмя кусками"
  let some (nach, svz) := «разрезСл» ost " как " | return .«не» "заголовок свёртки не читается четырьмя кусками"
  let some (acc, el) := «разрезСл» svz " и " | return .«не» "заголовок свёртки не читается четырьмя кусками"
  if «обрезать» chto ≠ po then return .«не» s!"свёртка идёт по «{«обрезать» chto}», а принцип — по «{po}»"
  if acc = "" || el = "" || acc = el then return .«не» "имена витка свёртки не различаются"
  let mut n := 0
  for l in «посылки» do
    if «правилоПосылки» l = "" then continue
    n := n + 1
    let step := (l.splitOn " вид step ").length > 1
    if nonneg then
      match «неотрицательно» s («т» (if step then vit else nach)) «чья» (if step then [acc] else []) 0 with
      | .error e => return .«не» s!"{if step then "виток" else "начало"} свёртки: {e}"
      | .ok _ => pure ()
    else match s.«тождествоСвёртки» «чья» «цель» («ёлочка» «принцип» 1) po nach acc el vit step with
      | .error e => return .«не» s!"{if step then "виток" else "начало"} свёртки: {e}"
      | .ok _ => pure ()
  if n = 0 then return .«мимо»
  return .«проигран» false

def «Исх».«узелВысказывания» (s : «Исх») (c : «Счёт») («имя» «цель» «принцип» : String) («посылки» : List String) : «Узел» := Id.run do
  let tip := «ёлочка» «принцип» 1
  let po := «ёлочка» «принцип» 2
  let o : «Порядок» := { «исх» := s }
  let base := s.«основа» tip
  let vs := if base = "список" || base = "строка" then [] else s.«вариантыТипа» tip
  if vs.isEmpty || «посылки».length ≠ vs.length || («разрезРавенства» («т» «цель»)).isNone then return .«мимо»
  if «посылки».any (fun l => let p := «правилоПосылки» l; p ≠ "" && p ≠ "тождество после переписки допущением") then return .«мимо»
  let mut n := 0
  let mut bad : List String := []
  for l in «посылки» do
    let v := «вариантПосылки» l
    if «правилоПосылки» l = "" then continue
    let some decl := s.«строкаВарианта» tip v | return .«не» s!"варианта «{v}» у типа «{tip}» в исходнике нет"
    n := n + 1
    let mut fields : Array String := #[]
    let mut lv : List String := []
    let mut rv : List String := []
    let mut own := 0
    if (decl.splitOn "содержит ").length > 1 then
      for part in («разрез» decl "содержит").«право».splitOn "," do
        let f := «обрезать» ((part.splitOn ":").headD "")
        let tf := «обрезать» ((part.splitOn ":").getD 1 "")
        if f = "" || «естьТ» («заменить» s!" {«т» «цель»} " s!" {f} равным " " ~ ") f then
          return .«не» s!"случай «{v}»: имя поля «{f}» занято целью утверждения"
        fields := fields.push s!"{f} равным {f}"
        if tf = s!"«{tip}»" then
          own := own + 1
          if let some (x, y) := «разрезРавенства» («вместоИмени» («т» «цель») po f) then
            lv := lv ++ [«свестиПорядком» o x 6]
            rv := rv ++ [«свестиПорядком» o y 6]
    let ctor := if fields.isEmpty then s!"вариант «{v}»" else s!"вариант «{v}» с {" и ".intercalate fields.toList}"
    let g := «вместоИмени» («т» «цель») po ctor
    if (own > 0) != («слово» («после» l "вид ") 1 = "step") then
      bad := bad ++ [s!"утверждение «{«имя»}», посылка «{v}»: у варианта {if own > 0 then "есть" else "нет"} поля типа «{tip}», а записана как «вид {«слово» («после» l "вид ") 1}»"]
    let some (L, P) := «разрезРавенства» g | return (if bad.isEmpty then .«не» s!"случай «{v}»: цель «{g}» — не равенство" else .«ложь» bad)
    if «равенствоПравилами» o L P lv rv 4 then continue
    let L2 := «свестиДопущением» o L lv rv
    let P2 := «свестиДопущением» o P lv rv
    if «стороныРазошлись» c L2 P2 then
      return .«ложь» (bad ++ [s!"утверждение «{«имя»}», случай «{v}»: обе стороны равенства замкнуты и посчитаны, и это РАЗНЫЕ значения — «{L2}» против «{P2}»"])
    return (if bad.isEmpty then .«не» s!"случай «{v}»: стороны «{L2}» и «{P2}» не сошлись знак в знак" else .«ложь» bad)
  if !bad.isEmpty then return .«ложь» bad
  if n = 0 then return .«мимо»
  return .«проигран» false

def «ветвьДна» («условие» «по» : String) : String :=
  if «слово» «условие» 1 ≠ «по» then "" else
  let tail := «словаС» «условие» 1
  let rels := [("не больше ", "то"), ("не меньше ", "иначе"), ("больше ", "иначе"), ("меньше ", "то"), ("равно ", "то")]
  match rels.find? (fun (r, _) => tail.startsWith r && («числоТочно» (tail.«сн» r.length)).isSome) with
  | some (_, w) => w
  | none => ""

def «цельДержится» («цель» «значение» : String) : Option Bool :=
  if !«цель».startsWith "результат " then none else
  match «числоТочно» «значение» with
  | none => none
  | some v =>
    let tail := «цель».«сн» 10
    let rels := ["не меньше ", "не больше ", "больше ", "меньше ", "равен "]
    match rels.find? (tail.startsWith ·) with
    | none => none
    | some r => match «числоТочно» (tail.«сн» r.length) with
      | none => none
      | some e => some (match r with
        | "не меньше " => v ≥ e
        | "не больше " => v ≤ e
        | "больше " => v > e
        | "меньше " => v < e
        | _ => v == e)

def «поСтрогоПоложителен» («условие» «по» : String) : Bool :=
  if «слово» «условие» 1 ≠ «по» then false else
  let tail := «словаС» «условие» 1
  if tail.startsWith "не больше " then (match «числоТочно» (tail.«сн» 10) with | some v => v ≥ 0 | none => false)
  else if tail.startsWith "меньше " then (match «числоТочно» (tail.«сн» 7) with | some v => v > 0 | none => false)
  else false

/-- В ветви спуска натуральное число не меньше единицы. Вычитание единицы
    точно, а умножение на число не меньше единицы не округляет положительное
    произведение до нуля. Проверяем всю ветвь, чтобы имя довода не было затенено. -/
def «Исх».«строгийСпуск» (s : «Исх») («чья» po : String) (ls : List String) : Bool :=
  let d := s.«доводы» «чья»
  let body := (ls.filter (· ≠ "")).dropWhile «объявление?С»
  d.«голые» = [po] && «названоНатуральным» (d.«типы».headD "") &&
    match body with
    | [cond, yes, no] => «т» cond = s!"если {po} не больше 0" && yes.startsWith "то " && no.startsWith "иначе "
    | _ => false

def «Исх».«узелОтрезка» (s : «Исх») («имя» «чья» «цель» «принцип» : String)
    («посылки» : List String) («постусловие» : Bool) : «Узел» := Id.run do
  let po := «ёлочка» «принцип» 2
  let nos := «слово» («после» «принцип» "носитель ") 1
  let shag := «номерПосле» «принцип» "шаг "
  let strict := «цель» = "результат больше 0"
  if nos ≠ "segment" || «посылки».length ≠ 2 || shag < 1 then return .«мимо»
  if strict then
    if !«постусловие» || shag ≠ 1 || «ёлочка» «принцип» 1 ≠ "неотрицательное" then return .«мимо»
    let base := «посылки».headD ""
    let step := «посылки».getD 1 ""
    if «слово» («после» base "вид ") 1 ≠ "base" || «правилоПосылки» base ≠ "вычисление замкнутой цели" ||
       «слово» («после» step "вид ") 1 ≠ "step" || «правилоПосылки» step ≠ "линейная арифметика" then return .«мимо»
  else
    if «цель» ≠ "результат не меньше 0" then return .«мимо»
    if «посылки».any (fun l => let p := «правилоПосылки» l; p ≠ "" && p ≠ "неотрицательность по построению") then return .«мимо»
  let some (a, b) := s.«блокС» «чья» | return .«мимо»
  let ls := (List.range' a (b - a)).map (s.«строка» ·)
  if strict && !s.«строгийСпуск» «чья» po (ls.drop 1) then return .«мимо»
  let ifs := ls.filter (·.startsWith "если ")
  let ths := ls.filter (·.startsWith "то ")
  let els := ls.filter (·.startsWith "иначе ")
  if ifs.length ≠ 1 || ths.length ≠ 1 || els.length ≠ 1 then return .«не» "тело функции — не одно «если» с одной парой ветвей"
  let usl := «после» (ifs.headD "") "если "
  let vto := «после» (ths.headD "") "то "
  let vin := «после» (els.headD "") "иначе "
  let dno := «ветвьДна» usl po
  if dno = "" then return .«не» s!"форма условия «{usl}» сверщику незнакома"
  let tdno := «т» (if dno = "то" then vto else vin)
  let tsp := «т» (if dno = "то" then vin else vto)
  match «цельДержится» «цель» tdno with
  | some true => pure ()
  | some false => return .«ложь» [s!"утверждение «{«имя»}»: дно даёт «{tdno}», и цель «{«цель»}» на нём НЕ держится"]
  | none => return .«не» s!"дно «{tdno}» — не замкнутое число"
  let call := «т» s!"«{«чья»}» от ( {po} минус {shag} )"
  let nat := s.«доводСДном» a b po
  let nn := fun (t : String) => match «числоТочно» t with | some v => v ≥ 0 | none => nat && t = po
  let sm := «разрез» tsp "плюс"
  if !strict && sm.«есть» && «ужатьТ» sm.«право» = call && nn («ужатьТ» sm.«лево») then return .«проигран» false
  if !strict && sm.«есть» && «ужатьТ» sm.«лево» = call && nn («ужатьТ» sm.«право») then return .«проигран» false
  let pr := «разрез» tsp "умножить на"
  if pr.«есть» && nat && «поСтрогоПоложителен» usl po then
    if «ужатьТ» pr.«право» = call && «ужатьТ» pr.«лево» = po then return .«проигран» false
    if «ужатьТ» pr.«лево» = call && «ужатьТ» pr.«право» = po then return .«проигран» false
  return .«не» s!"спуск «{tsp}» — ни сумма неотрицательного по построению, ни произведение строго положительного довода индукции — с вызовом «{call}»"

def «дноНулём» («условие» «п» : String) : Bool :=
  let tail := «словаС» «условие» 1
  let rels : List (String × Float) := [("не больше ", 0), ("меньше ", 1), ("больше ", 0), ("не меньше ", 1)]
  «слово» «условие» 1 = «п» &&
    match rels.find? (fun (r, _) => tail.startsWith r && («числоТочно» (tail.«сн» r.length)).isSome) with
    | some (r, k) => «числоТочно» (tail.«сн» r.length) == some k
    | none => false

def «Исх».«ветвьФормой» (s : «Исх») (f «по» : String) («шаг» : Bool) : Option String := do
  let [p] := (s.«доводы» f).«голые» | none
  let (a, b) ← s.«блокС» f
  let ls := (List.range' a (b - a)).map (s.«строка» ·)
  let ifs := ls.filter (·.startsWith "если ")
  let ths := ls.filter (·.startsWith "то ")
  let els := ls.filter (·.startsWith "иначе ")
  guard (ifs.length = 1 && ths.length = 1 && els.length = 1)
  let usl := «после» (ifs.headD "") "если "
  guard («дноНулём» usl p)
  let w := if («ветвьДна» usl p = "то") != «шаг» then «после» (ths.headD "") "то " else «после» (els.headD "") "иначе "
  some («вместо» («т» w) p «по»)

def «Исх».«развернутьФормой» (s : «Исх») («цель» «по» : String) («шаг» : Bool) : String :=
  s.«функции».foldl (fun t f =>
    let v := s!"«{f}» от {«по»}"
    if !«естьТ» t v then t else
    match s.«ветвьФормой» f «по» «шаг» with
    | some w => «вместо» t v w
    | none => t) («т» «цель»)

def «левоеНеотрицательности» (t : String) : String :=
  let r := «разрез» t "не меньше"
  if r.«есть» && «ужатьТ» r.«право» = "0" then «ужатьТ» r.«лево» else ""

def «неотрицательноФормой» (t ih «по» : String) («шаг» : Bool) : Bool :=
  let nn := fun (x : String) => match «числоТочно» x with | some v => v ≥ 0 | none => x = «по»
  let sm := «разрез» t "плюс"
  nn t || («шаг» && t = ih) ||
    («шаг» && sm.«есть» && ((«ужатьТ» sm.«право» = ih && nn («ужатьТ» sm.«лево»)) || («ужатьТ» sm.«лево» = ih && nn («ужатьТ» sm.«право»))))

def «шагПосылки» (l : String) : Bool := «слово» («после» l "вид ") 1 = "step"

/-- Имена встроенного отрезка — тот же закрытый список, что у сверщика на C
    (`НАТУРАЛЬНОЕ[]`) и в `flang/proof/tables/segments.tsv`. -/
def «натуральноеИмяОтрезка» (t : String) : Bool :=
  ["неотрицательное", "нат", "натуральное", "nat", "naturo", "自然数"].contains t

/-- Единица туда и обратно (ADR-0188, Тожд5): в посылке «спуск» индукции по
    натуральному отрезку `( по минус 1 ) плюс 1` и `1 плюс ( по минус 1 )` есть `по`
    — там `по` целое из [1, 2⁵³−1]. На дне не берётся: при −0 слева выходит +0. -/
def «единицаТудаОбратно» (t «по» : String) : String :=
  «т» («вместо» («вместо» («т» t) s!"( {«по»} минус 1 ) плюс 1" «по») s!"1 плюс ( {«по»} минус 1 )" «по»)

def «Исх».«узелФормой» (s : «Исх») (c : «Счёт») («имя» «цель» «принцип» : String) («посылки» : List String) : «Узел» := Id.run do
  let po := «ёлочка» «принцип» 2
  let ih := «вместо» («т» «цель») po s!"( {po} минус 1 )"
  let nn := «левоеНеотрицательности» («т» «цель») ≠ ""
  let eq0 := «разрезРавенства» («т» «цель»)
  if «посылки».length ≠ 2 || (!nn && eq0.isNone) then return .«мимо»
  let «своё» := if nn then "неотрицательность по построению" else "тождество после переписки допущением"
  if «посылки».any (fun l => let p := «правилоПосылки» l; p ≠ "" && p ≠ «своё» && p ≠ "цель есть допущение") then return .«мимо»
  let «живые» := «посылки».filter («правилоПосылки» · ≠ "")
  if «живые».isEmpty then return .«мимо»
  if nn then
    let ihl := «левоеНеотрицательности» ih
    for l in «живые» do
      let t := s.«развернутьФормой» «цель» po («шагПосылки» l)
      if !«неотрицательноФормой» («левоеНеотрицательности» t) ihl po («шагПосылки» l) then
        return .«не» s!"посылка «{«ёлочка» l 1}»: «{t}» не неотрицательна по построению"
    return .«проигран» false
  let o : «Порядок» := { «исх» := s }
  let (lv, rv) := match «разрезРавенства» ih with
    | some (a, b) => ([«свестиПорядком» o a 6], [«свестиПорядком» o b 6])
    | none => ([], [])
  for l in «живые» do
    let step := «шагПосылки» l
    let (il, ip) := if step then (lv, rv) else ([], [])
    let (L, P) := («разрезРавенства» (s.«развернутьФормой» «цель» po step)).getD (eq0.getD ("", ""))
    if «равенствоПравилами» o L P il ip 4 then continue
    let L2 := «свестиДопущением» o L il ip
    let P2 := «свестиДопущением» o P il ip
    if step && «натуральноеИмяОтрезка» («ёлочка» «принцип» 1) &&
        «тождественны» c («единицаТудаОбратно» L2 po) («единицаТудаОбратно» P2 po) 2 then continue
    if «стороныРазошлись» c L2 P2 then
      return .«ложь» [s!"утверждение «{«имя»}», посылка «{«ёлочка» l 1}»: стороны «{L2}» и «{P2}» замкнуты и РАЗНЫЕ"]
    -- Дно на нуле: посылка «дно» натурального отрезка говорит и о по = 0; стороны,
    -- замкнутые нулём и посчитанные разными, — ложь записи (минус ноль не считается).
    if !step && «натуральноеИмяОтрезка» («ёлочка» «принцип» 1) then
      let Lz := «вместо» L2 po "0"
      let Pz := «вместо» P2 po "0"
      if «стороныРазошлись» c Lz Pz then
        return .«ложь» [s!"утверждение «{«имя»}», посылка «{«ёлочка» l 1}»: при «{po}» = 0 стороны «{Lz}» и «{Pz}» замкнуты нулём и РАЗНЫЕ"]
    return .«не» s!"посылка «{«ёлочка» l 1}»: стороны «{L2}» и «{P2}» не сошлись знак в знак"
  return .«проигран» false

structure «Место» where
  «свои» : List String
  «имя» : String
  «чья» : String
  «цель» : String
  «высказывание» : Option String := none
  «доказанные» : List String := []
  «объявленные» : List String := []

def «всеЭлементыВ» (o : String) : Option (String × String × String) :=
  match «сверху» («ужатьТ» o) ":" with
  | l :: r :: rest =>
    let u := «ужатьТ» (" : ".intercalate (r :: rest))
    let lv := «ужатьТ» l
    if !lv.startsWith "для всех " then none else
    match «надвоеВ» (lv.«сн» 9) "из" with
    | some (p, ls) => if p ≠ "" && !((p.splitOn " ").length > 1) && ls ≠ "" && u ≠ "" then some (p, ls, u) else none
    | none => none
  | _ => none

/-- Выделить ровно одно добавление с любой стороны списка. -/
def «добавлениеВ» (t : String) : Option (String × String) :=
  let u := «ужатьТ» t
  if u.startsWith "добавить " then «приписатьКуски» ("приписать " ++ «словаС» u 1)
  else «приписатьКуски» u

/-- Шаг сохраняет длину, когда к хвосту либо к значению той же функции на
    хвосте добавлен один элемент. У вызова аргумент индукции остаётся на месте. -/
def «шагДлиныСписка» (t f tail : String) (i n : Nat) : Bool := Id.run do
  let some (_, rest) := «добавлениеВ» t | return false
  if rest = tail then return true
  let call := s!"«{f}» от "
  if !rest.startsWith call then return false
  let args := «сверху» (rest.«сн» call.length) "и"
  return args.length = n && «ужатьТ» (args.getD i "") = tail

def «приростНаОдин» (goal xs : String) : Bool :=
  «т» goal = s!"( длина результат ) равен ( ( длина {xs} ) плюс 1 )"

/-- В начале одно значение. За один шаг в накопитель попадает ровно один
    элемент исходного списка. Проверяем тело, включая имена обеих связанных
    переменных. Для вызова из ветви чужое обещание о длине не используется. -/
def «Исх».«свёрткаПлюсОдин» (s : «Исх») (f : String) (goal : Option String) : Bool := Id.run do
  let d := s.«доводы» f
  let [x, xs] := d.«голые» | return false
  let [_, ty] := d.«типы» | return false
  if x = "" || xs = "" || x = xs || !ty.startsWith "список " then return false
  if let some g := goal then
    if !«приростНаОдин» g xs then return false
  let some (a, b) := s.«блокС» f | return false
  let t := «т» (s.«телоТекстом» a b)
  let acc := «слово» t 7
  let item := «слово» t 9
  if acc = "" || item = "" || acc = item || d.«голые».contains acc || d.«голые».contains item then return false
  return t = s!"свёртка {xs} начиная с [{x}] как {acc} и {item} → добавить {item} к {acc}"

/-- Вызов целиком добавляет один элемент ко всему списку либо к результату
    той же функции на хвосте. В обоих случаях итоговая длина равна n + 1. -/
def «Исх».«шагПрироста» (s : «Исх») (arm f xs tail : String) : Bool := Id.run do
  let t := «ужатьТ» arm
  if !«вызовЦеликом» t then return false
  let add := «ёлочка» t 1
  let [_, rest] := «доводыВызова» («после» t s!"«{add}» от ") | return false
  if !s.«свёрткаПлюсОдин» add none then return false
  let r := «ужатьТ» rest
  if r = xs then return true
  if !«вызовЦеликом» r || «ёлочка» r 1 ≠ f then return false
  let [_, _, sub] := «доводыВызова» («после» r s!"«{f}» от ") | return false
  return «ужатьТ» sub = tail

/-- Размер результата на пустом входе задаёт прибавку. Для длины проверяем
    обе ветви, для включения — сохранение самой головы и вызов на хвосте. -/
def «Исх».«индукцияПоСписку» (s : «Исх») (f g po : String) (ps : List String) : Bool := Id.run do
  let d := s.«доводы» f
  let some i := d.«голые».idxOf? po | return false
  if d.«голые».length ≠ d.«типы».length || !(d.«типы».getD i "").startsWith "список " then return false
  let grow := «приростНаОдин» g po
  let len := grow || match «разрезРавенства» («т» g) with
    | some (l, r) => «ужатьТ» l = "длина результат" && «ужатьТ» r = s!"длина {po}"
    | none => false
  if !len then
    let some (x, xs, body) := «всеЭлементыВ» («т» g) | return false
    if d.«голые».length ≠ 1 || xs ≠ po || x = po || x = "результат" || body ≠ s!"результат содержит {x}" then return false
  let [base, step] := ps | return false
  if «вариантПосылки» base ≠ "пусто" || «вариантПосылки» step ≠ "голова и хвост" ||
     «слово» («после» base "вид ") 1 ≠ "base" || «слово» («после» step "вид ") 1 ≠ "step" then return false
  if «правилоПосылки» base ≠ (if len then "тождество после переписки допущением" else "все элементы по построению") ||
     «правилоПосылки» step ≠ (if len then "разбор цели по условию" else "все элементы по построению") then return false
  let some (a, b) := s.«блокС» f | return false
  let some (r, xs) := s.«строкаРазбора» a b | return false
  if xs ≠ po || (s.«найтиЛюбое» a b po).isSome then return false
  let some ci := s.«случайРазбора» r b "пусто" | return false
  let some cj := s.«случайРазбора» r b "голова и хвост" | return false
  let start := «т» (s.«телоСлучая» ci b)
  if grow then
    let some [x] := «членыСпискаВывода» start | return false
    if !d.«голые».contains x then return false
  else if !(start ∈ [«т» "[]", "пустой список"]) then return false
  let [h, tail] := «связанныеСлучая» («словаС» (s.«строка» cj) 1) | return false
  if h = tail || h = po || tail = po then return false
  let t := «т» (s.«телоСлучая» cj b)
  if len then
    let some (condition, yes, no) := «разрезВыбора» t | return false
    if grow then
      let [cmp, x, _] := d.«голые» | return false
      if i ≠ 2 || d.«типы» ≠ ["функция из числа и числа в признак", "число", "список числа"] then return false
      -- Перемена порядка аргументов сравнения меняет место вставки и сохраняет длину.
      if !(«ужатьТ» condition ∈ [s!"{cmp} от {x} и {h}", s!"{cmp} от {h} и {x}"]) then return false
      return s.«шагПрироста» yes f po tail && s.«шагПрироста» no f po tail
    let kept := fun arm => «шагДлиныСписка» arm f tail i d.«голые».length
    return kept yes && kept no
  let some (head, rest) := «добавлениеВ» t | return false
  return head = h && rest = «т» s!"«{f}» от {tail}"

/-- Проверяем разбор по объявлению аргумента. Список ветвей непуст и полон,
    у каждого конструктора единственная ветвь с его собственными полями. -/
def «Исх».«ветвиПараметра» (s : «Исх») (f x t : String) :
    Option (List («Образец» × String)) := do
  let some (y, ps, bs) := «разобратьРазбор» («т» t) | none
  guard (x = y)
  let [(_, ty)] := (s.«подпись» f).filter (·.1 = x) | none
  let tip := «ёлочка» ty 1
  guard (tip ≠ "" && ty = s!"«{tip}»")
  let vs := s.«вариантыТипа» tip
  let os := ps.map «образецСлучая»
  guard (!vs.isEmpty && os.length = vs.length && vs.eraseDups.length = vs.length)
  guard (vs.all (fun v => os.any (·.«тег» = v)) && os.all s.«полныйОбразец»)
  let names := (s.«подпись» f).map (fun arg => «голо» arg.1)
  guard (names.eraseDups = names)
  for o in os do
    let ns := o.«имена».map «голо»
    guard (ns = o.«имена» && ns.eraseDups = ns && !ns.any names.contains)
  return os.zip (bs.map «ужатьТ»)

/-- Для P(n) ≡ F(S n,n) = k достаточно двух уравнений определения.
    F(S a,Z) = k даёт базу. F(S a,S b) = F(a,b) сводит P(S n) к P(n).
    Оба аргумента рекурсивного вызова должны быть связаны разными образцами. -/
def «Исх».«индукцияДвумяРазборами» (s : «Исх») (m : «Место») (pr : String) (ps : List String) : Bool := Id.run do
  let some mv := m.«высказывание» | return false
  let tip := «ёлочка» pr 1
  let po := «ёлочка» pr 2
  let ty := s!"«{tip}»"
  let i := s.«высказывание» mv
  if s.«именаВысказывания» i ≠ [po] || s.«типВысказывания» i po ≠ ty then return false
  if pr ≠ s!"принцип тип {ty} по «{po}» носитель algebra база 1 шаг 1" then return false
  let [base, step] := ps | return false
  let z := «вариантПосылки» base
  let k := «вариантПосылки» step
  if z = k || s.«вариантыТипа» tip ≠ [z,k] then return false
  let baseRule := "тождество после переписки допущением"
  let claim := fun v h => s!"посылка «{v}» вид {h} вариант «{v}» вердикт доказано закрыта"
  if base ≠ s!"{claim z "base"} reduction шагов 0 правило «{baseRule}»" ||
     step ≠ s!"{claim k "step"} term шагов 1 правило «цель есть допущение»" then return false
  let [cl] := m.«свои».filter (·.startsWith "случай строка ") | return false
  let [sl] := m.«свои».filter (·.startsWith "шаг ") | return false
  let j := «номерПосле» cl "строка "
  let q := «номерПосле» sl "строка "
  if j ≥ q || cl ≠ s!"случай строка {j} шагов 1" ||
      sl ≠ s!"шаг 1 строка {q} закрывающий по предположению" ||
      s.«строка» q ≠ "то по предположению" then return false
  let some decl := s.«строкаВарианта» tip k | return false
  let field := «слово» («после» decl " содержит ") 1
  let fld := (field.splitOn ":").headD ""
  if fld = "" || decl ≠ s!"вариант «{k}» содержит {fld}: {ty}" ||
     s.«строкаВарианта» tip z ≠ some s!"вариант «{z}»" then return false
  let [p] := («образецСлучая» («словаС» (s.«строка» j) 1)).«имена» | return false
  if p = po || s.«строка» j ≠ s!"случай вариант «{k}» с {fld} как {p}" then return false
  let some (l,r) := «разрезРавенства» («т» m.«цель») | return false
  let f := «ёлочка» l 1
  if !(r ∈ ["да", "нет"]) || f = "" || !(s.«всеТребования» f).isEmpty then return false
  if «ужатьТ» l ≠ «т» s!"«{f}» от (вариант «{k}» с {fld} равным {po}) и {po}" then return false
  let [(x,tx),(y,ty')] := s.«подпись» f | return false
  if x = y || tx ≠ ty || ty' ≠ ty || s.«типВозвратаФункции» f ≠ "признак" then return false
  let some os := s.«ветвиПараметра» f x (s.«телоФункцииТермом» f) | return false
  let some (o,body) := os.find? (·.1.«тег» = k) | return false
  let [u] := o.«имена» | return false
  let some inner := s.«ветвиПараметра» f y body | return false
  let some (_,zero) := inner.find? (·.1.«тег» = z) | return false
  let some (w,recur) := inner.find? (·.1.«тег» = k) | return false
  let [v] := w.«имена» | return false
  return u ≠ v && zero = r && recur = s!"«{f}» от {u} и {v}"

/-- В каждой ветви доходим до явного конструктора и извлекаем проверяемое поле.
    Исключены связывания, которые могли бы затенить исходный аргумент. -/
def «Исх».«полеВоВсехВетвях» (s : «Исх») (f ty field expected body : String) : Nat → Bool
  | 0 => false
  | fuel + 1 => Id.run do
    if body.startsWith "разбор " then
      let some (x,_,_) := «разобратьРазбор» body | return false
      let some arms := s.«ветвиПараметра» f x body | return false
      return arms.all fun (o,b) =>
        o.«имена».isEmpty && s.«полеВоВсехВетвях» f ty field expected b fuel
    let some (ns,vs) := «поляС» body " равным " | return false
    let k := «ёлочка» body 1
    if !body.startsWith s!"вариант «{k}» с " || s.«вариантыТипа» ty ≠ [k] then return false
    let some (_,fields) := s.«типВарианта» k | return false
    if ns ≠ fields || ns.eraseDups ≠ ns || ns.length ≠ vs.length then return false
    return (ns.zip vs).lookup field = some expected

def «Исх».«проекцияРазбора» (s : «Исх») (f g body : String) : Bool := Id.run do
  let some (l,x) := «разрезРавенства» g | return false
  let projection := «ёлочка» l 1
  if «ужатьТ» l ≠ s!"«{projection}» от результат" || !(s.«всеТребования» projection).isEmpty then return false
  let [(v,t)] := s.«подпись» projection | return false
  let [(_,ty)] := (s.«подпись» f).filter (·.1 = x) | return false
  if !«точныйТипЦели» ty || s.«типВозвратаФункции» projection ≠ ty || s.«типВозвратаФункции» f ≠ t then
    return false
  let some [(o,out)] := s.«ветвиПараметра» projection v (s.«телоФункцииТермом» projection) | return false
  let some field := (o.«имена».zip o.«поля»).lookup out | return false
  return body.startsWith "разбор " && s.«полеВоВсехВетвях» f («ёлочка» t 1) field x body body.length

/-- Ветвь с совпавшим условием. В другой ветви равенство должно быть
    буквально тем же, что в требовании, с точностью до перестановки сторон. -/
def «Исх».«иначеПоТребованию» (s : «Исх») (f g body : String) : Bool := Id.run do
  let some (guard', "да", eq) := «разрезВыбора» g | return false
  let some ("результат", x) := «разрезРавенства» eq | return false
  let [(_,ty)] := (s.«подпись» f).filter (·.1 = x) | return false
  if !«точныйТипЦели» ty || s.«типВозвратаФункции» f ≠ ty then return false
  let expanded := s.«развернутьВариантом» body f
  if expanded ≠ body then
    let h := «ёлочка» body 1
    if !«вызовЦеликом» body || !(s.«всеТребования» h).isEmpty then return false
    let source := s.«телоФункцииТермом» h
    let some (arg,_,_) := «разобратьРазбор» source | return false
    if (s.«ветвиПараметра» h arg source).isNone then return false
  let some (test, _, alt) := «разрезВыбора» («т» expanded) | return false
  if test ≠ guard' || «естьТ» guard' "результат" || !«вызовЦеликом» alt then return false
  let some (l,r) := «разрезРавенства» test | return false
  let args := s.«подпись» f
  let [(_,lt)] := args.filter (·.1 = l) | return false
  let [(_,rt)] := args.filter (·.1 = r) | return false
  if lt ≠ rt || !«точныйТипЦели» lt then return false
  return (s.«всеТребования» f).any fun h =>
    if !h.startsWith s!"требует «{«ёлочка» h 1}» " || !«кавычкиЧисты» h then false else
    let fact := «т» («послеПервой» h "» ")
    match «разрезРавенства» fact with
    | some (a,b) => a = x && «однаПараТ» b && «ужатьТ» b = alt
    | none => false

def «Исх».«постусловиеВетвями» (s : «Исх») (m : «Место») : Bool := Id.run do
  if m.«высказывание».isSome || !m.«свои».contains "вид postcondition" ||
     !m.«свои».contains "теоремы нет" || !«кавычкиЧисты» m.«цель» then return false
  if m.«свои».any (fun l => l.startsWith "посылка " || l.startsWith "принцип ") then return false
  let [rule] := m.«свои».filter (·.startsWith "правило «") | return false
  let g := «т» m.«цель»
  if !g.startsWith "если " && !g.startsWith "«" then return false
  let body := s.«телоФункцииТермом» m.«чья»
  if body = "" then return false
  if rule = "правило «тождество после переписки допущением»" then return s.«проекцияРазбора» m.«чья» g body
  if rule = "правило «разбор цели по условию»" then return s.«иначеПоТребованию» m.«чья» g body
  return false

def «проигратьУзел» (c : «Счёт») (m : «Место») : «Узел» := Id.run do
  let s := c.«исх»
  let mut pr := (m.«свои».find? (·.startsWith "принцип тип ")).getD ""
  if pr = "" then return .«мимо»
  let pos := m.«свои».filter (·.startsWith "посылка ")
  if «слово» («после» pr "носитель ") 1 = "segment-form" then
    return if m.«высказывание».isSome then s.«узелФормой» c m.«имя» m.«цель» pr pos else .«мимо»
  let mut g := m.«цель»
  if let some mv := m.«высказывание» then
    if m.«чья» ≠ "" then
      let po := «ёлочка» pr 2
      let d := s.«доводы» m.«чья»
      let t := «т» g
      let c2 := «т» («заменить» («заменить» t s!"( «{m.«чья»}» от ( {po} ) )" "результат") s!"( «{m.«чья»}» от {po} )" "результат")
      let tsv := s.«типВысказывания» (s.«высказывание» mv) po
      if d.«голые».length = 1 && c2 ≠ t && !«естьТ» t "результат" && !«естьТ» c2 po && tsv ≠ "" && «обрезать» (d.«типы».headD "") = tsv then
        g := c2
        pr := «заменить» pr s!"по «{po}»" s!"по «{d.«голые».headD ""}»"
  let nos := «слово» («после» pr "носитель ") 1
  if m.«высказывание».isSome && nos = "algebra" && !«естьТ» («т» g) "результат" then
    if s.«индукцияДвумяРазборами» m pr pos then return .«проигран» false
    return s.«узелВысказывания» c m.«имя» g pr pos
  let post := m.«высказывание».isNone && m.«свои».contains "вид postcondition" && m.«свои».contains "теоремы нет"
  if post && nos = "algebra" && «ёлочка» pr 1 = "список" then
    -- Сравнение в условии не сворачивается до литерала. Верхний «если»
    -- сохраняется в базе и не может стать равенством или литералом «да».
    if let some (u, _, "да") := «разрезВыбора» («т» g) then
      if let some (l, "да") := «разрезРавенства» («ужатьТ» u) then
        if «однаПараТ» l && pos.any (fun q => «вариантПосылки» q = "пусто" &&
            «слово» («после» q "закрыта ") 1 = "reduction" && «правилоПосылки» q = "тождество после переписки допущением") then
          return .«ложь» [s!"утверждение «{m.«имя»}», случай «пусто»: правило тождества не закрывает «если» с равенством в условии"]
    if s.«индукцияПоСписку» m.«чья» g («ёлочка» pr 2) pos then return .«проигран» false
  if nos = "algebra" then return s.«узелАлгебры» c m.«чья» g pr pos
  if nos = "fold" then return s.«узелСвёртки» m.«чья» g pr pos
  return s.«узелОтрезка» m.«имя» m.«чья» g pr pos post

def «атомВарианта» (x «тег» : String) : String := «ужатьТ» («т» s!"{x} равен ( вариант «{«тег»}» )")

def «Исх».«разборомСлучаев» (s : «Исх») (c : «Счёт») («свои» : List String) («чья» «цель» : String) : Bool := Id.run do
  if «чья» = "" || «цель» = "" || !«кавычкиЧисты» «цель» then return false
  if «свои».any (·.startsWith "принцип тип ") || «свои».any (·.startsWith "посылка ") then return false
  match s.«блокС» «чья» with
  | none => return false
  | some (a, b) =>
    match s.«строкаРазбора» a b with
    | none => return false
    | some (_, x0) =>
      let x := «обрезать» x0
      if (x.splitOn " ").length > 1 then return false
      let «случаи» := (s.«меж» a b).filter (fun j => (s.«строка» j).startsWith "случай ")
      if «случаи».isEmpty then return false
      let d := s.«доводы» «чья»
      let «тип» := match (d.«голые».zip d.«типы»).find? (·.1 = x) with
        | some (_, t) => «обрезать» t
        | none => ""
      let «варианты» := if «тип» = "" then [] else s.«вариантыТипа» «тип»
      let mut «прежние» : List String := []
      for j in «случаи» do
        let «хвост» := «обрезать» («словаС» (s.«строка» j) 1)
        if !(«связанныеСлучая» «хвост»).isEmpty then return false
        let «тело» := s.«телоСлучая» j b
        if «тело» = "" then return false
        let «тег» := «вариантСлучая» «хвост»
        if «хвост» ≠ "любое" && («тег» = "" || «тег» = "голова и хвост") then return false
        let «против» := «прежние».map (fun w => («атомВарианта» x w, false))
        let «факты» := if «хвост» = "любое" then
            let «остаток» := «варианты».filter (fun v => !«прежние».contains v)
            «против» ++ (match «остаток» with | [v] => [(«атомВарианта» x v, true)] | _ => [])
          else («атомВарианта» x «тег», true) :: «против»
        let g := «т» («вместо» («т» «цель») "результат" «тело»)
        if «естьСвязыватель» g || !«закрытаПри» c g «факты» then return false
        if «хвост» ≠ "любое" then «прежние» := «прежние» ++ [«тег»]
      return true

/-- ADR-0103, крюк «цель есть ограничение»: Ц с телом вместо «результат» есть R
постусловия `для всех X таких что R обеспечивает «И» Ц`. -/
def «Исх».«цельЕстьОграничение» (s : «Исх») («высказывание» : Option String) («имя» «чья» «цель» : String) : Bool :=
  if «высказывание».isSome || «чья» = "" then false else
  let «где» := s.«свойство» «имя»
  if «где» < 1 || s.«хозяин» «где» ≠ «чья» then false else
  let («огр», «связ») := «ограничениеПостусловия» (s.«по» «где»)
  if «огр» = "" || !«связанныеПараметры» «связ» (s.«доводы» «чья»).«голые» then false else
  match s.«блокС» «чья» with
  | none => false
  | some (a, b) =>
    let «тело» := s.«телоТекстом» a b
    «тело» ≠ "" && !«естьСвязыватель» «тело» &&
      «совпали» («т» («вместо» («т» «цель») "результат" («вСкобки» («т» «тело»)))) («т» «огр»)

/-! ADR-0107, квантор под связкой — зеркало `квантор_под_связкой_проигран` сверщика на C.
Половины `и притом` и ветви `если` закрываются порознь; `есть такой м, а именно Т, что У` —
У[м:=Т]; `для всех э из Л : У` — Э1 (пустой), Э2 (отбор тем же условием), Э3 (`приписать`) либо
У при свободном э; лист — замыканием с фактами требований. Иное правило записи — беда. -/
def «кванторВ» (t : String) : Bool := «естьТ» t "есть такой" || «естьТ» t "для всех"

def «кванторПодСвязкой» («цель» : String) : Bool :=
  let t := «безВнешних» («т» «цель»)
  if !«кванторВ» t || t.startsWith "есть такой " || t.startsWith "для всех " then false
  else («найтиСв» t [" и притом "]).isSome || (t.startsWith "если " && («разрезЦепочкой» t).isSome)

def «захватВСв» («у» «п» «чем» : String) : Bool :=
  let ws := «у».splitOn " "
  let names := (List.range ws.length).filterMap fun i =>
    if (ws.getD i "" = "для" && ws.getD (i + 1) "" = "всех") || (ws.getD i "" = "есть" && ws.getD (i + 1) "" = "такой")
    then some («заменить» (ws.getD (i + 2) "") "," "") else none
  «естьСвязыватель» «у» || names.any fun n => n = «п» || «естьТ» «чем» n

def «отборВ» (l : String) : Option (String × String × String) :=
  let u := «ужатьТ» l
  if !u.startsWith "отфильтровать " then none else
  match «надвоеВ» (u.«сн» 14) "где" with
  | none => none
  | some (nad, hv) =>
    match («надвоеВ» hv "→").orElse (fun _ => «надвоеВ» hv ":") with
    | some (x, y) => if x ≠ "" && !((x.splitOn " ").length > 1) && y ≠ "" then some (nad, x, y) else none
    | none => none

def «приписатьВ» (l : String) : Option (String × String) :=
  let u := «ужатьТ» l
  if !u.startsWith "приписать " || («сверху» u "к").length ≠ 2 then none else
  let r := «разрез» u "к"
  let e := «ужатьТ» («словаС» r.«лево» 1)
  let ls := «ужатьТ» r.«право»
  if e ≠ "" && ls ≠ "" then some (e, ls) else none

def «вместоУЗапятой» (t «что» «на» : String) : String :=
  «заменить» («вместо» («заменить» t "," " ,") «что» «на») " ," ","

partial def «Исх».«подСвязкойЗакрыто» (s : «Исх») (c : «Счёт») («сырой» «тело» «чья» : String)
    («факты» «дно» : List String) («гл» : Nat) : Bool :=
  let t := «безВнешних» («т» «сырой»)
  let «дальше» := fun (x : String) => s.«подСвязкойЗакрыто» c x «тело» «чья» «факты» «дно» («гл» + 1)
  if «гл» > 16 then false
  else if !«кванторВ» t then
    let g := «вместо» («поляРезультатаВыбором» («поляРезультата» t «тело») «тело») "результат" «тело»
    if (match «разрезСл» g " не меньше " with
        | some (l, p) => «ужатьТ» p = "0" && (match «неотрицательно» s l «чья» «дно» 0 with | Except.ok () => true | Except.error _ => false)
        | none => false) then true
    else if (match «разрезСл» g " не больше " with
        | some (l, p) =>
          let l := «ужатьТ» l; let p := «ужатьТ» p
          l.startsWith "длина " && p.startsWith "длина " &&
            (match «отборВ» («ужатьТ» (l.«сн» 6)) with
             | some (nad, _, _) => «ужатьТ» nad = «ужатьТ» (p.«сн» 6)
             | none => false)
        | none => false) then true
    else if «связывательКромеРазбора» g then false
    else «закрыта» c g || (!«факты».isEmpty && «закрытаПри» c g («факты».map (·, true)))
  else match «найтиСв» t [" и притом "] with
  | some (g, _) => «дальше» («доЗнака» t g) && «дальше» («отЗнака» t (g + 10))
  | none =>
    match (if t.startsWith "если " then «разрезЦепочкой» t else none) with
    | some (_, a, b) => «дальше» a && «дальше» b
    | none =>
      match «существование» t with
      | some (m, tt, u) => !«захватВСв» («т» u) m («т» tt) && «дальше» («обещанная» t)
      | none =>
        match «всеЭлементыВ» t with
        | none => false
        | some (p, l0, u) =>
          let l := «ужатьТ» («вместо» («поляРезультатаВыбором» («поляРезультата» («т» l0) «тело») «тело») "результат" «тело»)
          if l = "пустой список" || «заменить» l " " "" = "[]" then true
          else if (match «отборВ» l with
              | some (_, r, a) => !«захватВСв» a r p && (p = r || !«естьТ» a p) && «т» («вместо» a r p) = «т» u
              | none => false) then true
          else match «приписатьВ» l with
          | some (x, b) => !«захватВСв» u p x && «дальше» («вместоУЗапятой» u p x) &&
              «дальше» s!"для всех {p} из {«вСкобки» b} : {u}"
          | none => !«естьТ» «тело» p && !«естьТ» l p && «дальше» u

/-- 1 — место снято, 0 — не взялся, 2 — правило записи не то (беда). -/
def «кванторПодСвязкойПроигран» (c : «Счёт») (m : «Место») : Nat × String :=
  let s := c.«исх»
  let pr := «ёлочка» ((m.«свои».find? (·.startsWith "правило «")).getD "") 1
  if m.«чья» = "" || !«кванторПодСвязкой» m.«цель» then (0, "") else
  if pr ≠ "разбор цели по условию" then
    (2, s!"утверждение «{m.«имя»}»: квантор под связкой ядро сводит только правилом «разбор цели по условию» (ADR-0094 §2.1, ADR-0107), а запись зовёт «{pr}»")
  else match s.«блокС» m.«чья» with
  | none => (0, "")
  | some (a, b) =>
    let body := s.«телоРазбора» a b
    if body = "" || !«кавычкиЧисты» body || ((body.splitOn "разбор ").length > 1 && s.«телоБезПуст» a b = "") then (0, "") else
    let dno := (s.«именаДоводовФункции» m.«чья»).filter (s.«доводСДном» a b ·)
    if s.«подСвязкойЗакрыто» c m.«цель» body m.«чья» (s.«требованияФункции» a b) dno 0 then (1, "") else (0, "")

/-- Аргументы поиска опровержения. Для неизвестного типа поиск пропускается,
    даже если цель не использует этот аргумент. -/
private def «пробыТипа» (t : String) : List String :=
  if «пфНатуральное» t then ["0", "1", "2", "3"]
  else if t = "строка" then ["\"\"", "\"а\"", "\"аб\""]
  else if t.startsWith "список " && («пфНатуральное» (t.«сн» 7) ||
      ["число", "числа"].contains (t.«сн» 7)) then ["пустой список", "[1]", "[1, 2]"]
  else []

/-- У списка вычислитель хранит текст элементов. Для поиска по длинам
    исключаем сравнения списков по записи и вызовы с чужими предусловиями. -/
private def «простоеИзмерение» (t : String) : Bool :=
  t ≠ "" && !t.toList.any (fun x => ['[', '"', '«'].contains x)

private def «поискПоДлинам» (s : «Исх») (f g : String) (ds : List String) : Bool := Id.run do
  let some (_, op, _) := «разборСравнения» g | return false
  if op = 2 || !«простоеИзмерение» g || !ds.all «простоеИзмерение» then return false
  if f = "" then return true
  let some (a, b) := s.«блокС» f | return false
  let guards := (s.«меж» a b).filter (fun i => (s.«строка» i).startsWith "требует ")
  return guards.length = ds.length && «простоеИзмерение» (s.«телоТекстом» a b)

/-- Ищем не более 256 наборов. Опровержение требует определённых значений
    всех аргументов, истинных допущений и вычисленного ложного результата.
    Исчерпание проб не даёт доказательства. -/
def «контрпример» (c : «Счёт») («свои» : List String) («чья» «цель» : String) : Option String := Id.run do
  let s := c.«исх»
  let G := «т» «цель»
  if (G.splitOn "\"").length > 1 then return none
  let (ns, ts, dop) :=
    if «чья» ≠ "" then
      let ps := (s.«подпись» «чья»).map (fun p => («голо» p.1, «обрезать» p.2))
      let tr := match s.«блокС» «чья» with
        | some (a, b) => s.«требованияФункции» a b
        | none => []
      (ps.map (·.1), ps.map (·.2), tr)
    else
      let kv := «свои».filter (·.startsWith "для всех «")
      (kv.map (fun l => «ёлочка» l 1), kv.map (fun l => «обрезать» («уголок» l 1)),
       («свои».filter (·.startsWith "таких что ")).map (fun l => «т» («уголок» l 1)))
  if «чья» ≠ "" && ns.isEmpty then return none
  if ns.length > 4 then return none
  let domains := ts.map «пробыТипа»
  if domains.any List.isEmpty then return none
  if !ts.all «пфНатуральное» && !«поискПоДлинам» s «чья» G dop then return none
  let total := domains.foldl (fun n xs => n * xs.length) 1
  if total > 256 then return none
  for k in [0:total] do
    let mut index := k
    let mut vals := #[]
    let mut e : «Среда» := {}
    let mut ok := true
    for (nm, xs) in ns.zip domains do
      let arg := xs.getD (index % xs.length) ""
      index := index / xs.length
      vals := vals.push arg
      let z := «значениеС» c arg
      if !z.«есть» then ok := false
      match e.«связать» nm z with
      | some e2 => e := e2
      | none => ok := false
    for d in dop do
      if ok then
        match ((«оценить» c e d 0).run' 0) with
        | .«приз» true => pure ()
        | _ => ok := false
    let mut rez : «Зн» := .«нет»
    if ok && «чья» ≠ "" then
      rez := ((«применить» c e «чья» vals.toList 0).run' 0)
      if !rez.«есть» then ok := false
    if ok then
      match ((«оценить» c { e with «рез» := rez } G 0).run' 0) with
      | .«приз» false =>
        return some (if ns.isEmpty then "любых значениях: имён нет" else ", ".intercalate ((ns.zip vals.toList).map (fun (a, v) => s!"{a} = {v}")))
      | _ => pure ()
  return none

private def lengthWitness (t g : String) (ds : List String := []) : Option String :=
  «контрпример» { «исх» := «исходник» "" } (s!"для всех «л» ⟨{t}⟩ строка 1" :: ds) "" g

#guard lengthWitness "список числа" "(длина л) не меньше 1" == some "л = пустой список"
#guard lengthWitness "список число" "(длина л) не больше 0" == some "л = [1]"
#guard lengthWitness "строка" "(длина л) не больше 0" == some "л = \"а\""
#guard lengthWitness "список числа" "(длина л) не меньше 1" ["таких что ⟨(длина л) больше 0⟩"] == none
#guard lengthWitness "список числа" "(длина л) не меньше 1" ["таких что ⟨неизвестно⟩"] == none
#guard lengthWitness "список «Ч»" "(длина л) не меньше 1" == none
#guard lengthWitness "список числа" "(длина л) не больше 2" == none
#guard lengthWitness "нат" "л меньше 3" == some "л = 3"

structure «ИтогКрюков» where
  «снял» : String := ""
  «беды» : List String := []
  «причины» : List String := []

/-- Число элементов вычисляем заново по исходнику. В оглавлении указано число строк. -/
def «Исх».«длинаТаблицы» (s : «Исх») (a b : Nat) : Option Nat := Id.run do
  let mut phase := 0
  let mut ready := false
  let mut n := 0
  for i in [a+1:b] do
    let l := s.«строка» i
    if l == "" then continue
    if phase == 0 && (l.startsWith "возвращает список " || l.startsWith "обеспечивает «") then continue
    if phase == 0 && l == "[" then phase := 1; continue
    if phase != 1 then return none
    if ready && l == "]" then phase := 2; continue
    let mut record := false
    let mut stop : Option Char := none
    let mut esc := false
    let cs := l.toList.toArray
    for j in [0:cs.size] do
      let c := cs[j]!
      if let some z := stop then
        if !esc && c == z then stop := none
        esc := !esc && c == '\\'
      else if record then
        if c == '"' || c == '\'' then stop := some c
        else if c == '«' then stop := some '»'
        else if c == ')' then record := false
        else if "([,]".toList.contains c then return none
      else if c == ' ' then continue
      else if ready && c == ',' then ready := false
      else if !ready && (c == '"' || (c == '(' && (l.drop j).toString.startsWith "(запись «")) then
        ready := true
        n := n + 1
        record := c == '('
        if !record then stop := some '"'
      else return none
    if record || stop.isSome then return none
  return if phase == 2 then some n else none

def «Исх».«тождествоПоТелу» (s : «Исх») («чья» «цель» «правило» : String) : Bool :=
  if «чья» = "" || «правило» ≠ "тождество после переписки допущением" then false else
  if s.«свёрткаПлюсОдин» «чья» (some «цель») then true else
  match s.«блокС» «чья» with
  | none => false
  | some (a, b) =>
    if «цель».contains "длина результат" && (s.«длинаТаблицы» a b).any (fun n =>
        n > 0 && «т» «цель» == «т» s!"(длина результат) равен {n}") then true else
    let body := s.«телоБезПуст» a b
    if body = "" || !«кавычкиЧисты» body || «естьСвязыватель» body then false else
    match «разрезРавенства» («т» («сРезультатом» «цель» body)) with
    | none => false
    | some (L, P) => «равенствоПравилами» { «исх» := s, «чья» := «чья» } L P [] [] 4

/-- Случай разбора по членству в строке (`случай_членства` сверщика на C): выбор снят известными
    условиями (иначе цель берётся целиком), итог — `да`, равенство одинаковых сторон или посчитанный
    признак. `some true` — сошлось, `some false` — случай ЛОЖЕН, `none` — не взялся. -/
def «случайЧленства» (c : «Счёт») (g : String) («усл» : List (String × Bool)) : Option Bool :=
  let t := match «пфВыбрать» g («усл».map (fun (u, v) => («т» u, v))) 0 with
    | .ok t => t
    | .error _ => «т» g
  let same := match «разрезРавенства» t with
    | some (l, p) => «т» l = «т» p
    | none => false
  if t = "да" || same then some true else
  match «значениеС» c t with
  | .«приз» b => some b
  | _ => none

/-- Разбор случаев по членству в строке (Р9, `членство_по_телу` сверщика на C): цель по телу несёт
    `"L" содержит т` (L — латинские буквы и цифры) и охрану `( длина т ) не равен 1` либо `равен 1`.
    Случаи: длина не 1; длина 1 и не член; т = "c" на каждый знак L. `.ok true` — сошлось,
    `.ok false` — не взялся, `.error` — беда: охраны нет либо случай ложен. -/
def «членствоПоТелу» (c : «Счёт») («чья» «цель» : String) : Except String Bool := do
  let s := c.«исх»
  let some (a, b) := s.«блокС» «чья» | return false
  let body := s.«телоРазбора» a b
  if body = "" || !«кавычкиЧисты» body then return false
  let g := «вместо» («поляРезультатаВыбором» («поляРезультата» («т» «цель») body) body) "результат" body
  if «естьСвязыватель» g then return false
  let some pre := (g.splitOn "\" содержит ").head? | return false
  if (g.splitOn "\" содержит ").length < 2 then return false
  let post := (g.drop (pre.length + "\" содержит ".length)).toString
  let lc := (pre.toList.reverse.takeWhile (· ≠ '"')).reverse
  if lc.isEmpty || lc.length = pre.length || !lc.all (fun ch => ch.isAlphanum) then return false
  let L := String.ofList lc
  let t := String.ofList (post.toList.takeWhile (fun ch => ch ≠ ' ' && ch ≠ ')'))
  if t = "" || t.toList.contains '"' || (t.splitOn "«").length > 1 then return false
  let «член» := s!"\"{L}\" содержит {t}"
  let neq := s!"( длина {t} ) не равен 1"
  let eq := s!"( длина {t} ) равен 1"
  let «нет1» := (g.splitOn neq).length > 1
  if !«нет1» && (g.splitOn eq).length < 2 then
    throw s!"правило «разбор случаев по членству в строке», а охраны длины {t} нет"
  let o := if «нет1» then neq else eq
  let «знаки» := lc.foldl (fun acc ch => if acc.contains ch then acc else acc ++ [ch]) []
  let rs := [«случайЧленства» c g [(o, «нет1»)], «случайЧленства» c g [(o, !«нет1»), («член», false)]] ++
    «знаки».map (fun ch =>
      let q := s!"\"{ch}\""
      «случайЧленства» c («заменитьСлово» g t q)
        [(s!"( длина {q} ) {if «нет1» then "не равен" else "равен"} 1", !«нет1»), (s!"\"{L}\" содержит {q}", true)])
  if rs.contains (some false) then throw s!"случай разбора по членству в строке «{L}» ЛОЖЕН"
  return rs.all (· = some true)

/-- Первый элемент доступен под проверкой непустоты. Вхождение следует
    как из добавления в начало, так и из добавления в конец списка. -/
def «Исх».«звеноПоТелу» (s : «Исх») (m : «Место») : Bool := Id.run do
  if m.«чья» = "" || m.«высказывание».isSome || !m.«свои».contains "вид postcondition" then return false
  if m.«свои».any (fun l => l.startsWith "ход " || l.startsWith "для всех ") then return false
  let [rule] := m.«свои».filter (·.startsWith "правило «") | return false
  let member := rule = "правило «вхождение по построению»"
  if !member && rule ≠ "правило «разбор цели по условию»" then return false
  let some (a, b) := s.«блокС» m.«чья» | return false
  let body := s.«телоБезПуст» a b
  let some (x, xs) := (if member then «добавлениеВ» body else «приписатьКуски» body) | return false
  if x = xs || x = "результат" || xs = "результат" then return false
  let args := s.«подпись» m.«чья»
  let [(_, t)] := args.filter (·.1 = x) | return false
  let [(_, ts)] := args.filter (·.1 = xs) | return false
  if t = "" || ts ≠ s!"список {t}" || ts ≠ s.«типВозврата» a b then return false
  let g := «т» m.«цель»
  if member then return «надвоеВ» g "содержит" == some ("результат", x)
  let some (guard, eq) := «надвоеВ» g "и притом" | return false
  return «надвоеВ» guard "не меньше" == some ("длина результат", "1") &&
    «надвоеВ» eq "равен" == some ("элемент 1 в результат", x)

def «крюкиПоТелу» (c : «Счёт») (m : «Место») : «ИтогКрюков» := Id.run do
  let s := c.«исх»
  let mut r : «ИтогКрюков» := {}
  if «ёлочка» ((m.«свои».find? (·.startsWith "правило «")).getD "") 1 = "разбор случаев по членству в строке" then
    return match «членствоПоТелу» c m.«чья» m.«цель» with
      | .ok true => { r with «снял» := "членство" }
      | .ok false => r
      | .error b => { r with «беды» := [s!"утверждение «{m.«имя»}»: {b}"] }
  if !m.«свои».any (fun l => l.startsWith "посылка " || l.startsWith "принцип ") then
    if s.«звеноПоТелу» m then return { r with «снял» := "звено_по_телу" }
    match «кванторПодСвязкойПроигран» c m with
    | (1, _) => return { r with «снял» := "разбор" }
    | (2, b) => return { r with «беды» := [b] }
    | _ => pure ()
  -- свободное утверждение со сравнениями: замыкание порядка по
  -- ограничению, иначе — поиск контрпримера; найденный — ложь записи
  if m.«чья» = "" && !m.«свои».any (·.startsWith "посылка ") && m.«свои».contains "вид statement" &&
     «порядокУтверждения» m.«свои» m.«чья» m.«цель» then return { r with «снял» := "порядок" }
  match «проигратьУзел» c m with
  | .«проигран» _ => return { r with «снял» := "узел" }
  | .«ложь» bs => r := { r with «беды» := bs }
  | .«не» p => r := { r with «причины» := [s!"утверждение «{m.«имя»}»: узел вердикта не проигран — {p}"] }
  | .«мимо» => pure ()
  match «сторожПереписки» c m.«свои» m.«чья» m.«цель» with
  | some (a, b) => r := { r with «беды» := r.«беды» ++ [s!"утверждение «{m.«имя»}»: обе стороны равенства замкнуты и посчитаны, и это РАЗНЫЕ значения — «{a}» против «{b}»"] }
  | none => pure ()
  if !m.«свои».any (·.startsWith "посылка ") && s.«цельЕстьОграничение» m.«высказывание» m.«имя» m.«чья» m.«цель» then
    return { r with «снял» := "цель_есть_ограничение" }
  if !m.«свои».any (fun l => l.startsWith "посылка " || l.startsWith "принцип ") &&
     s.«тождествоПоТелу» m.«чья» m.«цель» («ёлочка» ((m.«свои».find? (·.startsWith "правило «")).getD "") 1) then
    return { r with «снял» := "тождество_по_телу" }
  -- факты цели — только постусловию своей функции: у утверждения функции нет (как у сверщика на C)
  if «разборомЦели» c m.«свои» m.«чья» m.«цель» (if m.«высказывание».isSome then none else some m.«доказанные») then return { r with «снял» := "разбор" }
  if s.«разборомСлучаев» c m.«свои» m.«чья» m.«цель» then return { r with «снял» := "разбор_случаев" }
  if s.«постусловиеВетвями» m then return { r with «снял» := "разбор" }
  if m.«свои».any (·.startsWith "посылка ") then
    -- Если доказательство положительности не сошлось, вычисление на малых
    -- доводах может его опровергнуть. Принять узел по этой пробе нельзя.
    if r.«беды».isEmpty && m.«высказывание».isNone && m.«цель» = "результат больше 0" &&
       m.«свои».any (fun l => l.startsWith "принцип тип " && «слово» («после» l "носитель ") 1 = "segment") then
      if let some k := «контрпример» c m.«свои» m.«чья» m.«цель» then
        return { r with «беды» := [s!"утверждение «{m.«имя»}» ЛОЖНО: при {k} цель «{m.«цель»}» не держится"] }
    return r
  if s.«свёрткаНеДлиннее» m.«чья» m.«цель» then return { r with «снял» := "свёртка" }
  if s.«началоОтВызванной» m.«доказанные» m.«чья» m.«цель» then return { r with «снял» := "начало_от_вызванной" }
  if s.«цельОтВызванной» m.«доказанные» m.«чья» m.«цель» then return { r with «снял» := "цель_от_вызванной" }
  if s.«цельПостусловием» m.«высказывание» m.«имя» m.«чья» m.«цель» m.«доказанные» m.«объявленные» then return { r with «снял» := "цель_постусловием" }
  if s.«началоПоТелу» m.«чья» m.«цель» then return { r with «снял» := "начало_по_телу" }
  if «ужатьТ» («т» m.«цель») = "результат не меньше 0" && s.«прямаяПоПредположению» m.«чья» then return { r with «снял» := "прямая" }
  if s.«неотрицательноУтверждение» m.«высказывание» m.«цель» then return { r with «снял» := "неотр_утв" }
  -- не взял никто — поиск контрпримера; найденный — ложь записи
  if !m.«свои».any (fun l => l.startsWith "принцип " || l = "ход цель" || l = "вывод цель" || l.startsWith "свидетель ") then
    if let some k := «контрпример» c m.«свои» m.«чья» m.«цель» then
      return { r with «беды» := r.«беды» ++ [s!"утверждение «{m.«имя»}» записано доказанным, а оно ЛОЖНО: при {k} допущения верны, а цель «{«т» m.«цель»}» ложна"] }
  return r

end «Второй»
