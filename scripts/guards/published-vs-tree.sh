#!/bin/sh
# РАЗОШЛОСЬ ЛИ ОПУБЛИКОВАННОЕ С ДЕРЕВОМ. Одна команда, секунды, без node.
#
# ── Зачем ────────────────────────────────────────────────────────────────────
# Проект говорит о себе числами: «библиотека — столько-то модулей», «доказано
# столько-то процентов», «всё написано на flang». Числа эти сняты прогонами, но
# прогоны стоят часы, а дерево меняется за минуты. Разовая сверка протухает за
# неделю, и тогда опубликованное начинает описывать дерево, которого нет.
#
# 29 августа 2026 это измерено: из 24 дешёвых ключей `docs/site/numbers.json`
# разошлись 17. `библиотека.файлов` стоял 26 при 42 в дереве, `корпус.файлов` —
# 322 при 210. Ни одна проверка дерева этого не ловила: `numbers:check` умеет,
# но зовёт двоичный по всему корпусу — это часы, и ни один CI её не гоняет.
#
# Этот сторож берёт ровно ту часть, которую можно пересчитать БЕЗ двоичного и
# без прогона: правила счёта переписаны сюда из `docs/site/site-numbers.mjs`
# один в один. Дорогие ключи (`корпус.функций`, `утверждения.*`, `носители.*`,
# `сторож.*`, `словарь.*`) он не трогает и об этом говорит вслух.
#
# ── Как звать ────────────────────────────────────────────────────────────────
#   sh scripts/guards/published-vs-tree.sh            сверить; код 0 — сошлось, 1 — нет
#   sh scripts/guards/published-vs-tree.sh --числа    только ключи numbers.json
#   sh scripts/guards/published-vs-tree.sh --доля     только доля доказанного
#   sh scripts/guards/published-vs-tree.sh --перепись только перепись не-flang
#   sh scripts/guards/published-vs-tree.sh --выпуск  только выпуск: версия и теги
#   sh scripts/guards/published-vs-tree.sh --карта   только карта раскладки в docs/repository-layout
#   sh scripts/guards/published-vs-tree.sh --команды только напечатанные команды
#   sh scripts/guards/published-vs-tree.sh --проза   только числа прозы (страницы)
#
# ИМЕНА ЗДЕСЬ ЛАТИНИЦЕЙ, как в scripts/bootstrap-reprint.sh: ни dash, ни
# bash не принимают кириллицу в именах переменных.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$ROOT"

CHISLA=docs/site/numbers.json
DOLYA=scripts/ledgers/proved-share.json
VEDOMOST=scripts/ledgers/proved-share-ledger.txt
VREMENNO=${TMPDIR:-/tmp}/published-vs-tree.$$

razdel=${1:---всё}
plohih=0

# Развёрнутое дерево коммита съёмки — 99 МБ, и убрать его надо при ЛЮБОМ
# исходе, а не только на успешном пути: сверка живёт под `set -e` и обрывается
# на первой же неудаче команды.
trap 'rm -rf "$VREMENNO" "$VREMENNO".togda "$VREMENNO".togda-znacheniya "$VREMENNO".znacheniya 2>/dev/null || true' EXIT INT TERM

znach() { grep -oE "\"$1\": *[0-9\"][^,}]*" "$2" | head -1 | sed 's/.*: *//; s/^"//; s/"$//'; }
# Ключ .flangrc: «ключ = значение», последний одноимённый побеждает (как у
# scripts/settings-file.flang). Версия проекта живёт здесь с 17 сентября 2026 —
# package.json выброшен (задача 3570).
flangrc_klyuch() { sed -n 's/^'"$1"'[[:space:]]*=[[:space:]]*//p' .flangrc | tail -1; }

skazat() { # ключ опубликовано вдереве
  if [ "$2" = "$3" ]; then
    [ -n "${PODROBNO:-}" ] && printf '  %-22s %s\n' "$1" "сошлось: $2" || true
  else
    printf '  %-22s опубликовано %-9s в дереве %-9s РАЗОШЛОСЬ\n' "$1" "$2" "$3"
    plohih=$((plohih + 1))
  fi
}

# Правила счёта — из docs/site/site-numbers.mjs, функции «библиотека» и «модуль».
#
# СТРОКИ СЧИТАЮТСЯ НЕ `wc -l`, и это не придирка. Измеритель (`строкВ` в
# site-numbers.mjs) делит текст по переводам и отбрасывает пустой хвост; `wc -l`
# считает сами переводы. Расходятся они ровно на файлах БЕЗ перевода в конце:
# последнюю строку `wc -l` теряет, измеритель сохраняет.
#
# Правило здесь обязано совпадать с правилом измерителя: numbers.json пишет он,
# а эта сверка только спрашивает записанное.
#
# НЕТ ФАЙЛА — НОЛЬ, а не обрыв работы. Считать приходится по двум деревьям
# (нынешнему и тому, что было на коммите съёмки), и файл, заведённый позже
# съёмки, в старом дереве законно отсутствует. Молчания это не создаёт: ноль
# против опубликованного числа — расхождение, и оно краснеет своим чередом.
strok() {
  [ -f "$1" ] || { echo 0; return; }
  n=$(wc -l < "$1" | tr -d ' ')
  if [ -s "$1" ] && [ "$(tail -c1 "$1" | wc -l | tr -d ' ')" = 0 ]; then n=$((n + 1)); fi
  echo "$n"
}
fn()  { [ -f "$1" ] || { echo 0; return; }; grep -acE '^[[:space:]]*(тотальная функция|функция)[[:space:]]' "$1" || true; }
tot() { [ -f "$1" ] || { echo 0; return; }; grep -acE '^[[:space:]]*тотальная функция[[:space:]]' "$1" || true; }
pr()  { [ -f "$1" ] || { echo 0; return; }; grep -acE '^[[:space:]]*пример[[:space:]]' "$1" || true; }

# Проза читается плоской: перенос строки не должен решать, задан вопрос или нет.
plosko() { tr '\n' ' ' < "$1"; }

