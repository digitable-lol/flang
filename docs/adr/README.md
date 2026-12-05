# Решения (ADR)

Одно решение — один файл: задача, решение, что оно ломает, как проверить. Номер в имени файла
и в заголовке совпадает, это стережёт `bootstrap/flang run-script adr:numbers`.

Текст решения после принятия не переписывается. Меняется только строка «Состояние»:
решение, которое отменили, получает «заменено ADR-NNNN» или «снято» и довод.

## Что значат столбцы

**Статус** — судьба решения:

- **предложено** — слова владельца о принятии в записи нет;
- **принято** — владелец принял, его слова или дата стоят в строке «Состояние»;
- **заменено** — действует другое решение, оно названо в последнем столбце;
- **снято** — отменено без замены (ADR-0262).

**Исполнено** — есть ли решённое в дереве выпуска 0.7.34 (сверено 10 ноября 2026):

- **да** — код, пробы или прибор, названные решением, лежат в дереве;
- **частично** — часть лежит, остаток назван в строке «Состояние» или в открытых задачах;
- **нет** — кода нет;
- **—** — исполнять нечего: решение описывает положение дел либо заменено;
- **?** — не сверялось.

«Да» значит, что названное лежит в дереве, а не что каждый пункт раздела «Как проверить»
прогнан заново.

## Указатель

