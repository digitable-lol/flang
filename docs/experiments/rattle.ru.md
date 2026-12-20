# Из flang в Rattle на Linux x86-64

Эксперимент переводит функцию тарифа из [rattle-example.flang](../../flang/experimental/rattle-example.flang)
в программу Rattle. Вес посылки занимает один байт. Тариф равен 2 при весе от 0 до 9,
5 при весе от 10 до 99 и 9 при весе от 100 до 255. Входные примеры проверяют оба конца
каждого отрезка.

План [Emit](../../flang/experimental/rattle.fscript) запускает `flang check`, `flang test`
и `flang ast`. Из дерева он печатает функцию `eval(x: u8) -> u8` и точку входа `main`.
Выполняемый файл возвращает 0, если все перенесённые примеры совпали, и 1 при первом
расхождении. Вывода в терминал у программы нет.

## Какие функции можно перевести

В модуле должна быть ровно одна тотальная функция с одним параметром типа `u8`
и результатом `u8`. Импорты, объявления типов и контракты исключены. Нужны от 1 до 64
примеров с явными аргументами и ответами типа `u8`.

Тело задают аргументом, литералом `u8 N` либо выражением
`если x меньше u8 N то … иначе …`. Предел вложенности равен восьми. Каждый литерал
лежит от 0 до 255. Для иных операций план выдаёт `FLANG_RATTLE`.

## Получить программу

Понадобятся собранный в дереве `bootstrap/flang` и `jq`. Команды выполняйте из корня
репозитория в одной оболочке Bash.

```bash
set -euo pipefail
out=$(mktemp -d)
mkdir "$out/app"
bootstrap/flang io flang/experimental/rattle.fscript --plan Emit --trust -- \
  flang/experimental/rattle-example.flang > "$out/plan.json"
jq -er '.result' "$out/plan.json" > "$out/app/main.rt"
cat "$out/app/main.rt"
```

Ключ `--trust` относится только к плану перевода. Часть утверждений в его
зависимостях проверяется на сетке значений. По умолчанию flang отказывается
выполнять такой план. Перед запуском изучите его исходный код. Для входной программы
план вызывает проверку без этого ключа.

## Получить исходники Rattle

Для воспроизводимости здесь закреплена
[ревизия Rattle](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56).
Нужны Linux x86-64 с AVX2, Rustup, GCC, Bash от 4.4 и GNU Coreutils от 8.31. AnTT выбирает
версию Rust из `antt/rust-toolchain.toml`. Для изолированного запуска нужен Bubblewrap.
Следующие команды загружают исходники и зависимости.

```bash
repo="$out/upstream"
git clone --filter=blob:none --sparse --no-checkout https://github.com/anthropics/rattle.git "$repo"
git -C "$repo" sparse-checkout set antt/crates antt/lib antt/kernels antt/port \
  antt/third_party antt/tools rattle x86-model/x86 x86-model/x86-user x86-model/third_party
git -C "$repo" checkout --detach 3237c1496bb7566637d2bacf51c67d8c984d4e56
```

## Проверить программу в Rattle

Для штатной сборки нужен Bazel 9.3.1. Установите эту версию или Bazelisk с именем
`bazel`. На первое построение компилятора отведите несколько часов и 32 ГиБ памяти.
Сборка сравнит побайтно результаты этапов 4 и 5. Совпадение проверяет
воспроизводимость. Для компилятора в целом нет теоремы корректности.

```bash
(cd "$repo/antt" && rustup target add x86_64-unknown-linux-musl)
mkdir -p "$out/full"
cp -a "$repo/rattle" "$out/full/rattle"
ln -s "$repo/antt" "$repo/x86-model" "$out/full/"
(cd "$out/full/rattle" && JOBS=8 JOB_MEMORY=4 ./bootstrap.sh)
mkdir -p "$out/consumer/src"
cd "$out/consumer"
cp "$out/app/main.rt" src/main.rt
cat > MODULE.bazel <<'EOF'
bazel_dep(name = "rattle")
local_path_override(module_name = "rattle", path = "../full/rattle")
EOF
cat > BUILD.bazel <<'EOF'
load("@rattle//bazel:rules.bzl", "rattle_binary")

rattle_binary(name = "parcel")
EOF
bazel build :parcel
timeout 15s bwrap --unshare-all --die-with-parent --ro-bind "$PWD/bazel-bin/parcel" /parcel -- /parcel
```

В правиле `rattle_binary` по умолчанию включены доказательства. Без контракта
для `eval` проверяется безопасность, а верность тарифа пока подтверждают только
примеры. Код возврата 0 означает, что все они прошли.

### Доказать тариф для любого веса

Создайте вторую цель в том же модуле. Задайте тариф на натуральных числах независимо
от переводчика. Функция `ltb` сравнивает два числа, а `cond` выбирает ответ по результату
сравнения. Ручных доказательств для этого примера не потребуется.

```bash
mkdir -p checked/{src,specs,proofs}
cp BUILD.bazel checked/
cat > checked/specs/Lib.antt <<'EOF'
from Prim.Native.Nat use ℕ
from native.Bool use ltb
from std.Bool use cond

abbrev pub tariff : ℕ → ℕ
tariff x = cond (ltb x 10) 2 (cond (ltb x 100) 5 9)
EOF
cat > checked/proofs/Lib.antt <<'EOF'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where

pub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic
EOF
```

