# Checking reasoning in a text

`flang run-script argue:article` extracts the text of a Russian article
from LaTeX or Markdown. Its report links conclusions to premises and
shows which inferences the proof kernel accepted, rejected or could
not check. A valid inference says nothing about the truth of its
premises.

The command is experimental and requires a repository checkout. Run it
from the repository root. Choose a method for identifying claims and
the connections between them.

- Supply a markup file written by a person or a model. flang verifies
  quotations against the source before submitting each step to the
  proof kernel.
- Configure a command to produce the markup. flang invokes it on the
  extracted text.
- Use `--no-markup` to let the Russian grammar identify candidate claims
  and inferences. This mode can miss connections or suggest spurious
  ones.

If `article.claims` is next to `article.tex`, use the following command.

```bash
flang run-script argue:article -- article.tex
```

The report and markup use Russian. The [English argument analyser](#english-arguments)
accepts plain text through a separate command. See also
[What is checked about the tool itself](#what-is-checked-about-the-tool-itself).

## What is in the report

| Section | What it holds |
| --- | --- |
| Коротко (in short) | the main conclusion, how many steps lead to it and how many of them do not follow, the main assumption |
| Сводка (summary) | the counts of sentences, judgments, steps and kernel verdicts |
| Карта рассуждения (the map) | every step "premises → conclusion" as a list and as a diagram; conclusions with a failing step under them are marked |
| Провалы рассуждения (failures) | contradictions, vicious circles, shifted terms, conclusions without premises, steps that do not follow |
| Допущения автора (assumptions) | what a conclusion needs but the text does not say, and what is said without being derived; each with the conclusions that rest on it. Steps marked «допущение» go here too |
| Не доказательство (not a proof) | steps the markup itself calls less than a strict inference: a generalisation, a correlation, an appeal to authority, a step from significance, a step from a sample, a plausible step |
| Ядро не решило (not decided) | the steps the kernel did not check, each with its reason |
| Все шаги (all steps) | the table of steps with the kernel's verdict |
| Шаги при разных прочтениях (steps under different readings) | with `--projections`: the same steps judged by the forms of the grammar instead of the forms of the markup |
| Покрытие: маркеры вывода вне разметки (coverage) | sentences with a word of inference («следовательно», «значит») that the markup did not touch |
| Словарь понятий (glossary) | the notions of the article and the words whose meaning shifted |
| Кем прочитано (who read it) | for every sentence: who wrote down its meaning |
| Вне текста статьи (outside the article) | the reference list, a summary in another language, headings and table rows: they are not counted as sentences |
| Не досчитано (not finished) | steps whose check ran past the limit of time or memory |
| Выброшено из разметки (dropped) | markup entries whose quote is not in the text |

## Example: from a text to a report

The text is in `docs/examples/argue/service.txt`:

```
Под надёжным сервисом мы понимаем сервис, который отвечает на каждый запрос.
Все сервисы с резервной копией надёжны. Сервис «Архив» имеет резервную копию.
Следовательно, «Архив» надёжен. Пользователи называют «Архив» надёжным, так
что он отвечает на каждый запрос. После перехода на новую базу жалоб стало
меньше, значит, новая база повысила качество.
```

A finished markup lies next to it, in `docs/examples/argue/service.claims`, so
no markup command is needed here. Run from the root of the clone:

```bash
flang run-script argue:article -- docs/examples/argue/service.txt --out report.md
```

```
отчёт записан: report.md; провалов рассуждения: 1; подразумеваемых посылок: 0; шагов без доказательной силы: 2; шагов: 3, следует: 1, не следует: 2, без посылок: 0, посылки противоречат друг другу: 0, ядро не решило: 0; выброшено записей разметки: 0; не досчитано: 0
время: 32 с
```

The line says: one failure, no implied premises, two steps without the force
of a proof; three steps, one follows and two do not; nothing dropped and
nothing left unfinished. The second line is the whole time of the command: 51
seconds.

The report is a Markdown file. Its beginning:

```
## Коротко

- Главный вывод: [8] «новая база повысила качество».
- Шагов до него: 1; из них следуют: 0, не следуют: 1 (из них строгих шагов, которым не хватает одной посылки: 0), ядро не решило: 0.
- Главное допущение: скрытая посылка шага [8] из [7]: `если жалоб_меньше, то база_повысила_качество` (с ней шаг следует — доказано ядром) — в тексте её нет. Если это неверно, без опоры остаются выводы: [8].
- Другие итоговые выводы: [4], [6].
- Найдено: провалов рассуждения: 1; подразумеваемых посылок: 0; шагов без доказательной силы: 2.
```

The map goes from conclusions down to premises:

```
- [4] «Следовательно, «Архив» надёжен» — дедукция из [2], [3]: следует (доказано ядром).
  - [2] «Все сервисы с резервной копией надёжны» — принято без вывода
  - [3] «Сервис «Архив» имеет резервную копию» — принято без вывода
- [6] «он отвечает на каждый запрос» — ссылка на авторитет из [5]: не следует (пример против подтверждён ядром).
  - [5] «Пользователи называют «Архив» надёжным» — принято без вывода
```

Under the list the same map stands as a Mermaid diagram. GitHub, GitLab and
many Markdown editors draw it by themselves.

The assumptions section names a premise the text does not contain:

```
- скрытая посылка шага [8] из [7]: `если жалоб_меньше, то база_повысила_качество` (с ней шаг следует — доказано ядром) — в тексте её нет. Если это неверно, без опоры остаются выводы: [8].
```

The only failure in this text is a shifted term. The word «надёжным» is
defined in the first sentence as "answers every request", and in the fifth it
means "liked by the users".

## LaTeX and Markdown input

For `.tex` and `.md` files, flang extracts text without an external
converter. It preserves source line numbers so that you can locate a
passage in the original article. For `article.tex`, the extracted text
is saved as `article.argue.txt` alongside the report.

| Source | Treatment |
| --- | --- |
| LaTeX preamble, formatting commands, `%` and `<!-- -->` comments, Markdown front matter between `---` lines | Removed. |
| `\section{…}` or `# …` | Marks a section boundary. Headings are excluded from the sentence count. |
| `$…$`, `\[…\]`, `$$…$$`, `equation`, `align` and similar environments | Each distinct formula gets an identifier such as `ф01`. The numeric checks can interpret some simple expressions. See [Formulas](#formulas). |
| `\cite{…}` and `\ref{…}` | After a preposition or «см.», «рис.» or «табл.», flang substitutes a name derived from the key, spelling digits as letters. For example, «описан в `\cite{Ivanov:2020}`» becomes «описан в ivanovcaca». Such names never connect sentences. Elsewhere the reference, any preceding conjunction and empty brackets are removed. |
| `[@key]` | Removed. |
| Optional arguments in square brackets after a command or `\begin{…}` | Removed with the command. |
| `\footnote{…}` spanning one or more lines | Added as a sentence after the opening line. |
| `\newcommand{\name}[2]{…}`, `\def\name{…}` | Expanded for macros with up to nine parameters. |
| `\abstract{…}` before `\begin{document}` | Included as text. |
| `\emph{…}`, `\textbf{…}`, `**…**`, `*…*`, `[words](address)` | The words are retained. |
| Tables | The cells are processed separately for numeric comparisons. See [Tables](#tables). |
| Figures, references and code blocks | Excluded from the reasoning. In `--no-markup` mode they appear under «Не участвует в рассуждении». |
| List items | Each becomes a paragraph. |

The report includes the sentence number and the source line.

```
- [4] (предложение 5, строка 9) «При ф01 кит плавает»
- (предложение 6, строка 11) — не предложение: таблица, по строку 13
```

The extractor does not read files referenced by `\input` or expand
layout commands such as `\vspace`, `\penalty` and internal commands
containing `@`. It leaves footnotes and definitions longer than forty
lines intact. Words split by a hyphen at a line break stay split.
File extensions other than those listed here are treated as plain text.

## PDF, Word and other formats

Use `pdftotext` for `.pdf` files and `pandoc` for `.docx`, `.odt`,
`.rtf`, `.html`, `.epub` and `.fb2`. flang runs the converter and
reports a missing dependency before attempting to check the text.

```
для PDF нужна программа pdftotext, она не найдена. Поставьте пакет poppler-utils:
в Debian и Ubuntu — sudo apt install poppler-utils, в macOS — brew install poppler.
```

Check the extracted text before marking up the article. For `article.pdf`,
flang matches quotations against `article.argue.txt`. Page headers,
hyphenated words and parts of tables may remain in the file. If the PDF
contains only page images, run OCR first, for example with `ocrmypdf`.

Tables go into `article.argue.tables.txt`. The converter separates Word
and HTML tables from the article text. For PDF input, flang estimates
the positions of columns. It may miss a table or mistake columns of
ordinary text for one.

## Providing markup

**Existing file.** By default, flang looks for `article.claims` next
to the article. Use `--claims <file>` to specify a different path.

**External command.** The option `--markup-cmd` runs a command of your
choice. flang does not store credentials for language models. The
command receives the article text, so check where it sends that text.

```bash
flang run-script argue:article -- article.pdf --markup-cmd "claude -p"
```

The command receives the instructions from
`docs/examples/argue/claims-prompt.md` and the extracted article on
standard input. It must write the markup to standard output. flang
saves the result as `article.claims` and keeps the previous version
as `article.claims.bak`.

| Option | Effect |
| --- | --- |
| `--markup-cmd "claude -p"` | Sends the input to Claude Code. |
| `--markup-cmd "claude -p --model haiku"` | Selects the Haiku model. |
| `--markup-cmd 'cat markup/part$FLANG_ARGUE_PART.claims'` | Reads a separate local markup file for each part. |

`--markup-cmd` regenerates the markup on every run. To generate it
only when the file is missing, set `FLANG_ARGUE_MARKUP_CMD` instead.
If neither source is available, supply markup or select `--no-markup`.

### Long articles

By default, flang splits articles longer than 12,000 characters at
paragraph boundaries, starting a new part at a section boundary where
possible. Each part receives the concepts and assertions from previous
parts. This lets a step refer to an earlier assertion and keeps the
glossary consistent.

Use `--part-size <characters>` to change the limit. The markup command
receives four environment variables.

| Variable | Value |
| --- | --- |
| `FLANG_ARGUE_PART` | Current part number |
| `FLANG_ARGUE_PARTS` | Total number of parts |
| `FLANG_ARGUE_PROMPT_FILE` | Path to the instructions |
| `FLANG_ARGUE_TEXT_FILE` | Path to the text of the current part |

### Quotations

Every assertion in the markup needs a quotation. flang checks for an
exact match apart from whitespace and line breaks. If the quotation
is missing from the source, flang excludes the assertion and dependent
steps, lists them under «Выброшено из разметки» and continues.

```
- суждение [2] (строка 10 разметки): цитаты нет в тексте дословно: «Пингвин — это птица»
- шаг [3] из [1], [2] (строка 13 разметки): опирается на выброшенное суждение [2]
```

Copy quotations from the extracted text. A different quotation mark,
dash or word break may prevent a match. Other errors, such as a missing
quotation field, an undeclared concept or a reference to a nonexistent
assertion, stop the check. The error message includes the line number.

## How to read the report

**Main conclusion.** flang selects the final conclusion supported
by the largest number of steps. A tie goes to the last such conclusion
in the text. The next line lists the other final conclusions.

**Argument map.** «Принято без вывода» marks a claim with no derivation.
«Разобрано выше» refers to a claim already expanded in the diagram.
This can also indicate a cycle. The label «ниже есть шаг, который не
следует» marks a conclusion that depends on a failed inference.

**Failures and assumptions.** If one additional premise would suffice,
the report suggests it and lists the conclusions that depend on it.
Check whether the suggested premise is reasonable. A contradiction,
a cycle, a shift in terminology or a conclusion without premises goes
in the failures section.

The markup can also label an inference «допущение» (assumption),
for example “The grass is wet, so it rained.” If the kernel proves
such an inference from the stated premises, the report omits it from
the assumptions.

**Non-deductive steps.** The markup can classify a step as an
extrapolation from a sample (`выборка`), a correlation or another
non-deductive inference. The report explains what further assumptions
the inference would require. The following example concerns a sample.

```
- **Что не так:** шаг помечен в разметке как «выборка»: то, что верно для обследованных, верно для остальных, только если выборка на них похожа.
- **Что нужно шагу этого рода:** посылки, что выборка представляет всех: как она набрана и чем остальные на неё похожи.
```

**Who read it.** The section says who wrote down the meaning of every
sentence. If a judgment has the line `источник:` (origin) in the markup, the
mark is taken from it:

| Mark | What it means |
| --- | --- |
| грамматикой | the flang grammar wrote the judgment and it was left as it is |
| грамматикой, вариант 2 | the grammar gave several readings and the second was chosen |
| моделью | the judgment was written or rewritten by whoever edited the markup |

The section opens with a count of the judgments by origin:

```
Источник суждений: грамматика — 1; грамматика, другой вариант — 1; модель — 1; не назван — 18.
```

A judgment without the line `источник:` gets its mark from the comparison
with the grammar. The sentence then carries one of the marks:

| Mark | What it means |
| --- | --- |
| только моделью | the meaning of the sentence is written in the markup; the flang grammar did not confirm it |
| моделью, подтверждено грамматикой | the flang grammar parsed the quote and got the same form as the markup |
| моделью; грамматика прочла иначе | the grammar parsed the quote, but the form came out different; the report shows both |
| моделью; имена понятий не сопоставлены | the forms agree, but the notions are named differently and flang could not match them |
| никем | the markup does not have the sentence |

The word "model" here means whoever wrote the markup, a program or a human.
When a judgment has both the line `источник:` and an answer of the
comparison, the mark holds both: «моделью; грамматика подтвердила».

The section opens with a count over the judgments: how many the grammar
confirmed, how many differ, how many the grammar did not read and why. In the
example above one judgment of eight is confirmed. On scientific prose nearly
every judgment stays with the mark «только моделью»: on twelve articles the
grammar confirmed 22 judgments of 702. The report names the reason for each,
most often that the words of the quote did not connect into a sentence. An
unknown word is never the reason: it is introduced as a notion, and the report
lists such words under the count. What the grammar reads is described on the
page [Pregroup grammar for Russian](russian-grammar.html).

**Outside the article.** The reference list, a summary in another language,
headings, table rows and scraps of recognition are not counted as sentences
and do not enter the coverage. The section shows how many there are and which.

The report's words about the kernel:

| Words | What stands behind them |
| --- | --- |
| следует (доказано ядром) | the kernel accepted a proof of the step for all cases |
| не следует (пример против подтверждён ядром) | the kernel computed the premises and the conclusion on a found case: the premises hold, the conclusion fails |
| ядро не решило | the step is past one of the limits of the check, or the kernel did not accept the check; the section «Ядро не решило» names the reason |

## The dictionary

The Russian parser uses OpenCorpora for part of speech, case, gender
and number. Run `flang run-script playground:dictionary` once to build
the dictionary. This downloads about 17 MB and normally takes a few
minutes. `argue:article` searches `docs/site/out/playground/dictionary`
automatically. To choose another location, set `FLANG_ARGUE_DICTIONARY`
or pass `--dictionary <directory>`. The option takes precedence over
that variable. If `FLANG_ARGUE_WORDS` is set, the command reads a
prepared list of entries from that file instead of searching a directory.

The dictionary supplies word features for checking the markup against
the grammar and for the `--projections` and `--no-markup` modes. If the
dictionary is missing, the command still runs and prints a warning in
the report and on standard error.

```
Словарь не найден: слова, которых нет в малом встроенном списке, читаются догадкой по окончанию. Результату верить нельзя. Собрать словарь: flang run-script playground:dictionary; каталог готового словаря называет ключ --dictionary.
```

Without the dictionary, the parser relies on word endings. It can
mistake nouns for verbs, fail to parse a sentence or leave a step
unchecked. If more than a fifth of the words are missing from the
dictionary, the report also contains a warning.

## Checking alternative readings

A quoted sentence may have several interpretations. `--projections`
uses the markup to identify the premises and conclusion of each
step. The grammar derives logical forms from the quotations. The
kernel checks combinations of those forms, one per quotation, up
to the limits below.

The following example uses `docs/examples/argue/readings.txt` and
its companion markup file.

```
Кит дышит. Моби — кит. Следовательно, Моби дышит. Моби — кит, значит, Моби — рыба.
Киты — рыбы, поэтому куздра плавает.
```

```bash
flang run-script argue:article -- docs/examples/argue/readings.txt --projections --out report.md
```

The report gets the section «Шаги при разных прочтениях»:

```
Шагов: 3. Следует при любом прочтении: 0; следует при некоторых прочтениях: 1; не следует ни при каком прочтении: 2; не проверено: 0.

| Шаг | Ответ | Сочетаний прочтений | Причина |
| --- | --- | --- | --- |
| [3] из [1], [2] | следует при некоторых прочтениях | 2: следует 1, не следует 1 |  |
| [4] из [2] | не следует ни при каком прочтении | 1: следует 0, не следует 1 |  |
| [6] из [5] | не следует ни при каком прочтении | 2: следует 0, не следует 2 |  |

- [3] из [1], [2]:
  - цитата [1], прочтение 1 `дышать(кит)`: не следует
  - цитата [1], прочтение 2 `все x: если кит(x), то дышать(x)`: следует
- [4] из [2]:
  - не хватает посылки: `если кит(моби), то рыба(моби)` (при прочтении 1.1; с ней шаг доказан ядром)
  - следует, если «рыба» и «кит» — одно понятие (при прочтении 1.1; доказано ядром)
```

The grammar reads the sentence «Кит дышит» ("a whale breathes") in two ways:
about one whale and about every whale. Step [3] follows only under the second
reading, and the report names the quote this depends on.

A step gets one of four answers:

| Answer | What it means |
| --- | --- |
| следует при любом прочтении (follows under every reading) | the kernel proved the step under every combination of forms |
| следует при некоторых прочтениях (follows under some readings) | under some combinations the step is proved, under others a counterexample is found; the report names the quote and its readings |
| не следует ни при каком прочтении (follows under no reading) | a counterexample is found under every combination |
| не проверено (not checked) | the step was not judged, or not judged to the end; the reason stands in the table |

The reasons for «не проверено»: the grammar did not parse a quote; it parsed
the quote but built no form; there are more than a hundred combinations of
forms; a combination holds more than twenty elementary statements; the kernel
did not confirm the answer. The report names the number of combinations and
the number left unchecked.

A long sentence may have more parse trees than the grammar takes into account:
it takes the cheapest ones. The list of readings is then incomplete, and the
report says so at the step: «перечень прочтений неполон: цитата [3] — деревьев
разбора больше, чем учтено». The answer «не следует ни при каком прочтении»
is then worded differently: «не следует ни при одном из рассмотренных
прочтений; перечень неполон». A reading that was left out may be one under
which the step follows. In the count of answers such a step stands together
with «не следует ни при каком прочтении».

Notions of two quotes are one notion when they have the same dictionary form:
«дышит» and «дышат» are the one notion «дышать». flang does not look for
synonyms. When a step does not follow but would follow if two notions were
one, the report says so: «следует, если «рыба» и «кит» — одно понятие»
("follows if «рыба» and «кит» are one notion"). Whether they are one notion is
for the reader to decide. In the example they are not, and step [4] indeed
does not follow. Such conditions are looked for in the first three
combinations of a step and for at most six pairs of notions in each. For the
same three combinations the report names the premise the step lacks («не
хватает посылки»), when the kernel proved the step with it.

This section appears only with `--projections`.

A run on twelve scientific articles evaluated 129 steps with the
default dictionary. For 70 steps, the conclusion did not follow under
any interpretation tested. In 25 of those cases the list of readings
was incomplete. None of the tested steps received a positive verdict.
A premise and its conclusion often express the same concept in
different words, which the grammar may treat as distinct concepts.

The remaining 59 steps could not be checked. For 28, at least one
quotation failed to parse. Another 15 exceeded a hundred combinations,
7 had no logical form, 4 exceeded twenty atomic propositions for every
combination, 2 had too many readings of a single quotation, and 3 had
no premises.

### Linking concepts

An author often names one notion by different words: «каталепсия» and
«синдром», «галоперидол» and «нейролептик». The kernel does not link different
words, and a step with such a change of words does not follow. To tell a change
of words from a real gap, flang gathers links of notions from the text, by
formal marks only:

| Mark | What it gives |
| --- | --- |
| «X — это Y», «X, или Y,», «под X понимается Y», «X называется Y» | X and Y are one notion |
| one word in brackets after X, «X (далее — Y)»; not a number, a share, a reference to a figure or an adjective | X and Y are one notion |
| «X — Y» without «это», at most three words on the left | X is a Y, but not the other way round |
| «X, то есть Y» | listed, not used in the check |
| «этот X», «такой X», «данный X», «указанный X», when the previous judgment has exactly one noun in the nominative | listed, not used in the check |
| «он», «она», «оно» at the start of a judgment, when the previous one has exactly one fitting noun | listed, not used in the check |

When «этот X» or a pronoun has more than one candidate there is no link, and
the report names the ambiguity. The last three marks are not used in the
check, because on twelve articles they joined different things more often
than one thing: «X, то есть Y» gave no true link out of four, «этот X» with a
single candidate gave two true links out of seven. An apposition without a
mark («врач Иванов») is not recognised: it has no formal mark. flang does not
look for synonyms by meaning.
The dictionary gives no new links: a short form, a participle and a gerund
already come to one dictionary form, and the dictionary does not link a noun
with a verb or an adjective («зависимость» and «зависеть», «выраженность» and
«выраженный»).

A step is checked on three levels, and the report says on which it passed:

1. as it is: «следует»;
2. with the links: «следует при отождествлении, которое сделал сам автор»; the
   links are named at the step with the line of the text;
3. it does not follow with the links either. If the step would follow were a
   notion of the conclusion and a notion of a premise one notion, and the text
   links them nowhere, the report says «понятие вывода … нигде в тексте не
   связано с понятием посылки …». This is a candidate for a substituted
   notion, and such a finding stands above the others. Otherwise the report
   names the missing premise, as before.

A link a step was checked with is an assumption: the author made the notions
one, flang only read it. All such links are listed once in the section «На чём
держится рассуждение», and all the links found in the section «Связки понятий,
найденные в тексте». A link is applied once: from «A — это B» and «B — это C»
flang does not conclude that A and C are one notion. With markup the links
are looked for in the quotes of the markup, without markup in every sentence
of the article; without markup linked notions also count as shared when
premises are picked.

On twelve scientific articles 50 links «one notion» were found without a
markup (38 by a word in brackets, 12 by a definition), 2 inclusions, 19 links
listed without a check and 66 ambiguous references. No step began to follow
with these links: the steps lack a whole premise, not a name of a notion, and
in 27 steps of 75 the grammar did not parse a sentence. With markup, on the
same articles, one step of 129 got the answer «понятие вывода не связано», and
it is a false one: the quote of the conclusion starts with «что», and the
grammar put a wrong subject there.

What the links do not see. One word in two different senses is one notion for
flang: it does not find a change of sense under the same word. A link the
author did not put in any of the forms above is not seen, and the step stays
«не следует». The reference «этот X» links X with the subject of the previous
judgment, while the author may have meant another word; that is why a link is
called an assumption.

### Contradictions and numbers

The command looks for contradictions between statements and for
inconsistent numbers in the article text. These checks do not require
a language model or a list of inferences. With `--no-markup` the
report always includes both sections. With markup, add `--projections`
to include them.

**Contradictions.** A pair of judgments is checked when they share a notion
that is not frequent and carry a formal mark of opposition:

| Mark | Example |
| --- | --- |
| one word with a negation and without it | «зависит» and «не зависит» |
| opposite words from the table of flang | «выше» and «ниже», «увеличивает» and «снижает» |

The table of opposite words is short and lives in flang itself: 18 pairs, for
instance «высокий — низкий», «сильный — слабый», «увеличивать — снижать»,
«достоверный — недостоверный». The dictionary knows no opposites, and flang
does not guess them.

A reserve lifts the contradiction. If the judgments differ by one more content
word or a preposition — «у самок» and «у самцов», «утром» and «вечером» —
they are said of different conditions. Such a pair is named in the report as
a reserve and is not checked further:

```
- [1] (строка 1) и [2] (строка 1): противоположные слова: «выше» и «ниже»; различаются словами: «самок», «вечером», «самцов», «утром»
```

The other pairs are read by the grammar, and the kernel checks them under
every combination of readings: whether the two judgments hold together with
the rule «opposite words do not hold at once». There are four answers: they
contradict under any reading, under some, they do not contradict, not checked,
with the reason. If not every reading was listed, the report says so.

```
### П1. [1] и [3]: противоречат при некоторых прочтениях

- [1], строка 1: «Самооценка зависит от дохода»
- [3], строка 1: «Самооценка не зависит от дохода»
- признак: одно слово с отрицанием и без него: «зависит»
- сочетаний прочтений: 4 — несовместны 1, совместны 3, не судились 0, не решено 0
- формы, при которых суждения несовместны (прочтение 1.1): `зависеть_от(самооценка, доход)`; `не зависеть_от(самооценка, доход)`; несовместность доказана ядром
```

The answer «under some» for a plain pair is not a mistake. The sentence
«Препарат снижает давление» has four readings: about the named drug or about
every drug, and which of the two lowers which — for both words the nominative
is the same as the accusative. The pair «Препарат снижает давление. Препарат
не снижает давление» has sixteen combinations, and four do not hold together:
two where both judgments are about the named thing, two where both are about
every one. In eight combinations the roles of the words differ: in one
judgment the drug lowers, in the other the pressure does, and the judgments
have nothing to disagree about. In four, one judgment is about the named drug
and the other about every drug, and nothing says that the named drug is a
drug.

Two general judgments, «every drug lowers» and «every drug does not lower»,
hold together for the kernel alone: both are true if there are no drugs at
all. Here flang assumes that the thing spoken of exists and names this
assumption in the finding:

```
- допущение существования: при 2 из 4 несовместных сочетаний оба суждения прочитаны как общие («всякий …»), и принято, что предмет речи есть: `есть x: препарат(x)`; без этого допущения два общих суждения совместны
```

The same assumption is made when a step rests on two such premises: a
combination of readings where both premises are general and opposite is
counted as «посылки противоречат друг другу», not as «следует».

**Numbers.** Only what can be counted from the text itself is checked:

| What is checked | An example of a finding |
| --- | --- |
| the shares of one split, three or more in one judgment, give a hundred | `40 % + 35 % + 22 % = 97 %, а не 100 %; допуск на округление ±1,5 %` |
| «k из N (p %)» agrees with the division | `13 из 40 — это 32,5 %, а названо 36 %` |
| «в N раз» agrees with two numbers of one measure | `60 / 20 = 3, а сказано «в 2 раза»` |
| a word of rise or fall agrees with «с A до B» | `сказано «выросло», а число идёт с 60 до 20: второе меньше первого` |
| «достоверно» does not stand at a p above the threshold | `сказано «достоверно», а названо p > 0,05: это выше порога 0,05` |
| the parts after «из них» give the named whole | `22 + 20 = 42, а целое названо 40` |
| the same when the whole is named a sentence earlier | `120 + 90 = 210, а целое в предыдущем предложении (строка 1) названо 200` |

Every check reads only its own form of writing:

| Check | What is read | What is not read |
| --- | --- | --- |
| the sum of shares | three or more numbers with «%» in one judgment, off by at most ten points | shares spread over several sentences; two shares; a range and a bound — a number after «от», «до», «более», «менее», «свыше», «около» is not taken for a share of a split |
| «k из N (p %)» | one «k из N» and one share in brackets in the same judgment | a share without brackets; several «k из N» in one judgment |
| «в N раз» | exactly two other numbers followed by the same word | numbers of different measures or without a measure |
| the direction | «с A до B» and a word of rise or fall in the same judgment | «от A к B», «A против B» |
| reliability | «p», a sign and a number; the threshold comes from the words «порог», «уровень», «критический» beside the p or from a sentence about the accepted level | a p said in words; reliability said in the next sentence |
| parts and the whole | «из них» and two or more whole numbers after it; the whole is the last whole number before «из них» in the same sentence or the only whole number of the sentence before | a whole further than one sentence away; parts without the words «из них» |

The allowance for rounding is a half of the last digit of every number. The
threshold of reliability is taken from the text if the author named it
(«считали достоверными при p < 0,01»), otherwise it is 0.05. Every finding
names the line of the text and the calculation itself.

What these checks do not see. A contradiction by meaning said in different
words is not found: «выраженнее утром» and «заметнее вечером» are not an
opposition for flang. Numbers of tables in a text taken from a PDF are not read: there a
table is scattered over lines; in LaTeX and Markdown tables are read, see
below. Shares spread over several sentences are not
gathered into one split.

On twelve scientific articles 147 pairs with a mark of opposition were found,
and a reserve lifted every one: the judgments of each pair differ by at least
thirteen words. No contradiction was found. Among the numbers there is one
finding per 933 numbers in the judgments: in one article three shares of one
split give 93 %; 270 more numbers stand in lines that take no part. Of the ten
flaws of these two kinds a careful reader found in three of the articles, none
was found: the contradictions there are said in different words, and the
numbers stand in tables or are not named at all.

### Tables

A table in `.tex` and `.md` is read as a table: the first row holds the
headings of the columns, the first cell of a row is its heading. A finding
names the number of the table by its order in the file, the row and the column
of the cell and the line of the source file.

| What is checked | An example of a finding |
| --- | --- |
| the row «итого» against the sum of the cells of a column | `столбец 3 «Женщины»: 50 + 20 = 70, а в строке 4 «Всего» названо 75` |
| the column «итого» against the sum of the cells of a row | `строка 2 «Уфа»: 40 + 50 = 90, а в столбце 4 «Всего» названо 95` |
| a column of percents against a hundred | `столбец 2 «Доля, %»: 40 + 35 + 22 = 97 %, а не 100 %` |
| a share against «k из N» of the same row | `строка 2 «первая»: 13 из 40 — это 32,5 %, а названо 36 %` |
| a number of a sentence that refers to the table against its cells | `в предложении 58,9, а в табл. 4 такого числа нет; ближайшее — 0,579 (строка 2, столбец 2, строка источника 47)` |
| «достоверно» in such a sentence against the column p | `сказано «достоверны», а в столбце p табл. 5 названо p = 0,2, p = 0,31: это выше порога 0,05` |

flang does not guess what a column means, so every check rests on a mark seen
in the table itself:

- A total is known by the first word of the heading: «итого», «итог»,
  «всего», «сумма», «total». Whole numbers are compared exactly, fractions
  with the allowance for rounding. A cell with a dash adds nothing to the sum.
  If a column has a cell with a word, the column is not checked.
- A column of percents is one where the sign `%` stands in the heading or in
  every cell. There is a finding only if the sum lies between 90 and 110. If
  the row of the total of such a column does not agree either, there is one
  finding, about the total.
- A share and a whole: the row has one cell of the form «k из N» and one cell
  with a percent.
- A sentence refers to a table by the words «табл. N», «таблица N» or by the
  command `\ref` to the label of the table beside the word «таблица». A
  number of the sentence disagrees with the table if the table has no equal
  number but has a cell closer than two percent. The share 0.579 and 57.9 %
  are one number. Whole numbers under a thousand, years and numbers under 0.1
  are not compared.
- A row of the table named in the sentence. If a sentence refers to a table
  and names exactly one of its rows by a form of the first word of the
  heading, «в контрольной группе» for the row «Контрольная», then a number of
  the sentence that no cell of the table holds gives a finding:
  `в предложении 45, а в табл. 1 такого числа нет; в строке 2 «Контрольная» названо 40`.
  A form of a word is known by a common beginning, without the dictionary;
  words shorter than five letters are not compared. A number is compared only
  with a row that has a cell of the same kind, whole or fractional, at most
  twice as large or as small.
- Reliability: a column with the heading `p`; there is a finding if every p
  of the column is above the threshold.
- A sentence without a reference to a table. If it names, by forms of the
  heading words, exactly one row and exactly one column of one table —
  «средний возраст в контрольной группе» with the row «Контрольная» and the
  column «Возраст» — its number is compared with the cell where they cross:
  `в предложении 33, а в табл. 1 в строке 2 «Контрольная» и столбце 2 «Возраст» названо 31`.
  The column is chosen by the heading words that the headings of the other
  columns do not have: with the columns «Число больных» and «Число
  здоровых» the word «число» decides nothing, «больных» does. A percent of
  the sentence against a share under one is written in percents: `в
  предложении 58,9 %, а в табл. 2 в строке 3 «Новый» и столбце 2
  «Достоверность» названо 0,579 — это 57,9 %`; such a discrepancy does not
  go to the listing «число рядом с таблицей» a second time.
  There is no finding if the number of the sentence stands in any other cell
  of that table or differs from the cell more than twice. An uncertainty in
  brackets — `0.579(6)` — widens the cell: 57.3–58.5 % agree with it.

Two cases are weaker and do not count as errors; they stand in the section
«Числа» as a separate listing «Число предложения рядом с числом таблицы»:

```
- [7], строка 13, число рядом с таблицей: в предложении 58,9 %, а в табл. 2 в строке «8» названо 0,579 — это 57,9 % (строка источника 29); такого числа в таблицах нет
```

- a percent of a sentence that no table holds, while a share under one stands
  within two percent of it and the uncertainty of the cell does not cover the
  difference;
- a sentence names one row of one table by a word that occurs in at most
  three sentences of the article, names no column, and its number is not in
  the table.

A merged cell `\multicolumn{n}{…}{text}` takes its n columns, `\multirow`
its own row, and a row of totals is counted by the real columns. What the
reading of tables does not do: a table with uneven rows is not checked by
columns.
A number below zero is read with its sign and goes into sums:
`5 + −2 = 3, а в строке 4 «Итого» названо 4`; against the numbers of the text
it is compared without the sign. The number of a table is its order in the file: if
the author numbers otherwise, the words «табл. N» point at another table; the
reference `\ref` does not depend on that. A text taken from a PDF has no
tables.

### Formulas

A formula in the text stays one designation `ф01`: the reasoning sees it as
a sign. For the checks of numbers, though, flang reads simple things out of
the formula and puts what it read in place of the designation.

| In the formula | What is read |
| --- | --- |
| `$58{,}9\%$` | `58.9 %` |
| `$p<0{,}05$`, `$T_c \approx 2{,}27$`, `$N \ge 40$` | a name, a sign `= < > ≤ ≥ ≈` and a number |
| `$E_0 = 3\cdot 10^{3}~\text{эВ}$` | `E_0 = 3000 эВ`: the power of ten is opened, the unit is kept |
| `$3-5$` | a range; it does not go into the checks |
| `$x = -5$` | a number below zero; it does not go into the checks of shares and parts |
| `$0{,}579(6)$` | `0.579`: the uncertainty of the last digit in brackets is dropped |
| `$N = 40,\ x_i \in A$` | `N = 40`: a formula with commas is read part by part |
| `$40 + 35 = 75$` | an equality of numbers |

A fraction, a root, a sum sign, an index with an expression, any command
that is not read — the formula stays a designation, whole or in that part.

The numbers read go into all the earlier checks: the shares of one split,
«k of N», parts and the whole, «significant» with a named p, a number of a
sentence against a table. On top of that an equality of numbers in the
formula itself is checked — `a + b = c`, `a − b = c`, `a · b = c`,
`a / b = c`:

```
- [3], строка 9, арифметика в формуле: 40 + 35 = 80, а слева выходит 75
```

A sum is compared with an allowance for the rounding of its terms, a product
and a quotient — with an allowance for the last digit of the answer. Numbers
with more than three digits after the point are not checked.

One quantity named by its name with different numbers — `N = 40` in one
sentence and `N = 45` in another, with the same unit or without one — does
not count as an error and stands in the section «Числа» as a separate
listing:

```
- [5], строка 12, одна величина, разные числа: N = 45 в [5], строка 12, а раньше N = 40 в [4], строка 12
```

A quantity named as a condition — after the words «при», «для», «если»,
«где», «пусть», «около» — does not go into the listing; neither does a quantity from a sentence
where the condition is given by a formula: «при `T = 1` получено `a = 5`, а
при `T = 2` получено `a = 7`». On the ten articles
the listing has seven entries, and none of the seven is an error: the author
goes through the values of a parameter (`K = 60`, `K = 50`, `K = 40`) or sets
starting values in another calculation. That is why it is a listing and not
findings.

### Unknown words

For a word missing from both the dictionary and the function word
lists, flang infers part of speech, case, number and gender from the
ending. Each possible combination produces a separate reading. A word
containing a digit, lacking a vowel or consisting of at most three
letters is treated as an indeclinable noun. The resulting formula
keeps the original spelling, as in `плавает(куздра)`. The «Кем
прочитано» section lists the unknown words.

```
Слов, которых нет в словаре: 1. Каждое введено как понятие, смысл не известен; признаки слову даны по окончанию: «куздра».
```

A dictionary word is not touched by the guess: only a word the dictionary says
nothing about is read by its ending.

## Checking an article without markup

`--no-markup` analyses the text locally. It ignores any existing
markup file and skips the external command even when
`FLANG_ARGUE_MARKUP_CMD` is set. This mode does not require network
access.

```bash
flang run-script argue:article -- docs/examples/argue/readings.txt --no-markup --out report.md
```

The text is cut into sentences at a full stop, a question mark and an
exclamation mark. A full stop after an initial or a usual shortening —
«г.», «в.», «см.», «рис.», «т. е.» — does not end a sentence. It does in
three cases, if a word with a capital follows: after a unit that stands at
a number («на 1 см. Проволока должна…», «до 50 с. Для подавления…»), after
«и т. д.» and «и т. п.», after one small Latin letter («в момент t.
Тогда…»). After a year or a century («1991 г.», «XVIII в.») it does only
if the next word is also met in the same text with a small letter: «1991
г. Вместе с тем» is cut, «к началу XVIII в. Англия» is not. A sentence made
of marks alone — «]», «:» — is not a sentence; a square bracket in front
of it is taken off; a conjunction left at the edge of a part cut at a word
of conclusion («…выше, а») goes. A title in capitals and a line with three
authors beside a named university, stuck to the first sentence, go to what
takes no part in the reasoning.

Only a named conclusion starts a step, and
every step says how it was found. The words «можно сделать вывод» and
«приходим к выводу» count as a reference too:

| How the step was found | What its conclusion and premises are |
| --- | --- |
| by a word of inference at the start of a sentence: «следовательно», «значит», «поэтому», «итак», «таким образом», «стало быть», «выходит» | the conclusion is that sentence; the premises are the nearest earlier sentences that share a notion with it, and those that share a notion with them; when there are none, the sentence before |
| by a word of inference or reason inside a sentence: «так как», «потому что», «поскольку», «значит», «следовательно», «поэтому», «из чего следует, что», «в связи с чем», «вследствие чего», «объясняется тем, что» | the conclusion and the premise are the two parts of one sentence, as the word names them |
| by a reference to what was said: «из этого», «отсюда», «это показывает, что», «это означает, что», «на основании» (the full list is in `flang/experimental/argue/unmarked.flang`) | the conclusion is that sentence; the premises are the sentence before and the nearest earlier ones with shared notions |
| by the section of conclusions: a sentence under the heading «Выводы» or «Заключение» | the conclusion is that sentence; the premises are the nearest earlier sentences outside the section with shared notions; without shared notions there is no step |

A shared notion starts no step: two sentences about one subject are not yet a
conclusion and its premise. A shared notion only picks the premises of a
conclusion. The pairs of sentences that share a notion and have no named
conclusion between them are listed in the section «Связаны понятием, но вывода
не названо» (linked by a notion, no conclusion named); the kernel does not
judge them.

A notion here is a noun in its dictionary form, or a word outside the
dictionary whose ending allows only a noun; a verb is not a notion. A notion is
shared when the dictionary form is the same; synonyms are not looked for. At
most three premises are picked by shared notions: the sentences that share the
rarest notion are taken first. A notion met more than four times and in more
than a tenth of the judgments picks no premises: such words («результат»,
«время») link nearly everything to everything. They are named at the head of
the report.

Headings of sections, everything under the heading of the list of sources and
the lines about the edition and the authors (a mail address, a UDC code, key
words) enter no step and are named in the section «Не участвует в
рассуждении».

The parser checks each candidate step as in `--projections` mode. It reads
every sentence, and the kernel checks the step under every combination of
readings. The head of the report on the example:

```
- предложений: 5, из них не предложения: 0
- суждений: 7, из них вошли в шаги 7, прочитаны грамматикой среди вошедших 7
- шагов найдено: 3 — по слову вывода 1, по слову внутри предложения 2, по отсылке к сказанному 0, по разделу выводов 0
- связаны понятием, но вывода не названо: 3
- понятия, встреченные больше четырёх раз и больше чем в десятой доле суждений, посылок не подбирают: нет
- ответы: следует при любом прочтении 1, при некоторых 1, ни при каком 1, не проверено 0
- не участвует в рассуждении: 0
- главный вывод: [3] «Моби дышит» (вывод последнего шага, найденного по слову вывода в начале предложения)
```

A step that does not follow from the named premises is not counted as an
error: an author nearly always leans on a premise left unnamed. Such a step
stands in the section «На чём держится рассуждение» (what the reasoning rests
on), and the premise is named at the step; whether it is true is for the
reader to decide:

```
### 1. [3] из [1]: вывод держится на неназванной посылке (не следует ни при каком прочтении)
- неназванная посылка: `если вызывать(галоперидол, каталепсия), то опасный(галоперидол)` (при прочтении 1.1; с ней шаг доказан ядром)
```

The section «Ошибки» (errors) and the count of errors take three kinds of
findings: a notion of the conclusion is tied to no notion of a premise
anywhere in the text, a contradiction between judgments, and a disagreement
in numbers. The count stands at the head of the report and in the summary
line:

```
- ошибок: 0 — понятие вывода не связано с понятием посылки 0, противоречий 0, в числах 0; выводов на неназванной посылке: 2
```

Both sections in the report on the example:

```
## Ошибки

нет

## На чём держится рассуждение

### 1. [3] из [2], [1]: вывод следует не при каждом прочтении (следует при некоторых прочтениях)

- вывод [3], строка 1: «Моби дышит»
- посылка [2], строка 1: «Моби — кит»
- посылка [1], строка 1: «Кит дышит»
- как найден шаг: по слову вывода в начале предложения; посылки — ближайшие прежние предложения с общими понятиями и те, с кем общие понятия у них: «моби», «кит»
- место: под главным выводом
- сочетаний прочтений: 2 — следует 1, не следует 1, посылки противоречат друг другу 0, не решено 0
- цитата [1], прочтение 1 `дышать(кит)`: не следует
- цитата [1], прочтение 2 `все x: если кит(x), то дышать(x)`: следует

### 2. [7] из [6]: вывод из названных посылок не следует, неназванная посылка не подобрана (не следует ни при каком прочтении)

- вывод [7], строка 2: «куздра плавает»
- посылка [6], строка 2: «Киты — рыбы»
- как найден шаг: по слову вывода или причины внутри предложения
- место: вне главного вывода
- сочетаний прочтений: 2 — следует 0, не следует 2, посылки противоречат друг другу 0, не решено 0
```

The pairs without a named conclusion come as a list:

```
## Связаны понятием, но вывода не названо

У этих предложений есть общее понятие, но слова вывода между ними нет: ядро их не судило.

- [2] и [1] — общие понятия: «кит»
- [4] и [3], [2] — общие понятия: «моби», «кит»
- [6] и [5], [4] — общие понятия: «рыба», «кит»
```

The order of the findings is set by a rule, not by a judgment of importance.
The main conclusion is the conclusion of the last step of the section of
conclusions; when there is no such step, of the last step found by a reference
to what was said, then by a word of inference at the start of a sentence, then
of the last step found. Steps the main conclusion rests on, directly or
through other steps, stand higher. Among them a step that lacks the same thing
as other steps stands higher. Then «не следует ни при каком прочтении» stands
before «следует при некоторых».

A sentence that entered no step is named in the section «Не участвует в
рассуждении» (not in the reasoning) with the reason: it is not a sentence but
a heading, an entry of the list of sources or a line about the edition; no
notions were found in it; its notions occur nowhere else; it shares notions
but no conclusion is named between the sentences.

Use `--json` for machine-readable output. The fields
`judgments`, `steps`, `linked_by_notion_not_judged`, `frequent_notions`,
`not_in_reasoning`, `main_conclusion`, `introduced_words`, `contradictions`,
`figures`, `tables`, `errors`, `conclusions_on_unnamed_premise`, `formulas`
(how many formulas, how many read, how many numbers added) and
`same_name_different_numbers`; a step has
`found_by`, `answer`, `standing`, `unnamed_premise`, `under_main_conclusion`
and `details`. The field `standing` is one of `follows`, `unnamed_premise`,
`error`, `unchecked`. The count of errors looks like this:

```json
"errors": {"total": 6, "conclusion_notion_unlinked": 0, "contradictions": 0, "figures": 6}
```

To check for circular reasoning or changes in terminology, use markup.
Without markup, the tool can miss a conclusion that lacks a cue word,
a reference or a section heading. It treats an `if … then …` sentence
as one conditional statement. That statement can be a premise of a
later inference.

### Evaluation on PDF articles

A run on twelve scientific articles extracted from PDF used the
default dictionary and no additional word data. Each article took
40 seconds to two minutes and produced a report of 29 to 102 KB.

The analyser identified 77 steps. It found 27 by a marker at the
start of a sentence, 30 by a marker inside a sentence, 14 by a reference
to an earlier passage and 6 in conclusions sections. It attributed 36
inferences to unstated premises and proposed an explicit premise in
26 cases. Of 41 unchecked steps, 22 included a sentence that the
grammar could not parse.

The report flagged one numerical error and listed 688 pairs of
sentences linked only by a shared concept. Earlier versions counted
35 errors when a failed inference counted as an error, and 946 steps
when a shared concept sufficed to propose an inference.

The model-generated markup contained 129 steps for the same articles.

| Match between markup and automatic analysis | Steps |
| --- | ---: |
| Same conclusion and premises | 17 |
| Same conclusion and some shared premises | 20 |
| Same conclusion but different premises | 20 |
| Conclusion present in the text without an identified inference | 52 |
| Could not match the conclusion to a sentence | 20 |

A separate review identified 28 potential problems in three of the
articles. The automatic analysis reproduced none in full. In two cases
it questioned the same sentence for a different reason.

### Evaluation on LaTeX articles

The second sample contained ten Russian research articles from arXiv.
A search across ten subject areas returned 216 records tagged as
Russian. Of the 48 sources downloaded, 12 contained LaTeX suitable for
processing. Ten were selected. The sample contained no Markdown files.

Before the test, the language model used to implement the check
identified 127 potential issues in the ten articles. It analysed
them in separate sessions without seeing the tool’s output. This
comparison lacks independent human annotations.

| Measurement | Result |
| --- | --- |
| Tables | 31 with explicit columns and 697 numeric cell values |
| Inferences | 41 relied on an unstated premise, identified in 24 cases. Another 130 were unchecked. |
| Potential contradictions | 515 pairs, all excluded by qualifications in the text |
| Reported errors | Six numerical discrepancies |
| Time per article | 46 seconds to 11 minutes. Eight took about two minutes or less. |

Five discrepancies concerned columns whose values did not add up to
the totals reported in one table. In one column the 13 cells added up
to 212 and the total read 224. Another article cited a table value
as 484630 when the cell contained 485253. The check excludes ranges
and upper bounds from sums of percentages. An earlier version
incorrectly combined “5% to 20%” and “up to 70%” as shares of one
whole.

The six discrepancies correspond to two of the 127 annotated issues,
both numerical. In three other cases the tool identified the same
conclusion as depending on an unstated premise, without identifying
the reason. It missed the remaining 122 issues.

- Of 38 numerical issues, two were detected. Others required evaluating
  formulas or comparing values across sentences or tables without an
  explicit reference.
- The 20 potential contradictions used different wording.
- The 41 claims involving hidden premises or unsupported conclusions
  occurred in unchecked steps. Among all 130 unchecked steps, 88 had a
  sentence the grammar could not parse and 19 exceeded a hundred
  combinations of logical forms.

| Extraction or comparison | Result |
| --- | --- |
| Distinct formulas | 1,061, of which 212 were at least partially interpreted |
| Numbers included in the checks | 345 from formulas in addition to 607 from the text |
| Numeric table cells | 697, compared with 573 before handling negative values |
| Footnotes extracted as separate sentences | 33 of 33 |
| User-defined macros | 39 of 47 definitions recognised, 140 expansions |
| Different values for the same quantity | Seven candidates, all false positives |
| Additional errors identified from formulas | None |
| Candidate match by numeric proximity | One, 58.9% in the abstract and 0.579 in the table |
| Matches inferred from headings without a table reference | None |

The abstract used English and shared no heading words with the table.
The report listed the two close values for inspection without labelling
them as an error. The parser could not interpret 849 formulas involving
fractions, expressions in indices and custom notation. Other gaps include
layout commands and macro definitions with an optional argument.

## JSON output

`--json` writes the report as JSON. The default name for an input file
`article.tex` is `article.argue.json`. Use `--out` to choose a different
path.

```bash
flang run-script argue:article -- docs/examples/argue/service.txt --json --out report.json
```

The top-level fields: `summary`, `theses`, `steps`, `failures`,
`implied_premise_steps`, `map`, `assumptions`, `glossary`, `readers`,
`dropped`, `skipped`, `tables`, `outside_article_text`, `uncovered_markers`,
`boundary`. The option `--projections` adds the field `projections`. A step
looks like this:

```json
{"conclusion": "6", "premises": ["5"], "kind": "авторитет", "verdict": "fails", "missing_premise": "если пользователи_называют_надёжным(Архив), то отвечает_на_каждый(Архив)", "in_circle": false, "rests_on_weak_steps": "[6] из [5]"}
```

The verdicts of a step: `follows`, `fails`, `clash` (the premises contradict
each other), `none` (no premises), `undecided`. A judgment in `theses` has the
field `origin`, its line `источник:`; a sentence in `readers.sentences` has
the field `origins`. The words the dictionary does not have are listed in
`readers.introduced_words`.

A step in `projections.steps` looks like this:

```json
{"markup_line": 21, "conclusion": "3", "premises": ["1", "2"], "answer": "some", "answer_words": "следует при некоторых прочтениях", "reason": "", "combinations": 2, "follows": 1, "fails": 1, "premises_clash": 0, "undecided": 0, "too_large": 0, "details": ["цитата [1], прочтение 1 `дышать(кит)`: не следует", "цитата [1], прочтение 2 `все x: если кит(x), то дышать(x)`: следует"]}
```

The answers: `any`, `some`, `none`, `unchecked`. When the check by readings
did not start, the reason stands in `projections.fault`.

## Time and limits

The sample took about 30 seconds, including 18 seconds to check the
inferences. For twelve articles of 7,000 to 25,000 characters with
existing markup, times ranged from about 80 seconds to ten minutes.
Half took four minutes or less. The reports occupied 36 to 144 KB.

On the first run, flang translates the sentence parser to C and
builds it with `cc`. In the benchmark, translation took about
90 seconds and up to 3.7 GB of memory. Compilation took about
30 seconds. The executable stays in `.flang-cache/argue` until the
sources change. Without `cc`, interpreting the parser may take several
minutes per quotation.

The `--projections` option added 11 to 23 seconds per article.
Generating markup with `claude -p` took about 30 seconds for an
article of 7,000 characters and about five minutes for an article of
25,000 characters split into three parts.

The time of checking the steps stands in the report itself, in the section
«Коротко», and the command prints the whole time as its last line.

The command watches every step. When the check of one step, or the search for
contradictions of one judgment, runs longer than five minutes or hits the
memory limit, that place is left out and the check goes on. The report lists
what was left out in the section «Не досчитано».

| Environment variable | What it sets | Default |
| --- | --- | --- |
| `FLANG_ARGUE_UNIT_SECONDS` | time for one step or one judgment | 300 |
| `FLANG_ARGUE_MEMORY` | memory of the check | 16G |
| `FLANG_ARGUE_KERNEL_SECONDS` | time of the kernel for one proof | 600 |

Use `--jobs <number>` to set the number of proofs checked
concurrently. The default is eight.

## The markup format

| Line | Meaning |
| --- | --- |
| `понятие кит(x): пояснение` | a property of a thing |
| `понятие старше(x, y): пояснение` | a relation between two things |
| `понятие дождь: пояснение` | a whole statement |
| `имя Сократ, Моби` | the things the text names |
| `величина спрос, запас: пояснение` | numbers that are compared |
| `неотрицательная величина доля: пояснение` | a number that is never below zero |
| `[N] форма` | a numbered judgment |
| `цитата: слова текста` | where the judgment comes from; required |
| a second line `цитата:` | the judgment is put together from two places of the text; each quote is compared with the text |
| `сила: как правило` | the judgment is said with a reservation; a firm conclusion does not follow from such a premise |
| `источник: грамматика` | who wrote the judgment: `грамматика`, `грамматика, вариант 2` or `модель` |
| `вариант: другая форма` | another reading of the same quote; does not change the check |
| `почему: несколько слов` | why this form was chosen; does not change the check |
| `термин: слово = смысл` | the sense a word has in this quote |
| `определение: слово = смысл` | the same for the sentence where the author defines the word |
| `вывод [N] из [M], [K]` | a step of the reasoning |
| `вывод [N] из [M]: корреляция` | a step with its kind |
| `не суждение: слова текста` | a sentence with a word of inference that states nothing; it is not judged |
| `# текст` | a comment |

A logical form is written in words: `не` (not), `и` (and), `или` (or),
`если …, то …` (if … then …), brackets, `все x:` (for all x) and `есть x:`
(there is x). Examples: `все x: если кит(x), то не рыба(x)`,
`есть x: кит(x) и белый(x)`, `если дождь, то мокро`, `старше(Анна, Борис)`.
Quantifiers stand in front of the form, and the kind of quantifier may change
once: `все x: есть y: если студент(x), то наставник(x, y)`.

Numbers and declared quantities are compared with the signs `<`, `<=`, `=`,
`!=`, `>`, `>=` or with the words `меньше`, `не больше`, `равно`, `не равно`,
`больше`, `не меньше`: `спрос < запас`, `доля >= 50 %`,
`выручка_2021 = 1,12 * выручка_2020`. Quantities can be added, subtracted,
and multiplied or divided by a number.

The form `причина: если курит, то болеет` says that one thing causes the
other. As a premise it works as a plain condition. As a conclusion it follows
only from a judgment about the same cause: a cause is not derived from two
features that occur together.

The kind of a step is written after the colon in the line `вывод`. A step
without a kind is claimed to be a strict inference.

| Kind | What the step is |
| --- | --- |
| `обобщение` | from examples to all cases |
| `корреляция` | from two features that occur together to a cause |
| `авторитет` | from somebody's opinion to the claim itself |
| `определение` | an inference by the definition of a word; judged as a strict one |
| `значимость` | from statistical significance to an effect |
| `выборка` | from those examined to everybody |
| `правдоподобие` | the conclusion or a premise is said with a reservation: "probably", "as a rule" |
| `допущение` | the conclusion rests on a general rule the text does not state |
| `объяснение` | the author explains why something happened and does not prove it; it is not judged |

## What the kernel judges and what it does not

It judges:

- forms without quantifiers over statements and over named things;
- forms with quantifiers in front: of one kind (`все x, y: …`, `есть x: …`)
  and with one change of kind (`все x: есть y: …`, `есть y: все x: …`);
- notions of one place, of two and of more;
- comparisons of numbers and declared quantities with addition, subtraction,
  and multiplication and division by a number;
- a large step: flang cuts its proof into parts of two or three elementary
  statements, and the kernel checks every part.

It does not judge:

- a step that, after the things are substituted, has more than 40 elementary
  statements;
- a step where the substitution gives more than 600 combinations of things;
- a step with comparisons that has more than three quantities or more than
  four different comparisons;
- a form where the kind of quantifier changes more than once, and a comparison
  where one quantity is multiplied by another: markup containing them is rejected,
  and the message names the line;
- the truth of the premises: only the link between premises and conclusion is
  checked;
- a contradiction between three or more judgments when no two of them
  contradict each other and they are not the premises of one step.

A step past one of the first three limits gets the answer «ядро не решило»,
and the section «Ядро не решило» names the reason:

```
- [20] из [17], [18], [19]: предел: доказательство шага на 3 простых высказываний не делится на части, посильные ядру.
```

A step has three answers. «Следует»: the
kernel accepted every part of the proof. «Не следует»: a case was found on
which the kernel computed the premises true and the conclusion false. «Ядро
не решило»: there is neither. The proof and the counterexample are searched
for apart, so a failed search never turns into «следует» or «не следует».

flang expands a quantifier itself: it puts every thing named in the step in
place of the variable. The kernel receives a formula without quantifiers. In
a form with a change of quantifier kind the named things are sometimes not
enough for a proof nor for a counterexample; the answer is then «ядро не
решило».

## Interpreting the results

- The kernel checks the inference from the stated premises. The premises
  themselves can be false.
- The report places the quoted text next to its logical form. Compare
  them. A quotation can be exact even if the form misrepresents it.
- A report can miss an error. Check which steps were left unverified and
  which sentences the markup omitted under «Кем прочитано».
- The main conclusion and assumption are selected by counting steps. The
  author may have intended another conclusion to be central.

## Validating a markup file

Use `flang run-script argue -- text.txt` when editing a markup file by
hand. A quotation missing from the source stops the check immediately.
This shorter report omits the argument map, assumptions and glossary.

## What is checked about the tool itself

| Command | Scope |
| --- | --- |
| `flang run-script argue:probe` | 40 expectations for texts with existing markup. |
| `flang run-script argue:article:probe` | 227 expectations for article extraction, alternative readings, analysis without markup, contradictions, numbers, tables and formulas. |

The article tests process each input once and run up to eight in parallel,
subject to available memory. One run with eight workers took about four
minutes. The separate timing and coverage measurements above used
external collections. The repository excludes those articles, so these
commands cannot reproduce the measurements.

## English arguments

For short arguments in English, run the `Judge` plan from the root of
the repository. It accepts a plain text file with a path relative to
the repository root. The English plan and the Russian article
analyser have separate interfaces. It requires neither a `.claims` file nor an external
markup command.

```bash
bootstrap/flang io flang/proof/probes/english-reasoning/run.fscript \
  --plan Judge --max-steps 100000000000 -- \
  flang/proof/probes/english-reasoning/texts/affirming-the-consequent.txt
```

The file contains “All men are mortal. Socrates is mortal. Therefore,
Socrates is a man.” The conclusion does not follow. An individual could
be mortal without being a man. The command exits with code 1. The
report identifies `affirming-the-consequent` and gives the counterexample
`socrates: man = no, mortal = yes`.

To compare outcomes, substitute another filename from the same directory.

| File | Verdict | Exit code | Explanation |
| --- | --- | --- | --- |
| `barbara.txt` | `follows` | 0 | All men are mortal and all Greeks are men, so all Greeks are mortal. |
| `affirming-the-consequent.txt` | `does-not-follow` | 1 | The premises allow a counterexample. |
| `popularity.txt` | `not-judged` | 3 | The premise uses `most`, which the translator cannot represent. |

`flang io` wraps the report in JSON. On success, decode the JSON string
in `result` on standard output. For the other two examples, read the
JSON diagnostic on standard error and decode its `error` string. Progress
messages may precede the diagnostic. The diagnostic codes are
`FLANG_REASONING_DOES_NOT_FOLLOW` and `FLANG_REASONING_CANNOT_LOOK`,
respectively.

The report includes `premises`, `conclusion` and `verdict`. Check
`unparsed` for unsupported statements and `fallacy` for a possible error
in the argument. `map.claims` and `map.arguments` describe the argument
structure. `map.graph` contains the nodes and edges, and `map.mermaid`
contains the diagram source.

The analyser recognises markers such as `therefore` and `because`,
categorical statements with `all`, `no` or `some` and simple
`if … then …` arguments. A marker can identify a proposed inference
without establishing its validity. Quantifiers such as `most`, `many`
and `few` are outside this model. A compound premise such as
`since A and B, C` can be split incorrectly. Check the extracted claims
and the [sentence analysis](russian-grammar.html#english-words-and-sentences)
before interpreting the verdict.

For programmatic use, `flang/ct/english/argument.flang` exposes
`«Kernel program of»`, `«Reasoning json»` and `«Reasoning words»`.
These functions accept `en` as their language code. For other codes,
the first returns an empty program and the report functions explain
why the argument was left unjudged.

## Further

- [How it is proved](how-proofs-work.html) — what "proved by the kernel" means.
- [What the kernel proves by itself](what-the-kernel-accepts.html) — the limits of the kernel for programs.
- [Pregroup grammar for Russian](russian-grammar.html) — how flang parses a Russian sentence.