| № | Решение | Статус | Исполнено | Заменено |
|---|---|---|---|---|
| 0002 | [Исходящее соединение: словарь эффектов открывает сокет наружу](0002-outbound-connection.md) | принято | да |  |
| 0003 | [Своя машина пишется: решение «печатать в BEAM вместо своей» отменено](0003-own-machine-instead-of-emitting-to-beam.md) | принято | частично |  |
| 0004 | [Октеты в словаре эффектов: список чисел, а не строка](0004-octets-in-the-effects-dictionary.md) | предложено | да |  |
| 0005 | [Своя машина — это вычислитель с паузой, а не новый рантайм: замер и предложение](0005-preemption-and-hot-swap-in-the-evaluator.md) | предложено | нет |  |
| 0006 | [Октеты у файлов: вторая октетная пара и отказ вместо тихой порчи](0006-octets-for-files.md) | предложено | да |  |
| 0007 | [Шифрование берётся поручением внешнему хозяину, а не своим кодом](0007-encryption-by-request-to-an-external-host.md) | заменено | — | [ADR-0101](0101-the-binary-host-speaks-tls-with-the-printed-language-client.md) |
| 0008 | [Граница слоёв: flang решает, хозяин ждёт — и словарь поручений остаётся единственным выходом наружу](0008-layer-boundary.md) | предложено | ? |  |
| 0009 | [Задачи над языком живут в репозитории, по одной в файле](0009-tasks-live-in-the-repo.md) | принято | да |  |
| 0010 | [Что выпуск 0.7.0 обещает не сломать в разделе 0.x](0010-compatibility-promise-for-0-x.md) | предложено | ? |  |
| 0011 | [Служба на flang стоит на шести поручениях соединения: соединение процессом не делаем, шлюза наружу не заводим](0011-a-service-stands-on-the-order-dictionary.md) | предложено | ? |  |
| 0012 | [Корни доверия — довод программы, а не постоянная языка; умолчание двоичного хозяина — системный список](0012-trust-roots.md) | предложено | ? |  |
| 0013 | [Типизированный узел вводится дверью на границе слоя, а не заменой «Значения»: перевод внутрь и наружу, побайтовая печать остаётся у json.flang](0013-a-typed-node-enters-through-a-door-at-the-layer-boundary.md) | предложено | нет |  |
| 0014 | [Язык доказательств: шаг получает право нести промежуточный факт](0014-proof-language.md) | принято | частично |  |
| 0015 | [Одна мера у строки: поиск ходит по границам знаков, а не по представлению](0015-one-measure-for-strings.md) | предложено | да |  |
| 0016 | [Три расширения у программы: `.flang`, `.fp` и `.фп`](0016-three-file-extensions.md) | принято | частично |  |
| 0017 | [Живучесть пишется мерой и названным допущением, а не временной логикой](0017-liveness-without-temporal-logic.md) | принято | да |  |
| 0018 | [Расширения имени файла — один список, и `.фланг` в нём есть](0018-file-extensions-are-one-list.md) | принято | частично |  |
| 0019 | [К идущей программе подключаются сигналом, и отвечает ХОЗЯИН: ни нового слова, ни нового поручения, программа об этом не знает](0019-the-host-answers-the-signal-not-the-program.md) | предложено | да |  |
| 0020 | [Корень хранилища отделяет язык от оснастки: стенд уезжает в `tools/`, браузерные образцы — в `packaging/`](0020-the-root-separates-the-language-from-the-tooling.md) | заменено | — | слово владельца 11 сентября 2026 |
| 0021 | [Пакеты ставятся из сети, а собираются из замка: менеджер пишется в `scripts/`, язык не трогается](0021-packages-are-installed-over-the-network-and-locked-locally.md) | заменено | — | [ADR-0214](0214-a-package-is-a-link-with-a-hash-and-there-is-no-registry.md) |
| 0022 | [Факт о типе едет в записи ВЫВОДОМ, а не именем правила](0022-a-type-fact-travels-as-a-derivation.md) | предложено | да |  |
| 0023 | [Подделки живут отдельным набором, а не в корпусе метрики](0023-forgeries-live-in-a-set-not-in-the-metric-corpus.md) | принято | да |  |
| 0024 | [Файл настроек `.flangrc`, и язык вывода отделяется от языка записи](0024-the-settings-file-and-the-language-of-output.md) | предложено | да |  |
| 0025 | [Потолок уходит из типа и становится обязательством, которое доказывают](0025-the-ceiling-leaves-the-type-and-becomes-an-obligation.md) | предложено | ? |  |
| 0026 | [Кванторы над произвольными типами — это правка ядра и проверяющей программы, а не надстройка](0026-quantifiers-over-any-type-are-a-kernel-change.md) | принято | да |  |
| 0027 | [Разбор цели по условию (семейство Р) печатается ядром блоком `вывод` и переигрывается проверяющей программой сличением](0027-case-analysis-prints-as-a-derivation-and-is-replayed.md) | принято | да |  |
| 0028 | [`fmath` — библиотека доказательств О ПРОГРАММАХ, а не второй mathlib](0028-fmath-is-a-proof-library-for-programs-not-a-mathlib.md) | принято | частично |  |
| 0029 | [Арифметика под условием (Е-5): остаток целого и дно произведения переигрываются проверяющей программой сличением](0029-arithmetic-under-a-guard-is-replayed-by-matching.md) | принято | да |  |
| 0030 | [Печатник доказывает КАЖДЫЙ СВОЙ ЗАПУСК, а не себя целиком](0030-the-printer-proves-each-run-not-itself.md) | принято | частично |  |
| 0031 | [Сертификация — это процесс, а не свойство языка](0031-certification-is-a-process-not-a-property-of-the-language.md) | предложено | — |  |
| 0032 | [Из четырёх просьб владельца одна — недостающее правило, три — другие логики](0032-one-missing-rule-and-three-other-logics.md) | предложено | да |  |
| 0033 | [«Завершится» и «завершится не позже чем за N» — разные теоремы: первая у нас доказана, вторая есть анализом и в запись доказательства не доезжает](0033-termination-is-not-a-bound-on-steps.md) | предложено | да |  |
| 0034 | [Поведение при отказе сегодня описывается, а не доказывается: отказ приходит данными, множество отказов процесса закрыто, а утверждения о них высказать нечем](0034-hardware-failure-is-described-not-proved.md) | предложено | да |  |
| 0035 | [Проводник печатает строки потоком, и потому flang-tui в него не едет](0035-the-tutor-streams-lines-so-flang-tui-stays-out.md) | принято | да |  |
| 0036 | [Точное целое — это новый ВИД значения, а не новое имя типа](0036-an-exact-integer-is-a-new-kind-of-value-not-a-new-name.md) | принято | да |  |
| 0037 | [Второй порядок в этом языке — конечная конъюнкция над ярлыками функций, и ему не хватает трёх правил, а не новой логики](0037-second-order-is-a-finite-conjunction-over-function-tags.md) | предложено | да |  |
| 0038 | [Предусловие снимается выводом, который печатается в запись и переигрывается, — и входит в долю доказанного](0038-a-precondition-is-discharged-by-a-printed-derivation.md) | предложено | да |  |
| 0039 | [Закон категорной поверхности — утверждение о всех значениях носителя; сетка — только поиск контрпримера](0039-a-law-of-the-category-surface-is-a-statement-about-the-carrier.md) | предложено | да |  |
| 0040 | [Упрощатель переписывает цель доказанными равенствами, печатает каждый шаг и не добавляет доверия](0040-a-simplifier-rewrites-by-proved-equalities-and-prints-every-step.md) | предложено | да |  |
| 0041 | [У языка появляется механизированная семантика, а у сверщика — теорема состоятельности относительно неё](0041-the-checker-is-proved-sound-against-a-mechanised-semantics.md) | предложено | да |  |
| 0042 | [Двенадцать последних мест доли получают правила, а не исключения из знаменателя; семя перепечатывается одной партией](0042-the-last-twelve-places-get-rules-not-exceptions.md) | принято | да |  |
| 0043 | [Скрипт носит расширение `.fscript`, программа — `.flang`](0043-a-script-file-carries-the-fscript-extension.md) | принято | частично |  |
| 0044 | [Логика во времени, эффекты и процессы: 414 мест сосчитаны, три шага получают цену по файлам и одну строку бюджета сверщика](0044-time-effects-and-processes-are-counted-before-they-get-rules.md) | принято | ? |  |
| 0045 | [`flang run` и `flang io` печатают вердикт о доказанности и без `--на-веру` не запускают недоказанную программу](0045-run-and-io-print-the-verdict-and-refuse-an-unproved-program.md) | принято | да |  |
| 0046 | [Каталог доказательств называется по-английски и разложен по родам](0046-the-proof-directory-is-named-in-english.md) | принято | да |  |
| 0047 | [Силлогизму даётся одно слово поверхности, а не четыре](0047-a-syllogism-gets-one-surface-word-not-four.md) | принято | да |  |
| 0048 | [Ссылка на доказанное утверждение уже есть — и упирается в границу файла](0048-a-lemma-reference-exists-and-stops-at-the-file-boundary.md) | предложено | нет |  |
| 0049 | [Короткие команды проекта записаны в `.flangrc`, и зовёт их сам двоичный](0049-short-commands-live-in-the-settings-file.md) | принято | да |  |
| 0050 | [Рассуждение пишется объявленными словами и закрытым набором предложений](0050-a-reasoning-is-written-as-declared-words-and-fixed-sentences.md) | предложено | да |  |
| 0051 | [Ядро доказательств помнит ответы своих чистых функций внутри одного прогона](0051-the-proof-kernel-remembers-pure-calls-within-one-run.md) | принято | да |  |
| 0052 | [Блок текста `"""` снимает общий отступ](0052-a-text-block-literal-strips-its-common-indentation.md) | принято | да |  |
| 0053 | [Длина строки и глубина ветвлений — пределы в `.flangrc`, и меряет их `flang lint`](0053-line-length-and-conditional-depth-are-limits-in-the-settings-file.md) | принято | да |  |
| 0054 | [Профиль в `.flangrc` выбирает, какие модули библиотеки ввозятся](0054-a-profile-in-the-settings-file-selects-library-modules.md) | принято | да |  |
| 0055 | [Пресет роли называется в файле настроек проекта, а нужды пакета — в его манифесте](0055-a-role-preset-is-named-in-the-project-settings-not-in-the-package-manifest.md) | предложено | нет |  |
| 0056 | [Замеры кванторов в ADR-0026 и цены законов в ADR-0032 отстали: шаги 1 и 2 сделаны, а цена законов — не сорок правил, а ввоз в замыкание](0056-the-quantifier-and-law-measurements-of-two-decisions-are-stale.md) | предложено | ? |  |
| 0057 | [Ход доказательства печатается как рассуждение, которое человек читает](0057-a-derivation-is-printed-as-a-reasoning-a-human-reads.md) | предложено | да |  |
| 0058 | [Чужой язык входит недоверенным переводчиком, а не разборщиком в языке](0058-a-foreign-language-enters-through-an-untrusted-translator.md) | принято | да |  |
| 0059 | [Реестр — это ведомость имён, а не склад кода; разрешение версий сдаётся прогоном](0059-the-registry-is-a-ledger-of-names-not-a-store-of-code.md) | заменено | — | [ADR-0214](0214-a-package-is-a-link-with-a-hash-and-there-is-no-registry.md) (в части) |
| 0060 | [Русская морфология наполняет словарь, а объявление становится уточнением](0060-russian-morphology-fills-the-dictionary-and-the-declaration-becomes-a-correction.md) | принято | да |  |
| 0061 | [Предел чужому процессу называет ПОРУЧЕНИЕ, а убивает по нему ХОЗЯИН: новый вариант, а не новое поле, и ни одного нового полномочия](0061-killing-a-process-and-bounding-its-resources.md) | предложено | да |  |
| 0062 | [Точное дробное — пара точных целых, сокращённая при каждом действии; деление над ним определено, остаток над точным целым тоже](0062-an-exact-fraction-is-a-pair-of-exact-integers-reduced-at-the-action.md) | предложено | да |  |
| 0064 | [У каждого приёма проверяющей программы есть теорема состоятельности в Lean либо строка долга с номером задачи, и это стережёт прибор, а не проза](0064-every-checker-move-has-a-lean-theorem-or-a-named-debt-row.md) | предложено | да |  |
| 0067 | [Выпуск несёт готовые двоичные для четырёх троек из одного семени](0067-the-release-ships-binaries-for-four-triples-from-one-seed.md) | предложено | да |  |
| 0072 | [Нормальный параллелизм — это пул процессов без общей памяти, параллельный `отобразить` над тотальной функцией и свёртка только по доказанному моноиду](0072-normal-parallelism-is-the-pool-the-pure-map-and-a-proved-monoid.md) | предложено | да |  |
| 0073 | [Доказанным считается то, что проиграл сверщик; вердикт на слове ядра называется отдельно](0073-a-verdict-counts-as-proved-only-when-the-checker-replays-it.md) | предложено | да |  |
| 0074 | [Целая часть точного дробного — встроенная форма `целая часть`](0074-the-integer-part-of-an-exact-fraction-is-a-built-in-form.md) | предложено | да |  |
| 0075 | [Свободное утверждение получает индукцию по отрезку, строгий порядок над целым ужимается на единицу, конечная сумма перебирается ядром](0075-a-free-statement-gets-segment-induction-integer-tightening-and-enumeration.md) | предложено | да |  |
| 0076 | [Вторая реализация проверяющей программы написана на Lean 4](0076-the-second-record-checker-is-written-in-lean.md) | предложено | да |  |
| 0077 | [Хозяин выдаёт случайные октеты из системного источника](0077-the-host-hands-out-octets-from-the-system-random-source.md) | предложено | да |  |
| 0078 | [TLS 1.3 собран на языке и работает напечатанным, а `«Запросить»` по https остаётся за curl](0078-tls-1-3-is-assembled-in-the-language-and-runs-printed.md) | предложено | да |  |
| 0080 | [Кеш доказательств помнит ответы чистых функций ядра между прогонами](0080-a-proof-cache-remembers-pure-calls-across-runs.md) | предложено | да |  |
| 0081 | [Напечатанный код следует канону своей цели](0081-printed-code-follows-the-canon-of-its-target.md) | предложено | да |  |
| 0083 | [Цена функции известна до прогона: граница шагов и памяти от размеров входа, переведённая в секунды и байты названной машины](0083-cost-is-known-before-the-run.md) | предложено | да |  |
| 0084 | [Ядро переписывает цель доказанными равенствами, квантор раскрывается внутри формулы, свидетель ищется среди подтермов цели](0084-the-kernel-rewrites-a-goal-by-proved-equality-and-a-quantifier-opens-inside-a-formula.md) | предложено | да |  |
| 0085 | [Универсальные конструкции на категорной поверхности — объявленные конусы с законом единственности](0085-universal-constructions-on-the-category-surface-are-declared-cones-with-a-uniqueness-law.md) | предложено | да |  |
| 0086 | [\| `yoneda-preorder.flang` \| 261 \|\| `maybe-forgetful-adjunction.flang` \| 493 \| 30 \| 42 \| 3 \| 4 \| 2 (1 + 1) \| 4 (треугольники) \| код 2 \| 42/42 \|\| `mon-free-forgetful.flang` \| 437 \| 26 \| 39 \|# ADR-0086. Сопряжение — это объявленные единица и коединица с треугольными тождествами как законами; представимый функтор — это hom-функтор](0086-an-adjunction-is-a-declared-unit-and-counit-with-the-triangle-identities-as-laws.md) | предложено | да |  |
| 0087 | [Моноидальная структура — объявленный бифунктор с единичным объектом, пятиугольник и треугольник — законы о носителе; монада — моноид в эндофункторах](0087-a-monoidal-structure-is-a-declared-bifunctor-with-unit-and-the-pentagon-and-triangle-as-laws.md) | предложено | да |  |
| 0088 | [Двоичный судит каждый объявленный закон категорной поверхности или называет поимённо тот, который судить не умеет](0088-the-binary-judges-every-declared-law-of-the-category-surface-or-names-the-one-it-cannot.md) | предложено | да |  |
| 0090 | [Помощник ввезённой функции связывается в её модуле, а тёзка из другого файла — отказ связывания, не перекрытие](0090-a-helper-of-an-imported-function-binds-in-its-own-module-or-the-link-refuses.md) | предложено | да |  |
| 0092 | [Доказанное постусловие-равенство переписывает свой вызов, а ведомость называет порядок переписки](0092-a-proved-equality-postcondition-rewrites-its-call-and-the-ledger-names-the-order.md) | предложено | да |  |
| 0093 | [Спуск объявленной меры выводится ядром или отвергается при проверке, а сторож остаётся только там, где спуск взят на веру](0093-the-declared-measure-is-proved-by-the-kernel-or-refused-and-the-guard-stays-only-on-faith.md) | предложено | да |  |
| 0094 | [Квантор под связкой доказывается и вкладывается, а негодный названный свидетель отказывается — не опровергая существования](0094-a-quantifier-under-a-connective-is-proved-and-a-wrong-named-witness-is-refused.md) | предложено | да |  |
| 0095 | [Законы кольца — одно правило над точным целым, а над «число» — отказ с причиной](0095-ring-laws-are-one-rule-over-the-exact-integer-and-a-refusal-with-a-cause-over-number.md) | предложено | да |  |
| 0096 | [Вторая реализация сличителя — читатель записи на Lean, доведённый до вердикта; расхождение двух сличителей — находка, а не правка под ответ](0096-the-second-checker-is-the-lean-reader-and-a-disagreement-is-a-finding.md) | предложено | да |  |
| 0097 | [Доверенная база сверщика растёт вместе с его правилами, и потолок двигает этот документ; сторож таблиц идёт в CI](0097-the-trusted-base-of-the-checker-grows-with-its-rules-and-the-tables-guard-runs-in-ci.md) | предложено | да |  |
| 0098 | [Ядро читает условие ветви фактом в обеих половинах и сравнивает два литерала само](0098-the-prover-reads-the-branch-condition-and-compares-two-literals.md) | предложено | да |  |
| 0099 | [Объявленные типы держатся на входе напечатанной программы во всех целях и у `flang run`; примеры перед печатью — следующим шагом](0099-declared-types-hold-at-the-cli-of-every-target.md) | предложено | да |  |
| 0100 | [План печатается в C, Go, Rust и Python и исполняется прогонщиком цели](0100-a-plan-prints-into-c-go-rust-and-python-and-runs-from-the-runner.md) | предложено | да |  |
| 0101 | [Двоичный хозяин говорит по TLS клиентом на языке, напечатанным в него, и умеет датаграммы](0101-the-binary-host-speaks-tls-with-the-printed-language-client.md) | предложено | да |  |
| 0102 | [Компилятор отвечает на языке файла настроек: каталог шаблонов по коду, код FLANG_* прежний](0102-the-compiler-answers-in-the-language-of-the-settings.md) | предложено | да |  |
| 0103 | [Сверщик переигрывает ссылку на постусловие с ограничением, цель, равную ограничению, и шаг «по предположению» у теоремы над постусловием](0103-the-checker-replays-what-it-took-on-the-kernel-word.md) | предложено | да |  |
| 0104 | [Сличитель перевода переигрывает сторож меры по его закрытой форме](0104-the-translation-matcher-replays-the-measure-guard-by-its-closed-shape.md) | предложено | да |  |
| 0105 | [Строка с открытой круглой скобкой продолжается до закрывающей](0105-a-line-with-an-open-parenthesis-continues-to-its-close.md) | предложено | да |  |
| 0106 | [Формула с кванторами и LaTeX входит и выходит через недоверенный переводчик](0106-a-formula-enters-and-leaves-through-an-untrusted-notation-translator.md) | предложено | да |  |
| 0107 | [Оба сверщика переигрывают квантор под связкой по исходнику, и правило записи на таком месте — довод](0107-the-checkers-replay-a-quantifier-under-a-connective-from-the-source.md) | предложено | да |  |
| 0108 | [Двоичный сверяет устройство категорий и стрелок и прогоняет примеры блока `закон`](0108-the-binary-judges-the-shape-of-categories-and-runs-the-examples-of-a-law.md) | предложено | да |  |
| 0109 | [Грамматика русского — прегруппа, записанная на flang](0109-russian-grammar-is-a-pregroup-written-in-the-language.md) | предложено | да |  |
| 0112 | [Целые фиксированной ширины и битовые операции живут в самом языке](0112-fixed-width-integers-live-in-the-language.md) | предложено | да |  |
| 0115 | [Код возврата `check --proof` называет то, что доказано](0115-the-exit-code-of-a-proof-check-names-what-was-proved.md) | предложено | да |  |
| 0118 | [Правило показывают на ревью таблицей поведения и её диффом](0118-a-rule-is-reviewed-by-the-table-of-its-behavior-and-its-diff.md) | предложено | да |  |
| 0121 | [Закон объявления — утверждение, которое ядро судит обо всех значениях носителя; сетка остаётся поиском контрпримера](0121-a-declared-law-is-a-statement-the-kernel-judges-for-every-value.md) | предложено | да |  |
| 0124 | [Печать в C проверяется на каждой программе дважды: по устройству и по контракту; рантайм держится таблицей контрактов](0124-the-c-print-is-checked-per-program-by-structure-and-by-contract.md) | предложено | да |  |
| 0125 | [Свойства во времени: «всегда» доказывается инвариантом, «когда-нибудь» — мерой при названной справедливости, конечные модели перебираются целиком](0125-properties-over-time-are-invariants-and-measures-and-finite-models-are-explored.md) | предложено | да |  |
| 0126 | [Законы категорий: две работы закрывают свою часть, остаток назван и получает свои этапы](0126-category-laws-close-in-two-works-and-the-remainder-is-named.md) | предложено | да |  |
| 0127 | [Каждый ход половины в сверщике на C имеет теорему в Lean, и доверенная база растёт на эти ходы](0127-every-half-move-of-the-checker-has-a-lean-theorem.md) | предложено | да |  |
| 0130 | [Теоремы о всякой категории проверяются как равенства путей](0130-abstract-category-theorems-are-checked-as-path-equalities.md) | предложено | да |  |
| 0133 | [Ядро разворачивает вызов на выписанном конструкторе: своё поле не сводится дважды, приписанное — звено, вложенный разбор разносится, «любое» даёт посылку](0133-the-kernel-unfolds-a-call-on-a-built-constructor.md) | предложено | да |  |
| 0136 | [Эталон — семантика flang на Lean; проверяющая программа на Lean доказывается против него, программа на C остаётся быстрым путём со сверкой](0136-a-reference-semantics-in-lean-is-the-yardstick-for-the-checker-and-the-print.md) | предложено | да |  |
| 0139 | [Круг вызовов завершается по изменению размера](0139-a-cycle-of-calls-terminates-by-size-change.md) | предложено | да |  |
| 0145 | [Развёртка ставит доводы вызова на места параметров; ходы записи вне доказанной модели названы](0145-unfolding-substitutes-call-arguments-and-the-ceiling-grows.md) | предложено | да |  |
| 0148 | [Оболочка судит утверждения и силлогизмы](0148-the-shell-judges-statements-and-syllogisms.md) | предложено | да |  |
| 0149 | [Вызов связывается там, где его связал бы свой модуль, а тёзка в одной программе — отказ](0149-a-call-binds-where-its-module-binds-it-and-a-namesake-is-refused.md) | предложено | да |  |
| 0151 | [Страница — это проза и вставки из кода; сборка вставляет, проверка краснеет на расхождении](0151-a-page-is-prose-plus-inserts-taken-from-the-code.md) | предложено | да |  |
| 0154 | [Текст по Юникоду пишется на flang из базы символов, а ICU — эталон, а не зависимость](0154-unicode-text-is-written-in-flang-from-the-character-database.md) | предложено | да |  |
| 0155 | [Песочница исполняет двоичный компилятор, собранный в WebAssembly, прямо во вкладке](0155-the-playground-runs-the-compiler-as-webassembly-in-the-tab.md) | предложено | да |  |
| 0160 | [Сверщик читает то, что доказывает ядро; три дыры закрыты, потолок растёт](0160-the-checker-reads-what-the-kernel-proves-and-the-ceiling-grows.md) | предложено | да |  |
| 0163 | [Напечатанный C проверяется по каждой функции против эталонной семантики: перебором всей области, где она конечна, иначе символьно, иначе на свидетелях](0163-the-printed-c-is-validated-function-by-function-against-the-reference.md) | принято | частично |  |
| 0165 | [«Всегда» над конечной моделью процессов перебирается до границы и никогда не называется доказанным](0165-always-properties-of-a-finite-process-model-are-explored-to-a-bound-and-never-called-proved.md) | предложено | да |  |
| 0167 | [Рассуждение называет свою формальную ошибку, а о неформальных только подсказывает](0167-a-reasoning-names-its-formal-fallacy-and-hints-at-informal-ones.md) | принято | да |  |
| 0168 | [Пакет ставится по имени из реестра командой `flang install`; движок — план в `scripts/`](0168-a-package-is-installed-by-name-by-a-plan-and-not-by-the-binary.md) | заменено | — | [ADR-0214](0214-a-package-is-a-link-with-a-hash-and-there-is-no-registry.md) |
| 0171 | [Ядро доказывает записи по полям, равенство себе на точных типах и кольцо под остатком; число сужается проверкой](0171-the-kernel-proves-records-by-fields-self-equality-and-the-ring-under-remainder.md) | предложено | да |  |
| 0175 | [Предусловие о списке переходит на голову и хвост; список включает себя и прежние элементы](0175-a-list-precondition-passes-to-the-head-and-tail-and-a-list-includes-itself.md) | предложено | да |  |
| 0186 | [Разбор цели по условию печатает половины под условием и его отрицанием](0186-a-case-split-on-a-condition-prints-its-halves-under-the-condition.md) | предложено | да |  |
| 0187 | [Равенство, выписанное шагом теоремы, переписывает цель закрывающего шага](0187-a-theorem-step-equality-rewrites-the-goal-of-the-closing-step.md) | предложено | да |  |
| 0188 | [Единица туда и обратно на натуральном отрезке; на дне отрезка два нуля](0188-one-down-and-one-up-is-the-same-natural-and-the-floor-holds-two-zeros.md) | предложено | да |  |
| 0189 | [Свободное утверждение над списком доказывается индукцией, и оба сверщика её переигрывают](0189-a-free-statement-over-a-list-is-proved-by-induction.md) | предложено | да |  |
| 0190 | [Ядро разворачивает вызов на выписанной записи и композицию без ветвлений; цель, сведённая к «да», доказана; длина не ноль — больше нуля; включение идёт через приписанное по факту](0190-the-kernel-unfolds-calls-on-built-records-and-branch-free-compositions.md) | предложено | да |  |
| 0192 | [Ядро решает линейную арифметику, а запись несёт сертификат](0192-the-kernel-decides-linear-arithmetic-and-the-record-carries-the-certificate.md) | предложено | да |  |
| 0193 | [Опорная реализация сверщика — сверщик на Lean, и его состоятельность доказывается выводом; сверщик на C остаётся быстрым исполнителем, сверяемым с опорным на каждом прогоне](0193-the-lean-checker-is-the-reference-and-its-soundness-is-a-theorem.md) | принято | да |  |
| 0194 | [Нормальная форма кольца — многочлен с целыми множителями, и у неё есть мерянный предел](0194-the-ring-normal-form-has-integer-coefficients-and-a-measured-bound.md) | предложено | да |  |
| 0196 | [Законы монады и законы функтора списка — утверждения, которые судит ядро; доказанный закон снимает сетку с объявления](0196-monad-laws-and-list-functor-laws-are-statements-the-kernel-judges.md) | предложено | да |  |
| 0198 | [Места ядра без ходов оба сверщика переигрывают по исходнику: порядок по фактам, выбор по условиям, закон отбора и контрпример](0198-the-checkers-replay-kernel-places-without-moves-from-the-source.md) | предложено | да |  |
| 0202 | [Ходы теоремы состоятельны относительно модели целей: толкование с законами языка, теорема на каждый род хода](0202-moves-of-a-theorem-are-sound-against-a-model-of-goals.md) | предложено | да |  |
| 0204 | [Статья проверяется по шагам, и доказывает только ядро](0204-an-article-is-checked-step-by-step-and-only-the-kernel-proves.md) | предложено | да |  |
| 0206 | [Цикл с хранимыми значениями разворачивается в свёртку или в тотальную функцию](0206-a-loop-with-kept-state-expands-to-a-fold-or-a-total-function.md) | принято | да |  |
| 0208 | [Класс — это запись, её методы и закрытый вариант; изменяемого наследования нет](0208-a-class-is-a-record-its-methods-and-a-closed-variant-and-nothing-mutable.md) | принято | да |  |
| 0210 | [Диаграмма последовательности и диаграмма C4 — программы, сверенные с кодом](0210-a-sequence-diagram-and-a-c4-diagram-are-programs-checked-against-the-code.md) | предложено | нет |  |
| 0212 | [У каждой функции рантайма, которую зовёт печать, есть модель в эталоне, и она сверяется через функции, которые её зовут](0212-each-runtime-function-the-print-calls-has-a-model-in-the-reference-and-is-checked-through-its-callers.md) | предложено | да |  |
| 0214 | [Пакет — это ссылка с отпечатком; реестра нет](0214-a-package-is-a-link-with-a-hash-and-there-is-no-registry.md) | принято | да |  |
| 0218 | [Независимые обязательства судят процессы-работники, ответ собирается по номерам](0218-independent-obligations-are-judged-in-worker-processes.md) | предложено | да |  |
| 0220 | [Остальные ходы теоремы состоятельны относительно законов ядра: закон, переписать, поля, развернуть](0220-the-remaining-moves-are-sound-against-laws-of-the-kernel.md) | предложено | да |  |
| 0224 | [Страница — это значение, которое план показывает; хозяин вкладки держит файлы и запускает программы](0224-a-page-is-a-value-the-plan-shows-and-the-tab-host-keeps-files-and-runs-programs.md) | предложено | нет |  |
| 0228 | [Блок тотальности композицией читает модель: завершение в эталонном вычислителе](0228-the-model-reads-a-composition-totality-by-the-reference-evaluator.md) | предложено | да |  |
| 0230 | [Функция зовётся из консоли без JSON: аргументы литералами, по месту и по имени, недостающие спрашиваются](0230-a-function-is-called-from-the-console-without-json.md) | предложено | да |  |
| 0232 | [Блок тотальности композицией над рекурсивной функцией читает модель: рекурсия по части довода](0232-the-model-reads-a-composition-totality-over-a-function-recursive-on-a-part-of-its-argument.md) | предложено | да |  |
| 0234 | [Утверждение, закрытое примером у функции без доводов, читает модель; что нужно остальным блокам «на слове»](0234-the-model-reads-a-claim-closed-by-example-on-a-function-without-parameters.md) | предложено | да |  |
| 0236 | [Утверждения, закрытые правилами ядра «неотрицательность по построению» и «ограниченность точным потолком по построению», читает модель](0236-the-model-reads-claims-closed-by-kernel-rules-by-construction.md) | предложено | да |  |
| 0238 | [Класс проверяется по раскрытому тексту, а раскрытию доверяют, как компилятору C](0238-a-class-is-checked-by-its-expanded-text-and-the-expansion-is-trusted-like-the-c-compiler.md) | предложено | да |  |
| 0240 | [Постусловие — часть вызова: его самовызов обязан убывать](0240-a-postcondition-is-part-of-the-call-and-its-self-call-needs-descent.md) | предложено | да |  |
| 0242 | [Обещание совместимости: что замораживает 1.0 и как объявляется устаревание](0242-the-compatibility-promise-what-1-0-freezes-and-how-deprecation-is-announced.md) | предложено | нет |  |
| 0243 | [`flang check` без ключей называет число недоказанного, а ложное считает ошибкой](0243-a-plain-check-counts-what-is-not-proved.md) | предложено | да |  |
| 0244 | [Утверждение о функции, чьё завершение не доказано, доказано только при условии её завершения](0244-a-claim-over-a-function-not-known-to-terminate-is-proved-on-condition.md) | предложено | да |  |
| 0245 | [Встроенная операция, которая может отказать, в тотальной функции — до 0.9.0 предупреждение](0245-a-builtin-that-may-fail-in-a-total-function-warns-until-0-9-0.md) | принято | да |  |
| 0246 | [Сверщик на C опровергает подделку контрпримером и отличает ноль от единицы](0246-the-c-checker-refutes-by-a-witness-and-tells-zero-from-one.md) | предложено | да |  |
| 0247 | [Статья судится по разметке, а ядро судит шаг после подстановки предметов](0247-an-article-is-judged-from-its-markup-and-the-kernel-judges-the-grounded-step.md) | предложено | да |  |
| 0248 | [Набор пользовательских историй судится по величинам: общий ответ или опровержение](0248-a-set-of-user-stories-is-judged-per-quantity-by-an-answer-or-a-refutation.md) | предложено | да |  |
| 0249 | [Признаки русского слова берутся из открытого словаря, который собирается у пользователя](0249-russian-word-features-come-from-an-open-dictionary-built-on-the-users-machine.md) | предложено | да |  |
| 0250 | [Предложение научной прозы разбирается на карте кусков и отвечает всеми разборами](0250-a-sentence-of-scientific-prose-is-parsed-on-a-chart-and-answers-with-all-its-parses.md) | предложено | да |  |
| 0251 | [Разбор даёт логическую форму, а форма разметки сверяется с ней ядром](0251-a-parse-gives-a-logical-form-and-the-markup-is-checked-against-it.md) | предложено | да |  |
| 0252 | [Шаг рассуждения судится по частям, и каждый ответ несёт своё подтверждение](0252-a-step-is-judged-in-parts-and-each-answer-carries-its-own-witness.md) | предложено | да |  |
| 0253 | [Одна команда ведёт статью до отчёта, а отчёт показывает рассуждение целиком](0253-one-command-takes-an-article-to-a-report-that-shows-the-reasoning.md) | предложено | да |  |
| 0254 | [Сверщик на C проигрывает шаг индукции по списку, переписанный допущением](0254-the-c-checker-replays-a-list-induction-step-rewritten-by-the-hypothesis.md) | предложено | да |  |
| 0255 | [Ни один естественный язык не главный: файл называет свой язык, словарь один, формулы в записи доказательства пишутся знаками](0255-no-natural-language-is-the-main-one-a-file-names-its-language-and-the-proof-record-uses-signs.md) | принято | нет |  |
| 0257 | [Счётчик, который растёт к границе, — мера, спуск которой выводит ядро](0257-a-counter-that-grows-toward-a-bound-is-a-measure-the-kernel-proves.md) | предложено | да |  |
| 0258 | [Целое со знаком без потолка — слово без ширины, а деление над ним округляет вниз](0258-a-signed-integer-without-a-ceiling-is-a-word-without-width.md) | предложено | да |  |
| 0260 | [Функция-литерал — это объявленная функция, которой имя дал компилятор](0260-a-function-literal-is-a-declared-function-the-compiler-names.md) | принято | нет |  |
| 0261 | [Функция с параметрами типа становится значением там, где место называет её тип](0261-a-function-with-type-parameters-becomes-a-value-where-the-place-names-its-type.md) | предложено | нет |  |
| 0262 | [Десять знаков заменяют слова-действия английской записи; отдельной записи знаками нет](0262-ten-signs-replace-the-word-operators-of-the-english-surface-and-no-symbolic-surface-is-added.md) | снято | нет |  |
| 0263 | [Пример пишется одной строкой, запись строится из другого значения, а имя объявления остаётся в ёлочках](0263-an-example-is-one-line-a-record-is-built-from-a-value-and-a-declared-name-keeps-its-guillemets.md) | принято | нет |  |
| 0265 | [Строка со вставками пишется шаблоном, а четыре других сокращения выражений не вводятся](0265-a-string-with-insertions-is-written-as-a-template-and-four-other-shorthands-are-not-added.md) | предложено | нет |  |
| 0267 | [Доказанное утверждение входит в посылку индукции как «дано» и переписывает цель](0267-a-proved-statement-enters-an-induction-premise-as-a-given-and-rewrites-the-goal.md) | принято | нет |  |
| 0268 | [Инвариант цикла — предусловие порождённой функции витка](0268-a-loop-invariant-is-a-precondition-of-the-generated-step-function.md) | принято | нет |  |
| 0269 | [Объявленный тип-отрезок — это предусловие и постусловие, а целая арифметика замкнута под обязательством](0269-a-declared-range-type-is-a-precondition-and-a-postcondition-and-integer-arithmetic-is-closed.md) | предложено | нет |  |
| 0270 | [Утверждение над параметром типа переигрывается сверщиком, а его экземпляр — записанный ход](0270-a-statement-over-a-type-parameter-is-replayed-and-its-instance-is-a-recorded-step.md) | принято | нет |  |
| 0271 | [Что план вправе поручить — постусловие его обработчика; логики разделения не будет](0271-what-a-plan-may-order-is-a-postcondition-of-its-handler-and-there-is-no-separation-logic.md) | принято | нет |  |
| 0272 | [Функция только для спецификации проверяется и доказывается, но не печатается](0272-a-specification-only-function-is-checked-and-proved-and-not-emitted.md) | принято | нет |  |
| 0273 | [Язык доказательств получает шаг разбора случаев и шаг развёртки; тактик и термов доказательства не будет](0273-the-proof-language-gets-a-case-split-step-and-an-unfold-step-and-no-tactics.md) | предложено | нет |  |
| 0274 | [Профиль «проверенное ядро»: каждое обязательство доказано и переиграно, проверок при работе нет, C сверен](0274-the-verified-core-profile-every-obligation-proved-and-replayed-no-runtime-check-validated-c.md) | предложено | нет |  |
| 0275 | [Потолок программы проверки на C поднимается на 683 строки: точное чтение термов и чтение развёрнутого текста](0275-the-c-checker-ceiling-grows-by-the-term-reader-and-the-expansion-reader.md) | принято | да |  |
| 0276 | [Числа точны по умолчанию: целое и натуральное без потолка, дробь точна, двоичная плавающая точка — только своим словом](0276-numbers-are-exact-by-default-and-floating-point-is-an-explicit-word.md) | принято | нет |  |
| 0277 | [Цель делится на случаи по вхождению имени в строку-литерал](0277-a-goal-splits-by-membership-in-a-string-literal.md) | принято | да |  |
| 0278 | [Теория зависимых типов — отдельное ядро, которое перепроверяет ядро Lean](0278-a-dependent-type-theory-is-a-separate-kernel-checked-by-the-lean-kernel.md) | предложено | нет |  |

## Команды старых решений, которых больше нет

Решения до октября 2026 называют приборы на оболочке. С тех пор приборы переписаны планами
на языке; текст решений не правился, поэтому вместо названной команды зовётся нынешняя.

| В решении | Сейчас |
|---|---|
| `sh flang/proof/checker/tests/run.sh` | `bootstrap/flang run-script checker:check` |
| `sh flang/proof/corpus-share.sh --набор корпус` | `bootstrap/flang run-script proved-share:check` |
| `sh flang/proof/corpus-share.sh --проигрыванием` | `bootstrap/flang run-script share:replay` |
| `sh flang/proof/tables-guard.sh`, `scripts/tables-guard.sh` | `bootstrap/flang io flang/proof/tables-guard.fscript` |
| `flang/proof/lean/run.sh` | `bootstrap/flang io flang/proof/lean/run.fscript` |
| `flang/proof/checker/ratchet.txt` | `flang/proof/ratchets.txt` |
| `sh scripts/guards/cyrillic-file-names-guard.sh --check` | `bootstrap/flang run-script cyrillic:check` |
| `sh scripts/guards/translit-file-names-guard.sh --check` | `bootstrap/flang run-script transliteration:check` |
| `sh scripts/guards/who-calls-the-guards.sh --check` | `bootstrap/flang run-script guard-calls:check` |
| `sh scripts/guards/guards-without-forgery-probe.sh --check` | `bootstrap/flang run-script forgery-probe:check` |
