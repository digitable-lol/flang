# Проверка перевода из flang на всех значениях u8

В [примере с посылками](../../flang/experimental/rattle-example.flang) тариф меняется при весе
10 и 100. Шесть примеров проверяют границы. Если переводчик назначит весу 42 плату 6 вместо 5,
эти примеры пройдут. Чтобы заметить такую ошибку, получим ответ flang для каждого возможного веса.

[План Verify](../../flang/experimental/rattle-check.fscript) запрашивает у `flang run`
результаты для входов от 0 до 255. Тело функции Rattle строит тот же
[переводчик, что и в Emit](../../flang/experimental/rattle.fscript). Эталон строится
только из ответов запущенной программы. Из дерева flang для её запуска нужно имя функции.

## Собрать проверенный вариант

Сначала пройдите [сборку прямого примера](rattle.ru.md#проверить-программу-в-rattle)
на Linux x86-64 с AVX2. Для повторной проверки готовый компилятор Rattle подходит.
Вернитесь в корень репозитория flang в той же оболочке Bash. Переменная `out` должна
содержать путь из первого упражнения. Каталог `$out/consumer` уже содержит `MODULE.bazel`
и `BUILD.bazel`.

```bash
set -euo pipefail
consumer="$out/consumer"
sample=$(mktemp -d)
cp flang/experimental/rattle-example.flang "$sample/input.flang"
chmod 400 "$sample/input.flang"
bootstrap/flang io flang/experimental/rattle-check.fscript --plan Verify --trust -- \
  "$sample/input.flang" > "$sample/answers.json"
jq -e '.result.table | length == 256' "$sample/answers.json"
jq -r '.result.table[42]' "$sample/answers.json"
```

Два вызова `jq` печатают `true` и `5`. Ответы хранятся десятичными строками в порядке входов.
Используйте копию в отдельном каталоге и оставьте её неизменной до конца запуска.
План сверяет текст до и после вычислений. Если файл подменить и вернуть на место
между этими чтениями, он этого не заметит. Журнал в `answers.json` содержит исходный текст.

Ключ `--trust` разрешает исполнение плана с не полностью доказанными зависимостями.
План запускает `flang check`, `flang test`, `flang ast` и все вызовы `flang run` без
этого ключа. Ошибка команды, неполная таблица или нестандартная запись байта прервут
работу. Используйте доверенные исходники.

В журнале останутся 256 запусков `flang run`. Следующая проверка связывает каждый
вход с именем функции, путём к копии, её ответом, строкой таблицы и равенством в AnTT.
Для своей функции замените `Тариф` на её имя.

```bash
jq -e --arg path "$sample/input.flang" '
  .result.table as $table |
  .result.specification as $spec |
  [.log[] | select(."поручение".fields."аргументы"[3:5] == ["bootstrap/flang","run"])] as $runs |
  ($table|length) == 256 and ($runs|length) == 256 and
  all(range(256);
    . as $i | $runs[$i] as $run |
    $run."поручение".fields."аргументы" as $args |
    $run."отклик".fields as $reply |
    ($args[5:] == [$path, "--function", "Тариф", ($i|tostring)]) and
    ($reply."код" == 0) and ($reply."вывод" == $table[$i] + "\n") and
    ($spec|contains("\npub sample\($i) : reference \($i) ≡ \($table[$i])\nsample\($i) = refl"))
  )
' "$sample/answers.json"
```

Если проверка вернула `true`, перенесите в модуль Bazel программу, спецификацию
и команду автоматического доказательства. Сравните результат с прямой сборкой.

```bash
cd "$consumer"
mkdir covered
mkdir covered/{src,specs,proofs}
cp BUILD.bazel covered/
jq -er '.result.program' "$sample/answers.json" > covered/src/main.rt
jq -er '.result.specification' "$sample/answers.json" > covered/specs/Lib.antt
jq -er '.result.proof' "$sample/answers.json" > covered/proofs/Lib.antt
bazel build :parcel //covered:parcel
cmp bazel-bin/parcel bazel-bin/covered/parcel
timeout 15s bwrap --unshare-all --die-with-parent \
  --ro-bind "$PWD/bazel-bin/covered/parcel" /parcel -- /parcel
```

В обоих файлах `main` вызывает `eval` только с константами из примеров. Компилятор
может вычислить их заранее. При испытаниях даже для другого тарифа получился тот же
исполняемый файл. Сравнение показывает воспроизводимость сборки этого примера.
О поведении на всех входах судите по доказательству в Rattle. При смене функции
используйте свежий каталог цели и сравнивайте с её собственной сборкой `Emit`.

## Что проверяет AnTT

Одинаковые соседние ответы образуют интервал. Там, где ответ совпадает с аргументом
на нескольких соседних входах, разрешено оставить сам аргумент `x`. Для тарифа
в `covered/specs/Lib.antt` получается следующее определение.

```text
reference x = (cond (ltb x 10) 2 (cond (ltb x 100) 5 9))
```

Здесь `ltb` означает «меньше», а `cond` выбирает ответ по результату сравнения.
За определением следуют 256 равенств. Для веса 42, которого нет среди примеров,
в файл попадут две строки.

```text
pub sample42 : reference 42 ≡ 5
sample42 = refl
```

AnTT вычисляет левую часть равенства при проверке `refl`. Ошибку в границе интервала
можно обнаружить даже при верном коде Rattle. Компилятор проверяет постусловие
`eval` для произвольного байта и возврат 0 из `main`. Обе функции помечены
[`#[total]`][t].

## Найти две разные ошибки

Проверим, что назначение платы 6 на единственном входе 42 нарушает контракт `eval`.
Во второй копии изменим только записанный ответ в равенстве `sample42`.
В обоих случаях ожидается отказ сборки.

```bash
mkdir changed wrong
cp -R covered/. changed/
sed -i 's/if x < 100u8/if x < 42u8 { 5u8 } else if x < 43u8 { 6u8 } else if x < 100u8/' \
  changed/src/main.rt
if bazel build //changed:parcel 2> "$sample/changed.log"; then exit 1; fi
grep 'eval-returns' "$sample/changed.log"

cp -R covered/. wrong/
sed -i 's/^pub sample42 : reference 42 ≡ 5$/pub sample42 : reference 42 ≡ 6/' wrong/specs/Lib.antt
if bazel build //wrong:parcel 2> "$sample/wrong.log"; then exit 1; fi
grep 'sample42 = refl' "$sample/wrong.log"
```

## Границы эксперимента

Действуют [ограничения Emit](rattle.ru.md#какие-функции-можно-перевести).
В модуле одна тотальная функция `u8 → u8` без импортов, пользовательских типов
и контрактов. Допускаются параметр, литералы и ветвления по `x < u8 N` до глубины
восемь. Нужны от 1 до 64 примеров. Имя функции и путь не должны начинаться с дефиса.
План проверен на константе, тождественной функции, их чередовании и функции,
которая меняет значение только в точке 42. Даже если перевод прошёл, автоматическое
доказательство может не справиться со сложным набором ветвей.

Проверка связывает программу на уровне MIR Rattle с измеренными ответами данной
версии flang. Корректность интерпретатора flang, сбор таблицы и запись целей
остаются доверенными. Эксперимент не доказывает общий алгоритм перевода.
Сохраняются [допущения Rattle][r],
включая доверие к переходу от текста Rattle к MIR и ограничения ресурсов машины.

[t]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/GUIDE.md#contracts
[r]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/THREAT_MODEL.md
