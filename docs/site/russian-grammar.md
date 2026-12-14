# Russian grammar as a pregroup

This page shows how to parse a Russian sentence in flang. Every word has a
type, the types are multiplied, and the sentence is grammatical when the
product reduces to the single type `s`, "sentence". This is Lambek's pregroup
grammar.

The grammar is experimental. It is not part of an installed flang: the program
is in the directory `flang/ct/russian/` of the repository, and the commands
below are run from the root of its clone. The test sets are run through
`flang run-script`. How much the grammar reads on a large text is said in the
section ["What is checked and what is not"](#what-is-checked-and-what-is-not).

There are two entry points. `«Разобрать»` in `parse.flang` gives one verdict on
a simple sentence made of the words of its own dictionary. `«Разборы»` in
`sentence.flang` reads sentences of scientific prose — prepositional groups
anywhere, coordination, subordinate clauses, participial phrases, brackets and
numbers — and returns every parse, not one.

The answers are in Russian, like the data: `разборов 2` means two parses, `не
разобрано` means not parsed, `связи` are the links between words.

## Parse a sentence of an article

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"В статье раскрываются основные вопросы."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: в: r · n[предл ж ед 3]ˡ; статье: n[предл ж ед 3]; раскрываются: rʳ · s[мн 3] · n[им мн 3]ˡ; основные: a[им мн]; вопросы: a[им мн]ʳ · n[им мн 3]; связи: вопросы→основные определение, раскрываются→вопросы подлежащее, в→статье предлог, раскрываются→в обстоятельство"
```

("The article sets out the main questions.") The key `--trust` is required.
Termination of one parsing function, «Собрать куски», is not proved, and
without the key `flang run` does not start such a program. The first line says
just that: «на веру» means "without proof". The answer has three parts: the number of parses, the type of every word and the
links. A link reads "head→dependent role": `раскрываются→вопросы подлежащее`
is "sets out → questions, subject".

A sentence that reads several ways gets all its parses. Here the prepositional
group belongs either to the verb or to the noun:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Мама в доме читает книгу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 2: мама: n[им ж ед 3]; в: r · n[предл м ед 3]ˡ; доме: n[предл м ед 3]; читает: rʳ · n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, в→доме предлог, читает→в обстоятельство, читает→мама подлежащее || мама: n[им ж ед 3] · rˡ; в: r · n[предл м ед 3]ˡ; доме: n[предл м ед 3]; читает: n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, в→доме предлог, мама→в предложное определение, читает→мама подлежащее"
```

Parses are separated by `||`. The program returns all of them, ordered by
cost: the cheapest comes first. The cost is the sum of distances between
linked words. An object before the predicate, a subject after it, a
prepositional group attached to a noun, an apposition and a predicate without
a copula raise it. The order is a guess: the first parse is not necessarily
the right one.

A conclusion word gets a link of its own, so a step of reasoning is visible
without a dictionary:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Следовательно, система работает."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: следовательно: вывод; система: n[им ж ед 3]; работает: n[им ж ед 3]ʳ · s[ед 3]; связи: работает→система подлежащее, система→следовательно вывод"
```

## When there is no parse

The answer names the reason and the word where the parse stopped:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Мама читает книга."}'
на веру: доказанность не считалась — запуск по ключу --trust
"не разобрано: неверный падеж, слово «книга»"
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Автор рассматривает систему, который решает задачу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"не разобрано: нет согласования по роду, числу или лицу, слово «решает»"
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Мама читает куздру."}'
на веру: доказанность не считалась — запуск по ключу --trust
"не разобрано: неизвестное слово, слово «куздру»"
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Мама книгу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"не разобрано: нет сказуемого"
```

| Reason | Meaning |
| --- | --- |
| `неизвестное слово` | unknown word: it is neither in the closed lists nor in the dictionary |
| `нет сказуемого` | no predicate: no verb, no short form, no dash, no «это» |
| `нет согласования по роду, числу или лицу` | the sentence parses once agreement is not checked |
| `неверный падеж` | the sentence parses once cases are not checked |
| `неверный падеж и нет согласования` | it parses only without both checks |
| `слова не связываются в предложение` | the words are known but there is no whole parse |
| `превышен предел работы` | the parse was stopped: the sentence is too ambiguous |
| `предложение длиннее предела` | the sentence has more than 60 words |

The reasons about agreement and case are looked for only in sentences of up to
12 words. Without those checks almost any long sentence parses, so the reason
would say nothing.

The word named in the answer is the first one that no piece of a parse started
at the beginning of the sentence could reach. It is often the place of the
mistake, but not always.

## The answer for a program

`«Разборы»` returns the same answer as a value, not a string:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разборы»' --args '{"предложение":"Система не является проблемой."}'
на веру: доказанность не считалась — запуск по ключу --trust
{"вариант":"Предложение разобрано","разборы":[{"слова":["система","не","является","проблемой"],"леммы":["система","не","являться","проблема"],"части":["сущ","частица перед","глагол","сущ"],"типы":["n[им ж ед 3]","частица перед","n[им ж ед 3]ʳ · s[ед 3] · n[тв ж ед 3]ˡ","n[тв ж ед 3]"],"строй":[[{"вид":"n","падеж":"им","род":"ж","число":"ед","лицо":"3","сопряжение":0}],[],[{"вид":"n","падеж":"им","род":"ж","число":"ед","лицо":"3","сопряжение":1},{"вид":"s","падеж":"*","род":"*","число":"ед","лицо":"3","сопряжение":0},{"вид":"n","падеж":"тв","род":"ж","число":"ед","лицо":"3","сопряжение":-1}],[{"вид":"n","падеж":"тв","род":"ж","число":"ед","лицо":"3","сопряжение":0}]],"связи":[{"главное":3,"зависимое":4,"роль":"дополнение в творительном"},{"главное":3,"зависимое":1,"роль":"подлежащее"},{"главное":3,"зависимое":2,"роль":"частица перед"}]}],"сверх":{"цены":[3],"пометы":[["","","отрицание",""]],"вид":"предложение","полно":true},"всего":1,"работа":4}
```

| Field | What it holds |
| --- | --- |
| `разборы` | the list of parses; the fields of a parse are below |
| `всего` | how many parses the sentence really has |
| `работа` | how many pairs of pieces of the sentence were compared |
| `сверх` | per parse: `цены`, the cost the parses are ordered by, and `пометы`, the marks of the words — `отрицание` negation, `заглавное` capitalised, `имя` name, `сравнение` comparison; `вид` the kind — `предложение` sentence, `назывное` nominative sentence, `повеление` command or `придаточное` subordinate clause; `полно` — whether every parse tree is in the list |

A parse has six fields; the lists go word by word:

| Field of a parse | What it holds |
| --- | --- |
| `слова` | the words of the sentence in lower case |
| `леммы` | the dictionary form of every word |
| `части` | the part of speech; for a word that takes no part in the parse, its role |
| `типы` | the type of the word as a string, as in `«Разобрать подробно»` |
| `строй` | the same type as a list of simple types: kind, case, gender, number, person and adjoint (1 right, −1 left, 0 the letter itself) |
| `связи` | the head word, the dependent word and the role; words are named by number, counted from one |

`«Разборы»` returns at most eight parses. The field `всего` counts the ways to
build a parse, not the trees: the same set of links can be built in several
ways and enters the list once. So `всего` can be much larger than the number of
different trees. `«Разборы по словарю»` returns more: the number of parses is
its third argument. When there is no parse, the variant is `Предложение не
разобрано` with the fields `причина` (reason), `слово` (word), `место`
(position) and `работа`.

The field `полно` says whether every tree is in the list. It is `да` when no
place of the parse collected as many trees as it may keep — so none was
dropped. `«Все разборы по словарю»` (sentence, dictionary) makes two passes:
first it keeps 24 trees, and if the list is incomplete and there are at most
400 ways to build a parse, it parses again and keeps one tree more than there
are ways. There are never more different trees than ways, so after the second
pass the list is certainly complete. With more than 400 ways there is no second
pass: the list holds the 24 cheapest trees and `полно` is `нет`.

## A parse for building a logical form

Whoever builds a logical form from a parse is better served by a record per
word. `«Разборы для смысла»` gives it (sentence, dictionary, how many parses to
list):

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разборы для смысла по пробному словарю»' --args '{"предложение":"Система не является проблемой."}'
на веру: доказанность не считалась — запуск по ключу --trust
{"разборы":[{"слова":[{"слово":"система","лемма":"система","часть":"сущ","тип":[{"вид":"n","падеж":"им","род":"ж","число":"ед","лицо":"3","сопряжение":0}]},{"слово":"не","лемма":"не","часть":"не","тип":[]},{"слово":"является","лемма":"являться","часть":"связка","тип":[{"вид":"n","падеж":"им","род":"ж","число":"ед","лицо":"3","сопряжение":1},{"вид":"s","падеж":"*","род":"*","число":"ед","лицо":"3","сопряжение":0},{"вид":"n","падеж":"тв","род":"ж","число":"ед","лицо":"3","сопряжение":-1}]},{"слово":"проблемой","лемма":"проблема","часть":"сущ","тип":[{"вид":"n","падеж":"тв","род":"ж","число":"ед","лицо":"3","сопряжение":0}]}],"связи":[{"левое":3,"правое":4},{"левое":1,"правое":3}],"роли":["дополнение в творительном","подлежащее"],"стыки":[{"откуда":3,"гнездо":3,"куда":4,"паз":1},{"откуда":1,"гнездо":1,"куда":3,"паз":1}],"пометы":["","","отрицание",""],"приставные":[{"главное":3,"зависимое":2,"роль":"частица перед"}],"цена":3}],"всего":1,"причина":"","слово":"","вид":"предложение","полно":true}
```

| Field | What it holds |
| --- | --- |
| `слова` | for every word: the word, the lemma, the part of speech and the type as a list of simple types |
| `связи` | pairs of numbers of the words whose types cancelled: the left word and the right one |
| `роли` | the role of every link, in the same order |
| `стыки` | which simple type cancelled with which: `откуда` and `гнездо` are the left word and the number of the simple type inside its type, `куда` and `паз` are the right word and the number inside its type |
| `пометы` | per word: `отрицание` — «не» stands before the word, `заглавное` — a capitalised word that is not the first one, `имя` — the dictionary marks the word as a proper name |
| `приставные` | links of words without a type: particles, insertions, parenthetical words — head, dependent and role |
| `цена` | the cost of the parse; parses go from cheap to expensive |

The record itself also has the fields `вид` — `предложение`, `назывное`,
`повеление`, `придаточное`, or empty when there is no parse — and `полно`:
whether every parse tree is in the list.

## All readings or not all

The logical forms of a sentence are built by `«Прочитать»` from `meaning.flang`.
It takes the trees from `«Все разборы по словарю»` and turns each into a form:

```
$ flang run flang/ct/russian/meaning.flang --trust --function '«Прочитать»' --args '{"предложение":"Мама в доме читает книгу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"форм 3: читать(мама, книга) | все x: если мама(x), то читать(x, книга) | все x: если мама(x) и в_дом(x), то читать(x, книга)"
```

When there are more trees than are kept, the answer says so itself. Below is
the answer of the built program (how to build it is in "What it costs") to a
sentence with six prepositional groups, which has 550 ways to build a parse:

```
$ printf '%s\n' '{"fn":"Прочитать","args":[{"s":"Автор в статье рассматривает проблему формирования системы управления в статье о системе в разделе в доме."}]}' | build/meaning/flang_cli
{"ok":true,"value":{"s":"форм 3: рассматривать(автор, проблема) | все x: если автор(x), то рассматривать(x, проблема) | все x: если автор(x) и в_статья(x), то рассматривать(x, проблема); прочтения перечислены не все: деревьев разбора больше, чем учтено (24 самых дешёвых)"}}
```

The phrase after the semicolon reads "not all readings are listed: there are
more parse trees than were taken (the 24 cheapest)". In the `.claims` markup
such a form has the line `# прочтения перечислены не все: …` under it, the
record of forms has `полно` equal to `нет`, and the same phrase is in
`причины`.

The part of speech is refined here by lemma and by role: `квантор` quantifier
(«каждый», «все»), `модальное` modal («может», «можно», «необходимо»),
`связка` copula («является», «быть»), `бытийный` existence verb
(«существует»), `местоимение` pronoun, `числительное` numeral, `имя` name (a word marked `имя` or `заглавное`),
`родительный` a noun in the genitive attached to another noun, `сказ_прил` an
adjective inside the predicate. A word that takes no part in the parse has an
empty type; its part of speech is the word itself for «не», «то», «ни» and the
role for the others.

A pronoun gets the type of a noun phrase. What it refers to is not for the
grammar to decide. Nor does the grammar interpret a
singular subject: «иерархия затрудняет» is about one hierarchy and about any.

A unit of text without a predicate — a heading, a fragment, a table row — gets
the reason `нет сказуемого`. That is how such a unit is told from a sentence.

A subordinate clause left without its main clause is parsed with the kind
`придаточное`. This is how a sentence is read when it does not parse whole and
begins with a conjunction of cause — «так как», «т. к.», «поскольку», «потому
что», «ибо» — or with a relative word, which a preposition may precede:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Так как система работает."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1 (придаточное): так_как: союз причины; система: n[им ж ед 3]; работает: n[им ж ед 3]ʳ · s[ед 3]; связи: работает→система подлежащее, система→так_как союз причины"
```

The conjunction of cause takes no part in the parse: its role is `союз
причины`. A clause with «что», «если», «когда», «хотя» without a main clause is
not read: without the main clause one cannot see whether the author asserts it.

## How to read a type

| Written | Meaning |
| --- | --- |
| `n[им ж ед 3]` | noun phrase: nominative, feminine, singular, third person |
| `a[вин мн]` | modifier: an adjective or a participle |
| `s[ед 3]` | a predicate with everything that belongs to it |
| `r` | a preposition with its noun phrase |
| `d` | adverb |
| `i`, `g` | an infinitive and a gerund with their dependents |
| `c` | a subordinating conjunction with its clause |
| `&` | a coordinating conjunction with the word it joins |
| `q` | numeral |
| `aʳ` | waits for `a` on the left: `a · aʳ` cancels |
| `aˡ` | waits for `a` on the right: `aˡ · a` cancels |

The type of a word is its own letter and one adjoint for each dependent word:
those that wait for a dependent on the left stand to the left of the letter,
those that wait on the right stand to the right. In
`раскрываются: rʳ · s[мн 3] · n[им мн 3]ˡ` the verb waits for a prepositional
group on the left and for the subject on the right.

Words that take no part in the parse have a role instead of a type: `частица
перед` and `частица после` (a particle before or after a word), `вставка`
(brackets and references like [12]), `инициал` (an initial), `вводное` (a
parenthetical word), `вывод` (a conclusion word), `союз причины` (a conjunction
of cause before a clause that stands alone), `союз в начале` (a
conjunction that opens the sentence).

Link roles: `подлежащее` subject, `дополнение` object, `дополнение в
родительном`, `в дательном`, `в творительном` object in the genitive, dative,
instrumental, `именная часть` nominal part of the predicate, `инфинитив`,
`обстоятельство` adverbial, `определение` modifier, `обособленное определение`
detached modifier, `родительное` genitive attribute, `предложное определение`
prepositional attribute, `приложение` apposition, `количество` quantity,
`предлог` preposition, `союз` conjunction, `однородное` coordinated member,
`изъяснительное` complement clause, `придаточное` adverbial clause,
`придаточное определительное` relative clause, `деепричастный оборот` gerund
phrase, `подлежащее при связке` subject of a verbless predicate, `вводное`,
`вывод`, `пояснение` explanation after a colon, `сравнение` comparison,
`содержание` content of a complement clause, `косвенная речь` reported speech,
`источник` source.

Three roles serve whoever builds the meaning from a parse. `содержание` links
the conjunction «что» to the verb of its clause: everything under it is said
or thought, not asserted by the author. `косвенная речь` links a verb of
speech or thought («показал», «считает», «отмечает») to such a clause; whose
words they are is told by the subject of that verb. `источник` marks «как
показывает автор», «по мнению автора», «согласно данным»: whom the sentence
refers to.

## What is read

For every row of the table there are sentences that must parse and sentences
with a mistake that must not. They are all written in the table
`expected.tsv` of the probe set `russian-sentence`.

| Construction | Example |
| --- | --- |
| a prepositional group or an adverb anywhere | Автор в статье рассматривает проблему. |
| agreeing modifier | Автор рассматривает важную научную проблему. |
| chain of genitives | Автор рассматривает проблему формирования системы управления. |
| coordination with «и», «или», «а также», with commas | Автор рассматривает проблему, задачу и систему. |
| coordinated predicates | Автор рассматривает проблему и решает задачу. |
| clause with «что» | Автор считает, что система работает. |
| clause with «который» | Автор рассматривает систему, в которой работает узел. |
| clause with «если», «так как», «поскольку» | Если система работает, то автор решает задачу. |
| participial phrase | Автор рассматривает вопросы, связанные с эволюцией системы. |
| gerund phrase | Рассматривая проблему, автор решает задачу. |
| copula and dash | Система — это узел. Система является проблемой. |
| predicate without a copula | Дорога мокрая. Сократ не рыба. Если идет дождь, то дорога мокрая. |
| apposition with a name and between dashes | Сервис Архив имеет резервную копию. Одно из направлений — сети — переживает становление. |
| paired conjunction «как …, так и» | Автор рассматривает как систему, так и задачу. |
| «и» in the sense of "also" | В статье рассматриваются и задачи. |
| predicate with a measure | Расходы были равны 10 %. |
| short form and passive | Задача сложна. Задача была решена автором. |
| negation | Автор не решает задачи. |
| parenthetical and conclusion words | Автор, например, рассматривает проблему. Поэтому система работает. |
| brackets and references | Автор рассматривает систему (узел) и задачу. Автор рассматривает систему [12]. |
| numbers, units, numerals | Автор рассматривает три основных типа систем. Доля системы составляет 10 %. |
| infinitive with a verb and with «можно», «необходимо» | Эту задачу можно решать. |
| comparison | Автор рассматривает систему как узел. Система важнее задачи. |
| fixed phrases | Автор рассматривает систему в качестве узла. |
| explanation after a colon, in any case | Автор выделяет три задачи: систему, узел и сеть. Задача решена: система работает. |
| comparison with «чем», «более … чем» | Система работает лучше, чем узел. Система более сложна, чем узел. |
| reported speech and a source | Автор показывает, что система работает. По мнению автора, система работает. |
| nominative and elliptical sentences | Введение. Первый узел работает быстро, второй — медленно. |
| a subordinate clause without its main clause | Так как система работает. Которая решает задачу. |
| an adjective without a noun | Основные решают задачу. Автор рассматривает основные. |
| initials and a surname in any case | Автор помогает Д. Юму. Дж. Юм рассматривает проблему. |
| a label of one capital letter | Узел К решает задачу. |
| a quoted word after a noun | Автор рассматривает термин «система». |
| a quotation after a conjunction | Автор пишет, что «система решает задачу». |
| an infinitive after a dash or a colon | Задача — решить проблему. Задача: решить проблему. |
| a clarifying noun after a parenthetical word | Автор рассматривает системы, например сети. |
| «все» before a comparative | Система работает все лучше. |
| comparison at a noun | Автор рассматривает более важную задачу, чем система. |
| a collective subject | Множество систем решают задачу. |
| «один из» with an apposition | Одно из направлений — новые сети — переживает становление. |
| a clause after a predicate with an infinitive | Автор может решать задачу, так как система работает. |
| explanation by coordinated predicates | Задача решена: автор рассматривает систему, решает проблему. |
| a footnote number at the start of a line | 2 Автор рассматривает проблему. |
| apposition between commas, a repeated conjunction | Автор, брат мамы, читает книгу. Автор рассматривает и систему, и узел, и сеть. |
| a degree adverb at a predicate adjective | Статья очень новая. |
| a parenthetical word without commas as a short predicate | Становление системы вероятно. |
| «в основном», «в общем» before a noun without a comma | В основном доме спит кот. |
| «то есть» at the start of a sentence | То есть мама спала. |
| «и» after a particle before the predicate | Мама как раз и спала. |
| «можно будет» with an infinitive | Задачу можно будет решить. |
| an accusative of duration with an attribute | Мама эту неделю спала. |
| an adverbial at a comparative attribute, «несколько более» | Мама видит кошку, более мокрую вечером. Мама видит кошку, несколько более мокрую. |
| «один за другим», «один на другой» | Дети гуляют один за другим. |
| an infinitive at an active participle | Мама читает книгу, помогающую решить задачу. |
| an infinitive as the subject before a dash | Решить задачу — основная проблема. |
| a collective subject with «из» | Множество из них читают книгу. |
| a nominal sentence where a word coincides with a comparative form | Система основных целей. |
| an adverb from a short neuter adjective before a verb | Автор может единообразно решать задачи. |
| an abbreviation in capitals inside a sentence is also read as a name | Автор рассматривает узлы СПАЛ. |
| «такого рода», «своего рода» at a noun | Такого рода задачи решает автор. Автор решает задачи такого рода. |
| a number with a case ending: «1920-х», «90-е» | Автор читал книгу в 1920-х годах. |
| a comparative adverb with a genitive | Автор пишет лучше брата. |
| a plural attribute at a row of nouns | Автор читает новые книгу и статью. |
| «которые» at a row of nouns | Автор читает книгу и статью, которые рассматривают проблему. |
| a clause with «о чём», «чему» attached to the whole sentence | Автор решает задачу, о чем пишет мама. |
| the particle «и» before a copula | Автор и является проблемой. |
| a concession with «хотя и» | Автор решает задачу, хотя и читает книгу. |
| a clause after a predicate without a verb | Это проблема, хотя автор решает задачу. |
| a genitive at a word of quantity: «достаточно», «недостаточно» | Книг недостаточно. |
| a compound preposition before a comma is read as a preposition and a noun | Автор работает в области, которая является проблемой. |

The full inventory of construction kinds taken from a reference book of Russian
syntax — with the article, volume and page, examples and the grammar's answer —
is on the page
[«Какие конструкции русского предложения читает грамматика»](https://github.com/digitable-lol/flang/blob/dev/docs/russian-syntax-coverage.md)
(in Russian): 89 of 94 kinds are read.

## Where word features come from

The type of a word is derived from its part of speech and features. For the
open classes — nouns, adjectives, verbs, adverbs — the features come from a
dictionary:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Признаки слова»' --args '{"форма":"задачи"}'
на веру: доказанность не считалась — запуск по ключу --trust
[{"лемма":"задача","часть":"сущ","падеж":"род","род":"ж","число":"ед","лицо":"*","время":"*","прочее":"*"},{"лемма":"задача","часть":"сущ","падеж":"им","род":"ж","число":"мн","лицо":"*","время":"*","прочее":"*"},{"лемма":"задача","часть":"сущ","падеж":"вин","род":"ж","число":"мн","лицо":"*","время":"*","прочее":"*"}]
```

An unknown word gets an empty list. For now `«Признаки слова»` reads a small
sample dictionary, `sample-dictionary.flang`: it holds only the words of the
examples on this page and of the test sets. Your own dictionary goes to
`«Разборы по словарю»`: its second argument is a list of strings of the form
`form=lemma,part,case,gender,number,person,tense,marks`.

```flang fragment
«Разборы по словарю» от "Мама спит." и ["мама=мама,сущ,им,ж,ед", "спит=спать,глагол,*,*,ед,3,наст"] и 8
```

| Field | Values |
| --- | --- |
| part | `сущ` noun, `мест` pronoun, `прил` adjective, `прич` participle, `кр_прил` and `кр_прич` short forms, `глагол` verb, `инф` infinitive, `деепр` gerund, `нареч` adverb, `комп` comparative, `числ` numeral, `предик` predicative |
| case | `им`, `род`, `дат`, `вин`, `тв`, `предл` |
| gender, number, person | `м`, `ж`, `с`; `ед`, `мн`; `1`, `2`, `3` |
| tense | `наст`, `прош`, `буд` |
| marks | separated by spaces: `перех` transitive, `страд` passive, `возвр` reflexive, `неизм` indeclinable, `местоим` pronominal adjective, `сокр` abbreviation |

An asterisk or a missing tail means "not set". A form with several readings has
several strings.

A dictionary can also be given as a table: one line per reading, ten fields
separated by spaces — form, lemma, part of speech as a full word, case,
gender, number, person, tense, marks separated by commas, source. It is read
by `«Разборы по таблице признаков»` and `«Разобрать по таблице признаков»`:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать по таблице признаков»' --args '{"предложение":"Мама спит.","таблица":"мама мама существительное им ж ед * * одуш словарь\nспит спать глагол * * ед 3 наст несов,неперех словарь"}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: мама: n[им ж ед 3]; спит: n[им ж ед 3]ʳ · s[ед 3]; связи: спит→мама подлежащее"
```

The closed classes — prepositions with their cases, conjunctions, particles,
parenthetical words, conclusion words, fixed phrases — are written in
`lexicon.flang` and are not taken from the dictionary. A number, a word in
Latin letters and a text in quotation marks count as a name in any case. So
does an unknown capitalised word that is not the first word of the sentence.

Four more cases are decided by the sentence, not by the dictionary:

- A capitalised word after an initial is a surname: besides its dictionary
  readings it is read as a name in any case.
- One capital letter that is not the first word is a label: «узел К» is read
  both as a name and as the preposition «к».
- One word in quotation marks stays a word with its case, and the noun before
  it takes it as an apposition: «термин «система»». A quoted word that is
  neither a noun nor an adjective is read as a name: «слово «читает»».
- An adjective or a participle is read as a noun when no word that agrees with
  it follows. When a word that agrees with it follows («основные вопросы»),
  there is no such reading. A lone adjective after a copula («является
  важной») is not taken for a noun.

The dictionary knows «Юму» only as the accusative of the town Юма, and the
sentence with a surname after an initial parses:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Автор помогает Д. Юму."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: автор: n[им м ед 3]; помогает: n[им м ед 3]ʳ · s[ед 3] · n[3]ˡ; д.: инициал; юму: n[3]; связи: помогает→юму дополнение в дательном, помогает→автор подлежащее, юму→д. инициал"
```

An adjective without a noun is the subject:

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Основные решают задачу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: основные: n[им мн 3]; решают: n[им мн 3]ʳ · s[мн 3] · n[вин ж ед 3]ˡ; задачу: n[вин ж ед 3]; связи: решают→задачу дополнение, решают→основные подлежащее"
```

## How a text is cut into sentences

A text is cut into sentences by `«Предложения текста»` from
`meaning-text.flang`. A full stop does not end a sentence after an initial,
including two initials written without a space and «Дж.», after an abbreviation
from the list («рис.», «табл.», «г.», «т. е.», «т.е.») and before a word that
starts with a small letter. After «и т. д.», «и т. п.», «и др.», «и пр.» the
sentence ends if the next word starts with a capital letter:

```
$ flang run flang/ct/russian/meaning-text.flang --trust --function '«Предложения текста»' --args '{"текст":"По мнению Б.И. Куракина, партии различны, т.е. не равны. Автор изучает узлы, сети и т. д. Например, систему."}'
на веру: доказанность не считалась — запуск по ключу --trust
["По мнению Б.И. Куракина, партии различны, т.е. не равны","Автор изучает узлы, сети и т. д","Например, систему"]
```

A full stop after one capital letter is always taken for the stop of an
initial. So «…время Т. Координатор отслеживает…» stays one sentence. After
«г.» and «в.» the sentence does not end either, even when a new one follows.

## What it costs

`flang run` checks the program itself before it runs, so one sentence takes
about twenty seconds and a long one takes minutes. For a whole article, build the
program into an executable:

```
$ flang emit flang/ct/russian/sentence.flang --target c --out build/russian --cli --max-steps 1000000000000
$ make -C build/russian
$ printf '%s\n' '{"fn":"Разобрать подробно","args":[{"s":"Мама читает книгу."}]}' | build/russian/flang_cli
{"ok":true,"value":{"s":"разборов 1: мама: n[им ж ед 3]; читает: n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, читает→мама подлежащее"}}
```

The key `--max-steps` raises the step limit of the built program: without it
the limit is one million, and a long sentence is refused with
`FLANG_RECURSION_LIMIT`. The built program reads requests one per line.
`meaning.flang` with the function `«Прочитать»` is built the same way.

On twelve scientific articles the built program answered twice for each of the
1687 units of text: with a parse of 24 trees and with the forms after the second
pass. Both answers together took 0.03 seconds at the median and at most 5.9
seconds, counting the start of the process; a whole article took 8 to 37
seconds. Before the second pass and the rules of this section the same articles
took 6 to 46 seconds: the second pass added no time, because trees that have no
room in the list are no longer built.

Under `flang run` the second pass is expensive. The sentence «Автор
рассматривает проблему формирования системы управления в статье о системе в
разделе.», with 75 ways to build a parse, takes `«Прочитать»` 1 minute 19
seconds and 5.1 GiB of memory. For a text, build the program.

For a page in a browser the same program is built into JavaScript:

```
$ flang emit flang/ct/russian/sentence.flang --target js --out build/russian-js
```

No changes are needed for that: the parsing functions read nothing and write
nothing. The time of the JavaScript version has not been measured since the
rules of this section.

A parse does not hang. It counts how many pairs of pieces of the sentence it
has compared and stops at 80,000 pairs with the reason `превышен предел работы`.
On the judgments of twenty-two articles 30 out of 3418 hit the limit.

## What is checked and what is not

- **Proved** for all inputs: adjoints and multiplication of types keep the
  length they should, and one contraction never makes a type longer. See
  `flang check flang/ct/russian/pregroup.flang --proof`: 9 of 9 proved. The
  independent check repeated 2 of them; the other 7 are checked by the kernel
  alone.
- **Tested only:** the pregroup laws — associativity of multiplication,
  `(aˡ)ʳ = a`, `aˡ · a → 1` — in `flang/ct/russian/category.flang`. The
  `--proof` report on that file: 10 postconditions and laws, 1 proved, 9
  tested only; exit code 3.
- **Checked by a test set** of simple sentences: 75 sentences, 39 grammatical
  and 36 not. Run: `flang run-script russian-grammar:probe`.
- **Checked by a test set** of scientific prose: 337 sentences on 170 kinds of
  constructions, 228 must parse and 109 must not. Run:
  `flang run-script russian-sentence:probe`.
- **Measured on a large text** before the rules of this section: 44,687
  sentences of a linguistic reference dictionary, with word features from the
  full dictionary. 33.0 % of the definition sentences and 24.7 % of the other
  sentences parsed. The dictionary knows 96.1 % of the running words. This
  measurement has not been repeated since.
- **Measured on twelve scientific articles**, 1687 units of text: a line of an
  article is cut into sentences by `«Предложения текста»`; word features come
  from the OpenCorpora dictionary. The texts come from recognised printed
  pages, and 48 words torn by line breaks were repaired by hand in the copies
  of the texts beforehand. A word the dictionary does not know is read by its
  ending. 772 units with a predicate are parsed whole; before the rules of
  this section and without reading by ending it was 656 on the same texts.
  Another 671 are headings and captions parsed as nominative sentences, and 3
  are subordinate clauses without a main clause. 241 are not parsed: in 106
  the words do not link, 77 have no predicate (table rows, reference lists,
  cut lines), 36 have a wrong case, 11 hit the work limit, 6 have no words, 3
  are longer than 60 words, 2 have no agreement.
  The dictionary in this measurement was supplied by a separate measuring
  program: for every article a list of dictionary lines for its words was made
  beforehand. The `argue:article` command does not attach the OpenCorpora
  dictionary by itself: it takes lines only from the file named in the
  `FLANG_ARGUE_WORDS` variable, and without it reads almost every word by its
  ending and parses noticeably less.
- **Measured on the judgments of twenty-two articles**, 3418 judgments: the
  twelve earlier articles and ten articles typeset in LaTeX. The judgments come
  from the command `argue:article --no-markup` with its own dictionary. 2740
  judgments (80.2 %) parse whole; before the rules on an adverb from a short
  adjective, abbreviations, «такого рода» and the ones after them in the table
  above it was 2687 (78.6 %). 678 do not parse: in 466 the words do not link,
  69 have no predicate, 53 have a wrong case, 30 hit the work limit, 20 are
  longer than 60 words, 19 have no words, 18 have no agreement, 3 have an
  unknown word. Of the 53 judgments parsed for the first time the first form is
  right in 25, right but empty in 6 («видно», «заключить»), wrong in 18, and 4
  have no form; checked by reading, one reader.
- **The list of trees is not always complete.** Of the 772 parsed sentences
  with a predicate 573 have the complete list of trees. The other 199 have more
  than 400 ways to build a parse, their forms are built from the 24 cheapest
  trees, and the answer says so. Before the change the list stopped at 24 trees
  for 271 sentences of 656, and the answer was silent about it.
- **The order of parses is a guess.** On 30 sentences labelled by hand the
  first parse was right in 19. This was measured before the rules of this
  section and has not been repeated since.
- **Checked by nothing:** that the reason given is the one a person would
  give.

The texts of the articles and of the reference dictionary are not in the
repository. Neither measurement on them can be repeated with a command from
the repository.

What the grammar does not read yet:

- questions with a question word («Почему система работает?»);
- an infinitive sentence («Решить задачу.») and a part of a sentence cut off by
  a full stop («И задачу.»);
- an adjective or a participle in place of a noun when a word that agrees with
  it follows: «основополагающей составляющей дискуссии является…» is read only
  as modifiers of «дискуссии»;
- a quotation of several words that is itself a part of the sentence: «Англия
  «уже обладала стабильной структурой»»; such a quotation is read only as a
  name or, after a conjunction, as a whole clause;
- a dative with a verb that is not in the list, when the form also reads as a
  genitive, a nominative or an accusative;
- a dative or an instrumental with a noun («соответствие направлению»,
  «удовлетворённость положением»), except an instrumental with a noun in
  «-ние»;
- an omitted repeated word («имеет и объективную основу, и субъективную»), «да
  и», «если да»;
- a clause with «какой», «чей» and an indirect question after a preposition («о
  том, в каком случае…»);
- a postposition («два десятилетия спустя») and an accusative of duration
  without an attribute («спала неделю»);
- an attribute of the subject after the verb («живут одни») and «что» that
  refers to the whole clause («…, что опережало показатели»);
- an infinitive at a passive participle and at an adjective;
- formulas, table rows, reference lists.

The letter ё is read as е: words are looked up in the dictionary spelt with «е».

## The simple verdict: «Разобрать»

`«Разобрать»` in `parse.flang` knows the 141 word forms of its dictionary and
gives one verdict:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"Мама читает книгу."}'
доказано: утверждений 15
"грамматично: мама: n[им ж ед 3]; читает: n[им ед 3]ʳ · s · n[вин]ˡ; книгу: n[вин ж ед 3]; связи: мама—читает, читает—книгу"
```

("Mum reads a book.") `грамматично` means grammatical, `не грамматично` means
not. Word order is free, as in Russian:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"книгу мама читает"}'
доказано: утверждений 15
"грамматично: книгу: n[вин ж ед 3]; мама: n[им ж ед 3]; читает: n[им ед 3]ʳ · n[вин]ʳ · s; связи: мама—читает, книгу—читает"
```

An ungrammatical sentence gets a reason:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама читает книга"}'
доказано: утверждений 15
"не грамматично: неверный падеж"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама читают книгу"}'
доказано: утверждений 15
"не грамматично: нет согласования по роду, числу или лицу"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама книгу"}'
доказано: утверждений 15
"не грамматично: нет сказуемого"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама шьёт"}'
доказано: утверждений 15
"не грамматично: неизвестное слово «шьёт»"
```

