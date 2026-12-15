# Pregroup grammar for Russian

The parser assigns types to words and combines them in sentence order.
If the product of those types reduces to `s`, the grammar accepts the
sentence. This is Lambek’s pregroup grammar. Acceptance depends on the
lexicon and the rules implemented in the parser.

Run the commands below from the root of a flang checkout. These experimental
modules live in `flang/ct/russian/` and are separate from the installed
compiler. Choose an entry point according to the result you need.

| Function | Module | Result |
| --- | --- | --- |
| `«Разобрать»` | `parse.flang` | A single decision for a simple sentence from a small lexicon. |
| `«Разборы»` | `sentence.flang` | Alternative parses of a sentence, including prepositional phrases, coordination and subordinate clauses. |
| `«Разобрать подробно»` | `sentence.flang` | A readable description of the parses, word types and dependencies. |

The examples use Russian output. `разборов 2` means two parses,
`не разобрано` means no parse was found, and `связи` lists the
dependencies. For coverage and limitations, see
[What is checked and what is not](#what-is-checked-and-what-is-not).
For English input, use the [English parser](#english-words-and-sentences).

## Parse a sentence of an article

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"В статье раскрываются основные вопросы."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 1: в: r · n[предл ж ед 3]ˡ; статье: n[предл ж ед 3]; раскрываются: rʳ · s[мн 3] · n[им мн 3]ˡ; основные: a[им мн]; вопросы: a[им мн]ʳ · n[им мн 3]; связи: вопросы→основные определение, раскрываются→вопросы подлежащее, в→статье предлог, раскрываются→в обстоятельство"
```

The example means “The article discusses the main questions.” The
`--trust` option permits execution even though termination of the
parsing function `«Собрать куски»` has not been proved. The first
line reports that the command skipped proof checking.

The result gives the number of parses, types of the words and links
between them. Read a link as `head→dependent role`. For example,
`раскрываются→вопросы подлежащее` marks `вопросы` (questions) as
the subject of `раскрываются` (are discussed).

In the following sentence, the prepositional phrase can attach to
the verb or to the noun.

```
$ flang run flang/ct/russian/sentence.flang --trust --function '«Разобрать подробно»' --args '{"предложение":"Мама в доме читает книгу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"разборов 2: мама: n[им ж ед 3]; в: r · n[предл м ед 3]ˡ; доме: n[предл м ед 3]; читает: rʳ · n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, в→доме предлог, читает→в обстоятельство, читает→мама подлежащее || мама: n[им ж ед 3] · rˡ; в: r · n[предл м ед 3]ˡ; доме: n[предл м ед 3]; читает: n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, в→доме предлог, мама→в предложное определение, читает→мама подлежащее"
```

The separator `||` divides the alternatives. The parser ranks them by
increasing cost, starting with the sum of distances between linked
words. It adds penalties for an object before the predicate, a subject
after it, a prepositional phrase modifying a noun, an apposition or a
predicate without a copula. The lowest cost need not correspond to the
intended meaning.

The parser gives conclusion markers such as `следовательно` (therefore)
a distinct link.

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

The parser tries to isolate agreement and case errors only for sentences
of up to twelve words. Relaxing those constraints on a longer sentence
would yield too many possible parses for a useful diagnosis.

The reported word is the first point that no partial parse starting at
the beginning of the sentence can reach. The underlying error may occur
earlier.

## Structured output

`«Разборы»` returns a value with fields that a program can inspect.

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

## Incomplete lists of readings

The logical forms of a sentence are built by `«Прочитать»` from `meaning.flang`.
It takes the trees from `«Все разборы по словарю»` and turns each into a form:

```
$ flang run flang/ct/russian/meaning.flang --trust --function '«Прочитать»' --args '{"предложение":"Мама в доме читает книгу."}'
на веру: доказанность не считалась — запуск по ключу --trust
"форм 3: читать(мама, книга) | все x: если мама(x), то читать(x, книга) | все x: если мама(x) и в_дом(x), то читать(x, книга)"
```

If the parser discards trees, the output indicates that the list of
readings is incomplete. The following sentence has six prepositional
phrases and 550 possible parses. Build the executable for `meaning.flang`
as described in [Running the parser on an article](#running-the-parser-on-an-article).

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

## Running the parser on an article

`flang run` checks the program on every invocation. In one benchmark,
processing a sentence this way took about twenty seconds, and a long
sentence could take minutes. For multiple sentences, compile the
parser once and send it a JSON request per line.

```
$ flang emit flang/ct/russian/sentence.flang --target c --out build/russian --cli --max-steps 1000000000000
$ make -C build/russian
$ printf '%s\n' '{"fn":"Разобрать подробно","args":[{"s":"Мама читает книгу."}]}' | build/russian/flang_cli
{"ok":true,"value":{"s":"разборов 1: мама: n[им ж ед 3]; читает: n[им ж ед 3]ʳ · s[ед 3] · n[вин ж ед 3]ˡ; книгу: n[вин ж ед 3]; связи: читает→книгу дополнение, читает→мама подлежащее"}}
```

The option `--max-steps` sets the execution limit in the generated
program. A long sentence can exceed the default limit and trigger
`FLANG_RECURSION_LIMIT`. For logical forms, build a second executable
that exposes `«Прочитать»`.

```bash
flang emit flang/ct/russian/meaning.flang --target c --out build/meaning --cli --max-steps 1000000000000
make -C build/meaning
```

A benchmark on twelve scientific articles processed 1,687 text units.
For each unit, it obtained a parse with up to 24 trees and the logical
forms after a second pass. The two operations together took a median
of 0.03 seconds and a maximum of 5.9 seconds, including process startup.
An entire article took 8 to 37 seconds. An earlier implementation took
6 to 46 seconds on the same articles.

For comparison, under `flang run`, `«Прочитать»` took 79 seconds and
5.1 GiB of memory to process a sentence with 75 possible parses,
«Автор рассматривает проблему формирования системы управления в статье
о системе в разделе.»

For a browser, compile the parser to JavaScript.

```
$ flang emit flang/ct/russian/sentence.flang --target js --out build/russian-js
```

The parsing functions perform no I/O. There is no recent timing
measurement for the JavaScript version.

The parser stops after comparing 80,000 pairs of sentence fragments
and reports `превышен предел работы`. In a sample of 3,418 statements
from twenty-two articles, 30 reached this limit.

## What is checked and what is not

To distinguish proofs from tests, compare two reports from the
repository root.

```bash
bootstrap/flang check flang/ct/pregroup.flang --proof
bootstrap/flang check flang/ct/russian/category.flang --proof --explain
```

The first command exits with code 0. The kernel proves ten
postconditions. For example, taking an adjoint preserves length,
multiplication adds lengths and a contraction cannot increase length.
The independent checker replays three of the ten proofs.

The second command exits with code 3. Read the report in three parts.

- The seven explicit postconditions are checked only on examples.
  These include `(aˡ)ʳ = a` and `aˡ · a → 1`.
- The category and monoid declarations each pass finite tests. The
  report counts 448 triples of arrows for the category and 64 triples
  of elements for the monoid.
- The kernel also treats the monoid laws as claims over all values.
  It proves the **right identity** law for type multiplication. The
  left identity and associativity laws remain unproved. This accounts
  for the one proof in the final summary.

See the [category theory library](https://github.com/digitable-lol/flang/blob/dev/docs/ct/categories.md)
for the definitions and other examples.

The language tests use sentences with expected results.

| Command | Test cases |
| --- | --- |
| `flang run-script russian-grammar:probe` | 75 simple sentences, 39 expected to pass and 36 to fail. |
| `flang run-script russian-sentence:probe` | 337 sentences from scientific prose covering 170 constructions. The parser should accept 228 and reject 109. |

### Coverage and ambiguity

The source articles and dictionary used for the following measurements
are outside the repository. The test commands above cannot reproduce
these figures. They describe coverage of particular samples, not the
accuracy of the parser on new input.

| Sample | Result |
| --- | --- |
| 44,687 sentences from a linguistic reference dictionary | An earlier grammar parsed 33.0% of definitions and 24.7% of other sentences. The lexicon covered 96.1% of words. |
| 1,687 units from twelve scientific articles | The parser recognised 772 complete sentences with a predicate, 671 headings and captions as nominative sentences, and three subordinate clauses without a main clause. It could not parse 241 units. |
| 3,418 statements from twenty-two articles | The parser recognised 2,740 whole statements (80.2%). The earlier grammar recognised 2,687 (78.6%). |

The twelve articles came from OCR. The benchmark corrected 48 words
split across lines, used `«Предложения текста»` for sentence boundaries
and prepared OpenCorpora entries for each article. An earlier version
without inference from word endings recognised 656 complete sentences
with a predicate.

For the third sample, `argue:article --no-markup` processed the same
twelve articles and ten LaTeX articles. `argue:article` searches
`docs/site/out/playground/dictionary` for OpenCorpora by default. Use
`--dictionary` to select a directory. If `FLANG_ARGUE_WORDS` is set,
the command reads entries directly from that file. See
[The dictionary](argue.html#the-dictionary).

| Reason no parse was found | Twelve articles | Twenty-two articles |
| --- | ---: | ---: |
| No valid links between words | 106 | 466 |
| Missing predicate | 77 | 69 |
| Case mismatch | 36 | 53 |
| Work limit | 11 | 30 |
| More than 60 words | 3 | 20 |
| No words | 6 | 19 |
| Agreement failure | 2 | 18 |
| Unknown word | 0 | 3 |
| **Total** | **241** | **678** |

A successful parse does not establish that the logical form matches
the author’s meaning. One reviewer assessed the 53 statements newly
parsed in the third sample. In 25 cases the first form was correct,
in 6 it was correct but uninformative, in 18 it was incorrect and
in 4 no form was available.

Of the 772 sentences with a predicate, 573 had complete lists of trees.
The other 199 allowed more than 400 parses each. For these sentences
the parser used the 24 lowest-cost trees and reported that it had
omitted alternatives. An earlier version stopped at 24 without a
warning for 271 of the 656 recognised sentences.

In a separate earlier evaluation, the highest-ranked parse matched
the manual annotation in 19 of 30 sentences. That evaluation has not
been repeated. The diagnostic reasons for failed parses have not been
compared with human explanations.

### Unsupported constructions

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
доказано: утверждений 16
"грамматично: мама: n[им ж ед 3]; читает: n[им ед 3]ʳ · s · n[вин]ˡ; книгу: n[вин ж ед 3]; связи: мама—читает, читает—книгу"
```

("Mum reads a book.") `грамматично` means grammatical, `не грамматично` means
ungrammatical. The grammar also accepts an object before the subject.

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"книгу мама читает"}'
доказано: утверждений 16
"грамматично: книгу: n[вин ж ед 3]; мама: n[им ж ед 3]; читает: n[им ед 3]ʳ · n[вин]ʳ · s; связи: мама—читает, книгу—читает"
```

An ungrammatical sentence gets a reason:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама читает книга"}'
доказано: утверждений 16
"не грамматично: неверный падеж"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама читают книгу"}'
доказано: утверждений 16
"не грамматично: нет согласования по роду, числу или лицу"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама книгу"}'
доказано: утверждений 16
"не грамматично: нет сказуемого"
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама шьёт"}'
доказано: утверждений 16
"не грамматично: неизвестное слово «шьёт»"
```

The reasons are: wrong case; no agreement in gender, number or person; no
predicate; unknown word. A fifth one, `типы слов не сводятся к s`, means the
types do not reduce to `s` for any other reason. This entry point does not take
an adverbial in the middle of a sentence, and `«Разборы»` does:

```
$ flang run flang/ct/russian/parse.flang --function «Разобрать» --args '{"предложение":"мама в доме читает"}'
доказано: утверждений 16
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
доказано: утверждений 16
"s · n[им ед 3]ˡ; n[им ед 3]ʳ · s; s · n[вин]ˡ · n[им ед 3]ˡ; n[им ед 3]ʳ · s · n[вин]ˡ; n[вин]ʳ · n[им ед 3]ʳ · s; s · n[им ед 3]ˡ · n[вин]ˡ; n[вин]ʳ · s · n[им ед 3]ˡ; n[им ед 3]ʳ · n[вин]ʳ · s"
```

## English words and sentences

The English parser in `flang/ct/english/` uses the same pregroup
operations as the Russian parser. Each language supplies its own
morphology and lexical types. Run these commands from the repository root.

```bash
bootstrap/flang run flang/ct/english/morphology.flang --function Analyze --args '{"word":"went"}'
bootstrap/flang run flang/ct/english/parse.flang --function Parse --args '{"sentence":"The dog sleeps."}'
bootstrap/flang run flang/ct/english/parse.flang --function Parse --args '{"sentence":"The dogs sleeps."}'
```

- `Analyze` identifies `went` as an irregular past-tense form of `go`.
  A word may have several analyses. The last field gives the source of
  each reading, such as `irregular`, `rule` or `guess`.
- `Parse` accepts `The dog sleeps.` and returns a type for each word
  and links between words. The subject and verb agree in number.
- For `The dogs sleeps.` the result is
  `not grammatical: words do not agree in number or person`. The
  flang program itself runs successfully and returns this diagnostic.

The lexicon covers common nouns, verbs, adjectives and function words.
The analyser can infer a class from a suffix and marks the result
`guessed by form`. Unknown words can prevent a parse. The parser
does not cover arbitrary technical notation, comma-separated lists
or reduced relative clauses such as `the method used here`.

After each word the search retains at most 24 candidate states. If it
discarded alternatives and found no parse, it returns `not judged`.
That result leaves grammaticality open.

To check whether a conclusion follows from its premises, use
[English arguments](argue.html#english-arguments).

## Where next

- [Parsing an utterance against a concept graph](russian-syntax.html) — the same
  dictionary checks agreement between word forms in an analysis of a sentence.
- [Categories and monoids](categories.html) — what the compiler does with a
  declared category and monoid.
- [What is proved and what is not](what-is-proved.html) — the same boundary
  across the whole language.