# ── Разошлось: число УСТАРЕЛО или было НЕВЕРНЫМ ──────────────────────────────
#
# Это два разных случая, и до 30 августа 2026 сверка их не различала — краснела
# на оба. Первый чинится пушем, второй пушем не чинится вовсе.
#
# НЕВЕРНОЕ — число, которого дерево не говорило НИ В ОДИН момент: набрано рукой,
# списано с соседней страницы, оставлено от прежнего замера. Таким было
# `библиотека.файлов` 26 при 42 и `корпус.файлов` 322 при 212 (29 августа 2026).
# Это беда, и она обязана быть красной.
#
# УСТАРЕВШЕЕ — число, снятое верно и разошедшееся потому, что ствол уехал. Его
# не удержит ни один пуш: ветка, снявшая число верно, устаревает при слиянии.
#
# КАК ОТЛИЧАЮТСЯ — ПЕРЕСЧЁТОМ, А НЕ ПРИЗНАКОМ. У замера записано, НА КАКОМ
# КОММИТЕ он снят (`снято.дешёвыеКоммит`; site-numbers.mjs пишет его сам).
# Разошлось число — сверка считает тот же ключ ПО ДЕРЕВУ ТОГО КОММИТА и сличает
# с опубликованным:
#
#   тогда дерево говорило то же   — УСТАРЕЛО: печатается разница, работа зелена;
#   тогда дерево говорило другое  — числа не было НИКОГДА: РАЗОШЛОСЬ, красное;
#   пересчитать нечем (поля нет, коммита нет в клоне) — тоже красное.
#
# Второй проход по дереву платится только за расхождение: дерево коммита съёмки
# достаётся `git archive` во временный каталог, без рабочей копии.
#
# ЧЕГО ЭТО НЕ ЛОВИТ, честно: число, которое дерево на коммите съёмки говорило
# случайно — набрано с потолка и совпало, — пройдёт как устаревшее. Отличить
# «снято» от «угадано» нечем в принципе; зато угадать надо ровно то, что дерево
# говорило в названный день, а не что угодно.
#
# ПОЧЕМУ НЕ «КРАСНЕТЬ, ЕСЛИ ОТМЕТКА СТАРШЕ N КОММИТОВ». Возраст отметки — не
# ошибка: устаревшее число, снятое верно, пушем не чинится, и работа, красная от
# этого, за неделю приучает не смотреть (тот же довод держит `--доля` и
# невыпущенную работу в `--выпуск`). Возраст здесь печатается числом — ниже, у
# дорогих ключей, — а красным делается только ложь.

# Дерево на коммите съёмки. Достаётся ОДИН раз на весь раздел и только по нужде:
# пока все ключи сошлись, ни архива, ни второго счёта не бывает.
SNYATO_NA=
SNYATO_POCHEMU=
TOGDA=неспрошено
TAB=$(printf '\t')

snyato_otkuda() {
  SNYATO_NA=$(sed -n 's/.*"дешёвыеКоммит": *"\([^"]*\)".*/\1/p' "$CHISLA" | head -1)
  TOGDA=неспрошено
  if [ -z "$SNYATO_NA" ]; then
    SNYATO_POCHEMU="происхождения замера нет: в $CHISLA пусто поле снято.дешёвыеКоммит"
    TOGDA=нечем
    return 0
  fi
  if ! git rev-parse -q --verify "$SNYATO_NA^{commit}" >/dev/null 2>&1; then
    # «Не выгружен» и «не существует» здесь неразличимы, и оба означают одно:
    # пересчитать нечем, значит различить устаревшее и неверное нечем тоже.
    SNYATO_POCHEMU="коммита съёмки $SNYATO_NA нет в этом клоне (fetch-depth: 1? нужен 0)"
    TOGDA=нечем
  fi
}

# Готовит счёт по дереву коммита съёмки. Зовётся ТОЛЬКО из sverit и только в
# текущей оболочке: в $(…) состояние не пережило бы вызова, и архив
# разворачивался бы заново на каждый разошедшийся ключ.
togda_gotovo() {
  case $TOGDA in
    готово) return 0 ;;
    нечем)  return 1 ;;
  esac
  rm -rf "$VREMENNO.togda"
  if ! mkdir -p "$VREMENNO.togda" \
     || ! git archive "$SNYATO_NA" 2>/dev/null | tar -xf - -C "$VREMENNO.togda" 2>/dev/null
  then
    SNYATO_POCHEMU="дерево коммита $SNYATO_NA не разворачивается (git archive отказал)"
    TOGDA=нечем
    return 1
  fi
  poschitat "$VREMENNO.togda" > "$VREMENNO.togda-znacheniya"
  TOGDA=готово
  return 0
}

sverit() { # ключ опубликовано вдереве
  if [ "$2" = "$3" ]; then
    [ -n "${PODROBNO:-}" ] && printf '  %-22s %s\n' "$1" "сошлось: $2" || true
    return
  fi
  bylo=
  pochemu=$SNYATO_POCHEMU
  if togda_gotovo; then
    bylo=$(awk -F"$TAB" -v k="$1" '$1 == k {print $2}' "$VREMENNO.togda-znacheniya")
    # Пусто здесь — не «нечем», а «тогда такого входа не было»: ключ, чей файл
    # завели после съёмки. Числа с происхождением у него быть не могло.
    [ -n "$bylo" ] || pochemu="на $SNYATO_NA этого ключа дерево не считало — входа ещё не было"
  fi
  if [ -n "$bylo" ] && [ "$bylo" = "$2" ]; then
    printf '  %-22s опубликовано %-9s в дереве %-9s УСТАРЕЛО (на %s дерево говорило то же)\n' \
      "$1" "$2" "$3" "$SNYATO_NA"
    return
  fi
  if [ -z "$bylo" ]; then
    printf '  %-22s опубликовано %-9s в дереве %-9s РАЗОШЛОСЬ (пересчитать на съёмке нечем: %s)\n' \
      "$1" "$2" "$3" "$pochemu"
  else
    printf '  %-22s опубликовано %-9s в дереве %-9s РАЗОШЛОСЬ (на %s дерево говорило %s — числа не было никогда)\n' \
      "$1" "$2" "$3" "$SNYATO_NA" "$bylo"
  fi
  plohih=$((plohih + 1))
}