Добавьте к `eval` требование совпадения со спецификацией, к `main` требование вернуть 0.
Атрибут `#[total]` требует также доказать завершение без паники при
[условиях Rattle](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/GUIDE.md#contracts).
Тела функций оставьте прежними.

```bash
sed -e 's/^fn eval(x: u8) -> u8 {$/#[total]\nfn eval(x: u8) -> u8\n    ensures { result ≡ specs.tariff x }\n{/' \
    -e 's/^fn main() -> u8 {$/#[total]\nfn main() -> u8\n    ensures { result ≡ 0 }\n{/' \
    src/main.rt > checked/src/main.rt
bazel build //checked:parcel
cmp bazel-bin/parcel bazel-bin/checked/parcel
timeout 15s bwrap --unshare-all --die-with-parent \
  --ro-bind "$PWD/bazel-bin/checked/parcel" /parcel -- /parcel
```

При проверке обе сборки прошли, файлы совпали и вернули 0. Для `eval` контракт
теперь охватывает все значения `u8`. Он относится к представлению MIR в Rattle.
Соответствие исходной функции flang этой модели остаётся допущением. Ресурсы
машины также конечны, в частности возможен отказ при переполнении стека.

### Найти ошибку между примерами

Поднимите цену с 5 до 6 только для веса 42. Примеры на границах диапазонов
продолжат проходить. При сборке с контрактом появляется незакрытая цель
`eval-returns` о равенстве результата функции и тарифа.

```bash
mkdir -p samples/src interior
cp BUILD.bazel samples/
cp -r checked/{BUILD.bazel,specs,proofs,src} interior/
cp src/main.rt samples/src/
sed -i 's/if x < 100u8/if x < 42u8 { 5u8 } else if x < 43u8 { 6u8 } else if x < 100u8/' \
  samples/src/main.rt interior/src/main.rt
bazel build //samples:parcel
timeout 15s bwrap --unshare-all --die-with-parent \
  --ro-bind "$PWD/bazel-bin/samples/parcel" /parcel -- /parcel
if bazel build //interior:parcel 2> "$out/expect-failure.log"; then
  echo "Сборка приняла неверный тариф" >&2
  exit 1
fi
grep 'eval-returns' "$out/expect-failure.log"
```

## Отдельно проверить генератор кода через AnTT

Для этого упражнения собирать компилятор Rattle целиком не требуется.
После получения исходников и `main.rt` выполните эти команды. Они используют
эталонный компилятор первого этапа и могут занять десятки минут.

```bash
(cd "$repo/antt" && CARGO_PROFILE_RELEASE_LTO=false CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 \
  cargo build --locked --release -j 6 -p antt --bin antt)
export ANTT="$repo/antt/target/release/antt"
export ANTT_CACHE_DIR="$out/antt-cache"
export WORK="$out/reference"
printf '%s\n' 'core upstream/rattle/library/core/src/lib.rt' 'app app/main.rt' > "$out/crates"
(cd "$repo/rattle" && JOBS=5 JOB_MEMORY=4 \
  reference/stage0/stage0.sh --unproved "$out/crates" "$out/parcel")
file "$out/parcel"
timeout 15s bwrap --unshare-all --die-with-parent --ro-bind "$out/parcel" /parcel -- /parcel
```

При изменении программы создайте новый каталог `WORK`. Компилятор продолжает
предыдущую работу по файлам в этом каталоге и может повторно использовать старые
результаты. Корневой каталог программы `app` должен содержать только её исходники.

### Границы проверки первого этапа

[Эталонный компилятор](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/reference/stage0)
разбирает `main.rt`, строит промежуточное представление MIR и передаёт его
в [генератор машинного кода](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/bootstrap/BACKEND.md).
В [MIR](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/compiler/mir/src/body.rt)
тело функции состоит из инструкций. Например, `Cond` хранит условие и два вложенных тела.
План передаёт компилятору исходный текст, а построение MIR выполняет сам Rattle.

Эталонный путь требует `--unproved`. Перенос функции из flang и переход от исходного текста
Rattle к MIR остаются доверенными. Для этого запуска нет доказательства отсутствия
ошибок в MIR. Проверка примеров охватывает только переданные значения.

В испытании на Linux x86-64 с flang 0.9.6 (основа `59e5b402bf`) прошли все
шесть примеров из `rattle-example.flang`, исполняемый файл вернул 0.
<!-- СНЯТО 2026-12-20 примеров-в flang/experimental/rattle-example.flang = 6 -->
В отчёте о пропущенных объявлениях была 101 запись для `core`, пропусков в модуле
`app` не было. Проверьте отчёт до запуска других программ.

```bash
wc -l "$WORK/skipped" "$WORK/uncompiled" "$WORK/stubs"
grep -c ' core::' "$WORK/skipped"
test -z "$(grep ' app::' "$WORK/skipped")"
test ! -s "$WORK/uncompiled"
test ! -s "$WORK/stubs"
```

Для независимого от кеша повтора проверки теоремы генератора выполните

```bash
(cd "$WORK" && "$ANTT" check --no-cache --step-limit 400000000000 \
  --memory-limit 256GiB src/Compiled.antt)
```

В этом запуске AnTT принял теорему без пропусков, с включёнными расширениями
`nat`, `char` и `string`. Теорема имеет условие `AreComputed`. Она связывает
результат вычисления частей машинного кода с MIR при соблюдении
[допущений генератора](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/compiler/backend/refinement/README.md).

Anthropic распространяет Rattle как исследовательскую версию. Изучите
[допущения и ограничения](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/THREAT_MODEL.md).
Используйте изолированное окружение с доверенными исходниками.

## Как проверить все входы

Для функции с одним байтовым аргументом можно построить эталон
независимо от переводчика. [План Verify](rattle-check.ru.md) вызывает
flang на всех 256 значениях и печатает контракт вместе с равенствами
для проверки каждого ответа.