The reasons are: wrong case; no agreement in gender, number or person; no
predicate; unknown word. A fifth one, `типы слов не сводятся к s`, means the
types do not reduce to `s` for any other reason. This entry point does not take
an adverbial in the middle of a sentence, and `«Разборы»` does:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама в доме читает"}'
доказано: утверждений 15
"не грамматично: типы слов не сводятся к s"
```

In this entry point a verb is written as what it waits for, and the program
builds the types for every word order itself:

```flang fragment
«Переходный» от "читает" и («Подлежащее настоящего» от "ед" и "3") и "вин"
```

`«Типы слова»` shows the types a word got:

```
$ flang run flang/ct/russian/parse.flang --function '«Типы слова»' --args '{"слово":"читает"}'
доказано: утверждений 15
"s · n[им ед 3]ˡ; n[им ед 3]ʳ · s; s · n[вин]ˡ · n[им ед 3]ˡ; n[им ед 3]ʳ · s · n[вин]ˡ; n[вин]ʳ · n[им ед 3]ʳ · s; s · n[им ед 3]ˡ · n[вин]ˡ; n[вин]ʳ · s · n[им ед 3]ˡ; n[им ед 3]ʳ · n[вин]ʳ · s"
```

## Where next

- [Parsing an utterance against a concept graph](russian-syntax.html) — the same
  dictionary checks agreement between word forms in an analysis of a sentence.
- [The category surface](categories.html) — what the compiler does with a
  declared category and monoid.
- [What is proved and what is not](what-is-proved.html) — the same boundary
  across the whole language.