# ── Счёт дешёвых ключей по дереву ────────────────────────────────────────────
#
# ОДНА ФУНКЦИЯ НА ОБА ДЕРЕВА — нынешнее и то, что было на коммите съёмки. Двумя
# списками правил сверка сличала бы счёт со счётом, а не дерево с деревом:
# разойдись они хоть на файле без перевода строки в конце, и всякий ключ стал бы
# «неверным» на ровном месте — ровно та беда, что описана выше про `wc -l`.
#
# Считается ПО ФАЙЛАМ КАТАЛОГА, а не по git ls-files: дерево коммита съёмки
# развёрнуто архивом и своего индекса не имеет.
poschitat() { # каталог-корень -> строки «ключ<TAB>значение»
  ( cd "$1" || exit 1

  lf=0; lstrok=0; lfn=0
  for f in flang/stdlib/*.flang flang/stdlib/*.fp flang/stdlib/*.фп flang/stdlib/*.фланг flang/stdlib/*.fscript; do
    [ -f "$f" ] || continue
    lf=$((lf + 1)); lstrok=$((lstrok + $(strok "$f"))); lfn=$((lfn + $(fn "$f")))
  done
  printf 'библиотека.файлов\t%s\n'  "$lf"
  printf 'библиотека.строк\t%s\n'   "$lstrok"
  printf 'библиотека.функций\t%s\n' "$lfn"

  # Корпус — тот же набор, что у flang/scripts/proof-ledger.mjs (ФАЙЛЫ).
  kf=0; kstrok=0
  for f in $(find flang -type f \( -name '*.flang' -o -name '*.fp' -o -name '*.фп' -o -name '*.фланг' -o -name '*.fscript' \) \
             | grep -v '^flang/test/fixtures/' | grep -v '^flang/self/bootstrap/' | sort); do
    kf=$((kf + 1)); kstrok=$((kstrok + $(strok "$f")))
  done
  printf 'корпус.файлов\t%s\n' "$kf"
  printf 'корпус.строк\t%s\n'  "$kstrok"

  printf 'база.строк\t%s\n'     "$(strok flang/stdlib/postgres.flang)"
  printf 'база.функций\t%s\n'   "$(fn flang/stdlib/postgres.flang)"
  printf 'база.тотальных\t%s\n' "$(tot flang/stdlib/postgres.flang)"
  printf 'база.примеров\t%s\n'  "$(pr flang/stdlib/postgres.flang)"
  printf 'провод.строк\t%s\n'   "$(strok flang/stdlib/wire.flang)"
  printf 'провод.функций\t%s\n' "$(fn flang/stdlib/wire.flang)"
  printf 'провод.тотальных\t%s\n' "$(tot flang/stdlib/wire.flang)"
  printf 'провод.примеров\t%s\n'  "$(pr flang/stdlib/wire.flang)"
  printf 'план.строк\t%s\n'    "$(strok docs/examples/db/postgres-plan.flang)"
  printf 'план.примеров\t%s\n' "$(pr docs/examples/db/postgres-plan.flang)"
  printf 'планировщик.строк\t%s\n'    "$(strok flang/concurrency/scheduler.flang)"
  printf 'планировщик.функций\t%s\n'  "$(fn flang/concurrency/scheduler.flang)"
  printf 'планировщик.примеров\t%s\n' "$(pr flang/concurrency/scheduler.flang)"
  printf 'связь.строк\t%s\n'    "$(strok flang/concurrency/link.flang)"
  printf 'связь.функций\t%s\n'  "$(fn flang/concurrency/link.flang)"
  printf 'связь.примеров\t%s\n' "$(pr flang/concurrency/link.flang)"

  printf 'цели.всего\t%s\n'     "$(find flang/src/emit -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')"
  paired=0
  for target in flang/src/emit/*; do
    if [ -d "$target" ] && [ -f "flang/self/emit-${target##*/}.flang" ]; then paired=$((paired + 1)); fi
  done
  printf 'цели.близнецов\t%s\n' "$paired"
  printf 'выпуск.версия\t%s\n'  "$(flangrc_klyuch version)"

  o1=$(grep -oE 'FLANG_PROOF_[A-Z_]+' flang/self/obligations.flang 2>/dev/null | sort -u | wc -l | tr -d ' ')
  ov=$(cat flang/self/obligations.flang flang/self/proofterm.flang 2>/dev/null | grep -oE 'FLANG_PROOF_[A-Z_]+' | sort -u | wc -l | tr -d ' ')
  printf 'отказы.обязательств\t%s\n' "$o1"
  printf 'отказы.вывода\t%s\n'       "$((ov - o1))"
  printf 'отказы.всего\t%s\n'        "$ov"
  )
}

# ── Числа сайта ──────────────────────────────────────────────────────────────
chisla_sayta() {
  echo "ЧИСЛА САЙТА ($CHISLA) — дешёвые ключи, пересчитаны по исходникам:"
  snyato_otkuda
  poschitat . > "$VREMENNO.znacheniya"
  while IFS="$TAB" read -r klyuch vdereve; do
    [ -n "$klyuch" ] || continue
    sverit "$klyuch" "$(znach "$klyuch" "$CHISLA")" "$vdereve"
  done < "$VREMENNO.znacheniya"
  rm -rf "$VREMENNO.togda" "$VREMENNO.togda-znacheniya" "$VREMENNO.znacheniya"
  echo "  (дорогие ключи — корпус.функций, утверждения.*, носители.*, сторож.*,"
  echo "   словарь.* — здесь НЕ проверены: им нужен прогон двоичного по корпусу.)"
  vozrast_dorogih
}

# ── Возраст дорогих ключей ───────────────────────────────────────────────────
#
# ЗАЧЕМ. Дешёвая половина `numbers.json` пересчитывается здесь за секунды, и
# разойдясь, краснеет. Дорогая половина не пересчитывается ничем дешевле
# `bootstrap/flang run-script numbers:build` — прогон двоичного по всему корпусу, — и потому не краснела
# НИГДЕ И НИКОГДА. 29 августа 2026 это стоило вот чего: `корпус.файлов` в том же
# файле разошёлся 322 против 212, то есть корпус пересчитан заново, — а
# `корпус.функций` рядом остался стоять 24063 от 23 августа, и ни одна проверка
# об этом не сказала.
#
# ЧИСЛОМ, А НЕ СЛОВОМ. «Протухло» — не мера; мера — сколько файлов с тех пор
# сдвинулось. Приём тот же, что у ведомости доли доказанного: устаревание
# меряется числом.
#
# ПЕЧАТАЕТ, А НЕ КРАСНЕЕТ, и это решение, а не недосмотр. Работа CI, красная от
# того, чего ни один пуш починить не может (прогон стоит часы, а семя вдобавок
# отстало), за неделю приучает не смотреть. Тот же довод уже применён к разделу
# `--доля` и к невыпущенной работе в `--выпуск`.
vozrast_dorogih() {
  otkuda=$(sed -n 's/.*"дорогиеКоммит": *"\([^"]*\)".*/\1/p' "$CHISLA" | head -1)
  kogda=$(sed -n 's/.*"дорогиеДата": *"\([^"]*\)".*/\1/p' "$CHISLA" | head -1)
  if [ -z "$otkuda" ]; then
    echo "  дорогие ключи не говорят, когда сняты — происхождения в $CHISLA нет"
    return
  fi
  if ! git rev-parse -q --verify "$otkuda^{commit}" >/dev/null 2>&1; then
    # Коммит замера не в этом клоне — обычное дело при fetch-depth: 1, и это
    # НЕ беда: «не выгружен» и «не существует» здесь неразличимы.
    printf '  дорогие ключи сняты %s на %s — коммита нет в этом клоне, возраст не измерен\n' \
      "${kogda:-без даты}" "$otkuda"
    return
  fi
  sdvig=$(git diff --name-only "$otkuda" -- '*.flang' 2>/dev/null | wc -l | tr -d ' ')
  kommitov=$(git rev-list --count "$otkuda..HEAD" 2>/dev/null || echo '?')
  printf '  дорогие ключи сняты %s на %s: с тех пор коммитов %s, файлов .flang сдвинулось %s\n' \
    "${kogda:-без даты}" "$otkuda" "$kommitov" "$sdvig"
  if [ "${sdvig:-0}" -gt 0 ]; then
    echo "    значит они описывают дерево, которого нет. Пересъёмка — bootstrap/flang run-script numbers:build"
    echo "    (прогон двоичного по корпусу, часы), и она ждёт перепечатки семени."
  fi
}

# ── Доля доказанного ─────────────────────────────────────────────────────────
dolya_dokazannogo() {
  echo "ДОЛЯ ДОКАЗАННОГО ($DOLYA):"
  if [ ! -f "$DOLYA" ] || [ ! -f "$VEDOMOST" ]; then
    echo "  доля не записана — сверять нечего ($DOLYA, $VEDOMOST)"
    plohih=$((plohih + 1)); return
  fi
  zapisano_znam=$(znach знаменатель "$DOLYA")
  zapisano_chisl=$(znach числитель "$DOLYA")
  zapisano_dvoich=$(znach двоичный "$DOLYA")

  # Знаменатель считается по ИСХОДНИКАМ: строка, где обязательство объявлено.
  # Двоичный для этого не нужен.
  #
  # «для всех н обеспечивает …» — то же обязательство, написанное с явной
  # переменной. Счёт по ПЕРВОМУ СЛОВУ строки его не видел: строка начинается
  # с «для всех», а не с «обеспечивает». Так терялось 140 обязательств в
  # 76 файлах (замерено 30 августа 2026 на этом дереве: 13478 по прежнему
  # правилу против 13618 по нынешнему). Правило здесь обязано совпадать с
  # правилом scripts/ledgers/proved-share-of-a-file.fscript, иначе знаменатель сверки и
  # знаменатель ведомости расходятся молча.
  OBYAZ='^[[:space:]]*(для всех .*)?(обеспечивает|требует|закон)[[:space:]]'
  znam=$(git -c core.quotePath=false ls-files -z '*.flang' '*.fscript' \
         | xargs -0 grep -hacE "$OBYAZ" \
         | awk '{s += $1} END {print s + 0}')
  skazat "написано обязательств" "$zapisano_znam" "$znam"

  # ── ЗНАМЕНАТЕЛЬ РАЗЛОЖЕН: что в него входит и что из него ВЫНЕСЕНО ──────────
  #
  # «Не доказано» и «доказать нельзя» — разные вещи, и из знаменателя выносится
  # только второе. Иначе доля лжёт в другую сторону: потолок объявлен стом
  # процентами, которых достичь нельзя ни при какой работе (задача 1729).
  #
  # НИКОГДА — 92 строки, и причина у каждой по существу, а не «руки не дошли»:
  #   • «требует» (предусловие) — ДОПУЩЕНИЕ, а не утверждение о функции.
  #     Список приговоров строится фильтром `kind == "postcondition"`
  #     (flang/self/proof.flang), предусловие уезжает в ФАКТЫ доказательства
  #     постусловия, а наружу по нему идёт не вердикт, а счёт МЕСТ вызова
  #     ({sites, discharged}). Единица суда у него другая — вызов, а не строка:
  #     отказ зовётся FLANG_PRECONDITION_CALL и называет вызов. Строк столько
  #     же, мест — ноль, одно или сто.
  #   • «закон» в подделках flang/test/fixtures/binary-rules/** — файл написан
  #     затем, чтобы быть отвергнутым. У программы с замечаниями ведомости не
  #     бывает и не будет никогда.
  #
  # ОСТАЮТСЯ В ЗНАМЕНАТЕЛЕ «закон» честных программ: сегодня двоичный отвечает
  # по ним кодом 2 («судьи нет: правил не написано ни строкой»), но это долг
  # дерева, а не свойство обязательства. ⚠ Вшивание судьи их в числитель ещё не
  # приведёт: алфавит вердиктов у закона — "grid" и "violated", «доказано» у
  # него нет вовсе, и ведомость говорит это вслух («сетка конечна,
  # доказательством не является»). Нужен НОВЫЙ род вердикта, а не оракул.
  PODDELKI='flang/test/fixtures/binary-rules'
  treb=$(git -c core.quotePath=false ls-files -z '*.flang' '*.fscript' \
         | xargs -0 grep -hacE '^[[:space:]]*(для всех .*)?требует[[:space:]]' \
         | awk '{s += $1} END {print s + 0}')
  zak_pod=$(git -c core.quotePath=false ls-files -z "$PODDELKI/*.flang" \
         | xargs -0 grep -hacE '^[[:space:]]*(для всех .*)?закон[[:space:]]' \
         | awk '{s += $1} END {print s + 0}')
  zak_vse=$(git -c core.quotePath=false ls-files -z '*.flang' '*.fscript' \
         | xargs -0 grep -hacE '^[[:space:]]*(для всех .*)?закон[[:space:]]' \
         | awk '{s += $1} END {print s + 0}')
  nikogda=$((treb + zak_pod))
  segodnya=$((zak_vse - zak_pod))
  znam_doli=$((znam - nikogda))
  printf '  знаменатель разложен:  %s = %s постусловий + %s требует + %s закон\n' \
         "$znam" "$((znam - treb - zak_vse))" "$treb" "$zak_vse"
  printf '    НИКОГДА в числитель:  %s (требует %s + закон подделок %s) — вынесены\n' \
         "$nikogda" "$treb" "$zak_pod"
  printf '    нельзя сегодняшним двоичным: %s (закон честных программ) — остаются\n' \
         "$segodnya"
  skazat "знаменатель доли" "$(znach 'знаменатель доли' "$DOLYA")" "$znam_doli"

  # Опись обязана знать те же 97: поле «без приговора» считается по исходнику,
  # двоичный для него не нужен, и потому оно заполнено и там, где ведомости нет.
  bez_opis=$(awk -F'|' '/^\/\// || NF < 3 {next} $6 ~ /^[0-9]+$/ {s += $6} END {print s + 0}' "$VEDOMOST")
  skazat "без приговора в описи" "$bez_opis" "$((treb + zak_vse))"

  # Числитель воспроизводим ровно настолько, насколько не сдвинулись файлы, по
  # которым он снят. Ведомость хранит на файл md5, число написанных
  # обязательств И приговор — поэтому устаревание меряется числом, а вклад
  # сдвинувшегося файла можно вычесть поимённо.
  git -c core.quotePath=false ls-files '*.flang' '*.fscript' | while IFS= read -r f; do
    n=$(grep -acE "$OBYAZ" "$f" || true)
    [ "${n:-0}" -gt 0 ] || continue
    printf '%s|%s|%s\n' "$(md5sum "$f" | cut -d' ' -f1)" "$n" "$f"
  done > "$VREMENNO"

  # ПУТЬ БЕРЁТСЯ ИЗ ПОСЛЕДНЕГО ПОЛЯ, а не из третьего. Ведомость сменила
  # устройство: было «md5|написано|путь» (3 поля), стало
  # «md5|написано|доказано|сетка|объявлено|без приговора|путь» (7 полей).
  # При счёте по $3 путь читался из числа «доказано», ни одна строка не
  # сходилась с деревом, и сверка печатала «ушло 56, прибыло 439» — цифры,
  # не значащие ничего. $NF читает оба устройства и не заметит третьего.
  #
  # ЧИСЛИТЕЛЬ ТЕПЕРЬ СЧИТАЕТСЯ ПОИМЁННО. Прежняя опись держала на файл только
  # md5 и число НАПИСАННЫХ обязательств, поэтому вклад сдвинувшегося файла
  # вычесть было не из чего и доля снималась только целиком — 437 прогонов,
  # 12,7 ч. Теперь на каждый файл записан приговор, и числитель складывается
  # из несдвинувшихся файлов, а сдвинувшийся стоит отдельной строкой со своей
  # ценой: переснять надо ЕГО, а не дерево.
  itog=$(awk -F'|' '
    FNR == NR {
      if ($0 ~ /^\/\// || NF < 3) next
      p = $NF; bylo[p] = $1; obyaz[p] = $2
      if (NF >= 7 && $3 ~ /^[0-9]+$/) { dok[p] = $3; sudili[p] = 1 }
      next
    }
    {
      p = $NF; est[p] = 1
      if (!(p in bylo))        { pribylo += 1 }
      else if (bylo[p] != $1)  { sdvinulos += 1; podvoprosom += obyaz[p]
                                 if (p in dok) dok_sdv += dok[p]
                                 imena = imena "    сдвинулся " p " (" obyaz[p] ")\n" }
      else if (p in dok)       { chisl_zhiv += dok[p]; n_zhiv += 1 }
    }
    END {
      for (p in bylo) if (!(p in est)) { ushlo += 1; podvoprosom += obyaz[p]
                                        if (p in dok) dok_sdv += dok[p] }
      printf "%d %d %d %d %d %d %d\n%s", sdvinulos + 0, ushlo + 0, pribylo + 0, \
             podvoprosom + 0, chisl_zhiv + 0, n_zhiv + 0, dok_sdv + 0, imena
    }' "$VEDOMOST" "$VREMENNO")
  n_sdv=$(printf '%s' "$itog" | head -1 | cut -d' ' -f1)
  n_ush=$(printf '%s' "$itog" | head -1 | cut -d' ' -f2)
  n_pri=$(printf '%s' "$itog" | head -1 | cut -d' ' -f3)
  ob_sdv=$(printf '%s' "$itog" | head -1 | cut -d' ' -f4)
  ch_zhiv=$(printf '%s' "$itog" | head -1 | cut -d' ' -f5)
  n_zhiv=$(printf '%s' "$itog" | head -1 | cut -d' ' -f6)
  dok_sdv=$(printf '%s' "$itog" | head -1 | cut -d' ' -f7)

  if [ "$n_sdv" = 0 ] && [ "$n_ush" = 0 ] && [ "$n_pri" = 0 ]; then
    printf '  числитель %s — ЖИВ: ни один файл с обязательствами не сдвинулся\n' "$zapisano_chisl"
  else
    printf '  числитель %s — под вопросом на %s обязательств из %s\n' "$zapisano_chisl" "$ob_sdv" "$zapisano_znam"
    printf '    файлов сдвинулось %s, ушло %s, прибыло %s\n' "$n_sdv" "$n_ush" "$n_pri"
    [ -n "${PODROBNO:-}" ] && printf '%s\n' "$itog" | tail -n +2 || true
    plohih=$((plohih + 1))
  fi

  # Пересчёт ПО ФАЙЛАМ. Возможен только с ведомостью, несущей приговор: старая
  # (md5 и число написанных) этого не давала, и доля снималась целиком.
  if [ "$n_zhiv" -gt 0 ]; then
    printf '  доказано у несдвинувшихся файлов: %s (файлов %s)\n' "$ch_zhiv" "$n_zhiv"
    if [ "$dok_sdv" -gt 0 ]; then
      printf '    из числителя под вопросом %s доказанных у %s файлов — переснять надо их, а не дерево\n' \
             "$dok_sdv" "$((n_sdv + n_ush))"
    fi
  fi
  rm -f "$VREMENNO"

  if [ -x bootstrap/flang ]; then
    skazat "двоичный (md5)" "$zapisano_dvoich" "$(md5sum bootstrap/flang | cut -d' ' -f1)"
  else
    echo "  двоичный не собран — сверить нечем (make -C bootstrap -j8)"
  fi

  # Заслон, без которого всякая доля доказанного лжёт: двоичный собран из СЕМЕНИ,
  # и пока семя отстало, он судит по старым правилам.
  # Ключ обхода спрашивается ЗДЕСЬ, а не отдаётся заслону. Заслон при ключе
  # отвечает нулём — то же, что «семя свежее», — и сверка печатала бы «семя
  # отвечает исходникам» там, где семя не сверяли вовсе. Зелёное, полученное
  # обходом, остаётся зелёным, но обязано называть себя.
  if [ -n "${SEMYA_OTSTALO_ZNAYU:-}" ]; then
    echo "  СЕМЯ НЕ СВЕРЯЛОСЬ: судим по прямому указанию (SEMYA_OTSTALO_ZNAYU)."
    echo "    свежесть семени держит своя проверка: bootstrap/flang run-script seed:freshness"
  elif bootstrap/flang run-script seed:freshness --what "доля доказанного" >/dev/null 2>&1; then
    echo "  семя отвечает исходникам — приговоры про это дерево"
  else
    echo "  СЕМЯ ОТСТАЛО: двоичный судит по старым правилам, и всякая доля"
    echo "    доказанного описывает дерево, которого нет (bootstrap/flang run-script seed:freshness)"
    plohih=$((plohih + 1))
  fi
}

# ── Перепись не-flang ────────────────────────────────────────────────────────
perepis() {
  echo 'ЧТО В ДЕРЕВЕ НЕ НА FLANG (за утверждением «всё написано на flang»):'
  git -c core.quotePath=false ls-files '*.c' '*.h' '*.js' '*.mjs' '*.py' '*.sh' '*.java' \
      '*.cs' '*.go' '*.rs' '*.ex' '*.erl' '*.rb' '*.lua' '*.vim' '*.awk' '*.html' '*.css' \
  | while IFS= read -r f; do
      n=$(wc -l < "$f")
      if head -3 "$f" | grep -q 'Сгенерировано flang'; then k="напечатано компилятором"
      else
        case "$f" in
          flang/src/emit/*)         k="рантайм цели печати" ;;
          flang/concurrency/bin/node.*)    k="хозяин узла на цели" ;;
          docs/benchmarks/*|docs/examples/host-boundary/*) k="замеряемый материал" ;;
          docs/editors/*|packaging/homebrew/*|docs/site/search.js|docs/site/search-check.mjs|docs/examples/web/wasm/probe.mjs)
                                    k="чужая среда" ;;
          *)                        k="ДОЛГ" ;;
        esac
      fi
      echo "$k|$n"
    done \
  | awk -F'|' '{c[$1]++; s[$1]+=$2; vc++; vs+=$2}
               END {for (k in s) printf "  %-24s файлов %4d  строк %7d\n", k, c[k], s[k];
                    printf "  %-24s файлов %4d  строк %7d\n", "ВСЕГО НЕ НА FLANG", vc, vs}' \
  | sort
  git -c core.quotePath=false ls-files -z '*.flang' '*.fscript' | xargs -0 wc -l | tail -1 \
  | awk '{printf "  %-24s               строк %7d\n", "НА FLANG", $1}'
}

# ── Выпуск: объявленная версия против выпущенных ─────────────────────────────
#
# Объявленная версия обязана быть выпущена: это краснеет. Невыпущенная работа
# после тега называется числом: это печатается и не краснеет.
#
# «Теги не выгружены» и «тега нет» — разные исходы: `actions/checkout` по
# умолчанию тянет одну ревизию без тегов, и «тега нет» там значило бы «не
# выгружали». «Выпуск готовится» — третий исход. Коммит версии ложится в дерево
# до метки, и между ними сверка краснела на каждом выпуске. Готовящийся выпуск
# узнаётся по двум приметам сразу: версия старше самого свежего тега ровно на
# один шаг, и заметка о ней лежит в docs/release-notes.json. Тогда это
# предупреждение, код 0; нет любой из двух — расхождение настоящее.

# Версии по старшинству; предвыпуск младше своей версии: rc.2 < rc.10 < 1.0.0.
po_starshinstvu() {
  awk -F- '{ h = (NF > 1) ? substr($0, length($1) + 2) : "zz"; split($1, c, ".");
             print c[1], c[2], c[3], h, $0 }' | sort -k1,1n -k2,2n -k3,3n -k4,4V | awk '{ print $5 }'
}

# Один ли шаг от выпущенной $1 до объявленной $2: z+1, y+1 с нулём, x+1 с двумя
# нулями, либо следующий предвыпуск или выпуск той же версии (1.0.0-rc.1 → 1.0.0).
odin_shag() {
  b=${1%%-*}; n=${2%%-*}
  case "$b$n" in *[!0-9.]* | "") return 1 ;; esac
  x=${b%%.*}; y=${b#*.}; y=${y%%.*}; z=${b##*.}
  case "$n" in "$x.$y.$((z + 1))" | "$x.$((y + 1)).0" | "$((x + 1)).0.0") return 0 ;; esac
  [ "$n" = "$b" ] && [ "$1" != "$b" ] && [ "$1" != "$2" ]
}

# Заметка о версии $1: ключ выпуска стоит в файле с отступом в четыре пробела.
zametka_est() { grep -qs "^    \"$1\": {" docs/release-notes.json; }

vypusk() {
  echo "ВЫПУСК (объявленное деревом против выпущенного):"
  v_paket=$(flangrc_klyuch version)
  echo "  версия в .flangrc        $v_paket"

  if [ -z "$(git tag -l 'v[0-9]*' 2>/dev/null)" ]; then
    echo "  теги не выгружены — сверить нечем (git fetch --tags, в CI fetch-depth: 0)"
    return
  fi

  svezhiy=$(git tag -l 'v[0-9]*' | sed 's/^v//' | po_starshinstvu | tail -1)

  if ! git rev-parse -q --verify "refs/tags/v$v_paket" >/dev/null 2>&1 \
     && odin_shag "$svezhiy" "$v_paket" && zametka_est "$v_paket"; then
    echo "  ПРЕДУПРЕЖДЕНИЕ: выпуск $v_paket готовится — тега ещё нет, самый свежий тег v$svezhiy"
    echo "    версия старше тега на один шаг, заметка о ней есть; порядок — docs/releasing.md"
    return
  fi

  skazat "самый свежий тег" "$svezhiy" "$v_paket"

  if git rev-parse -q --verify "refs/tags/v$v_paket" >/dev/null 2>&1; then
    posle=$(git rev-list --count "v$v_paket..HEAD" 2>/dev/null || echo 0)
    umeniy=$(git log --format=%s "v$v_paket..HEAD" 2>/dev/null | grep -c '^feat' || true)
    pochinok=$(git log --format=%s "v$v_paket..HEAD" 2>/dev/null | grep -c '^fix' || true)
    printf '  после тега v%s: коммитов %s, из них новых умений %s, починок %s\n' \
      "$v_paket" "$posle" "$umeniy" "$pochinok"
    echo "    это НЕ беда: число — мера того, сколько работы стоит невыпущенной."
    echo "    Решение «выпускать» принимает человек; здесь оно перестаёт быть незаметным."
  else
    printf '  тега v%s НЕТ: дерево объявляет версию, которой никто не выпускал\n' "$v_paket"
    odin_shag "$svezhiy" "$v_paket" || echo "    это не готовящийся выпуск: от v$svezhiy до $v_paket не один шаг"
    zametka_est "$v_paket" || echo "    это не готовящийся выпуск: заметки о $v_paket нет в docs/release-notes.json"
    plohih=$((plohih + 1))
  fi
}

# ── Числа прозы: страницы против дерева ─────────────────────────────
#
# ЗАЧЕМ. Числа `numbers.json` держит подстановка `{{ключ}}`, и разойтись молча им
# больше не дают. Но добрая половина чисел, которые проект говорит о себе, стоит
# в прозе НАБРАННОЙ РУКОЙ — в README, в шапке `AGENTS.md`, на страницах сайта, —
# и её не сторожило ничто. 29 августа 2026 замер показал цену этого: примеров
# было объявлено 190 при 191 в дереве и «ещё 183» при 176; отпечаток семени
# объявлял 37 файлов при 42 строках; «три решающих правила» стояли на той же
# странице, где двенадцать. Ни одно из этих чисел не появилось со зла — каждое
# было верным в день, когда его написали.
#
# Здесь спрашиваются те из них, которые считаются БЕЗ двоичного: пересчёт стоит
# доли секунды, и потому вопрос можно задавать на каждый пуш.
#
# ЧТО СЮДА НЕ ВХОДИТ. Числа, для которых нужен прогон компилятора (доля
# доказанного, носители, утверждения) — их держит `--числа` и своя оговорка.
# БУКВЕННЫХ ДИАПАЗОНОВ ЗДЕСЬ НЕТ, И ЭТО НЕ ВКУС. Работа CI идёт без локали
# (LC_ALL не выставлен, значит POSIX), а `[а-я]` — диапазон ПО ПОРЯДКУ СЛОВАРЯ:
# без русской локали кириллица в нём не буква, и выражение не совпадает ни с
# чем. Замерено 30 августа 2026: `программ[а-я]* на flang в 22 наборах` под
# ru_RU.UTF-8 находит строку, под C — не находит ничего, и сверка сравнивает
# пустоту с 22, то есть краснеет на ровном месте. Поймать это раньше было
# нечем: до сегодня работа падала на первом же шаге и до прозы не доходила.
# Вместо диапазона — «что угодно, кроме разделителя»: `[^ ]*`, `[^,]+`. Они
# работают побайтно и одинаковы в любой локали.
proza() {
  echo "ЧИСЛА ПРОЗЫ (страницы против дерева):"

  # Примеры: сколько программ и сколько наборов.
  pr_vsego=$(find docs/examples -name '*.flang' | wc -l | tr -d ' ')
  pr_naborov=$(find docs/examples -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')
  pr_ostalnyh=$(find docs/examples -name '*.flang' \
                | grep -vE '^docs/examples/(web/shortener|library-api)/' | wc -l | tr -d ' ')
  skazat "layout.ru: программ"  "$(grep -oE 'docs/examples/ +[0-9]+ программ' docs/repository-layout.ru.md | grep -oE '[0-9]+')" "$pr_vsego"
  skazat "layout: программ"     "$(grep -oE 'docs/examples/ +[0-9]+ flang programs' docs/repository-layout.md | grep -oE '[0-9]+')" "$pr_vsego"
  skazat "layout.ru: наборов"   "$(grep -oE 'программ[^ ]* на flang в [0-9]+ наборах' docs/repository-layout.ru.md | grep -oE '[0-9]+' | tail -1)" "$pr_naborov"
  skazat "layout: наборов"      "$(grep -oE 'flang programs in [0-9]+ sets' docs/repository-layout.md | grep -oE '[0-9]+')" "$pr_naborov"
  skazat "layout.ru: остальных" "$(grep -oE 'ещё [0-9]+ программ' docs/repository-layout.ru.md | grep -oE '[0-9]+')" "$pr_ostalnyh"
  skazat "layout: остальных"    "$(grep -oE '[0-9]+ more programs in' docs/repository-layout.md | grep -oE '[0-9]+')" "$pr_ostalnyh"

  # Библиотека: модулей, функций, тотальных, примеров — одной фразой на обеих страницах раскладки.
  bf=0; bfn=0; btot=0; bpr=0
  for f in flang/stdlib/*.flang; do
    [ -f "$f" ] || continue
    bf=$((bf + 1)); bfn=$((bfn + $(fn "$f"))); btot=$((btot + $(tot "$f"))); bpr=$((bpr + $(pr "$f")))
  done
  skazat "layout.ru: модулей"   "$(grep -oE '\*\*[0-9]+ модул[^,]+, [0-9]+ функц' docs/repository-layout.ru.md | grep -oE '[0-9]+' | head -1)" "$bf"
  skazat "layout.ru: функций"   "$(grep -oE '\*\*[0-9]+ модул[^,]+, [0-9]+ функц' docs/repository-layout.ru.md | grep -oE '[0-9]+' | tail -1)" "$bfn"
  skazat "layout: модулей"      "$(grep -oE '\*\*[0-9]+ modules, [0-9]+' docs/repository-layout.md | grep -oE '[0-9]+' | head -1)" "$bf"
  skazat "layout: функций"      "$(grep -oE '\*\*[0-9]+ modules, [0-9]+' docs/repository-layout.md | grep -oE '[0-9]+' | tail -1)" "$bfn"

  # Теоремы: всего в дереве и в библиотеке. Ключ -a обязателен — без него
  # flang/concurrency/link.flang пропускается молча (это уже ловили).
  #
  # Проза читается ПЛОСКОЙ — переносы строк заменены пробелами. Иначе вопрос
  # зависит от того, где редактор перенёс строку: «из них 55 в\nстандартной»
  # не совпадает с образцом, а «из них 55 в стандартной» совпадает, и обёртка
  # молча превращает проверку в непроверку.
  t_vsego=$(grep -racE '^[[:space:]]*теорема ' flang --include='*.flang' | awk -F: '{s+=$2} END {print s+0}')
  t_bibl=$(grep -racE '^[[:space:]]*теорема ' flang/stdlib --include='*.flang' | awk -F: '{s+=$2} END {print s+0}')

  # Решающих правил ядра — счёт берётся у самого ядра, и на обеих страницах он
  # стоит дважды: цифрой в скобках при команде и словом в прозе.
  pravil=$(grep -c 'тотальная функция «Правило' flang/self/proof-kernel.flang | tr -d ' ')
  skazat "proofs: правил ядра"    "$(plosko docs/site/proofs.md | grep -oE 'The kernel has [0-9]+ rules' | grep -oE '[0-9]+')" "$pravil"
  skazat "proofs.ru: правил ядра" "$(plosko docs/site/proofs.ru.md | grep -oE 'У ядра [0-9]+ правил' | grep -oE '[0-9]+')" "$pravil"
  if grep -q 'три решающих правила\|the three decision rules' docs/site/proofs.ru.md docs/site/proofs.md docs/site/learning.ru.md 2>/dev/null; then
    echo "  правил ядра словом    на странице «три решающих правила» при $pravil в ядре  РАЗОШЛОСЬ"
    plohih=$((plohih + 1))
  fi

  # Отпечаток семени: сколько строк во ВХОДНОЙ половине (замыкание компилятора
  # и дословный рантайм) — ровно то, что называет README. С 31 августа 2026 у
  # отпечатка появилась ВТОРАЯ половина, «тело семени» (что печать положила в
  # bootstrap/, сверяется --telo), и она начинается со строки-метки «# ── тело
  # семени ──»: без `exit` на этой метке awk считал бы хеши из обеих половин
  # разом, а README всегда говорило только о первой — числа разошлись бы даже
  # на дереве, где всё остальное верно, и находка выглядела бы как чужая беда.
  otp=$(awk '/^# ── тело семени ──$/{exit} NF==2 && $1 ~ /^[0-9a-f]{64}$/' scripts/seed-fingerprint | wc -l | tr -d ' ')
  skazat "layout.ru: строк отпечатка" "$(grep -oE 'хешированной строке на файл — [0-9]+ строк' docs/repository-layout.ru.md | grep -oE '[0-9]+')" "$otp"
  skazat "layout: строк отпечатка"    "$(grep -oE 'one hashed line each — [0-9]+ lines' docs/repository-layout.md | grep -oE '[0-9]+')" "$otp"

}

# ── Напечатанные команды: работают ли они как напечатаны ─────────────────────
#
# ЗАЧЕМ. Число, которого нельзя воспроизвести командой, публиковать нельзя, — но
# и команда, которая не работает как напечатана, ничем не лучше числа с потолка.
# 29 августа 2026 таких команд в дереве нашлось ТРИДЦАТЬ ПЯТЬ, и одну из них
# читатель встречал на главной странице сайта первым же абзацем.
#
# Ловушка. `--plan` берёт имя плана КАК ЕСТЬ. Ёлочки — способ языка писать имена
# в исходнике, но в командной строке они становятся частью имени, а пробел без
# кавычек оболочки разбивает имя на два довода. Обе половины проверены прогоном:
#
#   flang io …shortcut-collector.fscript --plan «Целость»   FLANG_UNKNOWN_PLAN, код 2
#   flang io …kernel-forgeries.fscript --plan «Аксиом ноль»
#                                       «непонятный ключ «ноль»»», код 2
#   flang io …shortcut-collector.fscript --plan Целость     код 0
#   flang io …kernel-forgeries.fscript --plan 'Аксиом ноль'   код 0
#
# ЧТО СПРАШИВАЕТСЯ. Только строки вида `flang io … --plan «…»`, то есть команды,
# а не проза о ключе: «единственный отбор — `--plan «Имя»`» — рассказ об
# устройстве, его трогать незачем.
#
# ЧЕГО СПРАШИВАТЬ НЕЛЬЗЯ, и это не поблажка, а обратная сторона того же правила:
#
#   flang/self/cli.flang, flang/src/emit/**, bootstrap/**  — сама справка
#       двоичного. Она печатает `--plan «Имя»`, показывая ёлочками место под
#       имя. Справка сбивает с толку, и об этом сказано на странице про командную
#       строку, но переписать её можно только перепечаткой семени.
#   docs/javascript-inventory.md — ДОСЛОВНАЯ выписка вывода `flang io --help`.
#       Поправить выписку значило бы соврать о том, что двоичный печатает.
#   docs/site/cli.md, docs/site/cli.ru.md — там ломаная форма показана НАРОЧНО,
#       рядом с рабочей: страница учит именно этой разнице.
#   docs/zettel/flang-io-cannot-be-the-entry-point-for-shortcuts.md — заметка, в
#       которой ловушка и была измерена; она тоже показывает обе формы.
#   этот файл — по той же причине: разбор ловушки стоит десятью строками выше.
komandy() {
  echo "НАПЕЧАТАННЫЕ КОМАНДЫ (работают ли они как напечатаны):"
  git -c core.quotePath=false grep -n -- '--plan «' -- \
      ':!bootstrap' ':!flang/self/cli.flang' ':!flang/src/emit' \
      ':!docs/javascript-inventory.md' ':!docs/site/cli.md' ':!docs/site/cli.ru.md' \
      ':!docs/zettel/flang-io-cannot-be-the-entry-point-for-shortcuts.md' \
      ':!scripts/guards/published-vs-tree.sh' \
    | grep 'flang io ' > "$VREMENNO.kmd" || true

  n=$(wc -l < "$VREMENNO.kmd" | tr -d ' ')
  if [ "$n" = 0 ]; then
    [ -n "${PODROBNO:-}" ] && echo "  ни одной команды с ёлочками в имени плана" || true
  else
    printf '  команд с ёлочками в имени плана: %s — как напечатаны, они ОТКАЗЫВАЮТ\n' "$n"
    sed 's/^/    /' "$VREMENNO.kmd"
    echo "    лечится так: --plan 'Имя плана' — без ёлочек, в кавычках оболочки"
    plohih=$((plohih + n))
  fi
  rm -f "$VREMENNO.kmd"
}

# ── Карта раскладки: docs/repository-layout против корня дерева ──────────────────────────────
#
# ЗАЧЕМ. Карта каталогов в README сверялась пробой `flang/test/readme-layout.test.mjs`.
# Проба удалена вместе с реализацией на JavaScript, и с того дня карта держалась
# рукой. Держалась плохо: 29 августа 2026 README на обоих языках говорил «у корня
# 10 каталогов» при одиннадцати, а каталога `docs/tasks/` в карте не было вовсе —
# читатель, искавший открытую работу дерева, узнать о ней из README не мог.
#
# Здесь восстановлено ровно то, что делала проба, и без единой зависимости:
# число у корня и состав карты. Скрытые каталоги (`.github/`, `.claude/`) карта
# называть вправе, но не обязана; НЕскрытый каталог обязана назвать каждый.
#
# Сортировка идёт под LC_ALL=C: `comm` сличает строки байтами, и в другой
# раскладке он объявляет «input is not in sorted order» на ровном месте.
karta() {
  echo "КАРТА РАСКЛАДКИ (docs/repository-layout против корня дерева):"
  git -c core.quotepath=off ls-files | sed -n 's|^\([^./][^/]*\)/.*|\1|p' | LC_ALL=C sort -u > "$VREMENNO.derevo"
  n_dereve=$(wc -l < "$VREMENNO.derevo" | tr -d ' ')

  for f in docs/repository-layout.md docs/repository-layout.ru.md; do
    skazano=$(grep -aoE '(There are|У корня) [0-9]+ (directories at the root|каталогов)' "$f" \
              | head -1 | grep -oE '[0-9]+')
    skazat "$f: число у корня" "${skazano:-нет}" "$n_dereve"

    awk '/КАРТА-НАЧАЛО/{v=1; next} /КАРТА-КОНЕЦ/{v=0} v' "$f" \
      | grep -aoE '^[^[:space:]/]+/' | tr -d '/' | LC_ALL=C sort -u > "$VREMENNO.karta"

    ne_nazvan=$(LC_ALL=C comm -23 "$VREMENNO.derevo" "$VREMENNO.karta" | tr '\n' ' ')
    if [ -n "$(printf '%s' "$ne_nazvan" | tr -d ' ')" ]; then
      printf '  %-22s в дереве есть, в карте нет: %s  РАЗОШЛОСЬ\n' "$f" "$ne_nazvan"
      plohih=$((plohih + 1))
    fi

    vydumano=$(LC_ALL=C comm -13 "$VREMENNO.derevo" "$VREMENNO.karta" | grep -v '^\.' | tr '\n' ' ')
    if [ -n "$(printf '%s' "$vydumano" | tr -d ' ')" ]; then
      printf '  %-22s в карте есть, в дереве нет: %s  РАЗОШЛОСЬ\n' "$f" "$vydumano"
      plohih=$((plohih + 1))
    fi
  done
  rm -f "$VREMENNO.derevo" "$VREMENNO.karta"
}

case "$razdel" in
  --числа)    chisla_sayta ;;
  --доля)     dolya_dokazannogo ;;
  --перепись) perepis ;;
  --выпуск)   vypusk ;;
  --карта)    karta ;;
  --команды)  komandy ;;
  --проза)    proza ;;
  --всё)      chisla_sayta; echo; proza; echo; dolya_dokazannogo; echo; perepis; echo; vypusk; echo; karta; echo; komandy ;;
  *) echo "непонятный довод: $razdel" >&2; exit 2 ;;
esac

echo
if [ "$plohih" = 0 ]; then
  echo "опубликованное сходится с деревом"
  exit 0
fi
echo "ОПУБЛИКОВАННОЕ РАЗОШЛОСЬ С ДЕРЕВОМ в $plohih местах."
echo "Числа сайта переписываются прогоном: bootstrap/flang run-script numbers:build  (часы, зовёт двоичный)."
echo "Доля доказанного снимается заново по scripts/ledgers/proved-share.json."
exit 1
# короткая команда «published:check» sh — разошлось ли опубликованное с деревом: дешёвые числа сайта, доля доказанного и перепись не-flang — за секунды и без двоичного
