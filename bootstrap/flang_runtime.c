/*
 * Сгенерировано flang (бэкенд C, flang/self/emit-c.flang).
 * Не редактировать руками.
 * Модуль flang: «Compiler flang».
 * Файл: рантайм: реализация.
 * Правьте исходник на flang и печатайте заново:
 * любая правка здесь потеряется.
 */
/* SPDX-FileCopyrightText: 2026 Digitable (Marat Zimnurov) */
/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * Рантайм flang для бэкенда C — реализация.
 *
 * Всё, что здесь есть, существует ради одного требования: сгенерированная
 * программа обязана давать те же значения и те же диагностики (код И текст),
 * что flang/src/interpret.mjs. Поэтому сообщения скопированы дословно, вплоть
 * до кавычек-ёлочек, порядок операций в процентах — как в ядре FTS, а число
 * печатается по правилам ECMAScript Number::toString, а не «как выйдет у %g».
 *
 * Зависимости — только стандартная библиотека C99. Единственное исключение —
 * стек: `fl_call_deep` и `fl_stack_room` спрашивают о нём POSIX (pthread,
 * getrlimit), потому что в C99 стека нет вовсе, а обещание «завершится ИЛИ
 * ОТКАЖЕТ ЧЕСТНО» без него не держится. Исключение обнесено проверкой платформы
 * и выключается одним `-DFL_NO_POSIX_STACK`: тогда файл снова чистый C99, а
 * сторож в `fl_enter` считает по FL_STACK_ROOM_FALLBACK.
 *
 * Второе исключение — WebAssembly, и оно ровно про то же самое, только отвечает
 * не система, а сам двоичный файл: у wasm стека тоже нет в языке, зато есть в
 * РАЗМЕТКЕ ПАМЯТИ модуля, которую делает компоновщик, и оттуда его настоящий
 * размер виден без единого системного вызова (см. `fl_wasm_room`). Выключается
 * одним `-DFL_NO_WASM_STACK`.
 */
#if !defined(FL_NO_POSIX_STACK) && (defined(__unix__) || defined(__unix) ||    \
                                    (defined(__APPLE__) && defined(__MACH__)))
/* Просить POSIX-объявления обязательно: под `-std=c99` их не видно. */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#define FL_POSIX_STACK 1
#endif

/*
 * ТОТ ЖЕ РАЗРЫВ, ЧТО У `flang_repl.c` (см. его комментарий выше по дереву и
 * `docs/zettel/a-feature-macro-that-opens-on-glibc-closes-on-darwin.md`):
 * `_POSIX_C_SOURCE` на Darwin ЗАКРЫВАЕТ то, что на glibc открывает. Здесь под
 * ним `sigaction`/`sigemptyset` (окно наблюдения) и `getrlimit` (предел
 * стека) — не проверено на настоящем Darwin (машины нет), но фикс безвреден
 * там, где не нужен: `_DARWIN_C_SOURCE` только поднимает видимость, ничего
 * не забирая. Без него этот файл рискует тем же самым `error: call to
 * undeclared function`, только с другим именем функции.
 */
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
#define _DARWIN_C_SOURCE
#endif

#if defined(__wasm__) && !defined(FL_NO_WASM_STACK)
#define FL_WASM_STACK 1
#endif

#include "flang_runtime.h"

#include <errno.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#ifdef FL_POSIX_STACK
#include <pthread.h>
#include <sys/resource.h>
/* Окно наблюдения: сигнал, `write` в дескриптор 2 и чтение /proc/self/statm.
   Всё, что здесь нужно, объявлено тем же _POSIX_C_SOURCE, что и стек. */
#include <fcntl.h>
#include <signal.h>
#include <sys/time.h>
#include <unistd.h>
#define FL_WATCH 1
#define FL_THREAD_LOCAL __thread
#else
#define FL_THREAD_LOCAL
#endif

#ifdef FL_WASM_STACK
/*
 * Границы теневого стека, объявленные компоновщиком wasm. Символы слабые:
 * модуль, собранный так, что их нет, обязан собираться и работать — просто без
 * этого знания, по запасному числу. Значений у них нет, значение имеет их
 * АДРЕС: это отметки в разметке линейной памяти, а не переменные.
 */
extern char __heap_base __attribute__((weak));
extern char __data_end __attribute__((weak));
#endif

char *fl_read_all(FILE *stream, size_t *length) {
  size_t capacity = 65536;
  size_t used = 0;
  char *data = (char *)malloc(capacity);
  if (data == NULL) {
    return NULL;
  }
  for (;;) {
    const size_t room = capacity - used - 1;
    const size_t got = fread(data + used, 1, room, stream);
    char *bigger;
    if (ferror(stream)) {
      break;
    }
    used += got;
    if (got < room) {
      data[used] = '\0';
      *length = used;
      return data;
    }
    if (capacity > SIZE_MAX / 2) {
      break;
    }
    bigger = (char *)realloc(data, capacity * 2);
    if (bigger == NULL) {
      break;
    }
    data = bigger;
    capacity *= 2;
  }
  free(data);
  return NULL;
}

/* ═════════════════════════════ арена ═════════════════════════════ */

/*
 * Выравнивание: объединение самых «требовательных» типов. В C99 нет
 * max_align_t, а угадывать «наверное, 8» значило бы поймать SIGBUS на первой
 * же платформе со строгим выравниванием — а целятся сюда как раз такие
 * (RISC-V, старые ARM).
 */
typedef union fl_align {
  long double as_long_double;
  double as_double;
  void *as_pointer;
  size_t as_size;
} fl_align;

#define FL_ALIGNMENT (sizeof(fl_align))
#define FL_CHUNK_MIN (size_t)(64u * 1024u)

/*
 * Сколько кусков откат ОСТАВЛЯЕТ арене, отдавая остальные системе. Ноль значит
 * «отдать весь хвост»; разбор и цена каждого варианта — в замере над
 * `fl_arena_rollback`.
 */
#ifndef FL_ARENA_KEEP
#define FL_ARENA_KEEP (size_t)4
#endif

struct fl_chunk {
  fl_chunk *next;
  size_t used;
  size_t capacity;
  size_t recycle_mark;
  size_t recycle_next;
};

static size_t fl_round_up(size_t size) {
  const size_t remainder = size % FL_ALIGNMENT;
  return remainder == 0 ? size : size + (FL_ALIGNMENT - remainder);
}

static char *fl_chunk_data(fl_chunk *chunk) {
  return (char *)chunk + fl_round_up(sizeof(fl_chunk));
}

static size_t fl_memory_cap = 0;
static bool fl_memory_cap_told = false;
static size_t fl_memory_taken = 0;
static fl_memory_stop fl_memory_seen;
#ifdef FL_POSIX_STACK
static pthread_mutex_t fl_memory_guard = PTHREAD_MUTEX_INITIALIZER;
#endif

static void fl_memory_note(size_t asked);

static void fl_memory_lock(void) {
#ifdef FL_POSIX_STACK
  pthread_mutex_lock(&fl_memory_guard);
#endif
}

static void fl_memory_unlock(void) {
#ifdef FL_POSIX_STACK
  pthread_mutex_unlock(&fl_memory_guard);
#endif
}

static bool fl_memory_buy(size_t bytes) {
  bool fits = true;
  if (fl_memory_cap == 0) {
    return true;
  }
  fl_memory_lock();
  if (fl_memory_taken > fl_memory_cap ||
      bytes > fl_memory_cap - fl_memory_taken) {
    fits = false;
    fl_memory_note(bytes);
  } else {
    fl_memory_taken += bytes;
  }
  fl_memory_unlock();
  return fits;
}

static void fl_memory_sell(size_t bytes) {
  if (fl_memory_cap == 0) {
    return;
  }
  fl_memory_lock();
  fl_memory_taken = bytes > fl_memory_taken ? 0 : fl_memory_taken - bytes;
  fl_memory_unlock();
}

void fl_memory_limit_set(size_t bytes) {
  fl_memory_cap = bytes;
  fl_memory_cap_told = true;
}

size_t fl_memory_limit(void) { return fl_memory_cap; }

bool fl_memory_limit_told(void) { return fl_memory_cap_told; }

size_t fl_memory_held(void) { return fl_memory_taken; }

const fl_memory_stop *fl_memory_stopped(void) { return &fl_memory_seen; }

size_t fl_memory_physical(void) {
#if defined(FL_POSIX_STACK) && defined(_SC_PHYS_PAGES) && defined(_SC_PAGESIZE)
  const long pages = sysconf(_SC_PHYS_PAGES);
  const long page = sysconf(_SC_PAGESIZE);
  if (pages <= 0 || page <= 0 || (size_t)pages > ((size_t)-1) / (size_t)page) {
    return 0;
  }
  return (size_t)pages * (size_t)page;
#else
  return 0;
#endif
}

void fl_arena_init(fl_arena *arena) {
  fl_arena_init_small(arena, FL_CHUNK_MIN);
}

void fl_arena_init_small(fl_arena *arena, size_t least) {
  if (arena == NULL) {
    return;
  }
  arena->chunks = NULL;
  arena->current = NULL;
  arena->reserved = 0;
  arena->handed = 0;
  arena->guard_chunk = NULL;
  arena->guard_used = 0;
  arena->staging = NULL;
  arena->staging_size = 0;
  arena->deny = NULL;
  arena->recycle_mark = 0;
  arena->recycle_next = 0;
  arena->memo_pins = 0;
  arena->memo_owner = false;
  /* Нулевой кусок не бывает, а кусок больше общего минимума и есть общий
     минимум: мельчить умеем, крупнить незачем. */
  arena->least =
      least == 0 || least > FL_CHUNK_MIN ? FL_CHUNK_MIN : fl_round_up(least);
}

void *fl_arena_alloc(fl_arena *arena, size_t size) {
  if (arena == NULL) {
    return NULL;
  }
  const size_t wanted = fl_round_up(size == 0 ? 1 : size);

  /* Сперва текущий кусок, затем следующие уже купленные (после reset они
     пусты и переиспользуются), и только потом покупка нового. */
  while (arena->current != NULL) {
    if (arena->current->capacity - arena->current->used >= wanted) {
      char *block = fl_chunk_data(arena->current) + arena->current->used;
      arena->current->used += wanted;
      arena->handed += wanted;
      return block;
    }
    if (arena->current->next == NULL || arena->current->next->used != 0) {
      break;
    }
    arena->current = arena->current->next;
  }

  {
    const size_t header = fl_round_up(sizeof(fl_chunk));
    size_t capacity = arena->least == 0 ? FL_CHUNK_MIN : arena->least;
    fl_chunk *chunk = NULL;
    if (capacity < wanted) {
      /*
       * Запас сверх запрошенного. Кусок, купленный впритык, полон в момент
       * покупки, и ни fl_arena_extend, ни удвоение запаса в fl_b_dobavit не
       * найдут в нём ни байта: линейное «добавить» выродилось бы обратно в
       * копию на каждом шаге — ровно то, от чего оно и заведено. Полтора раза
       * дают геометрический рост: новый кусок покупается всё реже, суммарный
       * перерасход ограничен, а накопление списка остаётся линейным.
       */
      capacity = wanted;
      if (capacity <= ((size_t)-1) / 3 * 2) {
        capacity = wanted + wanted / 2;
      }
    }
    if (capacity > (size_t)-1 - header) {
      return NULL; /* переполнение размера — только при абсурдном запросе */
    }
    if (!fl_memory_buy(header + capacity)) {
      return NULL;
    }
    chunk = (fl_chunk *)malloc(header + capacity);
    if (chunk == NULL) {
      fl_memory_sell(header + capacity);
      return NULL;
    }
    chunk->capacity = capacity;
    chunk->used = wanted;
    chunk->next = NULL;
    chunk->recycle_mark = 0;
    chunk->recycle_next = 0;
    if (arena->current == NULL) {
      chunk->next = arena->chunks;
      arena->chunks = chunk;
    } else {
      chunk->next = arena->current->next;
      arena->current->next = chunk;
    }
    arena->current = chunk;
    arena->reserved += header + capacity;
    arena->handed += wanted;
    /* Следующий кусок вдвое больше — до общего минимума и не дальше. Арена с
       мелким первым куском обязана оставаться дешёвой для того, кто ничего не
       считает, и не становиться дорогой для того, кто считает: без удвоения
       процесс, накопивший мегабайт, купил бы его двумя тысячами походов к
       malloc. С удвоением их одиннадцать. */
    if (arena->least < FL_CHUNK_MIN) {
      arena->least *= 2u;
    }
    return fl_chunk_data(chunk);
  }
}

/*
 * Продление последней выдачи. Арена — бамп указателя, и единственное, что она
 * умеет переиграть, это самый последний блок: он лежит в конце занятой части
 * текущего куска, и за ним заведомо нет ничего чужого.
 *
 * Отсюда обе проверки: блок обязан кончаться ровно на границе занятого
 * (`used`), и добавка обязана поместиться в тот же кусок. Ни то, ни другое не
 * «осторожность на всякий случай» — не выполнись любая, и продление затёрло бы
 * чужие данные.
 *
 * ── Третья проверка: продление не переходит границу области ────────────────
 * Она появилась вместе с областью на вызов, и без неё область была бы
 * НЕИСПРАВНОЙ — молча, на редком входе. Разбор целиком, потому что случай
 * тонкий и найден рассуждением, а не тестом:
 *
 *   вызывающий накопил список, его массив — последняя выдача арены;
 *   вызываемый открыл область (отметка встала ровно за массивом);
 *   внутри области «добавить» к тому же списку берёт быстрый путь, видит, что
 *   запас исчерпан, зовёт fl_arena_extend — продление ложится ВЫШЕ отметки, —
 *   и тут же правит `grow->capacity` на месте, удваивая его;
 *   область закрывается, откат забирает продлённую половину, а `grow` лежит
 *   НИЖЕ отметки, и удвоенный `capacity` остаётся в нём навсегда.
 *
 * Дальше первое же «добавить» к этому списку проходит проверку
 * `count < grow->capacity` и пишет в память, которую арена уже отдала кому-то
 * другому. Это порча чужих данных, а не потеря своих.
 *
 * Лечится там, где рождается: продлевать блок, начало которого лежит ниже
 * границы ближайшей открытой области, нельзя. Вызывающий тогда идёт медленным
 * путём — копией с запасом, — и копия эта ложится выше отметки, то есть
 * откатывается штатно.
 */
bool fl_arena_extend(fl_arena *arena, const void *block, size_t size,
                     size_t extra) {
  fl_chunk *chunk = NULL;
  size_t taken = 0;
  size_t added = 0;
  if (arena == NULL || arena->current == NULL || block == NULL || extra == 0) {
    return false;
  }
  chunk = arena->current;
  taken = fl_round_up(size == 0 ? 1 : size);
  if (chunk->used < taken ||
      (const char *)block != fl_chunk_data(chunk) + (chunk->used - taken)) {
    return false; /* выдавали не это или выдавали не последним */
  }
  /*
   * Граница открытой области. Куски выдаются вперёд по цепочке, а откат
   * возвращает и границу, и текущий кусок разом, — поэтому `guard_chunk`
   * всегда стоит на текущем куске или раньше него. Значит другой кусок
   * означает «блок выдан позже границы», и продлевать его можно.
   */
  if (arena->guard_chunk == chunk &&
      (chunk->used - taken) < arena->guard_used) {
    return false;
  }
  if (size > ((size_t)-1) - extra) {
    return false;
  }
  /* Выравнивание оплачено ещё при первой выдаче, поэтому добавка считается по
     разнице округлённых размеров, а не по самому `extra`. */
  added = fl_round_up(size + extra) - taken;
  if (chunk->capacity - chunk->used < added) {
    return false; /* кусок кончился: пусть вызывающий выделит новый и скопирует
                   */
  }
  chunk->used += added;
  arena->handed += added;
  return true;
}

static void fl_region_forget(fl_arena *arena);
static void fl_memo_unpin(fl_arena *arena, const fl_chunk *from, size_t used);
static void fl_memo_disown(fl_arena *arena);
static bool fl_memo_carry_begin(const fl_arena *arena);
static void fl_memo_carry_note(int phase, fl_tag tag, const void *from,
                               const void *to);
static void fl_memo_carry_end(fl_arena *arena);

void fl_arena_reset(fl_arena *arena) {
  fl_chunk *chunk = NULL;
  if (arena == NULL) {
    return;
  }
  fl_memo_unpin(arena, NULL, 0);
  for (chunk = arena->chunks; chunk != NULL; chunk = chunk->next) {
    chunk->used = 0;
    chunk->recycle_next = 0;
  }
  arena->current = arena->chunks;
  arena->handed = 0;
  arena->recycle_next = 0;
  /* Открытых областей после сброса не бывает: сбрасывают между запросами, а не
     посреди вызова. Граница снимается, иначе она сторожила бы пустоту. */
  arena->guard_chunk = NULL;
  arena->guard_used = 0;
  fl_region_forget(arena);
}

void fl_arena_release(fl_arena *arena) {
  fl_chunk *chunk = NULL;
  if (arena == NULL) {
    return;
  }
  fl_memo_unpin(arena, NULL, 0);
  fl_memo_disown(arena);
  chunk = arena->chunks;
  while (chunk != NULL) {
    fl_chunk *next = chunk->next;
    fl_memory_sell(fl_round_up(sizeof(fl_chunk)) + chunk->capacity);
    free(chunk);
    chunk = next;
  }
  free(arena->staging);
  arena->chunks = NULL;
  arena->current = NULL;
  arena->reserved = 0;
  arena->handed = 0;
  arena->guard_chunk = NULL;
  arena->guard_used = 0;
  arena->staging = NULL;
  arena->staging_size = 0;
  free(arena->deny);
  arena->deny = NULL;
  arena->recycle_mark = 0;
  arena->recycle_next = 0;
}

/* ═════════════════════════════ стек ═════════════════════════════ */

/*
 * Сколько байт стека несёт расчёт. Ноль означает «ещё не спрашивали»; после
 * первого вопроса здесь лежит ответ, и второй раз никто не спрашивает — на
 * POSIX это системный вызов, а `fl_ctx_init` зовут на каждый запрос. Выключение
 * сторожа этим нулём не делается и делаться не может: выключает его поле
 * `ctx->stack_room` в конкретном контексте.
 */
static size_t fl_stack_known = 0;

/*
 * Сказали ли нам про стек, или мы его угадали.
 *
 * Разница между двумя этими случаями стоит целого вида отказа, поэтому она
 * названа полем, а не выведена из `fl_stack_known != 0`: там оба случая
 * выглядят одинаково. Угаданное число (FL_STACK_ROOM_FALLBACK) любой ЗАМЕР
 * вправе отменить — на то он и замер; объявленное `fl_stack_room_set` не вправе
 * отменить никто, потому что объявил его тот, кто знает, что делает, и берёт
 * последствия на себя.
 */
static bool fl_stack_told = false;

size_t fl_stack_wanted(size_t max_depth) {
  size_t wanted = 0;
  if (max_depth == 0) {
    /* Предел выключен — стеком его не обеспечить; берём столько, сколько берём
       по умолчанию, а дальше говорит сторож. */
    return FL_STACK_MIN;
  }
  /* Умножение с проверкой: `--max-depth` приходит от пользователя, а
     переполнение size_t дало бы КРОШЕЧНЫЙ стек там, где просили огромный. */
  if (max_depth > FL_STACK_MAX / (size_t)FL_STACK_PER_FRAME) {
    return FL_STACK_MAX;
  }
  wanted = max_depth * (size_t)FL_STACK_PER_FRAME + FL_STACK_MARGIN;
  if (wanted < FL_STACK_MIN) {
    return FL_STACK_MIN;
  }
  if (wanted > FL_STACK_MAX) {
    return FL_STACK_MAX;
  }
  return wanted;
}

void fl_stack_room_set(size_t bytes) {
  fl_stack_known = bytes;
  fl_stack_told = bytes != 0;
}

#ifdef FL_WASM_STACK
/*
 * Сколько теневого стека осталось под точкой `point`. Ноль значит «ответа нет»,
 * а НЕ «стека нет»: разметка незнакомая, и врать про неё нельзя.
 *
 * ── Откуда вообще берётся ответ ─────────────────────────────────────────────
 *
 * У WebAssembly нет ни getrlimit, ни сторожевой страницы, и потому казалось,
 * что спросить не у кого. Спросить есть у кого: теневой стек — не свойство
 * среды, а КУСОК ЛИНЕЙНОЙ ПАМЯТИ, который отвёл компоновщик, и его границы
 * компоновщик же и объявляет символами. Замер (clang 21.1.8, wasm32-wasi,
 * `-O2`):
 *
 *     сборка                            __data_end   __heap_base   ёмкость
 *     как есть (умолчание wasm-ld)           4 868        70 416    65 548
 *     -Wl,-z,stack-size=1048576              4 868     1 053 456 1 048 588
 *
 * То есть формула не «знает» про 64 КиБ и не зашивает их: она читает то, что
 * компоновщик отвёл на самом деле. Кто просит стек больше — получает и предел
 * глубины больше, тем же двоичным файлом и без второго флага, который надо не
 * забыть согласовать с первым.
 *
 * ── Почему проверка, а не формула ──────────────────────────────────────────
 *
 * Разметок у wasm-ld две. Обычная: данные, потом стек, потом куча — стек лежит
 * МЕЖДУ отметками, растёт вниз, и остаток под точкой это `point - __data_end`.
 * И `--stack-first`: стек уезжает в самое начало памяти, а `__heap_base` минус
 * `__data_end` даёт 12 байт — число, по которому сторож отказал бы всему на
 * свете. Отличить их нельзя рассуждением, зато можно спросить у самого стека:
 * где лежит `point`, там и стек. Замерено на обеих разметках, обе ветки ниже
 * проверены прогоном.
 *
 * Всё, что не легло ни в одну разметку (модуль считает на чужом стеке — нити
 * wasm, стек в куче), честно отвечает нулём и уходит к запасному числу.
 */
static size_t fl_wasm_room(const char *point) {
  /* Приведение указателя к `size_t`, а не к `uintptr_t` из <stdint.h>: этот
     заголовок в напечатанном C не появляется НИ ОДНИМ включением (сторож
     `emit-c.test.mjs` — «кроме стандартной библиотеки C зависимостей быть не
     может» — проверяет список поимённо), а у wasm32 и у всех целей бэкенда
     `size_t` ровно ширины указателя. */
  const size_t here = (size_t)point;
  const size_t low = (size_t)&__data_end;
  const size_t high = (size_t)&__heap_base;
  if (here == 0u || low == 0u || high == 0u || high <= low) {
    return 0;
  }
  if (here > low && here <= high) {
    return here - low; /* данные, стек, куча: дно стека — конец данных */
  }
  if (here < low) {
    /* `--stack-first`: стек занимает начало линейной памяти, и дном ему служит
       нулевой адрес — весь остаток под точкой это её собственный адрес. */
    return here;
  }
  return 0;
}
#endif

size_t fl_stack_room(void) {
  if (fl_stack_known != 0) {
    return fl_stack_known;
  }
#ifdef FL_POSIX_STACK
  {
    struct rlimit limit;
    if (getrlimit(RLIMIT_STACK, &limit) == 0) {
      if (limit.rlim_cur == RLIM_INFINITY) {
        /* Стек без объявленного предела: врать про бесконечность нельзя, потому
           что система всё равно во что-нибудь упрётся. Берём тот же потолок, до
           которого доводит `fl_stack_wanted`. */
        fl_stack_known = FL_STACK_MAX;
        return fl_stack_known;
      }
      if ((size_t)limit.rlim_cur > FL_STACK_MARGIN) {
        /* Отметку сторож снимает не на самом дне стека, а там, где начался
           расчёт, и над ней уже лежат кадры main и разбора запроса. Их немного
           (самый толстый кадр прогонщика — 416 байт), но списать на них полный
           запас честнее, чем не списать ничего. */
        fl_stack_known = (size_t)limit.rlim_cur - FL_STACK_MARGIN;
        return fl_stack_known;
      }
    }
  }
#endif
  fl_stack_known = FL_STACK_ROOM_FALLBACK;
  return fl_stack_known;
}

#if defined(FL_POSIX_STACK) && defined(__COMPCERT__)
/* CompCert не принимает __thread. Два ключа хранят тот же контекст и признак
   владельца по потокам. Обработчик сигнала читает только fl_watch_shown.
   Если ключи недоступны, наблюдение выключено, расчёт продолжается. */
static pthread_once_t fl_watch_keys_once = PTHREAD_ONCE_INIT;
static pthread_key_t fl_watch_ctx_key;
static pthread_key_t fl_watch_mine_key;
static bool fl_watch_keys_ready;

static void fl_watch_make_keys(void) {
  if (pthread_key_create(&fl_watch_ctx_key, NULL) == 0) {
    if (pthread_key_create(&fl_watch_mine_key, NULL) == 0) {
      fl_watch_keys_ready = true;
    } else {
      pthread_key_delete(fl_watch_ctx_key);
    }
  }
}

static bool fl_watch_have_keys(void) {
  return pthread_once(&fl_watch_keys_once, fl_watch_make_keys) == 0 &&
         fl_watch_keys_ready;
}

#define fl_watch_ctx                                                           \
  ((fl_ctx *)(fl_watch_have_keys() ? pthread_getspecific(fl_watch_ctx_key)     \
                                   : NULL))
#define fl_watch_mine                                                          \
  (fl_watch_have_keys() && pthread_getspecific(fl_watch_mine_key) != NULL)

static void fl_watch_bind(fl_ctx *ctx, int mine) {
  if (fl_watch_have_keys()) {
    pthread_setspecific(fl_watch_ctx_key, ctx);
    pthread_setspecific(fl_watch_mine_key, mine ? &fl_watch_mine_key : NULL);
  }
}
#else
static FL_THREAD_LOCAL fl_ctx *fl_watch_ctx = NULL;
static FL_THREAD_LOCAL int fl_watch_mine = 0;

static void fl_watch_bind(fl_ctx *ctx, int mine) {
  fl_watch_ctx = ctx;
  fl_watch_mine = mine;
}
#endif

static bool fl_spread_child = false;

#ifdef FL_POSIX_STACK
typedef struct fl_deep_work {
  void (*work)(void *);
  void *state;
  fl_ctx *watched;
  int mine;
} fl_deep_work;

static void *fl_deep_entry(void *raw) {
  fl_deep_work *carry = (fl_deep_work *)raw;
  fl_watch_bind(carry->watched, carry->mine);
  carry->work(carry->state);
  return NULL;
}
#endif

bool fl_call_deep(size_t stack_bytes, void (*work)(void *), void *state) {
#ifdef FL_POSIX_STACK
  fl_deep_work carry;
  pthread_attr_t attr;
  pthread_t worker;
  struct rlimit space;
  size_t asked = stack_bytes;
  if (work == NULL) {
    return false;
  }
  carry.work = work;
  carry.state = state;
  carry.watched = fl_watch_ctx;
  carry.mine = fl_watch_mine;
  /*
   * Стек берётся отображением, и под пределом адресного пространства он
   * ОТНИМАЕТ его у арены. Замер, который это и нашёл: под `ulimit -v 16384`
   * восьми мегабайт стека хватало, чтобы прогон конкурентности перестал
   * доходить до исхода — куча кончалась у планировщика, а не у процесса, и
   * надзору было нечего разбирать (`emit-c-conc.test.mjs`, шаг Г2).
   *
   * Отсюда правило: под объявленным пределом адресного пространства стек берёт
   * ЧЕТВЕРТЬ и не больше. Если четверти не хватает даже на системный минимум,
   * поток не заводится вовсе — и программа считает ровно там же и с той же
   * памятью, что до починки, а обещание держит сторож. Глубина, купленная ценой
   * чужой памяти, была бы не починкой, а переносом отказа в другое место.
   */
  if (getrlimit(RLIMIT_AS, &space) == 0 && space.rlim_cur != RLIM_INFINITY) {
    const size_t share = (size_t)(space.rlim_cur / 4);
    if (asked > share) {
      asked = share;
    }
    if (asked < FL_STACK_MIN) {
      return false;
    }
  }
  /*
   * Уступка вниз, а не отказ. Стек берётся у системы отображением, и под
   * `ulimit -v` (или в контейнере с пределом адресного пространства) большой
   * кусок не дадут. Отказаться совсем значило бы потерять и то, что дают;
   * поэтому просьба половинится до самого системного минимума, и лишь потом
   * расчёт идёт на своём стеке — со сторожем, который и скажет правду.
   */
  for (;;) {
    if (pthread_attr_init(&attr) != 0) {
      return false;
    }
    /* Запас объявляется ДО запуска, и это не придирчивость к порядку строк:
       поток спросит о нём в первом же `fl_ctx_init`. Объявить после
       `pthread_join` значило бы сторожить весь расчёт по стеку ГЛАВНОГО потока,
       то есть не воспользоваться заведённым ни на байт — снаружи это выглядит
       как «починка не работает», а не как ошибка порядка. */
    fl_stack_room_set(asked > FL_STACK_MARGIN ? asked - FL_STACK_MARGIN
                                              : asked);
    if (pthread_attr_setstacksize(&attr, asked) == 0 &&
        pthread_create(&worker, &attr, fl_deep_entry, &carry) == 0) {
      pthread_attr_destroy(&attr);
      return pthread_join(worker, NULL) == 0;
    }
    pthread_attr_destroy(&attr);
    fl_stack_room_set(0); /* поток не завёлся — объявленного запаса нет */
    if (asked <= FL_STACK_MIN) {
      return false;
    }
    asked /= 2;
    if (asked < FL_STACK_MIN) {
      asked = FL_STACK_MIN;
    }
  }
#else
  (void)stack_bytes;
  (void)work;
  (void)state;
  return false;
#endif
}

/* ═════════════════════════════ контекст ═════════════════════════════ */

/*
 * ПРЕДЕЛ ШАГОВ — ОДНО ЧИСЛО НА ПРОГРАММУ, И ЖИВЁТ ОНО ЗДЕСЬ.
 *
 * `FL_MAX_STEPS` печатается бэкендом перед этим файлом и потому неизменен: он
 * УМОЛЧАНИЕ, а не потолок. Кто знает про свой счёт больше компоновщика —
 * человек, сказавший `flang check --предел-шагов N`, — говорит об этом вслух, и
 * сказанное ложится сюда, в одно место. Иначе поднимать предел пришлось бы
 * пересборкой (scripts/bootstrap-reprint.sh), то есть переписывать число в двух
 * местах: в семени и в скрипте.
 *
 * Почему не поле контекста, а общее умолчание: контекст заводится заново на
 * КАЖДЫЙ вызов компилятора (`repl_cycle`), и назначенное одному контексту
 * следующий уже не помнил бы. Умолчание помнит.
 *
 * Ноль здесь значит «не сказано», а не «счёт выключен»: выключение счёта —
 * `ctx->max_steps = 0` на самом контексте, и путать эти два смысла в одном
 * числе нельзя.
 */
static size_t fl_max_steps_told = 0;

size_t fl_max_steps_default(void) {
  return fl_max_steps_told == 0 ? (size_t)FL_MAX_STEPS : fl_max_steps_told;
}

void fl_max_steps_default_set(size_t steps) { fl_max_steps_told = steps; }

/*
 * ПРЕДЕЛ ГЛУБИНЫ — ТО ЖЕ САМОЕ И ПО ТЕМ ЖЕ ДОВОДАМ, что предел шагов выше.
 *
 * Здесь его не было, и это стоило двух суток работы (задача 7444).
 * `FL_MAX_DEPTH` читался прямо в `fl_ctx_init`, поэтому предел глубины у
 * идущего двоичного не менялся НИЧЕМ, кроме пересборки: ключ `--max-depth` у
 * `emit` кладёт число в НАПЕЧАТАННУЮ программу, а своему прогону не говорит
 * ничего. Человек, поднявший ключом предел, получал тот же отказ с тем же
 * старым числом — и читал его как беду в своём файле.
 *
 * Ноль значит «не сказано», а не «предел снят»: снятие — `ctx->max_depth = 0`
 * на самом контексте, и путать эти два смысла в одном числе нельзя. Точно так
 * же устроен предел шагов, и расхождение здесь было бы ловушкой.
 *
 * ОДНОГО ЭТОГО ЧИСЛА МАЛО, и об этом надо знать. Глубину несёт стек, а стек
 * заводится один раз на процесс — до того, как разобран хоть один ключ
 * (`fl_call_deep` в flang_cli.c). Поэтому тот, кто поднимает предел здесь,
 * обязан поднять и стек: иначе `fl_enter` упрётся в `fl_stack_spent` и честно
 * скажет «исчерпала стек хозяина», не дойдя до объявленного предела.
 */
static size_t fl_max_depth_told = 0;

size_t fl_max_depth_default(void) {
  return fl_max_depth_told == 0 ? (size_t)FL_MAX_DEPTH : fl_max_depth_told;
}

void fl_max_depth_default_set(size_t depth) { fl_max_depth_told = depth; }

void fl_ctx_init(fl_ctx *ctx, fl_arena *arena) {
  /* Отметка стека: адрес локальной этой самой функции. Всё, что расчёт займёт
     под ней, сторож и меряет. Брать её здесь правильно потому, что
     `fl_ctx_init` зовут ровно там, где расчёт начинается, — на запрос
     прогонщика, на сессию оболочки, на вызов встраивающего. */
  char here = 0;
  if (ctx == NULL) {
    return;
  }
  ctx->arena = arena;
  ctx->depth = 0;
  ctx->max_depth = fl_max_depth_default();
  ctx->depth_peak = 0;
  ctx->copied = 0;
  ctx->lane = 0;
  ctx->steps = 0;
  ctx->max_steps = fl_max_steps_default();
  ctx->stack_base = &here;
  ctx->stack_room = fl_stack_room();
#ifdef FL_WASM_STACK
  /*
   * На wasm запас не угадывают, а МЕРЯЮТ, и меряют здесь, а не в
   * `fl_stack_room`, по одной причине: ответ зависит от того, откуда позвали.
   * `fl_stack_room` отвечает один раз на процесс и запоминает ответ, а расчёт
   * может начаться и у самой вершины стека (прогонщик), и глубоко внутри чужой
   * работы (встраивающий) — запомненное число во втором случае было бы завышено
   * ровно на всё, что уже съедено. Отметка `&here` снята там же, где
   * `stack_base`, поэтому меряется именно то, что расчёту и остаётся.
   *
   * Замер отменяет догадку, но не отменяет объявленное: сказавший
   * `fl_stack_room_set` знает про свой стек больше, чем компоновщик, — так
   * говорит, например, встраивающий, который считает на стеке, отведённом им
   * самим.
   */
  if (!fl_stack_told) {
    const size_t measured = fl_wasm_room(&here);
    if (measured != 0) {
      ctx->stack_room = measured;
    }
  }
#endif
  ctx->stack_seen = 0;
  ctx->stack_step = 0;
  /* Окно наблюдения показывает ЭТОТ расчёт: `fl_ctx_init` зовут ровно там, где
     расчёт начинается. Обработчик ставится один раз на процесс. */
  fl_watch_open(ctx);
}

const char *fl_status_text(fl_status status) {
  switch (status) {
  case FL_OK:
    return "ok";
  case FL_ERROR:
    return "вычисление прекращено ошибкой";
  case FL_INVALID_ARGUMENT:
    return "недопустимый аргумент";
  }
  return "неизвестный статус";
}

/* ═════════════════════════════ ошибки ═════════════════════════════ */

static const char *fl_vformat(fl_ctx *ctx, const char *format, va_list args) {
  va_list probe;
  int needed = 0;
  char *buffer = NULL;
  if (ctx == NULL || ctx->arena == NULL) {
    return NULL;
  }
  va_copy(probe, args);
  needed = vsnprintf(NULL, 0, format, probe);
  va_end(probe);
  if (needed < 0) {
    return NULL;
  }
  buffer = (char *)fl_arena_alloc(ctx->arena, (size_t)needed + 1);
  if (buffer == NULL) {
    return NULL;
  }
  vsnprintf(buffer, (size_t)needed + 1, format, args);
  return buffer;
}

fl_status fl_fail(fl_ctx *ctx, fl_error *error, const char *code,
                  const char *format, ...) {
  va_list args;
  const char *message = NULL;
  if (error == NULL) {
    /* Вызывающему текст не нужен — не строим его вовсе: диагностика стоит
       выделения памяти, а платить за неё молча неправильно. */
    return FL_ERROR;
  }
  va_start(args, format);
  message = fl_vformat(ctx, format, args);
  va_end(args);
  if (message == NULL) {
    error->code = FL_CODE_MEMORY;
    error->message = "недостаточно памяти для текста диагностики";
    return FL_ERROR;
  }
  error->code = code;
  error->message = message;
  return FL_ERROR;
}

static fl_status fl_no_memory(fl_error *error) {
  if (error != NULL) {
    error->code = FL_CODE_MEMORY;
    error->message = "недостаточно памяти";
  }
  return FL_ERROR;
}

/* ═════════════════════════════ граница входа ═════════════════════════════
 *
 * Значения, пришедшие СНАРУЖИ, против объявленных типов параметров. Таблица
 * печатается вместе с программой (`<модуль>_entry`), а сверяет её этот код —
 * один и тот же для всех программ, потому что второе понимание слов «значение
 * подходит типу» разошлось бы с первым молча.
 *
 * Тексты отказов — дословно те же, что у `checkValue` в flang/src/types.mjs.
 * Сверять их надо равенством строк: они и есть контракт, а не украшение.
 */

/* Текст в арену: метка пути внутрь значения строится на ходу («…[0]»). */
static const char *fl_label(fl_ctx *ctx, const char *format, ...) {
  va_list args;
  const char *text = NULL;
  va_start(args, format);
  text = fl_vformat(ctx, format, args);
  va_end(args);
  return text;
}

static fl_status fl_check_typed(fl_ctx *ctx, const fl_entry_table *table,
                                size_t index, fl_value *value, bool take,
                                const char *label, fl_error *error);
static fl_status fl_word_convert(fl_ctx *ctx, const char *form, unsigned width,
                                 bool sign, fl_value value, fl_value *out,
                                 fl_error *error);

static fl_status fl_check_number_type(fl_ctx *ctx, const fl_type *type,
                                      fl_value value, const char *label,
                                      fl_error *error) {
  char text[FL_NUMBER_TEXT_MAX];
  if (value.tag != FL_NUMBER || !isfinite(value.as.number)) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                   label, type->name);
  }
  fl_number_text(value.as.number, text);
  /* Целость проверяется ДО отрезка и на ней же кончается: у свидетеля тот же
     порядок, и второй отказ на одном значении был бы вторым текстом про одну
     беду. */
  if (type->integral && floor(value.as.number) != value.as.number) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "%s: %s не целое, а тип %s — целый", label, text,
                   type->name);
  }
  if (type->bounded &&
      (value.as.number < type->low || value.as.number > type->high)) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s: %s вне %s", label, text,
                   type->name);
  }
  return FL_OK;
}

static bool fl_exact_defect(fl_value digits, char *defect, size_t size) {
  char text[FL_NUMBER_TEXT_MAX];
  size_t index = 0;
  const size_t count = digits.as.list.count;
  const fl_value *items = digits.as.list.items;
  if (count > 0 && items[count - 1].tag == FL_NUMBER &&
      items[count - 1].as.number == 0.0 &&
      !signbit(items[count - 1].as.number)) {
    snprintf(defect, size,
             "старший разряд нулевой, а канон требует снять старшие нули");
    return true;
  }
  for (index = 0; index < count; index += 1) {
    const double digit = items[index].as.number;
    fl_number_text(digit, text);
    if (items[index].tag != FL_NUMBER || !isfinite(digit)) {
      snprintf(defect, size,
               "разряд не написан числом: посчитанное в точное целое без "
               "названного перевода не втекает");
    } else if (digit < 0.0) {
      snprintf(
          defect, size,
          "разряд %s отрицателен, а точное целое ниже нуля значений не имеет",
          text);
    } else if (floor(digit) != digit) {
      snprintf(defect, size,
               "разряд %s не целый, а разряды точного целого целы", text);
    } else if (signbit(digit)) {
      snprintf(defect, size,
               "разряд минус ноль — не ноль канона: нулевой разряд пишется без "
               "знака");
    } else if (digit >= 4194304.0) {
      snprintf(defect, size, "разряд %s не меньше основания 4194304", text);
    } else {
      continue;
    }
    return true;
  }
  return false;
}

static double fl_exact_small(fl_value digits) {
  const fl_value *items = digits.as.list.items;
  return digits.as.list.count == 0 ? 0.0
         : digits.as.list.count == 1
             ? items[0].as.number
             : items[0].as.number + 4194304.0 * items[1].as.number;
}

static bool fl_fraction_defect(fl_value value, char *defect, size_t size) {
  char text[FL_NUMBER_TEXT_MAX];
  char half[256];
  fl_value top;
  fl_value bottom;
  double left = 0.0;
  double right = 0.0;
  int steps = 128;
  if (value.as.list.count != 2) {
    snprintf(defect, size,
             "точное дробное записывается парой: числитель над знаменателем");
    return true;
  }
  top = value.as.list.items[0];
  bottom = value.as.list.items[1];
  if (top.tag != FL_LIST || bottom.tag != FL_LIST) {
    snprintf(defect, size,
             "обе половины точного дробного — списки разрядов: числитель и "
             "знаменатель");
  } else if (fl_exact_defect(top, half, sizeof half)) {
    snprintf(defect, size, "числитель: %s", half);
  } else if (fl_exact_defect(bottom, half, sizeof half)) {
    snprintf(defect, size, "знаменатель: %s", half);
  } else if (bottom.as.list.count == 0) {
    snprintf(defect, size, "знаменатель пуст: ноль внизу не определён");
  } else if (top.as.list.count == 0) {
    if (bottom.as.list.count == 1 && bottom.as.list.items[0].as.number == 1.0) {
      return false;
    }
    snprintf(defect, size,
             "нулевая дробь записывается пустыми разрядами над [1]");
  } else if (top.as.list.count > 2 || bottom.as.list.count > 2) {
    snprintf(defect, size,
             "дробь длиннее двух разрядов в записи не сверяется на "
             "сокращённость — получите её вычислением");
  } else {
    left = fl_exact_small(top);
    right = fl_exact_small(bottom);
    for (; steps > 0 && right != 0.0; steps -= 1) {
      const double rest = fmod(left, right);
      left = right;
      right = rest;
    }
    if (left == 1.0 && steps > 0) {
      return false;
    }
    fl_number_text(left, text);
    if (steps == 0) {
      snprintf(defect, size,
               "сокращённость не установлена за 128 шагов Евклида");
    } else {
      snprintf(defect, size,
               "дробь не сокращена: числитель и знаменатель делятся на %s",
               text);
    }
  }
  return true;
}

static fl_status fl_check_counted_type(fl_ctx *ctx, const fl_type *type,
                                       fl_value value, const char *label,
                                       fl_error *error) {
  char defect[512];
  const bool fraction = type->kind == FL_TYPE_FRACTION;
  if (value.tag != FL_LIST) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                   label, type->name);
  }
  if (fraction ? fl_fraction_defect(value, defect, sizeof defect)
               : fl_exact_defect(value, defect, sizeof defect)) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s записано не в каноне: %s",
                   fraction ? "точное дробное" : "точное целое", defect);
  }
  return FL_OK;
}

/*
 * ── Сравнение имён и строк без похода в libc ───────────────────────────────
 *
 * Имена полей сверяются линейным перебором на КАЖДОМ взятии поля, а взятие поля
 * — самое частое, что делает напечатанный код. Профиль `flang check
 * flang/self/tags.flang` (perf, 14 тысяч проб): `__strcmp_avx2` 12,3 %,
 * `__memcmp_avx2_movbe` 10,9 % — почти четверть всей работы уходит в libc на
 * сравнения, которые в подавляющем большинстве кончаются НЕсовпадением.
 *
 * Имена в flang русские, и это меняет отсечку: первый байт кириллической буквы
 * — D0 либо D1, то есть по нему не различается почти ничто. Различает ВТОРОЙ.
 * Поэтому отсев идёт по двум байтам сразу, и только сойдись они оба — зовётся
 * strcmp на остаток. Ответ тот же до буквы: это та же посимвольная сверка,
 * просто первые два символа сверены на месте.
 *
 * Указатели сверяются первыми не ради скорости на совпадении, а потому что имя
 * поля в напечатанном коде — литерал, и одинаковые литералы единицы трансляции
 * компилятор сливает: у совпавшего имени указатели чаще всего РАВНЫ.
 */
static bool fl_name_same(const char *left, const char *right) {
  if (left == right) {
    return true;
  }
  if (left[0] != right[0]) {
    return false;
  }
  if (left[0] == '\0') {
    return true;
  }
  if (left[1] != right[1]) {
    return false;
  }
  if (left[1] == '\0') {
    return true;
  }
  return strcmp(left + 2, right + 2) == 0;
}

/* То же для строк flang: длина уже сошлась, сверяются края, потом середина. */
static bool fl_bytes_same(const char *left, const char *right, size_t bytes) {
  if (left == right || bytes == 0) {
    return true;
  }
  if (left[0] != right[0] || left[bytes - 1] != right[bytes - 1]) {
    return false;
  }
  return memcmp(left, right, bytes) == 0;
}

static const fl_field *fl_find_field(const fl_field *fields, size_t count,
                                     const char *name) {
  size_t index = 0;
  for (index = 0; index < count; index += 1) {
    if (fields[index].name == name) {
      return &fields[index];
    }
  }
  for (index = 0; index < count; index += 1) {
    if (fl_name_same(fields[index].name, name)) {
      return &fields[index];
    }
  }
  return NULL;
}

static fl_field *fl_own_fields(fl_ctx *ctx, const fl_field *fields,
                               size_t count) {
  fl_field *own =
      (fl_field *)fl_arena_alloc(ctx->arena, (count + 1u) * sizeof *own);
  if (own != NULL && count > 0u) {
    memcpy(own, fields, count * sizeof *own);
  }
  return own;
}

static fl_status fl_check_fields(fl_ctx *ctx, const fl_entry_table *table,
                                 size_t from, size_t count, fl_field *given,
                                 size_t given_count, bool take,
                                 const char *label, const char *owner,
                                 bool of_variant, fl_error *error) {
  size_t index = 0;
  for (index = 0; index < count; index += 1) {
    const fl_type_field *declared = &table->fields[from + index];
    fl_field *found =
        (fl_field *)fl_find_field(given, given_count, declared->name);
    const char *inner = NULL;
    if (found == NULL) {
      /* Необязательное поле можно не задавать: отсутствие — это «ничто». */
      if (table->types[declared->type].optional) {
        continue;
      }
      if (of_variant) {
        return fl_fail(ctx, error, FL_CODE_TYPE,
                       "%s: вариант «%s» требует поле «%s»", label, owner,
                       declared->name);
      }
      return fl_fail(ctx, error, FL_CODE_TYPE,
                     "%s: не задано поле «%s» записи «%s»", label,
                     declared->name, owner);
    }
    inner = fl_label(ctx, "%s.%s", label, declared->name);
    if (inner == NULL) {
      return fl_no_memory(error);
    }
    FL_TRY(fl_check_typed(ctx, table, declared->type, &found->value, take,
                          inner, error));
  }
  return FL_OK;
}

static fl_status fl_check_typed(fl_ctx *ctx, const fl_entry_table *table,
                                size_t index, fl_value *slot, bool take,
                                const char *label, fl_error *error) {
  const fl_type *type = NULL;
  const fl_value value = *slot;
  size_t item = 0;
  if (index >= table->type_count) {
    return FL_OK;
  }
  type = &table->types[index];
  if (type->optional && value.tag == FL_NOTHING) {
    return FL_OK;
  }
  switch (type->kind) {
  case FL_TYPE_NUMBER:
    return fl_check_number_type(ctx, type, value, label, error);
  case FL_TYPE_EXACT:
  case FL_TYPE_FRACTION:
    return fl_check_counted_type(ctx, type, value, label, error);
  case FL_TYPE_WORD: {
    const bool sign = type->name[0] == 'i';
    if (strcmp(type->name, FL_SIGNED_NAME) == 0) {
      /* Слово без ширины: ширину из имени не вычитать. Довод — число или
         строка цифр, без предела величины. */
      if (value.tag == FL_WORD
              ? value.as.word.width == 0u
              : take && fl_b_signed(ctx, value, slot, NULL) == FL_OK) {
        return FL_OK;
      }
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    const unsigned width = (unsigned)strtoul(type->name + 1, NULL, 10);
    if (value.tag == FL_WORD
            ? value.as.word.width == width && value.as.word.sign == sign
            : take && fl_word_convert(ctx, type->name, width, sign, value, slot,
                                      NULL) == FL_OK) {
      return FL_OK;
    }
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                   label, type->name);
  }
  case FL_TYPE_STRING:
    if (value.tag != FL_STRING) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    return FL_OK;
  case FL_TYPE_FLAG:
    if (value.tag != FL_FLAG) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    return FL_OK;
  case FL_TYPE_NULL:
    if (value.tag != FL_NOTHING) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    return FL_OK;
  case FL_TYPE_LIST: {
    fl_value *items = (fl_value *)value.as.list.items;
    if (value.tag != FL_LIST) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    if (take && value.as.list.count > 0) {
      FL_TRY(fl_list_alloc(ctx, value.as.list.count, &items, error));
      memcpy(items, value.as.list.items, value.as.list.count * sizeof *items);
      *slot = fl_list(items, value.as.list.count);
    }
    for (item = 0; item < value.as.list.count; item += 1) {
      const char *inner = fl_label(ctx, "%s[%lu]", label, (unsigned long)item);
      if (inner == NULL) {
        return fl_no_memory(error);
      }
      FL_TRY(fl_check_typed(ctx, table, type->of, &items[item], take, inner,
                            error));
    }
    return FL_OK;
  }
  case FL_TYPE_RECORD: {
    fl_record *record = (fl_record *)value.as.record;
    if (value.tag != FL_RECORD) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    if (take) {
      record = (fl_record *)fl_arena_alloc(ctx->arena, sizeof *record);
      if (record == NULL) {
        return fl_no_memory(error);
      }
      record->count = value.as.record->count;
      record->fields =
          fl_own_fields(ctx, value.as.record->fields, record->count);
      if (record->fields == NULL) {
        return fl_no_memory(error);
      }
      slot->as.record = record;
    }
    FL_TRY(fl_check_fields(ctx, table, type->field_from, type->field_count,
                           (fl_field *)record->fields, record->count, take,
                           label, type->owner, false, error));
    for (item = 0; item < value.as.record->count; item += 1) {
      size_t at = 0;
      bool declared = false;
      for (at = 0; at < type->field_count; at += 1) {
        if (fl_name_same(table->fields[type->field_from + at].name,
                         value.as.record->fields[item].name)) {
          declared = true;
          break;
        }
      }
      if (!declared) {
        return fl_fail(ctx, error, FL_CODE_TYPE,
                       "%s: запись «%s» не имеет поля «%s»", label, type->owner,
                       value.as.record->fields[item].name);
      }
    }
    return FL_OK;
  }
  case FL_TYPE_SUM: {
    const fl_type_variant *variant = NULL;
    if (value.tag != FL_VARIANT && value.tag != FL_RECORD) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s не соответствует типу %s",
                     label, type->name);
    }
    if (value.tag == FL_VARIANT) {
      for (item = 0; item < type->variant_count; item += 1) {
        if (fl_name_same(table->variants[type->variant_from + item].name,
                         value.as.variant->name)) {
          variant = &table->variants[type->variant_from + item];
          break;
        }
      }
    }
    if (variant == NULL) {
      return fl_fail(ctx, error, FL_CODE_TYPE, "%s: ожидался вариант типа «%s»",
                     label, type->owner);
    }
    return fl_check_fields(
        ctx, table, variant->field_from, variant->field_count,
        (fl_field *)value.as.variant->fields, value.as.variant->count, false,
        label, variant->name, true, error);
  }
  case FL_TYPE_UNKNOWN:
  default:
    return FL_OK;
  }
}

/* ═════════════════════════ окно наблюдения ═════════════════════════
 *
 * К ИДУЩЕЙ ПРОГРАММЕ ПОДКЛЮЧАЮТСЯ СИГНАЛОМ, И ОТВЕЧАЕТ ХОЗЯИН.
 *
 * Зачем — задача 0061. 25–26 августа 2026 перепечатка семени шла девять с
 * половиной часов и не сказала о себе ни слова; чтобы понять, жива она или
 * зависла, пришлось читать /proc и сравнивать два профиля `perf` с получасовым
 * промежутком. Строка хода задачи 0031 говорит раз в полминуты и говорит имя
 * ШАГА; здесь тот же прибор отвечает, КОГДА СПРОСИЛИ, и называет функцию, на
 * которой счёт стоит прямо сейчас.
 *
 * Форма выбрана и обоснована в
 * docs/adr/0019-the-host-answers-the-signal-not-the-program.md. Три довода
 * оттуда, без которых этот код читается неверно:
 *
 * 1. ПРОГРАММА В ЭТОМ НЕ УЧАСТВУЕТ. Ни нового слова, ни нового поручения —
 *    и никакого способа заметить, что к ней подключились. Раз прогон под
 *    наблюдением неотличим от прогона без него, ни одно обещание программы от
 *    наблюдения не меняется. Отладка не входит в смысл программы.
 *
 * 2. НАБЛЮДАЕМОЕ ТЕЧЁТ ТОЛЬКО НАРУЖУ. Ни одно поле окна не лежит в `fl_ctx`,
 *    поэтому ни одна ветка расчёта до него не дотянется. Дай программе прочесть
 *    свои витки — она сможет по ним ветвиться, и два прогона одной программы
 *    дадут разные ответы.
 *
 * 3. ХОЗЯИН И БЕЗ ТОГО ЭТО СЧИТАЕТ. Витки считает `fl_tick`, глубину —
 *    `fl_enter`, имя функции приходит в `fl_enter` первым доводом. Новый здесь
 *    не факт, а СРОК: те же числа, но когда спросили, а не когда сломалось.
 *
 * УМОЛЧАНИЕ SIGUSR1 В POSIX — ЗАВЕРШИТЬ ПРОЦЕСС. То есть до этого окна
 * `kill -USR1 <pid>` не «ничего не делал», а УБИВАЛ идущий расчёт.
 *
 * ПОЧЕМУ ВСЁ РУКАМИ, А НЕ `fprintf`. Обработчик сигнала вправе звать только то,
 * что POSIX объявил безопасным; stdio в этот список не входит и, прерванный
 * посреди собственного буфера, кладёт процесс. Отсюда `write` в дескриптор 2 и
 * сборка строки в свой буфер. Ровно тем же и по той же причине устроена строка
 * хода в flang_repl.c — и её помощники переехали сюда, чтобы одно и то же число
 * не выглядело в двух строках по-разному.
 *
 * ПОЧЕМУ В stderr, А НЕ В stdout. Машинный вывод (`flang check --proof --json`,
 * `flang emit`, сверка семени байт в байт) идёт в stdout и обязан остаться
 * прежним до байта.
 */

/* ── печать без stdio ── */

size_t fl_say_text(char *out, size_t room, size_t at, const char *text) {
  size_t index = 0;
  if (text == NULL) {
    return at;
  }
  while (text[index] != 0 && at + 1 < room) {
    out[at] = text[index];
    at += 1;
    index += 1;
  }
  return at;
}

/* Число пробелами по три разряда: «4 800 000 000» читается глазом, а
   «4800000000» приходится считать пальцем по экрану. */
size_t fl_say_number(char *out, size_t room, size_t at, unsigned long value) {
  char digits[24];
  size_t count = 0;
  do {
    digits[count] = (char)('0' + (int)(value % 10));
    value /= 10;
    count += 1;
  } while (value != 0 && count < sizeof(digits));
  while (count > 0) {
    count -= 1;
    if (at + 1 < room) {
      out[at] = digits[count];
      at += 1;
    }
    if (count > 0 && count % 3 == 0) {
      at = fl_say_text(out, room, at, " ");
    }
  }
  return at;
}

/* Память теми же словами, какими её называет остальное дерево: ГиБ с одним
   знаком после запятой, ниже гигабайта — целые МиБ. */
size_t fl_say_size(char *out, size_t room, size_t at, unsigned long bytes) {
  const unsigned long gib = 1024UL * 1024UL * 1024UL;
  if (bytes >= gib) {
    at = fl_say_number(out, room, at, bytes / gib);
    at = fl_say_text(out, room, at, ",");
    at = fl_say_number(out, room, at, (bytes % gib) / (gib / 10));
    return fl_say_text(out, room, at, " ГиБ");
  }
  at = fl_say_number(out, room, at, bytes / (1024UL * 1024UL));
  return fl_say_text(out, room, at, " МиБ");
}

/*
 * Размер страницы снимается ЗАРАНЕЕ, вне обработчика: `sysconf` в списке
 * безопасных не значится. Там, где /proc нет (macOS, BSD, wasm), ответ 0, и
 * снимок просто обходится без памяти, а не пропадает целиком.
 */
static unsigned long fl_say_page = 0;

void fl_say_page_ready(void) {
#ifdef FL_WATCH
  if (fl_say_page == 0) {
    const long page = sysconf(_SC_PAGESIZE);
    fl_say_page = page > 0 ? (unsigned long)page : 0;
  }
#endif
}

unsigned long fl_say_resident(void) {
#ifdef FL_WATCH
  char raw[128];
  ssize_t got = 0;
  int file = -1;
  size_t at = 0;
  unsigned long pages = 0;
  if (fl_say_page == 0) {
    return 0;
  }
  file = open("/proc/self/statm", O_RDONLY);
  if (file < 0) {
    return 0;
  }
  got = read(file, raw, sizeof(raw) - 1);
  close(file);
  if (got <= 0) {
    return 0;
  }
  raw[got] = 0;
  while (raw[at] != 0 && raw[at] != ' ') {
    at += 1;
  }
  while (raw[at] == ' ') {
    at += 1;
  }
  while (raw[at] >= '0' && raw[at] <= '9') {
    pages = pages * 10 + (unsigned long)(raw[at] - '0');
    at += 1;
  }
  return pages * fl_say_page;
#else
  return 0;
#endif
}

/* ── что окно показывает ── */

/*
 * ИМЕНА ЖИВЫХ КАДРОВ ЛЕЖАТ ЗДЕСЬ, А НЕ В `fl_ctx`, и на то три причины.
 *
 * 1. `fl_ctx` заводится на стеке хозяина. Сигнал, пришедший после конца
 *    расчёта, читал бы мёртвый кадр. Здесь лежат указатели на строковые
 *    литералы напечатанного кода — они живут всю жизнь процесса, и
 *    разыменование не падает никогда.
 * 2. Ширина `fl_ctx` не меняется, значит `flang_conc.h` и всё, что кладёт
 *    контекст в свои структуры, не трогается вовсе.
 * 3. Программа до статики рантайма не дотянется, а до поля контекста дотянулась
 *    бы (см. довод 2 в шапке).
 */
static const char *fl_watch_frames[FL_WATCH_FRAMES];

/*
 * Контекст, чьи числа показывать. Хранится указателем, а не копией: копировать
 * пришлось бы на каждом витке, а это ровно та цена, которой здесь быть не
 * должно. Числа снимаются НА ХОДУ и потому могут отстать на виток — это
 * диагностика, а не учёт.
 */
static fl_ctx *fl_watch_shown = NULL;

#ifdef FL_POSIX_STACK
static pthread_once_t fl_watch_once = PTHREAD_ONCE_INIT;
static pthread_t fl_watch_owner;

static void fl_watch_claim(void) { fl_watch_owner = pthread_self(); }
#endif

/* Имя шага от хозяина и готовая строка «повторить». Обе собраны ВНЕ
   обработчика: обработчик их только пишет. */
static char fl_watch_label[192];
static char fl_watch_repeat[768];

#ifdef FL_WATCH
static volatile sig_atomic_t fl_watch_set = 0;
static volatile sig_atomic_t fl_watch_want = 0;
#endif

void fl_watch_step(const char *name) {
  size_t fit = name == NULL ? 0 : strlen(name);
  if (fit > sizeof(fl_watch_label) - 1) {
    fit = sizeof(fl_watch_label) - 1;
  }
  memcpy(fl_watch_label, name == NULL ? "" : name, fit);
  fl_watch_label[fit] = 0;
}

void fl_watch_repeat_set(const char *line) {
  size_t fit = line == NULL ? 0 : strlen(line);
  if (fit > sizeof(fl_watch_repeat) - 1) {
    /* Обрезаем по БУКВЕ буфера и говорим об этом многоточием: обрезанную строку
       нельзя вставить и повторить, и молчать об этом нельзя. Три точки одним
       знаком, а не тремя: три знака могли бы рассечь букву UTF-8 пополам. */
    fit = sizeof(fl_watch_repeat) - 4;
    /* Отступить до начала буквы: продолжающие байты UTF-8 несут 10xxxxxx, и
       обрыв на них дал бы в снимке битую букву. */
    while (fit > 0 && ((unsigned char)line[fit] & 0xC0u) == 0x80u) {
      fit -= 1;
    }
    memcpy(fl_watch_repeat, line, fit);
    memcpy(fl_watch_repeat + fit, "…", 3);
    fl_watch_repeat[fit + 3] = 0;
    return;
  }
  memcpy(fl_watch_repeat, line == NULL ? "" : line, fit);
  fl_watch_repeat[fit] = 0;
}

bool fl_watch_asked(void) {
#ifdef FL_WATCH
  if (fl_watch_want == 0) {
    return false;
  }
  fl_watch_want = 0;
  return true;
#else
  return false;
#endif
}

#ifdef FL_WATCH
/*
 * Ответ на подключение. Всё, что здесь есть, законно внутри обработчика: ни
 * stdio, ни выделения памяти, ни `sysconf`.
 *
 * Строка первая — где счёт стоит. Строка вторая — кто позвал, от глубокого к
 * мелкому; она и отвечает на вопрос «как мы сюда попали». Строка третья —
 * шаг, которым хозяин назвал бы работу целиком. Четвёртая — готовый вызов для
 * `flang run`: снимок отладки, который можно вставить и повторить.
 */
static void fl_watch_say(int signal_number) {
  char line[2048];
  size_t at = 0;
  size_t depth = 0;
  size_t seen = 0;
  size_t index = 0;
  unsigned long steps = 0;
  unsigned long limit = 0;
  unsigned long bytes = 0;
  ssize_t wrote = 0;
  (void)signal_number;
  fl_watch_want = 1;
  if (fl_watch_shown != NULL) {
    depth = fl_watch_shown->depth;
    steps = (unsigned long)fl_watch_shown->steps;
    limit = (unsigned long)fl_watch_shown->max_steps;
  }
  seen = depth < FL_WATCH_FRAMES ? depth : FL_WATCH_FRAMES;

  at = fl_say_text(line, sizeof(line), at, "ПОДКЛЮЧЕНИЕ: идёт ");
  if (seen > 0 && fl_watch_frames[seen - 1] != NULL) {
    at = fl_say_text(line, sizeof(line), at, "«");
    at = fl_say_text(line, sizeof(line), at, fl_watch_frames[seen - 1]);
    at = fl_say_text(line, sizeof(line), at, "»");
  } else {
    /* Ни одного живого кадра: расчёт либо ещё не начался, либо уже кончился, и
       врать про функцию нельзя. */
    at = fl_say_text(line, sizeof(line), at, "не функция — расчёт вне вызова");
  }
  at = fl_say_text(line, sizeof(line), at, ", глубина ");
  at = fl_say_number(line, sizeof(line), at, (unsigned long)depth);
  if (limit == 0) {
    at = fl_say_text(line, sizeof(line), at, ", витков ");
    at = fl_say_number(line, sizeof(line), at, steps);
    at = fl_say_text(line, sizeof(line), at, " (предел снят)");
  } else {
    /* Доля считается делением предела, а не умножением витков: витков к концу
       перепечатки миллиарды, и «витки × 100» переполнило бы 32-разрядное
       `unsigned long` там, где оно 32-разрядное. */
    const unsigned long part =
        limit >= 100 ? steps / (limit / 100) : steps * 100 / limit;
    at = fl_say_text(line, sizeof(line), at, ", витков ");
    at = fl_say_number(line, sizeof(line), at, steps);
    at = fl_say_text(line, sizeof(line), at, " из ");
    at = fl_say_number(line, sizeof(line), at, limit);
    at = fl_say_text(line, sizeof(line), at, " (");
    at = fl_say_number(line, sizeof(line), at, part);
    at = fl_say_text(line, sizeof(line), at, " %)");
  }
  bytes = fl_say_resident();
  if (bytes != 0) {
    at = fl_say_text(line, sizeof(line), at, ", ");
    at = fl_say_size(line, sizeof(line), at, bytes);
  }
  at = fl_say_text(line, sizeof(line), at, "\n");

  if (seen > 1) {
    at = fl_say_text(line, sizeof(line), at, "  звали:");
    for (index = seen - 1; index > 0; index -= 1) {
      const char *name = fl_watch_frames[index - 1];
      if (at + 256 > sizeof(line)) {
        at = fl_say_text(line, sizeof(line), at, " …");
        break;
      }
      at = fl_say_text(line, sizeof(line), at,
                       index == seen - 1 ? " «" : " ← «");
      at = fl_say_text(line, sizeof(line), at, name == NULL ? "?" : name);
      at = fl_say_text(line, sizeof(line), at, "»");
    }
    if (depth > seen) {
      at = fl_say_text(line, sizeof(line), at, " (и ещё ");
      at = fl_say_number(line, sizeof(line), at, (unsigned long)(depth - seen));
      at = fl_say_text(line, sizeof(line), at, " глубже)");
    }
    at = fl_say_text(line, sizeof(line), at, "\n");
  }

  if (fl_watch_label[0] != 0) {
    at = fl_say_text(line, sizeof(line), at, "  шаг хозяина: «");
    at = fl_say_text(line, sizeof(line), at, fl_watch_label);
    at = fl_say_text(line, sizeof(line), at, "»\n");
  }
  if (fl_watch_repeat[0] != 0) {
    at = fl_say_text(line, sizeof(line), at, "  повторить: ");
    at = fl_say_text(line, sizeof(line), at, fl_watch_repeat);
    at = fl_say_text(line, sizeof(line), at, "\n");
  }
  wrote = write(2, line, at);
  (void)wrote;
}
#endif

static void fl_memory_note(size_t asked) {
  size_t depth = 0;
  if (fl_memory_seen.reached) {
    return;
  }
  fl_memory_seen.reached = true;
  fl_memory_seen.limit = fl_memory_cap;
  fl_memory_seen.held = fl_memory_taken;
  fl_memory_seen.asked = asked;
  if (fl_watch_ctx != NULL) {
    depth = fl_watch_ctx->depth;
    fl_memory_seen.steps = fl_watch_ctx->steps;
    fl_memory_seen.depth = depth;
  }
  if (depth > FL_WATCH_FRAMES) {
    depth = FL_WATCH_FRAMES;
  }
  fl_memory_seen.function =
      depth == 0 || !fl_watch_mine ? NULL : fl_watch_frames[depth - 1];
}

static const fl_value *fl_memory_field(const fl_value *value, const char *name,
                                       fl_tag tag) {
  size_t index = 0;
  if (value->tag != FL_RECORD || value->as.record == NULL) {
    return NULL;
  }
  for (index = 0; index < value->as.record->count; index += 1) {
    const fl_field *field = &value->as.record->fields[index];
    if (field->name != NULL && strcmp(field->name, name) == 0 &&
        field->value.tag == tag) {
      return &field->value;
    }
  }
  return NULL;
}

static void fl_memory_guest(const fl_value *args, size_t count) {
  size_t index = 0;
  if (!fl_memory_seen.reached || fl_memory_seen.guest_known) {
    return;
  }
  for (index = 0; index < count; index += 1) {
    const fl_value *name = fl_memory_field(&args[index], "текущая", FL_STRING);
    const fl_value *steps = fl_memory_field(&args[index], "витки", FL_NUMBER);
    size_t fit = 0;
    if (name == NULL || steps == NULL) {
      continue;
    }
    fit = name->as.string.bytes;
    if (fit > sizeof(fl_memory_seen.guest) - 1) {
      fit = sizeof(fl_memory_seen.guest) - 1;
      while (fit > 0 &&
             ((unsigned char)name->as.string.utf8[fit] & 0xC0u) == 0x80u) {
        fit -= 1;
      }
    }
    if (fit > 0) {
      memcpy(fl_memory_seen.guest, name->as.string.utf8, fit);
    }
    fl_memory_seen.guest[fit] = 0;
    fl_memory_seen.guest_steps = steps->as.number;
    fl_memory_seen.guest_known = true;
    return;
  }
}

void fl_watch_open(fl_ctx *ctx) {
#ifdef FL_POSIX_STACK
  pthread_once(&fl_watch_once, fl_watch_claim);
  fl_watch_bind(ctx,
                fl_watch_mine || pthread_equal(fl_watch_owner, pthread_self()));
#else
  fl_watch_bind(ctx, 1);
#endif
  if (!fl_watch_mine) {
    return;
  }
  fl_watch_shown = ctx;
  fl_say_page_ready();
#ifdef FL_WATCH
  if (!fl_watch_set) {
    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_handler = fl_watch_say;
    sigemptyset(&action.sa_mask);
    /* SA_RESTART обязателен: без него подключение рвало бы `read` оболочки и
       `waitpid` внутри `system` кодом EINTR — то есть наблюдение ломало бы
       наблюдаемое. */
    action.sa_flags = SA_RESTART;
    if (sigaction(SIGUSR1, &action, NULL) != 0) {
      return;
    }
    fl_watch_set = 1;
  }
#endif
}

/*
 * СТРОКА «ПОВТОРИТЬ»: вызов, которым расчёт начался, — готовым доводом для
 * `flang run --args`.
 *
 * Собирается ЗДЕСЬ, в двери программы, а не в обработчике, и не на витке:
 * `fl_check_entry` зовётся один раз на внешний вызов, и `snprintf` в нём
 * законен. Обработчику остаётся написать готовые байты.
 *
 * ЧТО СЮДА НЕ ВЛЕЗАЕТ И ПОЧЕМУ ЭТО СКАЗАНО ВСЛУХ. Доводы ТЕКУЩЕГО внутреннего
 * вызова до рантайма не доезжают вовсе: напечатанный код зовёт
 * `fl_enter(ctx, "Имя", error)` — имя и ничего больше. Чтобы он понёс доводы,
 * надо править печать (`flang/self/emit-c.flang`), а печатает её двоичный
 * компилятор — значит правка доедет только перепечаткой семени. Разбор —
 * ADR-0019, раздел «Чего это решение НЕ делает».
 *
 * `--args` читает и составные доводы (списки, записи, варианты), но печатать
 * их обратно в JSON эта строка не умеет. Значит вызов с составным доводом
 * повторить ею нельзя, и снимок говорит об этом прямо, а не печатает неполное.
 */
static void fl_watch_note(const fl_entry_table *table, const char *name,
                          const fl_value *args, size_t count) {
  size_t at = 0;
  size_t index = 0;
  size_t said = 0;
  int wrote = 0;
  fl_watch_repeat[0] = 0;
  if (table == NULL || name == NULL) {
    return;
  }
  /* Имя в одинарных кавычках, а не в «ёлочках»: строку вставляют в оболочку, и
     пробел в имени функции без кавычек разорвал бы её на два довода. */
  wrote = snprintf(fl_watch_repeat, sizeof(fl_watch_repeat), "--function '%s'",
                   name);
  if (wrote <= 0 || (size_t)wrote >= sizeof(fl_watch_repeat)) {
    fl_watch_repeat[0] = 0;
    return;
  }
  at = (size_t)wrote;
  if (count == 0) {
    return; /* функция без параметров зовётся без `--args` */
  }
  wrote = snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at,
                   " --args '{");
  if (wrote <= 0 || (size_t)wrote >= sizeof(fl_watch_repeat) - at) {
    fl_watch_repeat[0] = 0;
    return;
  }
  at += (size_t)wrote;
  for (index = 0; index < table->param_count && said < count; index += 1) {
    const fl_entry_param *param = &table->params[index];
    const fl_value value = args[said];
    char shown[FL_NUMBER_TEXT_MAX];
    size_t shown_bytes = 0;
    if (!fl_name_same(param->function, name)) {
      continue;
    }
    if (said > 0) {
      if (at + 2 >= sizeof(fl_watch_repeat)) {
        fl_watch_repeat[0] = 0;
        return;
      }
      fl_watch_repeat[at] = ',';
      at += 1;
      fl_watch_repeat[at] = 0;
    }
    wrote = snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at,
                     "\"%s\":", param->name);
    if (wrote <= 0 || (size_t)wrote >= sizeof(fl_watch_repeat) - at) {
      fl_watch_repeat[0] = 0;
      return;
    }
    at += (size_t)wrote;
    switch (value.tag) {
    case FL_NUMBER:
      shown_bytes = fl_number_text(value.as.number, shown);
      wrote = snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at,
                       "%.*s", (int)shown_bytes, shown);
      break;
    case FL_FLAG:
      wrote = snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at, "%s",
                       value.as.flag ? "true" : "false");
      break;
    case FL_NOTHING:
      wrote =
          snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at, "null");
      break;
    case FL_STRING: {
      /*
       * Строка едет как есть или не едет вовсе. Экранирования здесь НЕТ
       * нарочно: строку вставляют в оболочку внутри одинарных кавычек, и
       * кавычка, обратная косая или перевод строки разорвали бы команду —
       * а не «выглядели бы некрасиво». Длинную не режем по той же причине:
       * обрезанный довод дал бы ДРУГОЙ вызов, а строка обещает тот же.
       */
      size_t byte = 0;
      for (byte = 0; byte < value.as.string.bytes; byte += 1) {
        const unsigned char symbol = (unsigned char)value.as.string.utf8[byte];
        if (symbol == '"' || symbol == '\\' || symbol == '\'' ||
            symbol < 0x20u) {
          break;
        }
      }
      if (byte != value.as.string.bytes || value.as.string.bytes > 200) {
        fl_watch_repeat[0] = 0;
        snprintf(fl_watch_repeat, sizeof(fl_watch_repeat),
                 "--function '%s' — довод «%s» строкой команды не передаётся "
                 "дословно",
                 name, param->name);
        return;
      }
      wrote = snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at,
                       "\"%.*s\"", (int)value.as.string.bytes,
                       value.as.string.utf8);
      break;
    }
    default:
      /* Список, запись, вариант: `--args` их не знает (см. шапку `flang run`),
         и врать нечем. */
      fl_watch_repeat[0] = 0;
      snprintf(fl_watch_repeat, sizeof(fl_watch_repeat),
               "--function '%s' — доводы не скаляры, строкой для «flang run» "
               "не повторяется",
               name);
      return;
    }
    if (wrote <= 0 || (size_t)wrote >= sizeof(fl_watch_repeat) - at) {
      fl_watch_repeat[0] = 0;
      return;
    }
    at += (size_t)wrote;
    said += 1;
  }
  if (said != count || at + 3 >= sizeof(fl_watch_repeat)) {
    /* Имени в таблице нет или число доводов не сошлось — об этом скажет
       диспетчер своим текстом, а строка «повторить» врать не станет. */
    fl_watch_repeat[0] = 0;
    return;
  }
  snprintf(fl_watch_repeat + at, sizeof(fl_watch_repeat) - at, "}'");
}

static fl_status fl_entry(fl_ctx *ctx, const fl_entry_table *table,
                          const char *name, fl_value *args, size_t count,
                          bool take, fl_error *error) {
  size_t index = 0;
  size_t declared = 0;
  size_t at = 0;
  if (ctx == NULL || table == NULL || name == NULL) {
    return FL_OK;
  }
  fl_watch_note(table, name, args, count);
  for (index = 0; index < table->param_count; index += 1) {
    if (fl_name_same(table->params[index].function, name)) {
      declared += 1;
    }
  }
  if (declared == 0 || declared != count) {
    return FL_OK;
  }
  for (index = 0; index < table->param_count; index += 1) {
    const fl_entry_param *param = &table->params[index];
    const char *label = NULL;
    if (!fl_name_same(param->function, name)) {
      continue;
    }
    label =
        fl_label(ctx, "вызов функции «%s»: аргумент «%s»", name, param->name);
    if (label == NULL) {
      return fl_no_memory(error);
    }
    FL_TRY(
        fl_check_typed(ctx, table, param->type, &args[at], take, label, error));
    at += 1;
  }
  return FL_OK;
}

fl_status fl_check_entry(fl_ctx *ctx, const fl_entry_table *table,
                         const char *name, const fl_value *args, size_t count,
                         fl_error *error) {
  return fl_entry(ctx, table, name, (fl_value *)args, count, false, error);
}

fl_status fl_take_entry(fl_ctx *ctx, const fl_entry_table *table,
                        const char *name, fl_value *args, size_t count,
                        fl_error *error) {
  return fl_entry(ctx, table, name, args, count, true, error);
}

/*
 * ── ГДЕ СНИМАЕТСЯ ЗАРЯД, и почему список именно такой ──────────────────────
 *
 * Заряжается ровно то, что пройдено, и в тех единицах, в каких работа и идёт:
 *
 *   соединить (две строки)  октеты склейки
 *   соединить (список)      элементы плюс октеты склейки
 *   содержит (список)       элементы ДО найденного, а не весь список
 *   содержит (строка)       пройденная часть стога, а не весь стог
 *   начинается с            октеты префикса
 *   разделить               октеты строки дважды: счёт кусков и нарезка
 *   символы                 октеты строки дважды: счёт точек и нарезка
 *   символ, подстрока       знаки от начала до дальнего края среза
 *   к числу                 октеты строки
 *   к строке (число)        пробы точности: snprintf и strtod на пробу
 *   добавить, приписать     длина списка — ТОЛЬКО на медленном пути, с копией
 *
 * Чего в списке НЕТ и почему. `длина`, `пусто`, `голова`, `хвост`, `элемент`,
 * `код символа`, `символ по коду`, `остаток от`, `процентов от` работают за
 * постоянное время: список в C — указатель и счётчик, `хвост` и срез строки
 * не копируют ничего. Зарядить их длиной значило бы соврать вверх — ошибка
 * того же рода, что прежний ноль, только в другую сторону.
 *
 * Остаётся ОДНА известная дыра, и она названа числом в задаче 0060: `fl_equal`
 * сравнивает списки и записи вглубь, а `ctx` у неё нет. Верхний уровень
 * `содержит` заряжен, глубина сравнения — нет.
 */
/*
 * Имя работающей функции. Кладётся в `fl_tick` и в `fl_enter`, читается тремя
 * приборами: выборкой по времени (обработчик SIGPROF), окном наблюдения и
 * ведомостью зарядов. Объявлено ЗДЕСЬ, а не у выборки по времени, потому что
 * `fl_charge` стоит выше по файлу и читает его первым.
 */
static const char *volatile fl_now = NULL;

/* Ведомость зарядов: определена ниже, вместе с ведомостью витков. Заряд и виток
   тратят ОДИН и тот же предел, и считаются в одном месте и в один файл. */
static void fl_charge_count(size_t count);

void fl_charge(fl_ctx *ctx, size_t count) {
  if (ctx == NULL || ctx->lane == 0) {
    fl_charge_count(count);
  }
  if (ctx == NULL || ctx->max_steps == 0 || count == 0) {
    return;
  }
  /* Переполнение считается, а не исключается допущением о длине списка: при
     нём счётчик встаёт на потолке size_t, и предел заведомо перейден. */
  if (count > (size_t)-1 - ctx->steps) {
    ctx->steps = (size_t)-1;
    return;
  }
  ctx->steps += count;
}

static void fl_charge_copy(fl_ctx *ctx, size_t count) {
  const size_t before = ctx == NULL ? 0 : ctx->steps;
  fl_charge(ctx, count);
  if (ctx != NULL) {
    ctx->copied += ctx->steps - before;
  }
}

/*
 * ВТОРОЙ ПУЛЬС — ПО ВИТКАМ, А НЕ ПО ВХОДАМ.
 *
 * Пульс `fl_pulse` висит на `fl_enter`, то есть считает ВХОДЫ В ФУНКЦИЮ. Для
 * дерева вызовов это почти то же, что работа. Для ХВОСТОВОГО САМОВЫЗОВА — нет:
 * печатник разворачивает его в `for (;;)`, и вход там ОДИН на всю петлю,
 * сколько бы витков она ни сделала. Перебор списка — ровно такая петля. Значит
 * пульс по входам занижает цену перебора ровно во столько раз, какова длина
 * перебора, и на выборке линейный поиск виден не будет НИКОГДА, как бы дорог
 * он ни был.
 *
 * Виток же начисляется каждой итерации петли и несёт имя функции — той самой,
 * чья петля крутится. Выборка по виткам — это выборка по работе.
 *
 * Цена, когда FLANG_WATCH_TICK не задан: одно сравнение указателя с NULL на
 * виток. Задан — плюс деление с остатком. Пишем в ОТДЕЛЬНЫЙ файл, чтобы две
 * выборки — по входам и по виткам — никогда не смешались в одной куче.
 */
static void fl_pulse_tick(fl_ctx *ctx, const char *function) {
  static FILE *pulse = NULL;
  static time_t started = 0;
  static unsigned long long ticks = 0;
  static unsigned long long every = 0;
  static int tried = 0;
  if (fl_spread_child) {
    return;
  }
  if (tried == 0) {
    const char *path = getenv("FLANG_WATCH_TICK");
    const char *step = getenv("FLANG_PULSE_TICK");
    tried = 1;
    started = time(NULL);
    every = (step != NULL && step[0] != '\0') ? strtoull(step, NULL, 10)
                                              : 5000000ULL;
    if (every == 0) {
      every = 5000000ULL;
    }
    if (path != NULL && path[0] != '\0') {
      pulse = fopen(path, "a");
    }
  }
  if (pulse == NULL) {
    return;
  }
  ticks += 1;
  if (ticks % every == 0) {
    long spent = (long)(time(NULL) - started);
    fprintf(pulse, "%4ld:%02ld  витков %llu млн, глубина %lu, сейчас «%s»\n",
            spent / 60, spent % 60, ticks / 1000000ULL,
            (unsigned long)(ctx != NULL ? ctx->depth : 0),
            function != NULL ? function : "?");
    fflush(pulse);
  }
}

/*
 * ТОЧНЫЙ СЧЁТ ШАГОВ ПО ИМЕНАМ: ВИТКИ, ЗАРЯД И ВХОДЫ В ОДНОЙ ВЕДОМОСТИ.
 *
 * Выборка отвечает «примерно» и на редких именах ошибается заметно. Здесь счёт
 * ТОЧНЫЙ: каждый виток, каждый заряд и каждый вход кладутся в ячейку по имени
 * своей функции, а при выходе таблица печатается. Ответ на вопрос «во что ушла
 * работа» — числом, а не долей на глаз.
 *
 * ТРИ СТРОКИ, А НЕ ОДНА, И ЭТО ГЛАВНОЕ. Предел шагов тратят два счётчика:
 * `fl_tick` — по единице за виток, `fl_charge` — числом за проход встроенной
 * формы. Шаг — это виток ИЛИ заряд, `ctx->steps` — их сумма, и шапка печатает
 * сумму первой строкой. Ведомость, писавшая одни витки, называла шагами от
 * 0,3 % до 11 % шагов (замер 29 августа 2026 на семи прогонах) и тем разводила
 * себя с часами: `«Закрыть уровни»` шла у неё 0,07 % «шагов» при 16,40 %
 * времени, а шагов берёт 22,11 %.
 *
 * ПОЧЕМУ ЭТО ДЁШЕВО. Имена функций — строковые литералы, напечатанные
 * бэкендом; их адреса неизменны за весь прогон. Значит ключ — УКАЗАТЕЛЬ, а не
 * строка: умножение, сдвиг и одно сравнение на виток, без единого `strcmp`.
 * Три таблицы по 8192 ячейки (384 КиБ вместе) держатся в кэше. Одинаковые
 * строки с разных адресов складываются при выводе, а не на горячем пути.
 *
 * ЧТО ДАЁТ СТОЛБЕЦ «ВИТКОВ НА ВХОД». Хвостовой самовызов печатник разворачивает
 * в `for (;;)`: вход туда ОДИН, а витков столько, сколько оборотов сделала
 * петля. Значит частное «витки ÷ входы» — это длина петли, то есть ровно та
 * величина, которая у перебора растёт с размером входа, а у поиска по хешу не
 * растёт. Мерить её больше нечем: счёт по входам её не видит вовсе.
 *
 * Переполнение таблицы НЕ ЗАМАЛЧИВАЕТСЯ: непоместившиеся витки идут отдельным
 * счётчиком и печатаются строкой «не поместилось», непоместившийся заряд —
 * своей строкой, потому что складывать штуки с единицами работы нельзя.
 *
 * Включается FLANG_TICKS_OUT=<файл>. Без него — одно сравнение с NULL на виток
 * и одно на заряд.
 */
#define FL_TICKS_SLOTS 8192u

struct fl_ticks_slot {
  const char *name;
  unsigned long long count;
};

static struct fl_ticks_slot fl_ticks_table[FL_TICKS_SLOTS];
static struct fl_ticks_slot fl_enters_table[FL_TICKS_SLOTS];
static struct fl_ticks_slot fl_charge_table[FL_TICKS_SLOTS];
static unsigned long long fl_ticks_total = 0;
static unsigned long long fl_enters_total = 0;
static unsigned long long fl_charge_total = 0;
static unsigned long long fl_ticks_lost = 0;
static unsigned long long fl_charge_lost = 0;
static const char *fl_ticks_path = NULL;
static int fl_ticks_tried = 0;

static void fl_ticks_dump(void) {
  FILE *out = NULL;
  unsigned index = 0;
  if (fl_ticks_path == NULL) {
    return;
  }
  out = fopen(fl_ticks_path, "w");
  if (out == NULL) {
    return;
  }
  fprintf(out, "шагов всего\t%llu\n", fl_ticks_total + fl_charge_total);
  fprintf(out, "витков всего\t%llu\n", fl_ticks_total);
  fprintf(out, "заряда всего\t%llu\n", fl_charge_total);
  fprintf(out, "входов всего\t%llu\n", fl_enters_total);
  fprintf(out, "не поместилось\t%llu\n", fl_ticks_lost);
  fprintf(out, "заряда не поместилось\t%llu\n", fl_charge_lost);
  for (index = 0; index < FL_TICKS_SLOTS; index++) {
    if (fl_ticks_table[index].name != NULL) {
      fprintf(out, "виток\t%llu\t%s\n", fl_ticks_table[index].count,
              fl_ticks_table[index].name);
    }
  }
  for (index = 0; index < FL_TICKS_SLOTS; index++) {
    if (fl_charge_table[index].name != NULL) {
      fprintf(out, "заряд\t%llu\t%s\n", fl_charge_table[index].count,
              fl_charge_table[index].name);
    }
  }
  for (index = 0; index < FL_TICKS_SLOTS; index++) {
    if (fl_enters_table[index].name != NULL) {
      fprintf(out, "вход\t%llu\t%s\n", fl_enters_table[index].count,
              fl_enters_table[index].name);
    }
  }
  fclose(out);
}

/* Возвращает 0, если имя не поместилось в таблицу: непоместившееся считает
   вызвавший, каждый в свою строку «не поместилось». */
static int fl_ticks_add(struct fl_ticks_slot *table, const char *function,
                        unsigned long long count) {
  const unsigned long long key = (unsigned long long)(size_t)function;
  const unsigned start =
      (unsigned)((key * 2654435761ULL) >> 19) & (FL_TICKS_SLOTS - 1u);
  unsigned probe = 0;
  for (probe = 0; probe < 16u; probe++) {
    struct fl_ticks_slot *slot =
        &table[(start + probe) & (FL_TICKS_SLOTS - 1u)];
    if (slot->name == function) {
      slot->count += count;
      return 1;
    }
    if (slot->name == NULL) {
      slot->name = function;
      slot->count = count;
      return 1;
    }
  }
  return 0;
}

static void fl_ticks_open(void) {
  if (fl_ticks_tried != 0) {
    return;
  }
  fl_ticks_tried = 1;
  fl_ticks_path = getenv("FLANG_TICKS_OUT");
  if (fl_ticks_path != NULL && fl_ticks_path[0] == '\0') {
    fl_ticks_path = NULL;
  }
  if (fl_ticks_path != NULL) {
    atexit(fl_ticks_dump);
  }
}

static void fl_ticks_count(const char *function) {
  fl_ticks_open();
  if (fl_ticks_path == NULL) {
    return;
  }
  fl_ticks_total += 1;
  if (!fl_ticks_add(fl_ticks_table, function, 1)) {
    fl_ticks_lost += 1;
  }
}

static void fl_enters_count(const char *function) {
  fl_ticks_open();
  if (fl_ticks_path == NULL) {
    return;
  }
  fl_enters_total += 1;
  if (!fl_ticks_add(fl_enters_table, function, 1)) {
    fl_ticks_lost += 1;
  }
}

/*
 * ЗАРЯД ПО ИМЕНАМ — ТРЕТИЙ СТОЛБЕЦ ТОЙ ЖЕ ВЕДОМОСТИ, А НЕ ОТДЕЛЬНЫЙ ПРИБОР.
 *
 * Предел шагов тратят ДВА счётчика: `fl_tick` по единице за виток и `fl_charge`
 * числом за проход встроенной формы. `ctx->steps` — их сумма. Ведомость же до
 * 29 августа 2026 писала только витки, и её шапку «витков всего» читали как
 * «шагов всего». На замыкании компилятора это давало ошибку в три с лишним
 * раза: витков 27,5 млрд, заряда 72,7 млрд, предел кончился на 100,2 млрд.
 *
 * Отсюда и расхождение с часами. Ведомость витков отдавала `«Закрыть уровни»`
 * 0,07 % при 16,40 % времени — в 234 раза мимо, — потому что вся работа этой
 * функции идёт во встроенных формах, а их ведомость не видела вовсе. Столбца
 * заряда не хватало не для полноты, а для того, чтобы два прибора отвечали про
 * одну величину.
 *
 * Имя берётся из `fl_now` — то же самое, по которому начисляет точку выборка по
 * времени. Значит доли заряда и доли времени считаны ОДНИМ ключом и сравнимы
 * прямо; будь ключи разные, сведение было бы подгонкой.
 *
 * Цена, когда `FLANG_TICKS_OUT` не задан: один вызов и одно сравнение с NULL на
 * заряд, ровно как у витка.
 */
static void fl_charge_count(size_t count) {
  const char *function = fl_now;
  fl_ticks_open();
  if (fl_ticks_path == NULL || count == 0) {
    return;
  }
  fl_charge_total += (unsigned long long)count;
  if (function == NULL ||
      !fl_ticks_add(fl_charge_table, function, (unsigned long long)count)) {
    fl_charge_lost += (unsigned long long)count;
  }
}

/*
 * ВЫБОРКА ПО ВРЕМЕНИ.
 *
 * Здесь мерится время. Каждый виток и каждый вход кладут своё имя в `fl_now`
 * (одна запись в глобальную переменную), часы ITIMER_PROF будят обработчик раз
 * в 10 мс ПРОЦЕССОРНОГО времени, и он начисляет точку тому имени, которое
 * стоит в `fl_now`. Доля имени — доля времени, а не доля вызовов.
 *
 * Обработчик не зовёт ни malloc, ни stdio: хеш указателя и инкремент в
 * статической таблице, и ничего больше.
 *
 * ТРИ ПРИБОРА ОТВЕЧАЮТ НА ТРИ РАЗНЫХ ВОПРОСА, и подменять один другим нельзя:
 * входы — «сколько раз позвали», витки — «во что ушёл ПРЕДЕЛ ШАГОВ», время —
 * «во что ушли ЧАСЫ». Программа умирает от предела шагов по первой причине, а
 * идёт сутки по третьей.
 *
 * Включается FLANG_TIME_OUT=<файл>. Без него — одна запись указателя на виток.
 */
#ifdef FL_WATCH
#define FL_TIME_SLOTS 8192u

static struct {
  const char *name;
  unsigned long long count;
} fl_time_table[FL_TIME_SLOTS];

static volatile sig_atomic_t fl_time_points = 0;
static volatile sig_atomic_t fl_time_nameless = 0;
static const char *fl_time_path = NULL;
static int fl_time_tried = 0;

static void fl_time_say(int signal_number) {
  const char *name = fl_now;
  unsigned long long key = 0;
  unsigned start = 0;
  unsigned probe = 0;
  (void)signal_number;
  fl_time_points += 1;
  if (name == NULL) {
    fl_time_nameless += 1;
    return;
  }
  key = (unsigned long long)(size_t)name;
  start = (unsigned)((key * 2654435761ULL) >> 19) & (FL_TIME_SLOTS - 1u);
  for (probe = 0; probe < 16u; probe++) {
    const unsigned at = (start + probe) & (FL_TIME_SLOTS - 1u);
    if (fl_time_table[at].name == name) {
      fl_time_table[at].count += 1;
      return;
    }
    if (fl_time_table[at].name == NULL) {
      fl_time_table[at].name = name;
      fl_time_table[at].count = 1;
      return;
    }
  }
  fl_time_nameless += 1;
}

static void fl_time_dump(void) {
  FILE *out = NULL;
  unsigned index = 0;
  if (fl_time_path == NULL) {
    return;
  }
  out = fopen(fl_time_path, "w");
  if (out == NULL) {
    return;
  }
  fprintf(out, "точек всего\t%lu\n", (unsigned long)fl_time_points);
  fprintf(out, "без имени\t%lu\n", (unsigned long)fl_time_nameless);
  for (index = 0; index < FL_TIME_SLOTS; index++) {
    if (fl_time_table[index].name != NULL) {
      fprintf(out, "%llu\t%s\n", fl_time_table[index].count,
              fl_time_table[index].name);
    }
  }
  fclose(out);
}

static void fl_time_open(void) {
  struct sigaction action;
  struct itimerval clock_setting;
  if (fl_time_tried != 0) {
    return;
  }
  fl_time_tried = 1;
  fl_time_path = getenv("FLANG_TIME_OUT");
  if (fl_time_path != NULL && fl_time_path[0] == '\0') {
    fl_time_path = NULL;
  }
  if (fl_time_path == NULL) {
    return;
  }
  memset(&action, 0, sizeof(action));
  action.sa_handler = fl_time_say;
  sigemptyset(&action.sa_mask);
  action.sa_flags = SA_RESTART;
  sigaction(SIGPROF, &action, NULL);
  clock_setting.it_interval.tv_sec = 0;
  clock_setting.it_interval.tv_usec = 10000;
  clock_setting.it_value.tv_sec = 0;
  clock_setting.it_value.tv_usec = 10000;
  setitimer(ITIMER_PROF, &clock_setting, NULL);
  atexit(fl_time_dump);
}
#else
static void fl_time_open(void) {}
#endif

fl_status fl_tick(fl_ctx *ctx, const char *function, fl_error *error) {
  if (ctx == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  if (ctx->lane == 0) {
    fl_pulse_tick(ctx, function);
    fl_ticks_count(function);
    fl_time_open();
  }
  if (fl_watch_mine && ctx->lane == 0) {
    fl_now = function;
  }
  /* Предел 0 — счёт отключён; иначе первый же виток при max_steps == 0 объявил
     бы исчерпанной любую программу. */
  if (ctx->max_steps == 0) {
    return FL_OK;
  }
  ctx->steps += 1;
  if (ctx->steps > ctx->max_steps) {
    /* Текст дословно как у интерпретатора: предел, затем глубина вызовов на
       момент исчерпания (не число шагов). */
    return fl_fail(
        ctx, error, FL_CODE_RECURSION_LIMIT,
        "функция «%s» исчерпала лимит шагов (%lu) на глубине вызовов %lu",
        function, (unsigned long)ctx->max_steps, (unsigned long)ctx->depth);
  }
  return FL_OK;
}

/*
 * Сторож стека: сколько его уже съедено и не пора ли отказать.
 *
 * Мерить нужно именно байты, а не кадры. Счётчик глубины считает кадры, а
 * несёт их стек, и толщина кадра — свойство ПРОГРАММЫ: 352 байта у функции с
 * одним параметром и 5 526 у функции с сорока связываниями. Один и тот же
 * предел 10 000 в первом случае вдвое ниже стека, а во втором выше него в
 * шесть с половиной раз — и вторая программа умирала по SIGSEGV.
 *
 * Запас под последним входом считается по САМОМУ ТОЛСТОМУ кадру, который эта
 * программа уже показала, а не по числу из заголовка: между двумя проверками
 * успевает лечь ровно такой кадр (а с вложенным телом «отобрать» или свёртки —
 * несколько), и запас в четыре его толщины покрывает это с обеих сторон.
 * Программе с тонким кадром это не стоит ничего: её запас тоже тонкий.
 *
 * `stack_seen` — верхняя отметка, и разматывание её не опускает. Значит после
 * глубокого спуска толщина следующего кадра может быть посчитана крупнее, чем
 * есть. Это ошибка в БЕЗОПАСНУЮ сторону — запас окажется больше нужного, а не
 * меньше, — и опускать отметку на возврате незачем: `fl_leave` стоит на каждом
 * кадре, и работа в нём стоит дороже, чем эта неточность.
 */
static bool fl_stack_spent(fl_ctx *ctx) {
  char here = 0;
  const char *point = &here;
  size_t used = 0;
  size_t reserve = 0;
  if (ctx->stack_room == 0 || ctx->stack_base == NULL) {
    return false; /* сторож выключен: так решил тот, кто знает, что делает */
  }
  /* Стек растёт вниз почти везде, но «почти» здесь не годится: разность берётся
     по модулю, и направление роста перестаёт быть допущением. */
  used = point < ctx->stack_base ? (size_t)(ctx->stack_base - point)
                                 : (size_t)(point - ctx->stack_base);
  if (used > ctx->stack_seen) {
    const size_t step = used - ctx->stack_seen;
    if (step > ctx->stack_step) {
      ctx->stack_step = step;
    }
    ctx->stack_seen = used;
  }
  /*
   * Запас — МЕНЬШЕЕ из объявленного потолка и четверти всего стека, и второе
   * слагаемое приехало от wasm. FL_STACK_MARGIN (128 КиБ) считался «сотнями
   * кадров рантайма», и на стеке в 8 МиБ он ими и остаётся. Но теневой стек
   * wasm по умолчанию 64 КиБ — ВДВОЕ МЕНЬШЕ запаса, — и правило «отказать, если
   * осталось меньше запаса» сработало бы на первом же входе в первую функцию:
   * программа, считающая на глубине два, получала бы FLANG_RECURSION_LIMIT.
   * Это была бы вторая ложь вместо первой, а не починка.
   *
   * Четверть — а не половина и не восьмая — потому, что запас обязан оставаться
   * запасом: три четверти стека остаются работе. На 64 КиБ это 16 КиБ, то есть
   * 68 кадров рантайма (240 байт худший) или 39 кадров прогонщика (416) — с тем
   * же порядком кратности, ради которого 128 КиБ и брались.
   * На 8 МиБ четверть равна 2 МиБ, потолок ниже, и ни одно число не меняется.
   */
  reserve = FL_STACK_MARGIN;
  if (reserve > ctx->stack_room / 4u) {
    reserve = ctx->stack_room / 4u;
  }
  if (ctx->stack_step > (FL_STACK_MAX - reserve) / 4u) {
    return true; /* кадр толще всего мыслимого стека — дальше идти некуда */
  }
  reserve += ctx->stack_step * 4u;
  return used + reserve > ctx->stack_room;
}

/*
 * ПУЛЬС — наблюдение за идущей программой без остановки и без правки программы.
 *
 * ЗАЧЕМ. Перепечатка компилятора идёт часами и до сих пор не говорила о себе
 * ничего: понять, работает она или встала, можно было только двумя снимками
 * `perf` с получасовым промежутком. Замер 28 августа 2026: заход шёл 25 часов и
 * не напечатал ни строки о том, где он.
 *
 * ЧЕМ ОТЛИЧАЕТСЯ ОТ ПОДКЛЮЧЕНИЯ СИГНАЛОМ. Сигнал (`kill -USR1`) отвечает на
 * вопрос «где ты СЕЙЧАС» и требует, чтобы кто-то спросил. Пульс пишет сам, и
 * потому годится там, где спрашивать некому: ночной прогон, прогон под
 * сборщиком, прогон, который упал и унёс ответ с собой. Одно не заменяет
 * другого.
 *
 * ПОЧЕМУ ЗДЕСЬ. Через `fl_enter` проходит каждый вызов языка, способный к
 * рекурсии, — другого места, где видно И имя функции, И глубину, И число шагов,
 * в рантайме нет.
 *
 * ПОЧЕМУ НЕ НА КАЖДЫЙ ВЫЗОВ. Их миллиарды: строка на вызов стоила бы времени
 * больше, чем сама работа. Пишем раз в FLANG_PULSE вызовов. Умолчание пять
 * миллионов — замерено: на перепечатке это строка примерно раз в минуту.
 *
 * ЦЕНА. Пока FLANG_WATCH не задан, всё стоит одного сравнения указателя с NULL
 * на вызов. Задан — плюс одно деление с остатком.
 *
 * Буфер сбрасывается сразу: при убийстве прогона пропали бы ровно последние
 * строки, а они самые нужные.
 */
static void fl_pulse(fl_ctx *ctx, const char *function) {
  static FILE *pulse = NULL;
  static time_t started = 0;
  static unsigned long calls = 0;
  static unsigned long every = 0;
  static int tried = 0;
  if (fl_spread_child) {
    return;
  }
  if (tried == 0) {
    const char *path = getenv("FLANG_WATCH");
    const char *step = getenv("FLANG_PULSE");
    tried = 1;
    started = time(NULL);
    every =
        (step != NULL && step[0] != '\0') ? strtoul(step, NULL, 10) : 5000000UL;
    if (every == 0) {
      every = 5000000UL;
    }
    if (path != NULL && path[0] != '\0') {
      pulse = fopen(path, "a");
    }
  }
  if (pulse == NULL) {
    return;
  }
  calls += 1;
  if (calls % every == 0) {
    long spent = (long)(time(NULL) - started);
    fprintf(pulse, "%4ld:%02ld  вызовов %lu млн, глубина %lu, сейчас «%s»\n",
            spent / 60, spent % 60, calls / 1000000UL,
            (unsigned long)(ctx != NULL ? ctx->depth : 0),
            function != NULL ? function : "?");
    fflush(pulse);
  }
}

fl_status fl_enter(fl_ctx *ctx, const char *function, fl_error *error) {
  if (ctx == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  if (ctx->lane == 0) {
    fl_pulse(ctx, function);
    fl_enters_count(function);
  }
  if (fl_watch_mine && ctx->lane == 0) {
    fl_now = function;
  }
  /* Вход в функцию — тоже виток: иначе нерекурсивная по хвосту, но бесконечно
     ветвящаяся программа считала бы глубину и не считала шаги. */
  FL_TRY(fl_tick(ctx, function, error));
  if (fl_stack_spent(ctx)) {
    /*
     * Стек хозяина кончился раньше объявленного предела. Отказ всё равно
     * ОБЪЯВЛЕННЫЙ — код из закрытого набора, — а текст называет хозяина, а не
     * предел, до которого не добрались: врать про предел нельзя, молчать тоже.
     * Тот же текст и по той же причине печатает бэкенд JavaScript ($hostDepth),
     * где поднять стек изнутри модуля нечем вовсе.
     */
    return fl_fail(ctx, error, FL_CODE_RECURSION_LIMIT,
                   "функция «%s» исчерпала стек хозяина на глубине %lu, не "
                   "дойдя до предела "
                   "глубины вызовов (%lu)",
                   function, (unsigned long)ctx->depth,
                   (unsigned long)ctx->max_depth);
  }
  /*
   * ОКНО НАБЛЮДЕНИЯ: имя этого кадра — по его глубине. Одно сравнение и одна
   * запись; ни `fl_tick`, ни `fl_leave`, ни виток цикла хвостового самовызова
   * не тронуты. `fl_leave` ничего не стирает нарочно: глубина убывает сама, и
   * снимок читает `frames[depth - 1]`, то есть всегда живой кадр.
   */
  if (fl_watch_mine && ctx->lane == 0 && ctx->depth < FL_WATCH_FRAMES) {
    fl_watch_frames[ctx->depth] = function;
  }
  ctx->depth += 1;
  if (ctx->depth > ctx->depth_peak) {
    ctx->depth_peak = ctx->depth;
  }
  if (ctx->depth > ctx->max_depth) {
    /* Текст дословно как у интерпретатора: сперва предел, потом достигнутая
       глубина (она на единицу больше предела). */
    return fl_fail(
        ctx, error, FL_CODE_RECURSION_LIMIT,
        "функция «%s» превысила предел глубины вызовов (%lu) на глубине %lu",
        function, (unsigned long)ctx->max_depth, (unsigned long)ctx->depth);
  }
  return FL_OK;
}

void fl_leave(fl_ctx *ctx) {
  if (ctx != NULL && ctx->depth > 0) {
    ctx->depth -= 1;
  }
}

/* ═════════════════════════ область на вызов ═════════════════════════ */

/*
 * Сколько байт область обязана нарастить, чтобы откат стоило делать.
 *
 * Порог не взят с потолка — он равен куску арены. Ниже куска область не стоила
 * арене НИ ОДНОЙ покупки у malloc: её мусор лежит в памяти, которая всё равно
 * уже куплена, и откат вернул бы то, что и так вернётся ближайшему `reset`.
 * Выше куска область и есть та причина, по которой арена растёт, — и вот тогда
 * за перекладку результата есть чем платить.
 *
 * Замерено, а не выбрано: порог 8 КиБ на самом компиляторе flang, собранном в
 * C, даёт 787,2 МиБ вместо 795,8 — то есть 1,1 % памяти за 23 % времени
 * (3,8–4,0 с против 3,1–3,3). Кусок арены — та точка, где ещё платят за дело.
 *
 * Величина настраиваемая (-DFL_REGION_MIN=…), но умолчание привязано к
 * устройству арены, а не к вкусу: поменяется кусок — поменяется и порог.
 */
#ifndef FL_REGION_MIN
#define FL_REGION_MIN FL_CHUNK_MIN
#endif

/*
 * Во сколько раз отданное обязано превысить переложенное: результат не больше
 * ЧЕТВЕРТИ наросшего, то есть область отдаёт втрое больше, чем копирует.
 *
 * Четвёрка тоже замерена. Перекладка стоит `live` байт буфера, и буфер этот
 * входит в пик кучи наравне с ареной — а куски арены откат системе НЕ
 * возвращает. При «не больше половины» буфер сравним с отданным, и на двух
 * настоящих программах это чистый убыток:
 *
 *   накопление списка через «добавить», миллион витков:
 *       пик 96,1 → 126,6 МиБ, время 0,10 → 0,14 с;
 *   сам компилятор flang, собранный в C, на flang/self/emit-c.flang:
 *       пик 799,0 → 844,9 МиБ, время 3,1 → 3,5 с.
 *
 * При четверти оба возвращаются к прежним числам до цифры, а сортировка
 * слиянием четырёх тысяч чисел теряет всего 2,2 → 3,5 МиБ при 1 655 МиБ без
 * области. Ужесточать дальше незачем: восьмая уже отказывается там, где откат
 * выгоден (проверка «четверть держит с обеих сторон» краснеет от сдвига
 * константы в любую сторону).
 */
#ifndef FL_REGION_GAIN
#define FL_REGION_GAIN (size_t)4
#endif

/*
 * Предел глубины обхода при перекладке. Глубже область просто ОТКАЗЫВАЕТСЯ
 * работать — она не имеет права ни падать по стеку, ни отказывать вычислению.
 * Обход рекурсивный, кадр его тонок, тысяча кадров — сотня килобайт стека.
 */
#ifndef FL_REGION_DEPTH
#define FL_REGION_DEPTH (size_t)1024
#endif

/*
 * ── Обмер: сколько займёт копия ────────────────────────────────────────────
 *
 * Считает ровно то, что выделит перекладка, — теми же размерами и тем же
 * округлением. Считает С БЮДЖЕТОМ и бросает счёт, как только бюджет перебран.
 *
 * Бюджет — не мелочь ради скорости, а то, чем ограничены три из четырёх
 * известных изъянов приёма «копия наружу»:
 *
 *   • копия разворачивает разделяемый подграф в дерево (один и тот же
 * подсписок, положенный в результат десять раз, станет десятью копиями), и в
 * худшем случае это ЭКСПОНЕНТА. С бюджетом обход такого значения обрывается на
 *     первых же байтах сверх бюджета — и область отказывается от отката, вместо
 *     того чтобы взорваться;
 *   • копия стоит O(размера результата), и у функции, которая возвращает много,
 *     а мусорит мало, это чистый убыток. Бюджет запрещает такой случай по
 *     построению;
 *   • накопление растущего результата на каждом витке даёт квадрат. Как только
 *     результат перерастает четверть мусора, копии прекращаются сами.
 *
 * Отсюда и величина бюджета: наросшее, делённое на FL_REGION_GAIN. Тогда работа
 * области — и обмер, и обе перекладки — ограничена долей той работы, которую
 * область уже проделала на выделении. Это и есть обещание: цена приёма не
 * может превысить постоянного множителя от объёма, которым он распоряжается.
 */
static bool fl_region_take(size_t *total, size_t budget, size_t need) {
  size_t rounded = 0;
  /* Сперва сырой размер, потом округление: так округлять нечему переполниться —
     бюджет заведомо меньше половины адресного пространства. */
  if (need > budget) {
    return false;
  }
  rounded = fl_round_up(need);
  if (rounded > budget || *total > budget - rounded) {
    return false;
  }
  *total += rounded;
  return true;
}

/*
 * ── Что откат ЗАБЕРЁТ, а что оставит на месте ──────────────────────────────
 *
 * Откат возвращает арене всё, что выдано ПОСЛЕ отметки, и не трогает ничего
 * ниже неё. Значит подграф, целиком лежащий ниже отметки, переживёт откат сам —
 * и копировать его незачем: ни обмеру считать его байты, ни перекладке их
 * возить. Тот же довод уже записан у имён полей («ни одно имя не рождается во
 * время расчёта»), только там он верен по построению, а здесь его надо спросить
 * у арены.
 *
 * Спрашивается он ОБОЛОЧКОЙ: наименьший и наибольший адрес памяти, выданной
 * после отметки. Оболочка, а не точный список кусков, потому что куски — это
 * отдельные покупки у malloc, в адресах они не подряд, и «внутри оболочки» ещё
 * не значит «выше отметки». Ошибка в эту сторону безобидна: узел просто
 * скопируется, как копировался всегда. Обратной ошибки быть не может — ни один
 * адрес выше отметки вне оболочки не лежит, потому что оболочка построена по
 * всем таким кускам разом.
 *
 * Цена — два сравнения на узел вместо нуля, и обход цепочки кусков от отметки
 * до текущего ОДИН раз на закрытие. Второе почти ничего не стоит: порог
 * FL_REGION_MIN проходит меньше четырёх процентов закрытий (замер 23 августа:
 * `check examples/wal/write-ahead-log.flang` — 5 415 из 613 703,
 * `check flang/self/tags.flang` — 744 273 из 19 924 228).
 */
typedef struct fl_live {
  const char *lo;
  const char *hi;
} fl_live;

static bool fl_live_in(fl_live zone, const void *p) {
  const char *q = (const char *)p;
  return q >= zone.lo && q < zone.hi;
}

static fl_live fl_region_live(const fl_arena *arena, fl_mark mark) {
  fl_live zone;
  fl_chunk *chunk = NULL;
  zone.lo = NULL;
  zone.hi = NULL;
  if (arena == NULL) {
    return zone;
  }
  for (chunk = mark.chunk == NULL ? arena->chunks : mark.chunk; chunk != NULL;
       chunk = chunk->next) {
    const char *base = fl_chunk_data(chunk);
    const char *lo = base + (chunk == mark.chunk ? mark.used : (size_t)0);
    const char *hi = base + chunk->used;
    if (lo < hi) {
      if (zone.lo == NULL || lo < zone.lo) {
        zone.lo = lo;
      }
      if (zone.hi == NULL || hi > zone.hi) {
        zone.hi = hi;
      }
    }
    if (chunk == arena->current) {
      break;
    }
  }
  return zone;
}

/*
 * ── Чего отсекать НЕЛЬЗЯ: списки ───────────────────────────────────────────
 *
 * Записи, варианты и строки заполняет ровно одно место — выдача, — и больше их
 * не правит ничто; значит у узла, лежащего ниже отметки, ниже отметки лежит и
 * всё, на что он указывает: оно выдано РАНЬШЕ него.
 *
 * У списка это неверно. Быстрый путь `fl_b_dobavit` пишет
 * `grow->items[grow->filled] = item` в уже выданный массив: массив может лежать
 * ниже отметки, а положенное в него значение — выше. Признак «массив с запасом»
 * отличить не помогает: `fl_list_slice` его роняет, и тот же массив приезжает
 * уже без признака. Проверено прогоном на прошлой попытке: отсечение списков
 * ответило «FLANG_UNKNOWN_NAME: запись не содержит поле «вид»» кодом 1.
 */

/*
 * ── Отказная памятка: обмер, который можно НЕ делать ───────────────────────
 *
 * Обмер кончается отказом в 98,7 % случаев (замер на `flang check
 * flang/self/tags.flang`), и стоит он треть всего расчёта, тогда как
 * перекладка, ради которой обмер и делается, — полпроцента. Мерят в шестьдесят
 * пять раз больше, чем перекладывают.
 *
 * Причина не в длине одного обхода, а в их ЧИСЛЕ и во вложенности. Области
 * вложены как вызовы: внутренняя закрывается, её результат становится частью
 * результата внешней, тот — частью результата следующей. И каждая мерит заново
 * ВЕСЬ свой результат, то есть один и тот же подграф обходится столько раз,
 * какова глубина рекурсии. Отсюда и сверхлинейность.
 *
 * Памятка обрывает этот повтор одним доказанным фактом. Обмер МОНОТОНЕН по
 * бюджету: `fl_region_take` отказывает тем охотнее, чем бюджет меньше, а
 * порядок обхода от бюджета не зависит вовсе. Значит из «значение v не
 * уложилось в бюджет B» следует «v не уложится ни в какой бюджет ≤ B» — то есть
 * отказ даёт НИЖНЮЮ ОЦЕНКУ: копии v нужно БОЛЬШЕ B байт.
 *
 * Эту оценку и запоминает арена — ровно одну, про последний отказавший
 * результат. Когда обход внешней области доходит до того же узла, у него в
 * запасе остаётся `budget - *total` байт; если запас не больше запомненного B,
 * узел заведомо не влезет, и обход обрывается сразу, не спускаясь внутрь.
 *
 * Чего памятка НЕ делает: она не отбирает ни одного отката, который состоялся
 * бы без неё. Обрыв происходит только там, где полный обход всё равно кончился
 * бы отказом, — это следствие монотонности, а не догадка. Поэтому память
 * остаётся прежней, а ведомости — прежними до знака.
 *
 * Узнаётся значение по тройке (метка, адрес, число элементов). Адреса живут в
 * арене, и после отката тот же адрес достаётся другому значению, — поэтому
 * `fl_arena_rollback` памятку снимает. Даже проспи он её, беды бы не случилось:
 * ошибочное срабатывание означает лишний ОТКАЗ области, а отказать область
 * вправе в любой момент, и снаружи отказ не виден ничем, кроме памяти.
 */
struct fl_deny {
  const void *id;
  size_t count;
  size_t need; /* доказано: копии этого узла нужно БОЛЬШЕ стольких байт */
  int tag;
};

/*
 * Памяток столько, какова обычная глубина вложенности областей на одном пути:
 * каждая записывает свою, и вытеснять друг друга им незачем. Таблица заводится
 * ЛЕНИВО и только у той арены, где обмер хоть раз отказал: арен в прогоне
 * бывает по две на процесс, а процессов — миллион, и восемь килобайт с рождения
 * стоили бы больше всей выгоды (см. `fl_arena_init_small`).
 */
#define FL_DENY_SLOTS (size_t)256

static void fl_region_forget(fl_arena *arena) {
  if (arena != NULL && arena->deny != NULL) {
    memset(arena->deny, 0, FL_DENY_SLOTS * sizeof(struct fl_deny));
  }
}

static struct fl_deny *fl_region_slot(struct fl_deny *table, const void *id) {
  /* Адреса в арене выровнены по FL_ALIGNMENT, поэтому младшие биты пусты. */
  return table +
         (((size_t)(const char *)id / FL_ALIGNMENT) & (FL_DENY_SLOTS - 1));
}

static bool fl_region_denied(const fl_arena *arena, int tag, const void *id,
                             size_t count, size_t budget, size_t total) {
  const struct fl_deny *slot = NULL;
  if (arena == NULL || arena->deny == NULL) {
    return false;
  }
  slot = fl_region_slot(arena->deny, id);
  return slot->id == id && slot->tag == tag && slot->count == count &&
         budget - total <= slot->need;
}

/*
 * Запомнить отказ. `need` — сколько байт узлу заведомо мало: обход начался,
 * когда в запасе было ровно столько, и не уложился. Оценка только РАСТЁТ:
 * тот же узел, отказавший при большем запасе, знает о себе больше.
 */
static void fl_region_note(fl_arena *arena, int tag, const void *id,
                           size_t count, size_t need) {
  struct fl_deny *slot = NULL;
  if (arena == NULL || id == NULL) {
    return;
  }
  if (arena->deny == NULL) {
    arena->deny =
        (struct fl_deny *)calloc(FL_DENY_SLOTS, sizeof(struct fl_deny));
    if (arena->deny == NULL) {
      return; /* без памятки обмер просто работает как раньше */
    }
  }
  slot = fl_region_slot(arena->deny, id);
  if (slot->id == id && slot->tag == tag && slot->count == count) {
    if (slot->need < need) {
      slot->need = need;
    }
    return;
  }
  slot->id = id;
  slot->tag = tag;
  slot->count = count;
  slot->need = need;
}
static bool fl_region_fields_size(fl_arena *arena, fl_live zone,
                                  const fl_field *fields, size_t count,
                                  size_t budget, size_t depth, size_t *total);

static bool fl_region_node_size(fl_arena *arena, fl_live zone, fl_value value,
                                size_t budget, size_t depth, size_t *total,
                                const fl_field **last);

static bool fl_region_size(fl_arena *arena, fl_live zone, fl_value value,
                           size_t budget, size_t depth, size_t *total) {
  const size_t first = *total;
  const fl_field *last = NULL;
  const fl_value head = value;
  bool moved = false;
  for (;;) {
    last = NULL;
    if (!fl_region_node_size(arena, zone, value, budget, depth, total, &last)) {
      if (moved && head.tag == FL_VARIANT) {
        fl_region_note(arena, (int)FL_VARIANT, head.as.variant,
                       head.as.variant->count, budget - first);
      }
      if (moved && head.tag == FL_RECORD) {
        fl_region_note(arena, (int)FL_RECORD, head.as.record,
                       head.as.record->count, budget - first);
      }
      return false;
    }
    if (last == NULL) {
      return true;
    }
    value = last->value;
    moved = true;
  }
}

static bool fl_region_node_size(fl_arena *arena, fl_live zone, fl_value value,
                                size_t budget, size_t depth, size_t *total,
                                const fl_field **last) {
  if (depth > FL_REGION_DEPTH) {
    return false;
  }
  switch (value.tag) {
  case FL_NOTHING:
  case FL_NUMBER:
  case FL_FLAG:
    return true;
  case FL_STRING:
    /* Ноль на конце копия ставит всегда, хотя исходник мог быть срезом. */
    if (value.as.string.bytes == (size_t)-1) {
      return false;
    }
    if (value.as.string.utf8 != NULL &&
        !fl_live_in(zone, value.as.string.utf8)) {
      return true; /* откат этих октетов не тронет */
    }
    return fl_region_take(total, budget, value.as.string.bytes + 1);
  case FL_LIST: {
    size_t index = 0;
    const void *id = (const void *)value.as.list.items;
    const size_t entry = *total;
    if (value.as.list.count == 0) {
      return true;
    }
    if (fl_region_denied(arena, (int)FL_LIST, id, value.as.list.count, budget,
                         entry)) {
      return false;
    }
    if (value.as.list.count > ((size_t)-1) / sizeof(fl_value) ||
        !fl_region_take(total, budget,
                        value.as.list.count * sizeof(fl_value))) {
      fl_region_note(arena, (int)FL_LIST, id, value.as.list.count,
                     budget - entry);
      return false;
    }
    for (index = 0; index < value.as.list.count; index += 1) {
      if (!fl_region_size(arena, zone, value.as.list.items[index], budget,
                          depth + 1, total)) {
        fl_region_note(arena, (int)FL_LIST, id, value.as.list.count,
                       budget - entry);
        return false;
      }
    }
    return true;
  }
  case FL_RECORD: {
    const void *id = (const void *)value.as.record;
    const size_t entry = *total;
    if (id == NULL) {
      return false;
    }
    if (!fl_live_in(zone, id)) {
      return true; /* откат эту запись не тронет */
    }
    if (fl_region_denied(arena, (int)FL_RECORD, id, value.as.record->count,
                         budget, entry)) {
      return false;
    }
    if (!fl_region_take(total, budget, sizeof(fl_record)) ||
        !fl_region_fields_size(arena, zone, value.as.record->fields,
                               value.as.record->count, budget, depth, total)) {
      fl_region_note(arena, (int)FL_RECORD, id, value.as.record->count,
                     budget - entry);
      return false;
    }
    *last = value.as.record->count == 0
                ? NULL
                : &value.as.record->fields[value.as.record->count - 1];
    return true;
  }
  case FL_VARIANT: {
    const void *id = (const void *)value.as.variant;
    const size_t entry = *total;
    if (id == NULL) {
      return false;
    }
    if (!fl_live_in(zone, id)) {
      return true; /* откат этот вариант не тронет */
    }
    if (fl_region_denied(arena, (int)FL_VARIANT, id, value.as.variant->count,
                         budget, entry)) {
      return false;
    }
    if (!fl_region_take(total, budget, sizeof(fl_variant)) ||
        !fl_region_fields_size(arena, zone, value.as.variant->fields,
                               value.as.variant->count, budget, depth, total)) {
      fl_region_note(arena, (int)FL_VARIANT, id, value.as.variant->count,
                     budget - entry);
      return false;
    }
    *last = value.as.variant->count == 0
                ? NULL
                : &value.as.variant->fields[value.as.variant->count - 1];
    return true;
  }
  default:
    return false;
  }
}

static bool fl_region_fields_size(fl_arena *arena, fl_live zone,
                                  const fl_field *fields, size_t count,
                                  size_t budget, size_t depth, size_t *total) {
  size_t index = 0;
  if (count == 0) {
    return true;
  }
  if (fields == NULL || count > ((size_t)-1) / sizeof(fl_field)) {
    return false;
  }
  if (!fl_region_take(total, budget, count * sizeof(fl_field))) {
    return false;
  }
  for (index = 0; index + 1 < count; index += 1) {
    if (!fl_region_size(arena, zone, fields[index].value, budget, depth + 1,
                        total)) {
      return false;
    }
  }
  return true;
}

/*
 * ── Перекладка: копия значения в плоский буфер ─────────────────────────────
 *
 * Выдача — бамп указателя внутри буфера, и размер буфера посчитан обмером
 * заранее ровно по тем же правилам. Значит переполниться буфер не может; если
 * всё-таки переполнился, обмер разошёлся с копией, и область отказывается от
 * отката вместо того, чтобы писать мимо.
 *
 * Имена полей и имя варианта НЕ копируются, и это не экономия, а свойство
 * дерева: имя приходит из модели (`.rodata`) либо из разобранного запроса,
 * который построен ДО вызова, то есть ниже любой отметки. Ни одно имя не
 * рождается во время расчёта — единственный, кто их выделяет, это разбор
 * запроса в прогонщике. Тот же довод записан в `fl_conc_clone`.
 *
 * ── `zone`: что копировать, а что взять ссылкой ────────────────────────────
 * Ровно та же граница, по которой считал обмер, — иначе буфер разошёлся бы с
 * посчитанным размером. Узел ВНЕ зоны копируется не глубже самого значения:
 * оно уже лежит там, где переживёт откат.
 *
 * Зона разная у двух перекладок одного закрытия, и это не небрежность:
 *   • вниз, в буфер: зона — память, выданная после отметки (её откат заберёт);
 *   • обратно, в арену: зона — сам буфер (всё, что не в нём, уже пережило
 *     откат и лежит на месте).
 * Множество копируемых узлов у обеих одно и то же, потому вторая и умещается
 * в тот же посчитанный размер.
 */
typedef struct fl_pack {
  char *base;
  size_t size;
  size_t used;
  fl_live zone;
  int carry;
} fl_pack;

static void *fl_pack_alloc(fl_pack *pack, size_t size) {
  const size_t wanted = fl_round_up(size == 0 ? 1 : size);
  char *block = NULL;
  if (wanted > pack->size - pack->used) {
    return NULL;
  }
  block = pack->base + pack->used;
  pack->used += wanted;
  return block;
}

static bool fl_pack_fields(fl_pack *pack, const fl_field *fields, size_t count,
                           size_t depth, const fl_field **out);

static bool fl_pack_node(fl_pack *pack, fl_value value, size_t depth,
                         fl_value *out, fl_value **next);

static bool fl_pack_value(fl_pack *pack, fl_value value, size_t depth,
                          fl_value *out) {
  fl_value *next = NULL;
  for (;;) {
    next = NULL;
    if (!fl_pack_node(pack, value, depth, out, &next)) {
      return false;
    }
    if (next == NULL) {
      return true;
    }
    value = *next;
    out = next;
  }
}

static bool fl_pack_node(fl_pack *pack, fl_value value, size_t depth,
                         fl_value *out, fl_value **next) {
  if (depth > FL_REGION_DEPTH) {
    return false;
  }
  switch (value.tag) {
  case FL_NOTHING:
  case FL_NUMBER:
  case FL_FLAG:
    *out = value;
    return true;
  case FL_STRING: {
    char *text = NULL;
    if (value.as.string.utf8 == NULL && value.as.string.bytes != 0) {
      return false;
    }
    if (value.as.string.utf8 != NULL &&
        !fl_live_in(pack->zone, value.as.string.utf8)) {
      *out = value;
      return true;
    }
    text = (char *)fl_pack_alloc(pack, value.as.string.bytes + 1);
    if (text == NULL) {
      return false;
    }
    if (value.as.string.bytes > 0) {
      memcpy(text, value.as.string.utf8, value.as.string.bytes);
    }
    text[value.as.string.bytes] = '\0';
    if (pack->carry != 0) {
      fl_memo_carry_note(pack->carry, FL_STRING, value.as.string.utf8, text);
    }
    *out = fl_text_borrow(text, value.as.string.bytes, value.as.string.points);
    return true;
  }
  case FL_LIST: {
    fl_value *items = NULL;
    size_t index = 0;
    if (value.as.list.count == 0) {
      *out = fl_list(NULL, 0);
      return true;
    }
    items =
        (fl_value *)fl_pack_alloc(pack, value.as.list.count * sizeof(fl_value));
    if (items == NULL) {
      return false;
    }
    if (pack->carry != 0) {
      fl_memo_carry_note(pack->carry, FL_LIST, value.as.list.items, items);
    }
    for (index = 0; index < value.as.list.count; index += 1) {
      if (!fl_pack_value(pack, value.as.list.items[index], depth + 1,
                         &items[index])) {
        return false;
      }
    }
    /* Хвостовой запас копии не передаётся: `fl_grow` считает ячейки от базы
       своего массива, а копия — другое выделение. Наблюдаемо это не меняет
       ничего (flang_runtime.h: «Поле не наблюдаемо»). */
    *out = fl_list(items, value.as.list.count);
    return true;
  }
  case FL_RECORD: {
    fl_record *record = NULL;
    if (!fl_live_in(pack->zone, (const void *)value.as.record)) {
      *out = value;
      return true;
    }
    record = (fl_record *)fl_pack_alloc(pack, sizeof(fl_record));
    if (record == NULL) {
      return false;
    }
    record->count = value.as.record->count;
    record->fields = NULL;
    if (pack->carry != 0) {
      fl_memo_carry_note(pack->carry, FL_RECORD, value.as.record, record);
    }
    if (!fl_pack_fields(pack, value.as.record->fields, value.as.record->count,
                        depth, &record->fields)) {
      return false;
    }
    out->tag = FL_RECORD;
    out->as.record = record;
    *next = record->count == 0
                ? NULL
                : (fl_value *)&record->fields[record->count - 1].value;
    return true;
  }
  case FL_VARIANT: {
    fl_variant *variant = NULL;
    if (!fl_live_in(pack->zone, (const void *)value.as.variant)) {
      *out = value;
      return true;
    }
    variant = (fl_variant *)fl_pack_alloc(pack, sizeof(fl_variant));
    if (variant == NULL) {
      return false;
    }
    variant->name = value.as.variant->name;
    variant->count = value.as.variant->count;
    variant->fields = NULL;
    if (pack->carry != 0) {
      fl_memo_carry_note(pack->carry, FL_VARIANT, value.as.variant, variant);
    }
    if (!fl_pack_fields(pack, value.as.variant->fields, value.as.variant->count,
                        depth, &variant->fields)) {
      return false;
    }
    out->tag = FL_VARIANT;
    out->as.variant = variant;
    *next = variant->count == 0
                ? NULL
                : (fl_value *)&variant->fields[variant->count - 1].value;
    return true;
  }
  default:
    return false;
  }
}

static bool fl_pack_fields(fl_pack *pack, const fl_field *fields, size_t count,
                           size_t depth, const fl_field **out) {
  fl_field *copy = NULL;
  size_t index = 0;
  if (count == 0) {
    *out = NULL;
    return true;
  }
  copy = (fl_field *)fl_pack_alloc(pack, count * sizeof(fl_field));
  if (copy == NULL) {
    return false;
  }
  for (index = 0; index < count; index += 1) {
    copy[index].name = fields[index].name;
    copy[index].value = fields[index].value;
    if (index + 1 < count && !fl_pack_value(pack, fields[index].value,
                                            depth + 1, &copy[index].value)) {
      return false;
    }
  }
  *out = copy;
  return true;
}

/*
 * Откат к отметке. Куски выше отметки ОТДАЮТСЯ СИСТЕМЕ — все, кроме первых
 * FL_ARENA_KEEP: их откат оставляет себе под ближайшую выдачу.
 *
 * ── Здесь стоял НЕЗАМЕРЕННЫЙ довод, и замер его отменил ────────────────────
 * До 24 августа 2026 откат не отдавал НИЧЕГО: куски помечались пустыми, ровно
 * как в `fl_arena_reset`, и ближайшая выдача брала их снова. Довод стоял прямо
 * здесь и звучал так: арена, которую откатывают, остаётся горячей в кэше, а
 * растущая покупает новое и гуляет по всей памяти, — то есть удержание кусков
 * не только бережёт память, но и УСКОРЯЕТ расчёт.
 *
 * Довод верен по знаку и ничтожен по величине. Следствие же его дорого:
 * `fl_arena_release` зовётся дважды и обе — в самом конце работы
 * (`flang_cli.c`), поэтому пик прогона равен НЕ рабочему набору, а всему, что
 * арена купила за жизнь. Отсюда «растёт по гигабайту в минуту и никогда не
 * падает» у долгого счёта.
 *
 * ── Замер 24 августа 2026 ──────────────────────────────────────────────────
 * `flang check flang/self/types.flang --proof`, четыре колонки ОДНИМ двоичным
 * (perf на машине закрыт; режим включался переменной среды, чтобы сравнивать
 * одну сборку с собою), подряд, при загрузке машины 14,7–15,2:
 *
 *   что делает откат          время      пик (maxRSS)   покупок у malloc
 *   держит весь хвост        1:34,92     6 236 536 КБ         94 022
 *   отдаёт весь хвост        1:36,06     3 952 772 КБ      1 303 680
 *   отдаёт, оставив 1        1:35,50     3 950 176 КБ      1 104 760
 *   отдаёт, оставив 4        1:34,99     3 974 552 КБ        657 256
 *
 * То есть ПАМЯТЬ −36,3 %, ВРЕМЯ +0,07 % — при разбросе повторов 0,45 %, то есть
 * времени не потеряно вовсе. Ответ ведомости побайтово тот же (1 635 строк,
 * одна сумма md5 на обе колонки).
 *
 * Почему оставлять всё-таки надо, и почему именно четыре: сразу после отката
 * `fl_region_close` кладёт копию результата обратно в арену. Отдав весь хвост,
 * она идёт за ним к malloc — отсюда 1,3 млн покупок вместо 94 тысяч и те
 * самые +1,2 % времени. Четыре куска эту покупку перекрывают, покупок остаётся
 * вдвое меньше, а пик не меняется: удержанное ограничено
 * FL_ARENA_KEEP кусками на арену, а не всей историей.
 *
 * ── И то же самое двумя двоичными, без счётчиков ───────────────────────────
 * Счётчики стоят около процента времени сами по себе, поэтому итог снят ещё раз
 * ДВУМЯ обычными сборками — стволом и этой правкой, — подряд, при загрузке
 * 15,8:
 *
 *   прогон                                     ствол            эта правка
 *   check flang/self/types.flang --proof     1:33,91           1:33,37
 *                                        6 235 232 КБ      3 965 748 КБ  (−36,4
 * %) check flang/self/parser.flang --proof    1:42,92           1:43,76 3 022
 * 784 КБ      1 172 216 КБ  (−61,2 %) check flang/stdlib/strings.flang 0:03,77
 * 0:04,03 211 152 КБ         89 064 КБ  (−57,8 %)
 *
 * Вывод у всех трёх побайтово тот же и код возврата тот же. Времени правка не
 * стоит: на самом тяжёлом прогоне она даже быстрее ствола на 0,6 %, на мелком
 * дороже на 0,26 с. Разброс повторов по времени 0,45 %, по пику 4,5 %.
 *
 * Чего замер НЕ показывает: перепечатку семени им не мерили — она в этот час
 * шла у соседа, а второй такой машина не выдержала бы. Мерили `check` на
 * исходниках самого компилятора; устройство арены у обеих команд одно, но доля
 * отката в пике у перепечатки не измерена: по замеру 21 августа память печати
 * лежит в глубокой НЕхвостовой рекурсии, где область отказывается от отката
 * ЗАКОННО, — а где отката нет, там и отдавать нечего.
 *
 * ── Долю печати В ПИКЕ ИЗМЕРИЛИ: её нет (25 августа 2026) ──────────────────
 * Задача 0032 просила связать этот откат с записью: печать компилятора копит
 * двадцать один мегабайт вывода в памяти и пишет его одним куском в конце,
 * значит-де «пик памяти включает весь накопленный вывод». Прогон отвечает: НЕ
 * ВКЛЮЧАЕТ. `flang emit flang/self/parser.flang --target c` — 5,87 МБ печати,
 * четверть компилятора, — разложен по шагам замером изнутри бинарника (VmHWM и
 * VmRSS из /proc/self/status на границах шагов):
 *
 *   шаг            время      VmHWM после шага   VmRSS после шага
 *   проверка      159,38 с        2 702 МиБ           976 МиБ
 *   печать         68,25 с        2 702 МиБ         1 379 МиБ
 *   запись файлов   0,00 с
 *
 * Пик НЕ СДВИНУЛСЯ ни на мегабайт: его ставит проверка, и ставит ДО того, как
 * печать началась. Запись по ходу этого пика не снимет ничем — снимать нечего.
 * Двадцать один мегабайт вывода против 250 ГБ пика перепечатки — восемь
 * тысячных процента; беда была названа по догадке, а не по замеру.
 *
 * Что печать всё-таки стоит — ВРЕМЯ: 68,25 с из 228,4 с, то есть 30 % прогона
 * на крупном файле, и весь этот срок каталог вывода ПУСТ (проверено опросом раз
 * в две секунды: первые байты появляются в последнюю секунду). Вот это в задаче
 * правда, и цена снятого прогона — эти 30 %, а не память.
 *
 * ── И то, ради чего врезка стоит именно здесь ──────────────────────────────
 * Арена в СЕМЕНИ на 516 строк старше этого файла: напечатанный `bootstrap/` не
 * знает ни отдачи хвоста системе, ни отказа копировать подграфы ниже отметки.
 * Перепечатка идёт СЕМЕНЕМ — то есть без всего, что здесь написано. Два
 * двоичных, собранных из одного `compiler_flang.c` и разных рантаймов, пущены
 * ПОДРЯД при одной загрузке на одном и том же `emit parser.flang`:
 *
 *   семя как есть                       6:28,84      пик 27,2 ГиБ
 *   оно же с рантаймом из этого файла   3:52,77      пик  2,64 ГиБ
 *
 * ВРЕМЯ −40 %, ПИК −90,3 % (в 10,3 раза). Напечатанное совпало байт в байт:
 * `diff -r` чист на обеих программах (`builtins.flang` и `parser.flang`), md5
 * одна на обе колонки. За сутки перепечатка умерла трижды, и один раз —
 * `FLANG_MEMORY`; эти десять раз по пику ей доступны СЕЙЧАС, пересборкой
 * `bootstrap/flang` с рантаймом отсюда, и перепечатки они не требуют.
 *
 * ── Почему хвост можно отдавать целиком ────────────────────────────────────
 * За текущим куском вся цепочка ПУСТА, и это не случай: `fl_arena_alloc`
 * продвигает `current` только на кусок с `used == 0`, а новый вставляет сразу
 * за ним, — значит «после текущего всё пусто» держится с рождения арены. Куски
 * от отметки до текущего пустеют этим самым откатом. Стало быть после отката
 * пуст весь хвост за `mark.chunk`, и отдать его — то же самое, что занулить,
 * только память при этом уходит системе.
 *
 * ── И почему обход до конца цепочки больше не дорог ────────────────────────
 * Здесь стояло правило «обход обрывается на текущем куске, а не идёт до конца
 * цепочки», и стояло оно по делу: за текущим лежали куски ВСЕХ прежних откатов,
 * то есть вся история арены, и зануление их стоило 16 % времени на 665 тысячах
 * откатов (`docs/zettel/subgraphs-below-the-rollback-mark-need-no-copy.md`).
 * Отдача снимает саму причину: после каждого отката за отметкой остаётся не
 * больше FL_ARENA_KEEP кусков, поэтому хвост — это то, что выдано ПОСЛЕ
 * отметки, а не всё, что арена купила за жизнь. Истории в цепочке больше нет, и
 * обрывать обход не на чем.
 */
static void fl_arena_rollback(fl_arena *arena, fl_mark mark) {
  const size_t header = fl_round_up(sizeof(fl_chunk));
  fl_chunk *chunk = NULL;
  fl_chunk *keep_head = NULL;
  fl_chunk *keep_tail = NULL;
  size_t kept = 0;
  fl_memo_unpin(arena, mark.chunk, mark.used);
  if (mark.chunk == NULL) {
    /* На отметке арена была пуста: пусто всё, что после неё. */
    chunk = arena->chunks;
  } else {
    mark.chunk->used = mark.used;
    chunk = mark.chunk->next;
  }
  while (chunk != NULL) {
    fl_chunk *next = chunk->next;
    if (kept < (size_t)FL_ARENA_KEEP) {
      chunk->used = 0;
      chunk->next = NULL;
      if (keep_tail == NULL) {
        keep_head = chunk;
      } else {
        keep_tail->next = chunk;
      }
      keep_tail = chunk;
      kept += 1;
    } else {
      /* `reserved` — это купленное у malloc, и отданное из него вычитается:
         иначе арена считала бы своим то, чего у неё уже нет. */
      arena->reserved -= header + chunk->capacity;
      fl_memory_sell(header + chunk->capacity);
      free(chunk);
    }
    chunk = next;
  }
  if (mark.chunk == NULL) {
    arena->chunks = keep_head;
    arena->current = keep_head;
  } else {
    mark.chunk->next = keep_head;
    arena->current = mark.chunk;
  }
  arena->handed = mark.handed;
  /* Память выше отметки сейчас достанется кому-то другому, и запомненные адреса
     могли бы совпасть с чужими значениями. Памятка снимается вместе с памятью.
   */
  fl_region_forget(arena);
}

/** Буфер под перекладку: живёт между вызовами, отдаётся в `fl_arena_release`.
 */
static bool fl_region_staging(fl_arena *arena, size_t need) {
  char *buffer = NULL;
  if (arena->staging_size >= need) {
    return true;
  }
  buffer = (char *)malloc(need);
  if (buffer == NULL) {
    return false;
  }
  free(arena->staging);
  arena->staging = buffer;
  arena->staging_size = need;
  return true;
}

/* Одна и та же отметка может встретиться снова после отката или у вложенной
   свёртки, открытой до первой выдачи. Порог не переходит между ними. */
static void fl_region_clear_retry(fl_arena *arena, fl_mark mark) {
  if (mark.chunk == NULL) {
    arena->recycle_next = 0;
  } else if (mark.chunk->recycle_mark == mark.handed) {
    mark.chunk->recycle_next = 0;
  }
}

fl_mark fl_region_open(fl_ctx *ctx) {
  fl_mark mark;
  fl_arena *arena = ctx == NULL ? NULL : ctx->arena;
  mark.chunk = NULL;
  mark.used = 0;
  mark.handed = 0;
  mark.guard_chunk = NULL;
  mark.guard_used = 0;
  if (arena == NULL) {
    return mark;
  }
  mark.chunk = arena->current;
  mark.used = arena->current == NULL ? 0 : arena->current->used;
  mark.handed = arena->handed;
  mark.guard_chunk = arena->guard_chunk;
  mark.guard_used = arena->guard_used;
  arena->guard_chunk = mark.chunk;
  arena->guard_used = mark.used;
  fl_region_clear_retry(arena, mark);
  return mark;
}

/*
 * ── Закрытие области ───────────────────────────────────────────────────────
 *
 * Порядок такой и другим быть не может:
 *
 *   1. вернуть границу объемлющей области — ВСЕГДА, каким бы ни был исход;
 *   2. на отказе не трогать ничего: текст диагностики лежит в арене выше
 *      отметки, и откат стёр бы сообщение об ошибке;
 *   3. обмерить результат с бюджетом в четверть наросшего;
 *   4. переложить результат в буфер вне арены;
 *   5. откатить арену;
 *   6. переложить результат из буфера обратно, одним блоком.
 *
 * Шаги 3–6 могут не состояться — и тогда область просто НЕ ДЕЛАЕТ НИЧЕГО.
 * Это главное её свойство: она вправе отказаться в любой момент до шага 5, и
 * отказ не виден снаружи ничем, кроме памяти. Отказывается она, когда:
 *
 *   • область наросла меньше куска арены (платить не за что);
 *   • результат больше четверти наросшего (см. FL_REGION_GAIN);
 *   • результат не влез в бюджет — разделяемый подграф, большой ответ,
 *     накопление (см. обмер выше);
 *   • значение глубже FL_REGION_DEPTH;
 *   • не дали буфера;
 *   • обмер разошёлся с перекладкой (такого быть не должно, но проверка
 *     дешевле доверия).
 *
 * Единственное место, где область всё-таки может отказать вычислению, — шаг 6:
 * после отката память под копию уже нужна, и не дать её может только настоящее
 * исчерпание. Тогда честный FLANG_MEMORY, а не тишина.
 */
fl_status fl_region_close(fl_ctx *ctx, fl_mark mark, fl_status status,
                          fl_value *result, fl_error *error) {
  fl_arena *arena = ctx == NULL ? NULL : ctx->arena;
  size_t grown = 0;
  size_t live = 0;
  fl_pack pack;
  fl_live zone;
  fl_value staged = fl_nothing();
  fl_value moved = fl_nothing();
  char *block = NULL;

  if (arena == NULL) {
    return status;
  }
  arena->guard_chunk = mark.guard_chunk;
  arena->guard_used = mark.guard_used;
  fl_region_clear_retry(arena, mark);
  if (status != FL_OK || result == NULL) {
    return status;
  }

  grown = arena->handed - mark.handed;
  if (grown < (size_t)FL_REGION_MIN) {
    return FL_OK;
  }
  zone = fl_region_live(arena, mark);
  if (!fl_region_size(arena, zone, *result, grown / FL_REGION_GAIN, 0, &live)) {
    return FL_OK;
  }
  if (live == 0) {
    /* Копировать нечего: результат — скаляр, пустой список либо целиком лежит
       ниже отметки. Во всех трёх случаях он переживёт откат как есть. */
    fl_arena_rollback(arena, mark);
    return FL_OK;
  }
  if (!fl_region_staging(arena, live)) {
    return FL_OK;
  }
  pack.base = arena->staging;
  pack.size = live;
  pack.used = 0;
  pack.zone = zone;
  pack.carry = fl_memo_carry_begin(arena) ? 1 : 0;
  if (!fl_pack_value(&pack, *result, 0, &staged)) {
    return FL_OK;
  }

  fl_arena_rollback(arena, mark);

  block = (char *)fl_arena_alloc(arena, live);
  if (block == NULL) {
    return fl_no_memory(error);
  }
  pack.base = block;
  pack.size = live;
  pack.used = 0;
  pack.carry = pack.carry != 0 ? 2 : 0;
  /* Обратно копируется ровно то, что легло в буфер; всё прочее уже пережило
     откат и лежит на месте. */
  pack.zone.lo = arena->staging;
  pack.zone.hi = arena->staging + live;
  if (!fl_pack_value(&pack, staged, 0, &moved)) {
    return fl_no_memory(error);
  }
  if (pack.carry != 0) {
    fl_memo_carry_end(arena);
  }
  *result = moved;
  return FL_OK;
}

/*
 * ── Область на накопитель свёртки ──────────────────────────────────────────
 *
 * Область на ВЫЗОВ не помогает свёртке: свёртка печатается обычным циклом C, и
 * функция, внутри которой она стоит, вправе не быть рекурсивной — тогда области
 * у неё нет вовсе. А накопителей за цикл получается столько же, сколько витков,
 * и каждый из них живёт до конца объемлющего вызова. «Сортировка вставками» из
 * `examples/rosetta/quicksort.flang` — ровно этот случай: на четырёх
 * тысячах элементов живых значений четыре тысячи, а мёртвых почти восемь
 * миллионов, то есть 99,95 % пика.
 *
 * Довод законности здесь ПРЯМЕЕ, чем у области на вызов, и виден прямо в
 * напечатанном C:
 *
 *   fl_value akk = <начальное>;              ← ниже отметки
 *   const fl_mark m = fl_region_open(ctx);
 *   for (...) {
 *     const fl_value el = list.as.list.items[i];   ← ниже отметки: элемент
 *     ... akk = <тело>; ...                          входного списка
 *     FL_TRY(fl_region_recycle(ctx, m, &akk, error));
 *   }
 *
 * После присваивания прежний накопитель не читает НИКТО: имя `akk` —
 * единственное, что на него указывало, и оно уже переприсвоено; значения flang
 * неизменяемы, замыканий нет, ссылок наружу нет. А входной список и его
 * элементы построил вызывающий, и лежат они НИЖЕ отметки, то есть откат их не
 * трогает. Поэтому «переиспользовать на месте разрешено там, где доказано, что
 * старое значение больше не читается» выполняется здесь не догадкой, а видом
 * цикла.
 *
 * Почему нужна отдельная функция, а не голый `fl_region_close`: тот ВСЕГДА
 * возвращает границу объемлющей области (шаг 1 над ним), и со второго витка
 * цикл шёл бы без сторожа. Тогда `fl_arena_extend` продлил бы на месте блок,
 * лежащий ниже отметки, — а его вот-вот откатят.
 *
 * Отметка после отката остаётся действительной: откат восстанавливает ровно
 * `mark.chunk`/`mark.used`. Если область отказалась (см. список над
 * `fl_region_close`), отметка тем более действительна — арена не двигалась
 * ниже неё. Поэтому взводить сторож можно в обоих исходах одинаково.
 *
 * Границу объемлющей области возвращает НЕ эта функция, а `fl_region_close`,
 * который печатается один раз после цикла. На раннем возврате по ошибке из тела
 * цикла граница остаётся взведённой на отметке свёртки — это строго
 * консервативно (`fl_arena_extend` откажет там, где мог бы согласиться) и
 * снимается ближайшим `fl_region_close` объемлющего вызова либо
 * `fl_arena_reset`.
 */
/*
 * Бюджет витка строже, чем бюджет вызова, и это ЗАМЕРЕНО. Свёрткой в дереве
 * записаны две разные вещи, и им нужны разные пороги:
 *
 *   • накопление — `свёртка ... как акк и эл → добавить эл к акк`. Здесь
 *     «добавить» пишет в хвостовой запас на месте (см. `fl_b_dobavit`), мусора
 *     почти нет, и наросшее лишь вдвое больше живого. Откат тут — чистый
 *     убыток: он копирует накопитель И теряет запас, так что следующее
 *     «добавить» идёт на копию;
 *   • перестройка — `свёртка ... как акк и эл → «Вставить по порядку» от эл и
 *     акк`. Здесь каждый виток строит новый накопитель целиком, прежний
 *     мгновенно мёртв, и наросшее к витку k — это все прежние накопители, то
 *     есть примерно k²/2 при живых k.
 *
 * При бюджете вызова (четверть наросшего) первый случай проходит впритык и
 * платит: «Сортировка вставками» на 4 000 элементах стала 262 с вместо 151.
 * При бюджете витка (одна шестнадцатая) накопление отказывается по построению,
 * а перестройка проходит с k ≈ 32 — и обе меряются одним числом, а не
 * догадкой о том, что написал автор.
 */
#ifndef FL_REGION_LOOP_GAIN
#define FL_REGION_LOOP_GAIN (size_t)16
#endif

fl_status fl_region_recycle(fl_ctx *ctx, fl_mark mark, fl_value *result,
                            fl_error *error) {
  fl_arena *arena = ctx == NULL ? NULL : ctx->arena;
  size_t *next = NULL;
  size_t grown = 0;
  size_t live = 0;
  fl_status status = FL_OK;

  if (arena == NULL || result == NULL) {
    return FL_OK;
  }
  grown = arena->handed - mark.handed;
  if (grown < (size_t)FL_REGION_MIN) {
    return FL_OK;
  }
  /* Начальный кусок жив до закрытия области. Вложенный цикл в другом куске
     не собьёт её порог. Две отметки в одном куске могут вытеснить друг друга,
     тогда обмер просто состоится раньше. До первой выдачи порог у арены. */
  next = &arena->recycle_next;
  if (mark.chunk != NULL) {
    next = &mark.chunk->recycle_next;
    if (mark.chunk->recycle_mark != mark.handed) {
      mark.chunk->recycle_mark = mark.handed;
      *next = 0;
    }
  }
  if (grown < *next) {
    /* В прошлый раз обмер отказал, и наросшее с тех пор не удвоилось. Пробовать
       снова незачем: ответ будет тот же, а стоить он будет уже дороже. */
    return FL_OK;
  }
  if (!fl_region_size(arena, fl_region_live(arena, mark), *result,
                      grown / FL_REGION_LOOP_GAIN, 0, &live)) {
    /* Накопление: живого столько же, сколько наросло. Откат не окупится. */
    *next = grown > ((size_t)-1) / 2 ? (size_t)-1 : grown * 2;
    return FL_OK;
  }
  status = fl_region_close(ctx, mark, FL_OK, result, error);
  if (status != FL_OK) {
    return status;
  }
  arena->guard_chunk = mark.chunk;
  arena->guard_used = mark.used;
  return FL_OK;
}

/* ═════════════════════════════ UTF-8 ═════════════════════════════ */

/*
 * Строки flang меряются кодовыми точками (SPEC, раздел 5), поэтому весь UTF-8
 * здесь — свой, без единой сторонней библиотеки. Ведущий байт кодовой точки
 * узнаётся тем же способом, что и везде: у продолжения старшие биты 10.
 *
 * ГДЕ НАЧИНАЕТСЯ ЗНАК — один ответ на все формы, и до 22 августа 2026 его не
 * было. Первый октет строки начинает знак ВСЕГДА, даже если он октет
 * продолжения: иначе строка из одних продолжений оказывалась «длиной 0» и
 * «пустой», оставаясь при этом непустой по содержимому. Прогон на этой ветке:
 * у строки из октетов BC D0 `длина` давала 1, а `разложить … на символы` — два
 * куска, и второй кусок писался ЗА КОНЕЦ выделенного массива, потому что
 * массив мерился длиной. Одна мера — значит и счёт, и нарезка, и поиск ходят по
 * одному и тому же множеству начал.
 */
static bool fl_utf8_starts(const char *utf8, size_t index) {
  return index == 0 || ((unsigned char)utf8[index] & 0xC0u) != 0x80u;
}

/* Правило начала знака выписано ОДИН раз и зовётся отовсюду, включая эти два
   цикла. Развернуть его здесь руками (вынести нулевой октет из цикла) — значит
   завести вторую копию правила ради 1,8 % времени: замер `flang check` на
   90-килобайтном flang/stdlib/strings.flang, лучшее из семи, — 2,29 с с общим
   правилом против 2,25 с с развёрнутым при 2,14 с до правки. Вторая копия
   правила — это ровно тот способ, каким меры разошлись в прошлый раз. */
static size_t fl_utf8_points(const char *utf8, size_t bytes) {
  size_t points = 0;
  size_t index = 0;
  for (index = 0; index < bytes; index += 1) {
    if (fl_utf8_starts(utf8, index)) {
      points += 1;
    }
  }
  return points;
}

/*
 * ГДЕ СОДЕРЖИМОЕ ПЕРЕСТАЁТ БЫТЬ ТЕКСТОМ. Счёт точек выше не проверяет НИЧЕГО:
 * он делит байты на ведущие и продолжающие и на любом мусоре отвечает числом.
 * Этого хватает строкам самого языка — они собраны из литералов и из чтения
 * текста, — но не хватает хозяину, которому дали двоичный файл: 13 886 504
 * октета он назовёт 11 776 136 знаками и не скажет ни слова. Здесь спрашивается
 * прямо, и живут обе стороны вопроса в ОДНОМ месте, чтобы два хозяина на C
 * (`flang io` и планировщик конкурентности) не разошлись ответами.
 *
 * Возвращает номер (от 1) ПЕРВОГО октета, который не складывается в правильный
 * UTF-8, и 0 — если складывается весь.
 *
 * НУЛЕВОЙ ОКТЕТ ЗДЕСЬ ЗАКОНЕН, и это решение по улике, а не недосмотр. U+0000 —
 * обычная кодовая точка, и в дереве есть исходник, который её содержит:
 * `flang/self/link.flang` разделяет нулём имена в ключе (октет 91 689 из
 * 138 872). Запрет ловил бы ЭТОТ файл и не ловил бы ничего сверх того, что
 * ловится неправильным UTF-8: в заголовке ELF первый неправильный октет — 26-й,
 * а первый нулевой — 8-й, отвергаются оба файла одинаково. Опасен ноль был
 * ровно там, где длину брали `strlen`ом; длину теперь берут у значения.
 */
size_t fl_utf8_not_text_at(const char *utf8, size_t bytes) {
  size_t at = 0;
  while (at < bytes) {
    const unsigned char lead = (unsigned char)utf8[at];
    unsigned long point = 0;
    size_t more = 0;
    size_t step = 0;
    if (lead < 0x80u) {
      at += 1;
      continue;
    }
    if ((lead & 0xE0u) == 0xC0u) {
      more = 1;
      point = (unsigned long)(lead & 0x1Fu);
    } else if ((lead & 0xF0u) == 0xE0u) {
      more = 2;
      point = (unsigned long)(lead & 0x0Fu);
    } else if ((lead & 0xF8u) == 0xF0u) {
      more = 3;
      point = (unsigned long)(lead & 0x07u);
    } else {
      return at + 1;
    }
    if (at + more >= bytes)
      return at + 1;
    for (step = 1; step <= more; step += 1) {
      const unsigned char next = (unsigned char)utf8[at + step];
      if ((next & 0xC0u) != 0x80u)
        return at + 1;
      point = (point << 6) | (unsigned long)(next & 0x3Fu);
    }
    /* Пересокращённая запись, суррогат и всё выше U+10FFFF — тоже не текст:
       иначе у одного знака было бы два написания, и счёт разошёлся бы. */
    if (more == 1 && point < 0x80UL)
      return at + 1;
    if (more == 2 && point < 0x800UL)
      return at + 1;
    if (more == 3 && point < 0x10000UL)
      return at + 1;
    if (point > 0x10FFFFUL)
      return at + 1;
    if (point >= 0xD800UL && point <= 0xDFFFUL)
      return at + 1;
    at += more + 1;
  }
  return 0;
}

/** Байтовое смещение кодовой точки с номером point (от нуля). */
static size_t fl_utf8_offset(const char *utf8, size_t bytes, size_t point) {
  size_t seen = 0;
  size_t index = 0;
  for (index = 0; index < bytes; index += 1) {
    if (fl_utf8_starts(utf8, index)) {
      if (seen == point) {
        return index;
      }
      seen += 1;
    }
  }
  return bytes;
}

/** Стоит ли смещение на границе знака: конец строки границей считается тоже. */
static bool fl_utf8_boundary(const char *utf8, size_t bytes, size_t index) {
  return index >= bytes || fl_utf8_starts(utf8, index);
}

static unsigned long fl_utf8_decode(const char *utf8, size_t bytes,
                                    size_t offset, size_t *width) {
  const unsigned char lead = (unsigned char)utf8[offset];
  unsigned long code = lead;
  size_t length = 1;
  if (lead >= 0xF0u) {
    length = 4;
    code = lead & 0x07u;
  } else if (lead >= 0xE0u) {
    length = 3;
    code = lead & 0x0Fu;
  } else if (lead >= 0xC0u) {
    length = 2;
    code = lead & 0x1Fu;
  }
  if (offset + length > bytes) {
    length = 1;
    code = lead;
  } else if (length > 1) {
    size_t index = 1;
    for (index = 1; index < length; index += 1) {
      code = (code << 6) | ((unsigned char)utf8[offset + index] & 0x3Fu);
    }
  }
  if (width != NULL) {
    *width = length;
  }
  return code;
}

/* Пробел по ECMAScript: WhiteSpace + LineTerminator. Список закрытый, поэтому
   он здесь целиком, а не «всё, что скажет isspace» — isspace зависит от locale
   и не знает про U+00A0 и U+2028. */
static bool fl_js_space(unsigned long code) {
  switch (code) {
  case 0x0009u:
  case 0x000Au:
  case 0x000Bu:
  case 0x000Cu:
  case 0x000Du:
  case 0x0020u:
  case 0x00A0u:
  case 0x1680u:
  case 0x2028u:
  case 0x2029u:
  case 0x202Fu:
  case 0x205Fu:
  case 0x3000u:
  case 0xFEFFu:
    return true;
  default:
    return code >= 0x2000u && code <= 0x200Au;
  }
}

/* ═════════════════════════════ значения ═════════════════════════════ */

fl_value fl_nothing(void) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_NOTHING;
  value.as.number = 0.0;
  return value;
}

fl_value fl_number(double number) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_NUMBER;
  value.as.number = number;
  return value;
}

fl_value fl_flag(bool flag) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_FLAG;
  value.as.flag = flag;
  return value;
}

fl_value fl_text_borrow(const char *utf8, size_t bytes, size_t points) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_STRING;
  value.as.string.utf8 = utf8;
  value.as.string.bytes = bytes;
  value.as.string.points = points;
  return value;
}

/** Строка-константа рантайма («да», «нет», «ничто»): длины считаются на месте.
 */
static fl_value fl_text_static(const char *utf8) {
  const size_t bytes = strlen(utf8);
  return fl_text_borrow(utf8, bytes, fl_utf8_points(utf8, bytes));
}

fl_status fl_text(fl_ctx *ctx, const char *utf8, size_t bytes, fl_value *out,
                  fl_error *error) {
  char *copy = NULL;
  if (ctx == NULL || out == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  copy = (char *)fl_arena_alloc(ctx->arena, bytes + 1);
  if (copy == NULL) {
    return fl_no_memory(error);
  }
  if (bytes > 0) {
    memcpy(copy, utf8, bytes);
  }
  copy[bytes] = '\0';
  *out = fl_text_borrow(copy, bytes, fl_utf8_points(copy, bytes));
  return FL_OK;
}

/*
 * Запас массива — с двух концов. Запись одна на массив и общая для всех
 * значений списка, которые на этот массив смотрят: «добавить» занимает ячейку
 * за концом, «приписать» — перед началом, а два водораздела не дают двум разным
 * спискам занять одну и ту же ячейку. Целиком правило — над `fl_b_dobavit`.
 */
struct fl_grow {
  const fl_arena *owner;
  fl_value *items; /* база массива; значение с запасом смотрит внутрь неё */
  size_t head;     /* первая занятая кем-то ячейка; только убывает */
  size_t filled;   /* ячеек занято до этой, не включая; только растёт */
  size_t capacity; /* ячеек в массиве всего */
};

fl_value fl_list(const fl_value *items, size_t count) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_LIST;
  value.as.list.items = items;
  value.as.list.count = count;
  value.as.list.grow = NULL; /* запас заводит только «добавить» */
  return value;
}

/** То же, но с запасом: единственный, кто им пользуется, — «добавить». */
static fl_value fl_list_grown(const fl_value *items, size_t count,
                              fl_grow *grow) {
  fl_value value = fl_list(items, count);
  value.as.list.grow = grow;
  return value;
}

fl_status fl_list_alloc(fl_ctx *ctx, size_t count, fl_value **items,
                        fl_error *error) {
  if (ctx == NULL || items == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  if (count == 0) {
    *items = NULL;
    return FL_OK;
  }
  if (count > ((size_t)-1) / sizeof(fl_value)) {
    return fl_no_memory(error);
  }
  *items = (fl_value *)fl_arena_alloc(ctx->arena, count * sizeof(fl_value));
  if (*items == NULL) {
    return fl_no_memory(error);
  }
  return FL_OK;
}

/*
 * Хвост списка — срез, а не копия. В JS «хвост» копирует, потому что массив
 * нельзя разделить с суффиксом; здесь значения неизменяемы и живут в арене,
 * поэтому срез наблюдаемо неотличим от копии, а рекурсия «голова и хвост» по
 * длинному списку из квадратичной становится линейной.
 *
 * Запас срезу не передаётся (`fl_list` ставит NULL), и это обязательно: запись
 * запаса считает ячейки от базы массива, а срез начинается не с неё.
 */
fl_value fl_list_slice(fl_value list, size_t from) {
  if (list.tag != FL_LIST || from >= list.as.list.count) {
    return fl_list(NULL, 0);
  }
  return fl_list(list.as.list.items + from, list.as.list.count - from);
}

/*
 * Цепочка — список ЛИБО строка: образцы «пусто» и «голова и хвост» разбирают
 * обе. Причина одна на все восемь целей: у строки ровно два случая, пустая и
 * «первый символ и остаток», третьего нет. До этих четырёх функций посимвольный
 * проход обязан был начинаться с «разложить … на символы», и это меняло
 * сигнатуру функции.
 *
 * Голова строки — строка из ОДНОЙ кодовой точки, а не байт: `fl_utf8_offset`
 * считает точки, как «длина», «символ» и «символы». Байтовая нарезка
 * разваливала бы эмодзи пополам, и разбор строки разошёлся бы с её длиной.
 *
 * Обе — срезы без копирования, как `fl_list_slice`: значения неизменяемы,
 * память общая, и рекурсия по строке остаётся линейной.
 */
bool fl_chain_empty(fl_value value) {
  if (value.tag == FL_STRING) {
    return value.as.string.points == 0;
  }
  return value.tag == FL_LIST && value.as.list.count == 0;
}

bool fl_chain_cons(fl_value value) {
  if (value.tag == FL_STRING) {
    return value.as.string.points > 0;
  }
  return value.tag == FL_LIST && value.as.list.count > 0;
}

fl_value fl_chain_head(fl_value value) {
  if (value.tag == FL_STRING) {
    size_t stop =
        fl_utf8_offset(value.as.string.utf8, value.as.string.bytes, 1);
    return fl_text_borrow(value.as.string.utf8, stop, 1);
  }
  return value.as.list.items[0];
}

fl_value fl_chain_tail(fl_value value) {
  if (value.tag == FL_STRING) {
    size_t start =
        fl_utf8_offset(value.as.string.utf8, value.as.string.bytes, 1);
    return fl_text_borrow(value.as.string.utf8 + start,
                          value.as.string.bytes - start,
                          value.as.string.points - 1);
  }
  return fl_list_slice(value, 1);
}

static fl_status fl_fields_new(fl_ctx *ctx, const char *const *names,
                               const fl_value *values, size_t count,
                               const fl_field **out, fl_error *error) {
  fl_field *fields = NULL;
  size_t index = 0;
  if (count == 0) {
    *out = NULL;
    return FL_OK;
  }
  if (count > ((size_t)-1) / sizeof(fl_field)) {
    return fl_no_memory(error);
  }
  fields = (fl_field *)fl_arena_alloc(ctx->arena, count * sizeof(fl_field));
  if (fields == NULL) {
    return fl_no_memory(error);
  }
  for (index = 0; index < count; index += 1) {
    fields[index].name = names[index];
    fields[index].value = values[index];
  }
  *out = fields;
  return FL_OK;
}

fl_status fl_record_new(fl_ctx *ctx, const char *const *names,
                        const fl_value *values, size_t count, fl_value *out,
                        fl_error *error) {
  fl_record *record = NULL;
  if (ctx == NULL || out == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  record = (fl_record *)fl_arena_alloc(ctx->arena, sizeof(fl_record));
  if (record == NULL) {
    return fl_no_memory(error);
  }
  record->count = count;
  record->fields = NULL;
  FL_TRY(fl_fields_new(ctx, names, values, count, &record->fields, error));
  out->tag = FL_RECORD;
  out->as.record = record;
  return FL_OK;
}

fl_status fl_variant_new(fl_ctx *ctx, const char *name,
                         const char *const *names, const fl_value *values,
                         size_t count, fl_value *out, fl_error *error) {
  fl_variant *variant = NULL;
  if (ctx == NULL || out == NULL) {
    return FL_INVALID_ARGUMENT;
  }
  variant = (fl_variant *)fl_arena_alloc(ctx->arena, sizeof(fl_variant));
  if (variant == NULL) {
    return fl_no_memory(error);
  }
  variant->name = name;
  variant->count = count;
  variant->fields = NULL;
  FL_TRY(fl_fields_new(ctx, names, values, count, &variant->fields, error));
  out->tag = FL_VARIANT;
  out->as.variant = variant;
  return FL_OK;
}

bool fl_is_list(fl_value value) { return value.tag == FL_LIST; }

bool fl_is_record(fl_value value) { return value.tag == FL_RECORD; }

bool fl_is_variant(fl_value value) { return value.tag == FL_VARIANT; }

bool fl_is_scalar(fl_value value) {
  return value.tag == FL_NOTHING || value.tag == FL_NUMBER ||
         value.tag == FL_FLAG || value.tag == FL_STRING || value.tag == FL_WORD;
}

bool fl_variant_is(fl_value value, const char *name) {
  return value.tag == FL_VARIANT && fl_name_same(value.as.variant->name, name);
}

/* ═════════════════════════ число → текст ═════════════════════════ */

/*
 * Правила ECMAScript Number::toString. Меньше всего хотелось писать это
 * руками, но выбора нет: «к строке» от числа и половина текстов диагностик
 * содержат число, а printf("%g") печатает «1e+21» как «1e+21» и «100000» как
 * «100000», зато 0.1 — как «0.1» лишь по счастливой случайности выбранной
 * точности. Совпадение с интерпретатором обязано быть посимвольным.
 *
 * Шаг первый — кратчайшая запись, читающаяся обратно тем же double: пробуем
 * точности от 1 до 17 и берём первую, которую strtod возвращает без потерь.
 * Шаг второй — расстановка точки и экспоненты ровно по таблице стандарта.
 */
/*
 * Проб точности — от одной до семнадцати, и каждая стоит snprintf плюс strtod.
 * Это самая дорогая работа среди встроенных форм на один вызов, и счётчику она
 * до сих пор ничего не стоила. `probes` считает сделанные пробы; NULL — не
 * считать (диагностикам счёт не нужен, они не в счёте витков программы).
 */
static size_t fl_number_text_cost(double value, char *buffer, size_t *probes) {
  char probe[64];
  char digits[32];
  size_t offset = 0;
  size_t count = 0;
  const char *cursor = NULL;
  int precision = 1;
  int exponent = 0;
  int n = 0;
  int k = 0;

  if (isnan(value)) {
    memcpy(buffer, "NaN", 4);
    return 3;
  }
  if (value == 0.0) {
    /* String(-0) === "0": знак нуля не печатается (но Object.is его различает).
     */
    buffer[0] = '0';
    buffer[1] = '\0';
    return 1;
  }
  if (value < 0.0) {
    buffer[offset] = '-';
    offset += 1;
    value = -value;
  }
  if (isinf(value)) {
    memcpy(buffer + offset, "Infinity", 9);
    return offset + 8;
  }

  for (precision = 1; precision < 17; precision += 1) {
    snprintf(probe, sizeof probe, "%.*e", precision - 1, value);
    if (probes != NULL) {
      *probes += 1;
    }
    if (strtod(probe, NULL) == value) {
      break;
    }
  }
  snprintf(probe, sizeof probe, "%.*e", precision - 1, value);

  for (cursor = probe; *cursor != '\0' && *cursor != 'e'; cursor += 1) {
    if (*cursor >= '0' && *cursor <= '9') {
      digits[count] = *cursor;
      count += 1;
    }
  }
  digits[count] = '\0';
  exponent = (*cursor == 'e') ? atoi(cursor + 1) : 0;

  k = (int)count;
  n = exponent + 1;

  if (k <= n && n <= 21) {
    memcpy(buffer + offset, digits, count);
    offset += count;
    while (n > k) {
      buffer[offset] = '0';
      offset += 1;
      n -= 1;
    }
  } else if (n > 0 && n <= 21) {
    memcpy(buffer + offset, digits, (size_t)n);
    offset += (size_t)n;
    buffer[offset] = '.';
    offset += 1;
    memcpy(buffer + offset, digits + n, count - (size_t)n);
    offset += count - (size_t)n;
  } else if (n > -6 && n <= 0) {
    buffer[offset] = '0';
    buffer[offset + 1] = '.';
    offset += 2;
    while (n < 0) {
      buffer[offset] = '0';
      offset += 1;
      n += 1;
    }
    memcpy(buffer + offset, digits, count);
    offset += count;
  } else {
    buffer[offset] = digits[0];
    offset += 1;
    if (k > 1) {
      buffer[offset] = '.';
      offset += 1;
      memcpy(buffer + offset, digits + 1, count - 1);
      offset += count - 1;
    }
    buffer[offset] = 'e';
    offset += 1;
    buffer[offset] = (n - 1) < 0 ? '-' : '+';
    offset += 1;
    offset += (size_t)snprintf(buffer + offset, FL_NUMBER_TEXT_MAX - offset,
                               "%d", n - 1 < 0 ? -(n - 1) : n - 1);
  }
  buffer[offset] = '\0';
  return offset;
}

size_t fl_number_text(double value, char *buffer) {
  return fl_number_text_cost(value, buffer, NULL);
}

/* ═════════════════════════ буфер для текстов ═════════════════════════ */

typedef struct fl_buffer {
  char *data;
  size_t length;
  size_t capacity;
} fl_buffer;

static bool fl_buffer_reserve(fl_ctx *ctx, fl_buffer *buffer, size_t extra) {
  size_t capacity = buffer->capacity == 0 ? 64 : buffer->capacity;
  char *data = NULL;
  if (buffer->length + extra + 1 <= buffer->capacity) {
    return true;
  }
  while (capacity < buffer->length + extra + 1) {
    capacity *= 2;
  }
  /* Арена не умеет освобождать, поэтому рост — это копирование в новый блок.
     Строки диагностик короткие, а значит и копий одна-две. */
  data = (char *)fl_arena_alloc(ctx->arena, capacity);
  if (data == NULL) {
    return false;
  }
  if (buffer->length > 0) {
    memcpy(data, buffer->data, buffer->length);
  }
  buffer->data = data;
  buffer->capacity = capacity;
  return true;
}

static bool fl_buffer_add(fl_ctx *ctx, fl_buffer *buffer, const char *text,
                          size_t bytes) {
  if (!fl_buffer_reserve(ctx, buffer, bytes)) {
    return false;
  }
  if (bytes > 0) {
    memcpy(buffer->data + buffer->length, text, bytes);
  }
  buffer->length += bytes;
  buffer->data[buffer->length] = '\0';
  return true;
}

static bool fl_buffer_text(fl_ctx *ctx, fl_buffer *buffer, const char *text) {
  return fl_buffer_add(ctx, buffer, text, strlen(text));
}

/* ═════════════════════════ описание значений ═════════════════════════ */

static uint64_t fl_word_mask(unsigned width) {
  return width >= 64u ? UINT64_MAX : ((UINT64_C(1) << width) - 1u);
}

static uint64_t fl_word_sign_bit(unsigned width) {
  return UINT64_C(1) << (width - 1u);
}

fl_value fl_word(unsigned width, bool sign, uint64_t bits) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_WORD;
  value.as.word.bits = bits & fl_word_mask(width);
  value.as.word.width = (unsigned char)width;
  value.as.word.sign = sign;
  return value;
}

/* Слово без ширины — «точное целое со знаком»; его код — ниже, у fl_nat. */
static bool fl_signed_is(fl_value value) {
  return value.tag == FL_WORD && value.as.word.width == 0u;
}

static fl_status fl_signed_into_word(fl_ctx *ctx, unsigned width, bool sign,
                                     fl_value value, fl_value *out,
                                     fl_error *error);
static fl_status fl_signed_arith(fl_ctx *ctx, const char *op, fl_value left,
                                 fl_value right, fl_value *out,
                                 fl_error *error);
static fl_status fl_signed_ordered(fl_ctx *ctx, fl_value left, fl_value right,
                                   int *order, fl_error *error);
static bool fl_signed_equal(fl_value left, fl_value right);
static bool fl_signed_exact(fl_value value, double *out);
static fl_status fl_signed_to_number(fl_ctx *ctx, fl_value value, fl_value *out,
                                     fl_error *error);
static fl_status fl_signed_to_text(fl_ctx *ctx, fl_value value, fl_value *out,
                                   fl_error *error);
static const char *fl_signed_text(fl_ctx *ctx, fl_value value);

static const char *fl_word_name(unsigned width, bool sign) {
  switch (width) {
  case 0u:
    return FL_SIGNED_NAME;
  case 8u:
    return sign ? "i8" : "u8";
  case 16u:
    return sign ? "i16" : "u16";
  case 32u:
    return sign ? "i32" : "u32";
  default:
    return sign ? "i64" : "u64";
  }
}

static bool fl_word_negative(fl_value value) {
  return value.as.word.sign &&
         (value.as.word.bits & fl_word_sign_bit(value.as.word.width)) != 0u;
}

static uint64_t fl_word_magnitude(fl_value value) {
  if (fl_word_negative(value)) {
    return ((~value.as.word.bits) & fl_word_mask(value.as.word.width)) + 1u;
  }
  return value.as.word.bits;
}

static void fl_word_text(fl_value value, char *buffer, size_t size) {
  if (fl_word_negative(value)) {
    snprintf(buffer, size, "-%" PRIu64, fl_word_magnitude(value));
    return;
  }
  snprintf(buffer, size, "%" PRIu64, value.as.word.bits);
}

static bool fl_word_exact(fl_value value) {
  return fl_word_magnitude(value) <= UINT64_C(9007199254740991);
}

static double fl_word_number(fl_value value) {
  const double magnitude = (double)fl_word_magnitude(value);
  return fl_word_negative(value) ? -magnitude : magnitude;
}

static bool fl_word_fits(uint64_t magnitude, bool negative, unsigned width,
                         bool sign) {
  if (!sign) {
    return negative ? magnitude == 0u : magnitude <= fl_word_mask(width);
  }
  if (negative) {
    return magnitude <= fl_word_sign_bit(width);
  }
  return magnitude < fl_word_sign_bit(width);
}

static uint64_t fl_word_from_magnitude(uint64_t magnitude, bool negative,
                                       unsigned width) {
  return negative ? ((~magnitude) + 1u) & fl_word_mask(width)
                  : magnitude & fl_word_mask(width);
}

static fl_status fl_word_from_number(fl_ctx *ctx, unsigned width, bool sign,
                                     double number, fl_value *out,
                                     fl_error *error) {
  char text[FL_NUMBER_TEXT_MAX];
  const bool negative = number < 0.0;
  const double magnitude = negative ? -number : number;
  fl_number_text(number, text);
  if (number != floor(number) || isinf(number)) {
    return fl_fail(ctx, error, FL_CODE_OVERFLOW,
                   "%s не целое и в %s не переводится", text,
                   fl_word_name(width, sign));
  }
  if (magnitude >= 18446744073709551616.0 ||
      !fl_word_fits((uint64_t)magnitude, negative, width, sign)) {
    return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%s не помещается в %s", text,
                   fl_word_name(width, sign));
  }
  *out = fl_word(width, sign,
                 fl_word_from_magnitude((uint64_t)magnitude, negative, width));
  return FL_OK;
}

static fl_status fl_word_from_digits(fl_ctx *ctx, const char *form,
                                     unsigned width, bool sign, fl_value value,
                                     fl_value *out, fl_error *error) {
  const char *digits = value.as.string.utf8;
  size_t bytes = value.as.string.bytes;
  size_t index = 0;
  bool negative = false;
  bool spilled = false;
  uint64_t magnitude = 0u;
  if (bytes > 0u && digits[0] == '-') {
    negative = true;
    index = 1u;
  }
  if (index == bytes) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: строка %s — не десятичное целое", form,
                   fl_describe(ctx, value));
  }
  for (; index < bytes; index += 1u) {
    const unsigned digit =
        (unsigned)(unsigned char)digits[index] - (unsigned)'0';
    if (digit > 9u) {
      return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                     "«%s»: строка %s — не десятичное целое", form,
                     fl_describe(ctx, value));
    }
    if (magnitude > (UINT64_MAX - digit) / 10u) {
      spilled = true;
    }
    magnitude = magnitude * 10u + digit;
  }
  if (spilled || !fl_word_fits(magnitude, negative, width, sign)) {
    return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%.*s не помещается в %s",
                   (int)bytes, digits, fl_word_name(width, sign));
  }
  *out =
      fl_word(width, sign, fl_word_from_magnitude(magnitude, negative, width));
  return FL_OK;
}

static fl_status fl_word_convert(fl_ctx *ctx, const char *form, unsigned width,
                                 bool sign, fl_value value, fl_value *out,
                                 fl_error *error) {
  char text[32];
  if (value.tag == FL_NUMBER) {
    return fl_word_from_number(ctx, width, sign, value.as.number, out, error);
  }
  if (value.tag == FL_STRING) {
    return fl_word_from_digits(ctx, form, width, sign, value, out, error);
  }
  if (value.tag != FL_WORD) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: переводится число или слово, получено %s", form,
                   fl_type_name(ctx, value));
  }
  if (fl_signed_is(value)) {
    return fl_signed_into_word(ctx, width, sign, value, out, error);
  }
  if (!fl_word_fits(fl_word_magnitude(value), fl_word_negative(value), width,
                    sign)) {
    fl_word_text(value, text, sizeof text);
    return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%s не помещается в %s", text,
                   fl_word_name(width, sign));
  }
  *out = fl_word(width, sign,
                 fl_word_from_magnitude(fl_word_magnitude(value),
                                        fl_word_negative(value), width));
  return FL_OK;
}

static fl_status fl_word_pair(fl_ctx *ctx, fl_value *left, fl_value *right,
                              fl_error *error) {
  const fl_value pattern = left->tag == FL_WORD ? *left : *right;
  fl_value *other = left->tag == FL_WORD ? right : left;
  const unsigned width = pattern.as.word.width;
  const bool sign = pattern.as.word.sign;
  if (other->tag == FL_NUMBER) {
    return fl_word_from_number(ctx, width, sign, other->as.number, other,
                               error);
  }
  if (other->tag != FL_WORD) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s и %s не смешиваются",
                   fl_word_name(width, sign), fl_type_name(ctx, *other));
  }
  if (other->as.word.width != width || other->as.word.sign != sign) {
    return fl_fail(ctx, error, FL_CODE_TYPE, "%s и %s не смешиваются",
                   fl_word_name(width, sign),
                   fl_word_name(other->as.word.width, other->as.word.sign));
  }
  return FL_OK;
}

static void fl_word_wide(uint64_t left, uint64_t right, uint64_t *high,
                         uint64_t *low) {
  const uint64_t a0 = left & UINT64_C(0xffffffff);
  const uint64_t a1 = left >> 32;
  const uint64_t b0 = right & UINT64_C(0xffffffff);
  const uint64_t b1 = right >> 32;
  const uint64_t p00 = a0 * b0;
  const uint64_t p01 = a0 * b1;
  const uint64_t p10 = a1 * b0;
  const uint64_t p11 = a1 * b1;
  const uint64_t middle =
      (p00 >> 32) + (p01 & UINT64_C(0xffffffff)) + (p10 & UINT64_C(0xffffffff));
  *low = (middle << 32) | (p00 & UINT64_C(0xffffffff));
  *high = p11 + (p01 >> 32) + (p10 >> 32) + (middle >> 32);
}

static fl_status fl_word_overflow(fl_ctx *ctx, const char *op, fl_value left,
                                  fl_value right, fl_error *error) {
  char left_text[32];
  char right_text[32];
  fl_word_text(left, left_text, sizeof left_text);
  fl_word_text(right, right_text, sizeof right_text);
  return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%s «%s» %s не помещается в %s",
                 left_text, op, right_text,
                 fl_word_name(left.as.word.width, left.as.word.sign));
}

static fl_status fl_word_result(fl_ctx *ctx, const char *op, fl_value left,
                                fl_value right, uint64_t magnitude,
                                bool negative, bool spilled, fl_value *out,
                                fl_error *error) {
  const unsigned width = left.as.word.width;
  const bool sign = left.as.word.sign;
  if (spilled || !fl_word_fits(magnitude, negative, width, sign)) {
    return fl_word_overflow(ctx, op, left, right, error);
  }
  *out =
      fl_word(width, sign, fl_word_from_magnitude(magnitude, negative, width));
  return FL_OK;
}

static fl_status fl_word_sum(fl_ctx *ctx, const char *op, fl_value left,
                             fl_value right, bool subtract, fl_value *out,
                             fl_error *error) {
  const uint64_t a = fl_word_magnitude(left);
  const uint64_t b = fl_word_magnitude(right);
  const bool a_negative = fl_word_negative(left);
  const bool b_negative =
      fl_word_negative(right) != subtract && fl_word_magnitude(right) != 0u;
  if (a_negative == b_negative) {
    const uint64_t sum = a + b;
    return fl_word_result(ctx, op, left, right, sum, a_negative, sum < a, out,
                          error);
  }
  if (a >= b) {
    return fl_word_result(ctx, op, left, right, a - b, a_negative, false, out,
                          error);
  }
  return fl_word_result(ctx, op, left, right, b - a, b_negative, false, out,
                        error);
}

static fl_status fl_word_product(fl_ctx *ctx, const char *op, fl_value left,
                                 fl_value right, fl_value *out,
                                 fl_error *error) {
  uint64_t high = 0u;
  uint64_t low = 0u;
  fl_word_wide(fl_word_magnitude(left), fl_word_magnitude(right), &high, &low);
  return fl_word_result(ctx, op, left, right, low,
                        fl_word_negative(left) != fl_word_negative(right),
                        high != 0u, out, error);
}

static fl_status fl_word_divide(fl_ctx *ctx, const char *op, fl_value left,
                                fl_value right, bool remainder, fl_value *out,
                                fl_error *error) {
  const uint64_t a = fl_word_magnitude(left);
  const uint64_t b = fl_word_magnitude(right);
  char text[32];
  if (b == 0u) {
    fl_word_text(left, text, sizeof text);
    return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%s «%s» 0: деление на ноль",
                   text, op);
  }
  if (remainder) {
    return fl_word_result(ctx, op, left, right, a % b, fl_word_negative(left),
                          false, out, error);
  }
  return fl_word_result(ctx, op, left, right, a / b,
                        fl_word_negative(left) != fl_word_negative(right),
                        false, out, error);
}

static int fl_word_order(fl_value left, fl_value right) {
  const bool a_negative = fl_word_negative(left);
  const bool b_negative = fl_word_negative(right);
  const uint64_t a = fl_word_magnitude(left);
  const uint64_t b = fl_word_magnitude(right);
  if (a_negative != b_negative) {
    return a_negative ? -1 : 1;
  }
  if (a == b) {
    return 0;
  }
  if (a_negative) {
    return a > b ? -1 : 1;
  }
  return a < b ? -1 : 1;
}

static bool fl_word_any(fl_value left, fl_value right) {
  return left.tag == FL_WORD || right.tag == FL_WORD;
}

static fl_status fl_word_arith(fl_ctx *ctx, const char *op, fl_value left,
                               fl_value right, fl_value *out, fl_error *error) {
  uint64_t high = 0u;
  uint64_t low = 0u;
  unsigned width = 0u;
  /* Образец — левая сторона, если она слово (как в fl_word_pair). */
  if (fl_signed_is(left.tag == FL_WORD ? left : right)) {
    return fl_signed_arith(ctx, op, left, right, out, error);
  }
  FL_TRY(fl_word_pair(ctx, &left, &right, error));
  width = left.as.word.width;
  if (strcmp(op, "add") == 0) {
    return fl_word_sum(ctx, op, left, right, false, out, error);
  }
  if (strcmp(op, "sub") == 0) {
    return fl_word_sum(ctx, op, left, right, true, out, error);
  }
  if (strcmp(op, "mul") == 0) {
    return fl_word_product(ctx, op, left, right, out, error);
  }
  if (strcmp(op, "div") == 0) {
    return fl_word_divide(ctx, op, left, right, false, out, error);
  }
  if (strcmp(op, "mod") == 0) {
    return fl_word_divide(ctx, op, left, right, true, out, error);
  }
  if (strcmp(op, "addWrap") == 0) {
    *out = fl_word(width, left.as.word.sign,
                   left.as.word.bits + right.as.word.bits);
    return FL_OK;
  }
  if (strcmp(op, "subWrap") == 0) {
    *out = fl_word(width, left.as.word.sign,
                   left.as.word.bits - right.as.word.bits);
    return FL_OK;
  }
  if (strcmp(op, "mulWrap") == 0) {
    fl_word_wide(left.as.word.bits, right.as.word.bits, &high, &low);
    *out = fl_word(width, left.as.word.sign, low);
    return FL_OK;
  }
  if (strcmp(op, "bitAnd") == 0) {
    *out = fl_word(width, left.as.word.sign,
                   left.as.word.bits & right.as.word.bits);
    return FL_OK;
  }
  if (strcmp(op, "bitOr") == 0) {
    *out = fl_word(width, left.as.word.sign,
                   left.as.word.bits | right.as.word.bits);
    return FL_OK;
  }
  if (strcmp(op, "bitXor") == 0) {
    *out = fl_word(width, left.as.word.sign,
                   left.as.word.bits ^ right.as.word.bits);
    return FL_OK;
  }
  return fl_fail(ctx, error, FL_CODE_TYPE, "над %s «%s» не определено",
                 fl_word_name(width, left.as.word.sign), op);
}

static fl_status fl_word_ordered(fl_ctx *ctx, fl_value left, fl_value right,
                                 int *order, fl_error *error) {
  if (fl_signed_is(left.tag == FL_WORD ? left : right)) {
    return fl_signed_ordered(ctx, left, right, order, error);
  }
  FL_TRY(fl_word_pair(ctx, &left, &right, error));
  *order = fl_word_order(left, right);
  return FL_OK;
}

static fl_status fl_word_shift(fl_ctx *ctx, const char *op, fl_value left,
                               fl_value right, fl_value *out, fl_error *error) {
  double count = -1.0;
  unsigned width = 0u;
  uint64_t bits = 0u;
  uint64_t step = 0u;
  bool rotate = strcmp(op, "rotateLeft") == 0 || strcmp(op, "rotateRight") == 0;
  if (left.tag != FL_WORD) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: сдвиг на %s не меньше ширины %s", op,
                   fl_describe(ctx, right), fl_type_name(ctx, left));
  }
  if (fl_signed_is(left)) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "над " FL_SIGNED_NAME " «%s» не определено", op);
  }
  width = left.as.word.width;
  bits = left.as.word.bits;
  if (right.tag == FL_NUMBER) {
    count = right.as.number;
  } else if (fl_signed_is(right)) {
    if (!fl_signed_exact(right, &count)) {
      count = right.as.word.sign ? -1.0 : 9007199254740991.0;
    }
  } else if (right.tag == FL_WORD) {
    count = fl_word_exact(right) ? fl_word_number(right) : 9007199254740991.0;
  }
  if (count < 0.0 || count != floor(count) || isinf(count)) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: величина сдвига — целое не меньше нуля, получено %s",
                   op, fl_describe(ctx, right));
  }
  if (!rotate && count >= (double)width) {
    char text[FL_NUMBER_TEXT_MAX];
    fl_number_text(count, text);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: сдвиг на %s не меньше ширины %s", op, text,
                   fl_word_name(width, left.as.word.sign));
  }
  step = (uint64_t)fmod(count, (double)width);
  if (strcmp(op, "shiftLeft") == 0) {
    *out = fl_word(width, left.as.word.sign, bits << step);
    return FL_OK;
  }
  if (strcmp(op, "shiftRight") == 0) {
    if (fl_word_negative(left)) {
      *out = fl_word(width, true, ~(((~bits) & fl_word_mask(width)) >> step));
      return FL_OK;
    }
    *out = fl_word(width, left.as.word.sign, bits >> step);
    return FL_OK;
  }
  if (strcmp(op, "rotateRight") == 0) {
    step = (width - step) % width;
  }
  *out =
      fl_word(width, left.as.word.sign,
              step == 0u ? bits : ((bits << step) | (bits >> (width - step))));
  return FL_OK;
}

static bool fl_word_equal(fl_value left, fl_value right) {
  if (fl_signed_is(left) || fl_signed_is(right)) {
    return fl_signed_equal(left, right);
  }
  if (left.tag == FL_WORD && right.tag == FL_WORD) {
    return left.as.word.width == right.as.word.width &&
           left.as.word.sign == right.as.word.sign &&
           left.as.word.bits == right.as.word.bits;
  }
  if (left.tag == FL_NUMBER) {
    return fl_word_exact(right) && fl_word_number(right) == left.as.number;
  }
  if (right.tag == FL_NUMBER) {
    return fl_word_exact(left) && fl_word_number(left) == right.as.number;
  }
  return false;
}

fl_status fl_add_wrap(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                      fl_error *error) {
  return fl_word_arith(ctx, "addWrap", left, right, out, error);
}

fl_status fl_sub_wrap(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                      fl_error *error) {
  return fl_word_arith(ctx, "subWrap", left, right, out, error);
}

fl_status fl_mul_wrap(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                      fl_error *error) {
  return fl_word_arith(ctx, "mulWrap", left, right, out, error);
}

fl_status fl_mul_wide(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                      fl_error *error) {
  static const char *const names[2] = {"старшая", "младшая"};
  fl_value halves[2];
  uint64_t high = 0u;
  uint64_t low = 0u;
  unsigned width = 0u;
  if (fl_signed_is(left.tag == FL_WORD ? left : right)) {
    return fl_signed_arith(ctx, "mulWide", left, right, out, error);
  }
  FL_TRY(fl_word_pair(ctx, &left, &right, error));
  width = left.as.word.width;
  fl_word_wide(left.as.word.bits, right.as.word.bits, &high, &low);
  if (width < 64u) {
    high = low >> width;
  }
  halves[0] = fl_word(width, left.as.word.sign, high);
  halves[1] = fl_word(width, left.as.word.sign, low);
  return fl_record_new(ctx, names, halves, 2u, out, error);
}

fl_status fl_bit_and(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                     fl_error *error) {
  return fl_word_arith(ctx, "bitAnd", left, right, out, error);
}

fl_status fl_bit_or(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                    fl_error *error) {
  return fl_word_arith(ctx, "bitOr", left, right, out, error);
}

fl_status fl_bit_xor(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                     fl_error *error) {
  return fl_word_arith(ctx, "bitXor", left, right, out, error);
}

fl_status fl_shift_left(fl_ctx *ctx, fl_value left, fl_value right,
                        fl_value *out, fl_error *error) {
  return fl_word_shift(ctx, "shiftLeft", left, right, out, error);
}

fl_status fl_shift_right(fl_ctx *ctx, fl_value left, fl_value right,
                         fl_value *out, fl_error *error) {
  return fl_word_shift(ctx, "shiftRight", left, right, out, error);
}

fl_status fl_rotate_left(fl_ctx *ctx, fl_value left, fl_value right,
                         fl_value *out, fl_error *error) {
  return fl_word_shift(ctx, "rotateLeft", left, right, out, error);
}

fl_status fl_rotate_right(fl_ctx *ctx, fl_value left, fl_value right,
                          fl_value *out, fl_error *error) {
  return fl_word_shift(ctx, "rotateRight", left, right, out, error);
}

fl_status fl_b_bit_not(fl_ctx *ctx, fl_value value, fl_value *out,
                       fl_error *error) {
  if (value.tag != FL_WORD) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«bitNot»: аргумент должен быть словом, получено %s",
                   fl_type_name(ctx, value));
  }
  if (fl_signed_is(value)) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "над " FL_SIGNED_NAME " «bitNot» не определено");
  }
  *out = fl_word(value.as.word.width, value.as.word.sign, ~value.as.word.bits);
  return FL_OK;
}

fl_status fl_b_u8(fl_ctx *ctx, fl_value value, fl_value *out, fl_error *error) {
  return fl_word_convert(ctx, "u8", 8u, false, value, out, error);
}

fl_status fl_b_u16(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "u16", 16u, false, value, out, error);
}

fl_status fl_b_u32(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "u32", 32u, false, value, out, error);
}

fl_status fl_b_u64(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "u64", 64u, false, value, out, error);
}

fl_status fl_b_i8(fl_ctx *ctx, fl_value value, fl_value *out, fl_error *error) {
  return fl_word_convert(ctx, "i8", 8u, true, value, out, error);
}

fl_status fl_b_i16(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "i16", 16u, true, value, out, error);
}

fl_status fl_b_i32(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "i32", 32u, true, value, out, error);
}

fl_status fl_b_i64(fl_ctx *ctx, fl_value value, fl_value *out,
                   fl_error *error) {
  return fl_word_convert(ctx, "i64", 64u, true, value, out, error);
}

static fl_status fl_word_to_number(fl_ctx *ctx, fl_value value, fl_value *out,
                                   fl_error *error) {
  char text[32];
  if (fl_signed_is(value)) {
    return fl_signed_to_number(ctx, value, out, error);
  }
  if (!fl_word_exact(value)) {
    fl_word_text(value, text, sizeof text);
    return fl_fail(ctx, error, FL_CODE_OVERFLOW,
                   "%s за потолком точных чисел 9007199254740991", text);
  }
  *out = fl_number(fl_word_number(value));
  return FL_OK;
}

static fl_status fl_word_to_text(fl_ctx *ctx, fl_value value, fl_value *out,
                                 fl_error *error) {
  char text[32];
  if (fl_signed_is(value)) {
    return fl_signed_to_text(ctx, value, out, error);
  }
  fl_word_text(value, text, sizeof text);
  return fl_text(ctx, text, strlen(text), out, error);
}

const char *fl_type_name(fl_ctx *ctx, fl_value value) {
  switch (value.tag) {
  case FL_NOTHING:
    return "ничто";
  case FL_STRING:
    return "строка";
  case FL_NUMBER:
    return "число";
  case FL_WORD:
    return fl_word_name(value.as.word.width, value.as.word.sign);
  case FL_FLAG:
    return "признак";
  case FL_LIST:
    return "список";
  case FL_RECORD:
    return "запись";
  case FL_VARIANT: {
    fl_buffer buffer;
    buffer.data = NULL;
    buffer.length = 0;
    buffer.capacity = 0;
    if (!fl_buffer_text(ctx, &buffer, "вариант «") ||
        !fl_buffer_text(ctx, &buffer, value.as.variant->name) ||
        !fl_buffer_text(ctx, &buffer, "»")) {
      return "вариант";
    }
    return buffer.data;
  }
  }
  return "неизвестное значение";
}

/** JSON.stringify для строки: диагностики интерпретатора печатают строки им. */
static bool fl_buffer_quote(fl_ctx *ctx, fl_buffer *buffer, const char *utf8,
                            size_t bytes) {
  size_t index = 0;
  if (!fl_buffer_text(ctx, buffer, "\"")) {
    return false;
  }
  for (index = 0; index < bytes; index += 1) {
    const unsigned char byte = (unsigned char)utf8[index];
    char escape[8];
    switch (byte) {
    case '"':
      if (!fl_buffer_text(ctx, buffer, "\\\""))
        return false;
      continue;
    case '\\':
      if (!fl_buffer_text(ctx, buffer, "\\\\"))
        return false;
      continue;
    case '\b':
      if (!fl_buffer_text(ctx, buffer, "\\b"))
        return false;
      continue;
    case '\f':
      if (!fl_buffer_text(ctx, buffer, "\\f"))
        return false;
      continue;
    case '\n':
      if (!fl_buffer_text(ctx, buffer, "\\n"))
        return false;
      continue;
    case '\r':
      if (!fl_buffer_text(ctx, buffer, "\\r"))
        return false;
      continue;
    case '\t':
      if (!fl_buffer_text(ctx, buffer, "\\t"))
        return false;
      continue;
    default:
      break;
    }
    if (byte < 0x20u) {
      snprintf(escape, sizeof escape, "\\u%04x", (unsigned)byte);
      if (!fl_buffer_text(ctx, buffer, escape))
        return false;
      continue;
    }
    if (!fl_buffer_add(ctx, buffer, (const char *)&byte, 1))
      return false;
  }
  return fl_buffer_text(ctx, buffer, "\"");
}

static bool fl_describe_into(fl_ctx *ctx, fl_buffer *buffer, fl_value value) {
  char number[FL_NUMBER_TEXT_MAX];
  size_t index = 0;
  switch (value.tag) {
  case FL_STRING:
    return fl_buffer_quote(ctx, buffer, value.as.string.utf8,
                           value.as.string.bytes);
  case FL_VARIANT:
    if (!fl_buffer_text(ctx, buffer, value.as.variant->name))
      return false;
    if (value.as.variant->count == 0)
      return true;
    if (!fl_buffer_text(ctx, buffer, "("))
      return false;
    for (index = 0; index < value.as.variant->count; index += 1) {
      if (index > 0 && !fl_buffer_text(ctx, buffer, ", "))
        return false;
      if (!fl_buffer_text(ctx, buffer, value.as.variant->fields[index].name))
        return false;
    }
    return fl_buffer_text(ctx, buffer, ")");
  case FL_LIST:
    snprintf(number, sizeof number, "%lu", (unsigned long)value.as.list.count);
    return fl_buffer_text(ctx, buffer, "список из ") &&
           fl_buffer_text(ctx, buffer, number);
  case FL_RECORD:
    if (!fl_buffer_text(ctx, buffer, "запись {"))
      return false;
    for (index = 0; index < value.as.record->count; index += 1) {
      if (index > 0 && !fl_buffer_text(ctx, buffer, ", "))
        return false;
      if (!fl_buffer_text(ctx, buffer, value.as.record->fields[index].name))
        return false;
    }
    return fl_buffer_text(ctx, buffer, "}");
  case FL_NOTHING:
    return fl_buffer_text(ctx, buffer, "ничто");
  case FL_FLAG:
    return fl_buffer_text(ctx, buffer, value.as.flag ? "да" : "нет");
  case FL_NUMBER:
    fl_number_text(value.as.number, number);
    return fl_buffer_text(ctx, buffer, number);
  case FL_WORD:
    if (fl_signed_is(value)) {
      return fl_buffer_text(ctx, buffer, fl_signed_text(ctx, value));
    }
    fl_word_text(value, number, sizeof number);
    return fl_buffer_text(ctx, buffer, number);
  }
  return fl_buffer_text(ctx, buffer, "неизвестное значение");
}

const char *fl_describe(fl_ctx *ctx, fl_value value) {
  fl_buffer buffer;
  buffer.data = NULL;
  buffer.length = 0;
  buffer.capacity = 0;
  if (!fl_describe_into(ctx, &buffer, value)) {
    return "значение";
  }
  return buffer.data;
}

/** Строка в кавычках JSON — для диагностик «к числу». */
static const char *fl_quoted(fl_ctx *ctx, fl_value text) {
  fl_buffer buffer;
  buffer.data = NULL;
  buffer.length = 0;
  buffer.capacity = 0;
  if (!fl_buffer_quote(ctx, &buffer, text.as.string.utf8,
                       text.as.string.bytes)) {
    return "\"\"";
  }
  return buffer.data;
}

/* ═════════════════════════ равенство ═════════════════════════ */

static bool fl_same_number(double left, double right) {
  /* Object.is: NaN равен NaN, 0 не равен −0. */
  if (isnan(left) || isnan(right)) {
    return isnan(left) && isnan(right);
  }
  if (left != right) {
    return false;
  }
  if (left == 0.0) {
    return (signbit(left) != 0) == (signbit(right) != 0);
  }
  return true;
}

/*
 * ── ДИАГОНАЛЬ ПОПАДАЕТ ВСЕГДА: ЗАМЕР, А НЕ НАДЕЖДА ────────────────────────
 *
 * Поле ищется не перебором, а сверкой на СВОЁМ месте: у двух записей одного
 * типа поля напечатаны в порядке объявления, а имя поля — литерал единицы
 * трансляции, и одинаковые литералы компилятор сливает. Перебор оставлен под
 * `иначе` — на случай, когда поля написаны в разном порядке: порядок ключей
 * равенству не важен, и это семантика языка, а не подробность.
 *
 * СКОЛЬКО РАЗ ПЕРЕБОР НУЖЕН НА САМОМ ДЕЛЕ, снято счётчиками двоичным нынешнего
 * печатника на работе `emit flang/self/lexer.flang --target c`:
 *
 *     зовов fl_fields_equal      14 838 502 744
 *     полей просмотрено          41 262 203 904   (наибольшая запись — 13
 * полей) витков перебора           134 303 803 982   3,25 витка на поле —
 * КВАДРАТ диагональ совпала бы       41 262 203 904   ВСЕ поля до единого
 *     промахов диагонали                      0
 *
 * Ноль промахов на сорока одном миллиарде полей. Значит диагональ снимает
 * 134 млрд витков перебора и все зовы `fl_name_same` вместе с ними — отсюда и
 * `__strcmp_avx2` в профиле перепечатки.
 */
static bool fl_fields_equal(const fl_field *left, size_t left_count,
                            const fl_field *right, size_t right_count) {
  size_t index = 0;
  size_t other = 0;
  if (left_count != right_count) {
    return false;
  }
  /* Порядок ключей неважен — важен состав, как в recordsEqual интерпретатора.
   */
  for (index = 0; index < left_count; index += 1) {
    bool found = false;
    if (left[index].name == right[index].name) {
      found = fl_equal(left[index].value, right[index].value);
    } else {
      for (other = 0; other < right_count; other += 1) {
        if (fl_name_same(left[index].name, right[other].name)) {
          found = fl_equal(left[index].value, right[other].value);
          break;
        }
      }
    }
    if (!found) {
      return false;
    }
  }
  return true;
}

/*
 * ── ОДИН И ТОТ ЖЕ УКАЗАТЕЛЬ — ОДНО СРАВНЕНИЕ, А НЕ ОБХОД ДЕРЕВА ────────────
 *
 * Записи, варианты и списки flang неизменяемы и живут в арене: `равен` над
 * ними почти всегда зовётся на ОДНОМ И ТОМ ЖЕ значении — значение сверяется с
 * самим собой или с собственным подузлом, приехавшим по другому пути. До этой
 * правки каждый такой зов обходил всё дерево до листьев.
 *
 * СКОЛЬКО ИХ, снято счётчиками, врезанными в этот файл, двоичным нынешнего
 * печатника (`bootstrap-pechatnyy`, тем самым, который сейчас печатает семя),
 * работа `emit flang/self/lexer.flang --target c`, 8 мин 50 с:
 *
 *     зовов fl_equal            49 112 829 764
 *       запись                   7 485 029 278   тот же указатель 7 480 721 921
 * 99,942 % вариант                  7 353 480 760   тот же указатель 7 341 572
 * 922  99,838 % список                   1 742 910 604   тот же указатель 1 741
 * 380 199  99,912 % строка                  18 368 031 077   тот же указатель
 * 18 311 592 023 99,693 %
 *
 * То есть 34,9 млрд зовов из 49,1 (71 %) — это сверка значения с самим собой.
 * У строк отсев уже был (`fl_bytes_same` начинается со сверки указателей); у
 * записи, варианта и списка его не было, и он вносится здесь.
 *
 * ПОЧЕМУ ЭТО ТОЧНО, А НЕ «ПОЧТИ». Отсев верен ровно настолько, насколько
 * равенство flang рефлексивно, — и оно рефлексивно на ВСЕХ значениях языка,
 * включая края: `не число` (`0 делить на 0`) равен сам себе (`fl_same_number`
 * возвращает истину для двух NaN, в отличие от IEEE 754), минус ноль равен
 * минус нулю (знак у обоих один и тот же). Будь равенство IEEE-шным, отсев по
 * указателю был бы НЕВЕРЕН на записи с `не число` внутри — поэтому здесь он
 * стоит вместе со ссылкой на `fl_same_number`, а не сам по себе.
 *
 * У списка сверяется ПАРА «начало и длина»: один и тот же массив, взятый
 * разной длины, — разные списки, и длина проверяется первой.
 */
bool fl_equal(fl_value left, fl_value right) {
  if (left.tag == FL_WORD || right.tag == FL_WORD) {
    return fl_word_equal(left, right);
  }
  if (fl_is_scalar(left) || fl_is_scalar(right)) {
    if (!fl_is_scalar(left) || !fl_is_scalar(right) || left.tag != right.tag) {
      return false;
    }
    switch (left.tag) {
    case FL_NOTHING:
      return true;
    case FL_FLAG:
      return left.as.flag == right.as.flag;
    case FL_NUMBER:
      return fl_same_number(left.as.number, right.as.number);
    case FL_STRING:
      return left.as.string.bytes == right.as.string.bytes &&
             fl_bytes_same(left.as.string.utf8, right.as.string.utf8,
                           left.as.string.bytes);
    default:
      return false;
    }
  }
  if (left.tag == FL_LIST && right.tag == FL_LIST) {
    size_t index = 0;
    if (left.as.list.count != right.as.list.count) {
      return false;
    }
    if (left.as.list.items == right.as.list.items) {
      return true;
    }
    for (index = 0; index < left.as.list.count; index += 1) {
      if (!fl_equal(left.as.list.items[index], right.as.list.items[index])) {
        return false;
      }
    }
    return true;
  }
  if (left.tag == FL_VARIANT && right.tag == FL_VARIANT) {
    if (left.as.variant == right.as.variant) {
      return true;
    }
    if (!fl_name_same(left.as.variant->name, right.as.variant->name)) {
      return false;
    }
    return fl_fields_equal(left.as.variant->fields, left.as.variant->count,
                           right.as.variant->fields, right.as.variant->count);
  }
  if (left.tag == FL_RECORD && right.tag == FL_RECORD) {
    if (left.as.record == right.as.record) {
      return true;
    }
    return fl_fields_equal(left.as.record->fields, left.as.record->count,
                           right.as.record->fields, right.as.record->count);
  }
  return false;
}

/* ═════════════════════════ операции языка ═════════════════════════ */

fl_status fl_field_search(fl_ctx *ctx, fl_value target, const char *name,
                          fl_value *out, fl_error *error) {
  size_t index = 0;
  if (target.tag == FL_VARIANT) {
    /* Поле СУММЫ ИЗ ОДНОГО ВАРИАНТА. Что вариант ровно один, проверила проверка
     * типов, поэтому сюда приезжает значение, у которого поле есть. Отказ ниже
     * остаётся прежним: он про сумму из двух и более. */
    for (index = 0; index < target.as.variant->count; index += 1) {
      if (target.as.variant->fields[index].name == name) {
        *out = target.as.variant->fields[index].value;
        return FL_OK;
      }
    }
    for (index = 0; index < target.as.variant->count; index += 1) {
      if (fl_name_same(target.as.variant->fields[index].name, name)) {
        *out = target.as.variant->fields[index].value;
        return FL_OK;
      }
    }
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "поле «%s» нельзя взять у варианта «%s» — нужен разбор",
                   name, target.as.variant->name);
  }
  if (target.tag != FL_RECORD) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "поле «%s» можно взять только у записи, получено %s", name,
                   fl_type_name(ctx, target));
  }
  {
    const fl_field *fields = target.as.record->fields;
    size_t count = target.as.record->count;
    for (index = 0; index < count; index += 1) {
      if (fields[index].name == name) {
        *out = fields[index].value;
        return FL_OK;
      }
    }
    for (index = 0; index < count; index += 1) {
      if (fl_name_same(fields[index].name, name)) {
        *out = fields[index].value;
        return FL_OK;
      }
    }
  }
  return fl_fail(ctx, error, FL_CODE_UNKNOWN_NAME,
                 "запись не содержит поле «%s»", name);
}

fl_status fl_variant_field(fl_ctx *ctx, fl_value target, const char *name,
                           fl_value *out, fl_error *error) {
  size_t index = 0;
  for (index = 0; index < target.as.variant->count; index += 1) {
    if (target.as.variant->fields[index].name == name) {
      *out = target.as.variant->fields[index].value;
      return FL_OK;
    }
  }
  for (index = 0; index < target.as.variant->count; index += 1) {
    if (fl_name_same(target.as.variant->fields[index].name, name)) {
      *out = target.as.variant->fields[index].value;
      return FL_OK;
    }
  }
  return fl_fail(ctx, error, FL_CODE_UNKNOWN_NAME,
                 "вариант «%s» не содержит поле «%s»", target.as.variant->name,
                 name);
}

fl_status fl_cond(fl_ctx *ctx, fl_value value, bool *out, fl_error *error) {
  if (value.tag != FL_FLAG) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "условие «если» должно быть признаком, получено %s",
                   fl_type_name(ctx, value));
  }
  *out = value.as.flag;
  return FL_OK;
}

fl_status fl_keep(fl_ctx *ctx, fl_value value, bool *out, fl_error *error) {
  if (value.tag != FL_FLAG) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "условие «отфильтровать» должно быть признаком, получено %s",
                   fl_type_name(ctx, value));
  }
  *out = value.as.flag;
  return FL_OK;
}

fl_status fl_post(fl_ctx *ctx, fl_value value, const char *property,
                  const char *function, bool *out, fl_error *error) {
  if (value.tag != FL_FLAG) {
    return fl_fail(
        ctx, error, FL_CODE_TYPE,
        "постусловие «%s» функции «%s» должно давать признак, получено %s",
        property, function, fl_type_name(ctx, value));
  }
  *out = value.as.flag;
  return FL_OK;
}

fl_status fl_pre(fl_ctx *ctx, fl_value value, const char *property,
                 const char *function, bool *out, fl_error *error) {
  if (value.tag != FL_FLAG) {
    return fl_fail(
        ctx, error, FL_CODE_TYPE,
        "предусловие «%s» функции «%s» должно давать признак, получено %s",
        property, function, fl_type_name(ctx, value));
  }
  *out = value.as.flag;
  return FL_OK;
}

fl_status fl_match_fail(fl_ctx *ctx, fl_value value, fl_error *error) {
  return fl_fail(ctx, error, FL_CODE_MATCH_NOT_EXHAUSTIVE,
                 "разбор не покрывает значение %s", fl_describe(ctx, value));
}

fl_status fl_require_list(fl_ctx *ctx, fl_value value, const char *label,
                          fl_value *out, fl_error *error) {
  if (value.tag != FL_LIST) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "«%s» работает только со списком, получено %s", label,
                   fl_type_name(ctx, value));
  }
  /*
   * Единственная точка входа всех трёх циклов по списку — `отфильтровать`,
   * `отобразить`, `свёртка`, — и единственная, где рантайму видна длина. Заряд
   * снимается здесь; почему именно здесь, сказано у `fl_charge`.
   *
   * Заряд НЕ отказывает, хотя мог бы: у рантайма нет имени объемлющей функции,
   * а отказ обязан назвать её дословно так, как называет толкователь
   * («функция «Имя» исчерпала лимит шагов …»). Назвать вместо неё форму —
   * «функция «отфильтровать»» — значило бы напечатать текст, которого
   * толкователь не печатает никогда, то есть развести бэкенды. Поэтому предел
   * ловит ближайший `fl_tick`: вход в функцию, виток хвостового цикла или
   * отскок батута. Перелёт ограничен длиной ОДНОГО списка — список уже лежит в
   * памяти целиком, убежать ему некуда, — и это строго лучше прежнего, где
   * предел не срабатывал на этой работе вовсе.
   */
  fl_charge(ctx, value.as.list.count);
  *out = value;
  return FL_OK;
}

/*
 * Отказ арифметики: текст живёт ЗДЕСЬ И ТОЛЬКО ЗДЕСЬ.
 *
 * Зовут его двое: `fl_numbers` ниже, когда проверку делает рантайм, и сам
 * напечатанный код, когда проверку делает он (см. шапку в flang_runtime.h).
 * Один текст на оба пути — иначе они разошлись бы молча в тот день, когда
 * сообщение поправят в одном месте.
 */
fl_status fl_not_numbers(fl_ctx *ctx, const char *op, fl_value left,
                         fl_value right, fl_error *error) {
  const char *left_name = fl_type_name(ctx, left);
  return fl_fail(ctx, error, FL_CODE_TYPE,
                 "операция «%s» допустима только для чисел, получено %s и %s",
                 op, left_name, fl_type_name(ctx, right));
}

/* Сообщение дословно как в ядре (src/utility.ts, compare). */
fl_status fl_not_order(fl_ctx *ctx, fl_value left, fl_value right,
                       fl_error *error) {
  (void)left;
  (void)right;
  return fl_fail(ctx, error, FL_CODE_TYPE, "%s",
                 "сравнения порядка допустимы только для чисел");
}

static fl_status fl_numbers(fl_ctx *ctx, const char *op, fl_value left,
                            fl_value right, fl_error *error) {
  if (left.tag != FL_NUMBER || right.tag != FL_NUMBER) {
    return fl_not_numbers(ctx, op, left, right, error);
  }
  return FL_OK;
}

static fl_status fl_order(fl_ctx *ctx, fl_value left, fl_value right,
                          fl_error *error) {
  if (left.tag != FL_NUMBER || right.tag != FL_NUMBER) {
    return fl_not_order(ctx, left, right, error);
  }
  return FL_OK;
}

#define FL_EXACT_BASE 4194304.0

/* «Разряды ли знач»: список, и каждый элемент — число. Пустой список годится.
 */
static bool fl_exact_digits(fl_value value) {
  size_t index;
  if (value.tag != FL_LIST) {
    return false;
  }
  for (index = 0; index < value.as.list.count; index++) {
    if (value.as.list.items[index].tag != FL_NUMBER) {
      return false;
    }
  }
  return true;
}

/* «Срезать старшие нули»: старший разряд стоит в конце. */
static size_t fl_exact_trim(const double *digits, size_t count) {
  while (count > 0 && digits[count - 1] == 0.0) {
    count--;
  }
  return count;
}

/* «Разряды малого точного»: значение → до трёх разрядов. Пишет ровно три. */
static size_t fl_exact_small_digits(double value, double *out) {
  double low = fmod(value, FL_EXACT_BASE);
  double high = (value - low) / FL_EXACT_BASE;
  double middle = fmod(high, FL_EXACT_BASE);
  out[0] = low;
  out[1] = middle;
  out[2] = (high - middle) / FL_EXACT_BASE;
  return fl_exact_trim(out, 3);
}

/*
 * «Уложить разряды»: перенос по столбцам, затем разряды переноса сверху.
 * Читает columns[i] до записи out[i], поэтому зовётся и на месте (out ==
 * columns). Под out нужно count + 3 ячейки.
 */
static size_t fl_exact_settle(const double *columns, size_t count,
                              double *out) {
  double carry = 0.0;
  size_t index;
  for (index = 0; index < count; index++) {
    double sum = columns[index] + carry;
    double low = fmod(sum, FL_EXACT_BASE);
    carry = (sum - low) / FL_EXACT_BASE;
    out[index] = low;
  }
  return fl_exact_trim(out, count + fl_exact_small_digits(carry, out + count));
}

typedef struct {
  double *d;
  size_t n;
} fl_nat;

static fl_status fl_nat_room(fl_ctx *ctx, size_t room, fl_nat *out,
                             fl_error *error) {
  size_t index;
  if (room > ((size_t)-1) / sizeof(double) - 4) {
    return fl_no_memory(error);
  }
  out->d = (double *)fl_arena_alloc(ctx->arena, (room + 4) * sizeof(double));
  if (out->d == NULL) {
    return fl_no_memory(error);
  }
  for (index = 0; index < room + 4; index++) {
    out->d[index] = 0.0;
  }
  out->n = 0;
  return FL_OK;
}

static fl_status fl_nat_canon(fl_ctx *ctx, fl_value value, fl_nat *out,
                              fl_error *error) {
  size_t count = value.as.list.count;
  size_t index;
  FL_TRY(fl_nat_room(ctx, count, out, error));
  for (index = 0; index < count; index++) {
    out->d[index] = value.as.list.items[index].as.number;
  }
  out->n = fl_exact_settle(out->d, count, out->d);
  return FL_OK;
}

static fl_status fl_nat_value(fl_ctx *ctx, fl_nat nat, fl_value *out,
                              fl_error *error) {
  fl_value *items = NULL;
  size_t index;
  FL_TRY(fl_list_alloc(ctx, nat.n, &items, error));
  for (index = 0; index < nat.n; index++) {
    items[index] = fl_number(nat.d[index]);
  }
  *out = fl_list(items, nat.n);
  return FL_OK;
}

static int fl_nat_cmp(fl_nat left, fl_nat right) {
  size_t index;
  if (left.n != right.n) {
    return left.n < right.n ? -1 : 1;
  }
  for (index = left.n; index > 0; index--) {
    if (left.d[index - 1] != right.d[index - 1]) {
      return left.d[index - 1] < right.d[index - 1] ? -1 : 1;
    }
  }
  return 0;
}

static fl_status fl_nat_add(fl_ctx *ctx, fl_nat left, fl_nat right, fl_nat *out,
                            fl_error *error) {
  size_t wide = left.n > right.n ? left.n : right.n;
  size_t index;
  FL_TRY(fl_nat_room(ctx, wide, out, error));
  for (index = 0; index < wide; index++) {
    out->d[index] = (index < left.n ? left.d[index] : 0.0) +
                    (index < right.n ? right.d[index] : 0.0);
  }
  out->n = fl_exact_settle(out->d, wide, out->d);
  return FL_OK;
}

static fl_status fl_nat_sub(fl_ctx *ctx, fl_nat left, fl_nat right, fl_nat *out,
                            fl_error *error) {
  double borrow = 0.0;
  size_t index;
  FL_TRY(fl_nat_room(ctx, left.n, out, error));
  for (index = 0; index < left.n; index++) {
    double column =
        left.d[index] - (index < right.n ? right.d[index] : 0.0) - borrow;
    borrow = column < 0.0 ? 1.0 : 0.0;
    out->d[index] = column < 0.0 ? column + FL_EXACT_BASE : column;
  }
  out->n = fl_exact_trim(out->d, left.n);
  return FL_OK;
}

static fl_status fl_nat_mul_small(fl_ctx *ctx, fl_nat left, double factor,
                                  fl_nat *out, fl_error *error) {
  size_t index;
  FL_TRY(fl_nat_room(ctx, left.n, out, error));
  for (index = 0; index < left.n; index++) {
    out->d[index] = left.d[index] * factor;
  }
  out->n = fl_exact_settle(out->d, left.n, out->d);
  return FL_OK;
}

static fl_status fl_nat_mul(fl_ctx *ctx, fl_nat left, fl_nat right, fl_nat *out,
                            fl_error *error) {
  size_t wide = left.n + right.n;
  size_t row;
  size_t column;
  FL_TRY(fl_nat_room(ctx, wide, out, error));
  if (left.n == 0 || right.n == 0) {
    return FL_OK;
  }
  for (row = 0; row < left.n; row++) {
    for (column = 0; column < right.n; column++) {
      out->d[row + column] += left.d[row] * right.d[column];
    }
    out->n = fl_exact_settle(out->d, wide, out->d);
  }
  return FL_OK;
}

static fl_status fl_nat_divmod(fl_ctx *ctx, fl_nat left, fl_nat right,
                               fl_nat *quotient, fl_nat *rest,
                               fl_error *error) {
  size_t place;
  FL_TRY(fl_nat_room(ctx, left.n, quotient, error));
  if (right.n == 0) {
    *rest = left;
    return FL_OK;
  }
  FL_TRY(fl_nat_room(ctx, 0, rest, error));
  for (place = left.n; place > 0; place--) {
    fl_nat current;
    fl_nat taken;
    double low = 0.0;
    double high = FL_EXACT_BASE - 1.0;
    size_t index;
    FL_TRY(fl_nat_room(ctx, rest->n + 1, &current, error));
    current.d[0] = left.d[place - 1];
    for (index = 0; index < rest->n; index++) {
      current.d[index + 1] = rest->d[index];
    }
    current.n = fl_exact_trim(current.d, rest->n + 1);
    while (low < high) {
      double middle = floor((low + high + 1.0) / 2.0);
      FL_TRY(fl_nat_mul_small(ctx, right, middle, &taken, error));
      if (fl_nat_cmp(current, taken) < 0) {
        high = middle - 1.0;
      } else {
        low = middle;
      }
    }
    quotient->d[place - 1] = low;
    FL_TRY(fl_nat_mul_small(ctx, right, low, &taken, error));
    FL_TRY(fl_nat_sub(ctx, current, taken, rest, error));
  }
  quotient->n = fl_exact_trim(quotient->d, left.n);
  return FL_OK;
}

static fl_status fl_nat_gcd(fl_ctx *ctx, fl_nat left, fl_nat right, fl_nat *out,
                            fl_error *error) {
  while (right.n > 0) {
    fl_nat quotient;
    fl_nat rest;
    FL_TRY(fl_nat_divmod(ctx, left, right, &quotient, &rest, error));
    left = right;
    right = rest;
  }
  *out = left;
  return FL_OK;
}

static const char *fl_nat_text(fl_ctx *ctx, fl_nat nat) {
  char *text;
  size_t used = 0;
  size_t index;
  text = (char *)fl_arena_alloc(ctx->arena, nat.n * 32 + 3);
  if (text == NULL) {
    return "[]";
  }
  text[used++] = '[';
  for (index = 0; index < nat.n; index++) {
    used +=
        (size_t)sprintf(text + used, "%s%.0f", index ? ", " : "", nat.d[index]);
  }
  text[used++] = ']';
  text[used] = '\0';
  return text;
}

/* ═════════════════════ точное целое со знаком ═════════════════════
 *
 * Слово без ширины (width == 0, см. fl_value.as.word в flang_runtime.h):
 * знак и величина разрядами по основанию 2^22 — теми же, что у «точного
 * целого», поэтому вся арифметика величин — это fl_nat_* выше. Здесь только
 * знак, перевод и тексты. Сложение, вычитание и умножение точны и не
 * переполняются; «div» и «mod» округляют ВНИЗ, как // и % в Python:
 * остаток несёт знак делителя.
 */

/*
 * Две записи одного вида (задача 8619). МАЛОЕ значение — модуль не больше
 * 2^53 - 1: digits == NULL, модуль в bits, знак в sign (ноль — bits == 0 без
 * знака). БОЛЬШОЕ — модуль больше 2^53 - 1: разряды в digits, их число в bits.
 * Запись однозначна: каждое действие кладёт итог в малую запись, если он туда
 * помещается, поэтому равенство, хеш и печать сравнивают записи, а не значения.
 */
#define FL_SIGNED_SMALL_MAX UINT64_C(9007199254740991)

static bool fl_signed_small(fl_value value) {
  return value.as.word.digits == NULL;
}

static fl_value fl_signed_of_small(bool negative, uint64_t magnitude) {
  fl_value value;
  memset(&value, 0, sizeof value);
  value.tag = FL_WORD;
  value.as.word.width = 0u;
  value.as.word.bits = magnitude;
  value.as.word.sign = negative && magnitude > 0u;
  value.as.word.digits = NULL;
  return value;
}

/* Малое значение со знаком; модуль не больше 2^53 - 1, поэтому влезает в
   int64_t и в double без потерь. */
static int64_t fl_signed_small_int(fl_value value) {
  const int64_t magnitude = (int64_t)value.as.word.bits;
  return value.as.word.sign ? -magnitude : magnitude;
}

static fl_value fl_signed_of_int(int64_t number) {
  return number < 0 ? fl_signed_of_small(true, (uint64_t)(-number))
                    : fl_signed_of_small(false, (uint64_t)number);
}

static bool fl_signed_int_small(int64_t number) {
  return number <= (int64_t)FL_SIGNED_SMALL_MAX &&
         number >= -(int64_t)FL_SIGNED_SMALL_MAX;
}

static fl_value fl_signed_of_nat(fl_nat nat, bool negative) {
  fl_value value;
  /* Три разряда по 22 бита — до 2^66; 2^53 = 512 * 2^44, поэтому при
     старшем разряде от 512 значение заведомо большое. */
  if (nat.n < 3u || (nat.n == 3u && nat.d[2] < 512.0)) {
    uint64_t magnitude = 0u;
    size_t index = 0;
    for (index = nat.n; index > 0u; index -= 1u) {
      magnitude = (magnitude << 22) | (uint64_t)nat.d[index - 1u];
    }
    if (magnitude <= FL_SIGNED_SMALL_MAX) {
      return fl_signed_of_small(negative, magnitude);
    }
  }
  memset(&value, 0, sizeof value);
  value.tag = FL_WORD;
  value.as.word.width = 0u;
  value.as.word.bits = (uint64_t)nat.n;
  value.as.word.sign = negative;
  value.as.word.digits = nat.d;
  return value;
}

/* Разряды значения. У малого их нет в памяти — они раскладываются в room
   (три ячейки: 2^53 - 1 — это три разряда по 22 бита). */
static fl_nat fl_signed_nat(fl_value value, double *room) {
  fl_nat nat;
  if (fl_signed_small(value)) {
    uint64_t magnitude = value.as.word.bits;
    nat.d = room;
    nat.n = 0u;
    while (magnitude > 0u) {
      room[nat.n] = (double)(magnitude & UINT64_C(4194303));
      nat.n += 1u;
      magnitude >>= 22;
    }
    return nat;
  }
  /* Разряды неизменяемы: fl_nat_* читают входы и пишут только в выход. */
  nat.d = (double *)value.as.word.digits;
  nat.n = (size_t)value.as.word.bits;
  return nat;
}

/* Величина целого double — разрядами в out (под out не меньше 48 ячеек:
   2^1024 — это 47 разрядов по 22 бита). Даёт число разрядов. */
static size_t fl_signed_number_digits(double magnitude, double *out) {
  size_t count = 0;
  while (magnitude > 0.0) {
    const double low = fmod(magnitude, FL_EXACT_BASE);
    out[count] = low;
    count += 1;
    magnitude = (magnitude - low) / FL_EXACT_BASE;
  }
  return count;
}

static fl_status fl_signed_from_number(fl_ctx *ctx, double number,
                                       fl_value *out, fl_error *error) {
  char text[FL_NUMBER_TEXT_MAX];
  fl_nat nat;
  if (number != floor(number) || isinf(number)) {
    fl_number_text(number, text);
    return fl_fail(ctx, error, FL_CODE_OVERFLOW,
                   "%s не целое и в " FL_SIGNED_NAME " не переводится", text);
  }
  if (number <= 9007199254740991.0 && number >= -9007199254740991.0) {
    *out = fl_signed_of_int((int64_t)number);
    return FL_OK;
  }
  FL_TRY(fl_nat_room(ctx, 48u, &nat, error));
  nat.n = fl_signed_number_digits(number < 0.0 ? -number : number, nat.d);
  *out = fl_signed_of_nat(nat, number < 0.0);
  return FL_OK;
}

static fl_status fl_signed_from_digits(fl_ctx *ctx, fl_value value,
                                       fl_value *out, fl_error *error) {
  const char *digits = value.as.string.utf8;
  const size_t bytes = value.as.string.bytes;
  size_t index = 0;
  bool negative = false;
  fl_nat nat;
  if (bytes > 0u && digits[0] == '-') {
    negative = true;
    index = 1u;
  }
  if (index == bytes) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«" FL_SIGNED_NAME "»: строка %s — не десятичное целое",
                   fl_describe(ctx, value));
  }
  /* Шесть десятичных цифр — меньше 2^20: разрядов не больше bytes / 6 + 1. */
  FL_TRY(fl_nat_room(ctx, bytes / 6u + 2u, &nat, error));
  for (; index < bytes; index += 1u) {
    const unsigned digit =
        (unsigned)(unsigned char)digits[index] - (unsigned)'0';
    double carry = (double)digit;
    size_t place = 0;
    if (digit > 9u) {
      return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                     "«" FL_SIGNED_NAME "»: строка %s — не десятичное целое",
                     fl_describe(ctx, value));
    }
    for (place = 0; place < nat.n; place += 1u) {
      const double column = nat.d[place] * 10.0 + carry;
      nat.d[place] = fmod(column, FL_EXACT_BASE);
      carry = (column - nat.d[place]) / FL_EXACT_BASE;
    }
    if (carry > 0.0) {
      nat.d[nat.n] = carry;
      nat.n += 1u;
    }
  }
  *out = fl_signed_of_nat(nat, negative);
  return FL_OK;
}

static fl_status fl_signed_from_word(fl_ctx *ctx, fl_value value, fl_value *out,
                                     fl_error *error) {
  uint64_t magnitude = fl_word_magnitude(value);
  fl_nat nat;
  if (magnitude <= FL_SIGNED_SMALL_MAX) {
    *out = fl_signed_of_small(fl_word_negative(value), magnitude);
    return FL_OK;
  }
  FL_TRY(fl_nat_room(ctx, 3u, &nat, error));
  while (magnitude > 0u) {
    nat.d[nat.n] = (double)(magnitude % UINT64_C(4194304));
    nat.n += 1u;
    magnitude /= UINT64_C(4194304);
  }
  *out = fl_signed_of_nat(nat, fl_word_negative(value));
  return FL_OK;
}

fl_status fl_b_signed(fl_ctx *ctx, fl_value value, fl_value *out,
                      fl_error *error) {
  /* Литерал и целое число в пределе 2^53 - 1 — сразу малое значение. */
  if (value.tag == FL_NUMBER && value.as.number <= 9007199254740991.0 &&
      value.as.number >= -9007199254740991.0 &&
      (double)(int64_t)value.as.number == value.as.number) {
    *out = fl_signed_of_int((int64_t)value.as.number);
    return FL_OK;
  }
  if (value.tag == FL_NUMBER) {
    return fl_signed_from_number(ctx, value.as.number, out, error);
  }
  if (value.tag == FL_STRING) {
    return fl_signed_from_digits(ctx, value, out, error);
  }
  if (fl_signed_is(value)) {
    *out = value;
    return FL_OK;
  }
  if (value.tag == FL_WORD) {
    return fl_signed_from_word(ctx, value, out, error);
  }
  return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                 "«" FL_SIGNED_NAME
                 "»: переводится число или слово, получено %s",
                 fl_type_name(ctx, value));
}

/*
 * Десятичная запись. Под text нужно 7 * n + 3 байт, под work — 3 * n + 2
 * ячеек (n — число разрядов): разряд в 2^22 — меньше семи десятичных цифр.
 * Делится столбиком на 10^6: частичное делимое меньше 10^6 * 2^22 < 2^53,
 * и double считает его точно.
 */
static void fl_signed_render(fl_value value, char *text, double *work) {
  const size_t count = (size_t)value.as.word.bits;
  double *rest = work;
  double *groups = work + count;
  size_t length = count;
  size_t taken = 0;
  size_t used = 0;
  size_t index = 0;
  if (count == 0u) {
    text[0] = '0';
    text[1] = '\0';
    return;
  }
  memcpy(rest, value.as.word.digits, count * sizeof(double));
  while (length > 0u) {
    double carry = 0.0;
    for (index = length; index > 0u; index -= 1u) {
      const double part = carry * FL_EXACT_BASE + rest[index - 1u];
      const double whole = floor(part / 1e6);
      rest[index - 1u] = whole;
      carry = part - whole * 1e6;
    }
    groups[taken] = carry;
    taken += 1u;
    while (length > 0u && rest[length - 1u] == 0.0) {
      length -= 1u;
    }
  }
  if (value.as.word.sign) {
    text[used] = '-';
    used += 1u;
  }
  used += (size_t)sprintf(text + used, "%.0f", groups[taken - 1u]);
  for (index = taken - 1u; index > 0u; index -= 1u) {
    used += (size_t)sprintf(text + used, "%06.0f", groups[index - 1u]);
  }
}

/* Под малое значение: знак, шестнадцать цифр 2^53 - 1 и ноль в конце. */
#define FL_SIGNED_SMALL_TEXT 24u

static void fl_signed_small_render(fl_value value, char *text) {
  snprintf(text, FL_SIGNED_SMALL_TEXT, "%s%" PRIu64,
           value.as.word.sign ? "-" : "", value.as.word.bits);
}

/* Десятичная запись в арене; без памяти — "0", как и прочие описания. */
static const char *fl_signed_text(fl_ctx *ctx, fl_value value) {
  const size_t count = (size_t)value.as.word.bits;
  char *text = NULL;
  double *work = NULL;
  if (fl_signed_small(value)) {
    text = (char *)fl_arena_alloc(ctx->arena, FL_SIGNED_SMALL_TEXT);
    if (text == NULL) {
      return "0";
    }
    fl_signed_small_render(value, text);
    return text;
  }
  if (count > ((size_t)-1) / (4u * sizeof(double)) - 1u) {
    return "0";
  }
  text = (char *)fl_arena_alloc(ctx->arena, 7u * count + 3u);
  work =
      (double *)fl_arena_alloc(ctx->arena, (3u * count + 2u) * sizeof(double));
  if (text == NULL || work == NULL) {
    return "0";
  }
  fl_signed_render(value, text, work);
  return text;
}

char *fl_signed_decimal(fl_value value) {
  const size_t count = (size_t)value.as.word.bits;
  char *text = NULL;
  double *work = NULL;
  if (fl_signed_small(value)) {
    text = (char *)malloc(FL_SIGNED_SMALL_TEXT);
    if (text != NULL) {
      fl_signed_small_render(value, text);
    }
    return text;
  }
  if (count > ((size_t)-1) / (4u * sizeof(double)) - 1u) {
    return NULL;
  }
  text = (char *)malloc(7u * count + 3u);
  work = (double *)malloc((3u * count + 2u) * sizeof(double));
  if (text != NULL && work != NULL) {
    fl_signed_render(value, text, work);
  } else {
    free(text);
    text = NULL;
  }
  free(work);
  return text;
}

/* Значение как double, если оно не дальше потолка точных чисел. */
static bool fl_signed_exact(fl_value value, double *out) {
  const size_t count = (size_t)value.as.word.bits;
  double total = 0.0;
  if (fl_signed_small(value)) {
    *out = (double)fl_signed_small_int(value);
    return true;
  }
  if (count > 3u) {
    return false;
  }
  if (count > 2u) {
    total += value.as.word.digits[2] * FL_EXACT_BASE * FL_EXACT_BASE;
  }
  if (count > 1u) {
    total += value.as.word.digits[1] * FL_EXACT_BASE;
  }
  if (count > 0u) {
    total += value.as.word.digits[0];
  }
  /* Одно округление на всё: значение за 2^53 - 1 не станет ближе к нулю. */
  if (total > 9007199254740991.0) {
    return false;
  }
  *out = value.as.word.sign ? -total : total;
  return true;
}

/* Величина, если она помещается в 64 бита. */
static bool fl_signed_magnitude(fl_value value, uint64_t *out) {
  const size_t count = (size_t)value.as.word.bits;
  uint64_t total = 0u;
  size_t index = 0;
  if (fl_signed_small(value)) {
    *out = value.as.word.bits;
    return true;
  }
  if (count > 3u || (count == 3u && value.as.word.digits[2] >= 1048576.0)) {
    return false;
  }
  for (index = count; index > 0u; index -= 1u) {
    total = (total << 22) | (uint64_t)value.as.word.digits[index - 1u];
  }
  *out = total;
  return true;
}

static fl_status fl_signed_into_word(fl_ctx *ctx, unsigned width, bool sign,
                                     fl_value value, fl_value *out,
                                     fl_error *error) {
  uint64_t magnitude = 0u;
  if (!fl_signed_magnitude(value, &magnitude) ||
      !fl_word_fits(magnitude, value.as.word.sign, width, sign)) {
    return fl_fail(ctx, error, FL_CODE_OVERFLOW, "%s не помещается в %s",
                   fl_signed_text(ctx, value), fl_word_name(width, sign));
  }
  *out = fl_word(width, sign,
                 fl_word_from_magnitude(magnitude, value.as.word.sign, width));
  return FL_OK;
}

static fl_status fl_signed_to_number(fl_ctx *ctx, fl_value value, fl_value *out,
                                     fl_error *error) {
  double number = 0.0;
  if (!fl_signed_exact(value, &number)) {
    return fl_fail(ctx, error, FL_CODE_OVERFLOW,
                   "%s за потолком точных чисел 9007199254740991",
                   fl_signed_text(ctx, value));
  }
  *out = fl_number(number);
  return FL_OK;
}

static fl_status fl_signed_to_text(fl_ctx *ctx, fl_value value, fl_value *out,
                                   fl_error *error) {
  const char *text = fl_signed_text(ctx, value);
  return fl_text(ctx, text, strlen(text), out, error);
}

/* Вторая сторона — число переводится, как в «точное целое со знаком x»;
   прочее не смешивается. Первая сторона уже точное целое со знаком. */
static fl_status fl_signed_side(fl_ctx *ctx, fl_value *other, fl_error *error) {
  if (other->tag == FL_NUMBER) {
    return fl_signed_from_number(ctx, other->as.number, other, error);
  }
  if (!fl_signed_is(*other)) {
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   FL_SIGNED_NAME " и %s не смешиваются",
                   fl_type_name(ctx, *other));
  }
  return FL_OK;
}

static fl_status fl_signed_pair(fl_ctx *ctx, fl_value *left, fl_value *right,
                                fl_error *error) {
  return fl_signed_side(ctx, fl_signed_is(*left) ? right : left, error);
}

static int fl_signed_order(fl_value left, fl_value right) {
  double left_room[3];
  double right_room[3];
  const bool a_negative = left.as.word.sign;
  int order = 0;
  if (fl_signed_small(left) && fl_signed_small(right)) {
    const int64_t a = fl_signed_small_int(left);
    const int64_t b = fl_signed_small_int(right);
    return a < b ? -1 : (a > b ? 1 : 0);
  }
  if (a_negative != right.as.word.sign) {
    return a_negative ? -1 : 1;
  }
  order = fl_nat_cmp(fl_signed_nat(left, left_room),
                     fl_signed_nat(right, right_room));
  return a_negative ? -order : order;
}

static fl_status fl_signed_sum(fl_ctx *ctx, fl_value left, fl_value right,
                               bool subtract, fl_value *out, fl_error *error) {
  double left_room[3];
  double right_room[3];
  const fl_nat a = fl_signed_nat(left, left_room);
  const fl_nat b = fl_signed_nat(right, right_room);
  const bool a_negative = left.as.word.sign;
  const bool b_negative = right.as.word.sign != subtract;
  fl_nat result;
  if (a_negative == b_negative) {
    FL_TRY(fl_nat_add(ctx, a, b, &result, error));
    *out = fl_signed_of_nat(result, a_negative);
    return FL_OK;
  }
  if (fl_nat_cmp(a, b) >= 0) {
    FL_TRY(fl_nat_sub(ctx, a, b, &result, error));
    *out = fl_signed_of_nat(result, a_negative);
    return FL_OK;
  }
  FL_TRY(fl_nat_sub(ctx, b, a, &result, error));
  *out = fl_signed_of_nat(result, b_negative);
  return FL_OK;
}

static fl_status fl_signed_divide(fl_ctx *ctx, const char *op, fl_value left,
                                  fl_value right, bool remainder, fl_value *out,
                                  fl_error *error) {
  double left_room[3];
  double right_room[3];
  const fl_nat b = fl_signed_nat(right, right_room);
  const bool a_negative = left.as.word.sign;
  const bool b_negative = right.as.word.sign;
  fl_nat quotient;
  fl_nat rest;
  fl_nat one;
  if (b.n == 0u) {
    return fl_fail(ctx, error, FL_CODE_PROPERTY,
                   FL_SIGNED_NAME ": «%s» на ноль не определено", op);
  }
  FL_TRY(fl_nat_divmod(ctx, fl_signed_nat(left, left_room), b, &quotient, &rest,
                       error));
  /* Частное усечено к нулю; при разных знаках и ненулевом остатке пол на
     единицу дальше от нуля, а остаток — дополнение до делителя. */
  if (rest.n > 0u && a_negative != b_negative) {
    FL_TRY(fl_nat_room(ctx, 1u, &one, error));
    one.d[0] = 1.0;
    one.n = 1u;
    FL_TRY(fl_nat_add(ctx, quotient, one, &quotient, error));
    FL_TRY(fl_nat_sub(ctx, b, rest, &rest, error));
    *out = remainder ? fl_signed_of_nat(rest, b_negative)
                     : fl_signed_of_nat(quotient, true);
    return FL_OK;
  }
  *out = remainder ? fl_signed_of_nat(rest, a_negative)
                   : fl_signed_of_nat(quotient, a_negative != b_negative);
  return FL_OK;
}

/*
 * Быстрый путь: оба значения малые. Модули не больше 2^53 - 1, поэтому сумма и
 * разность считаются в int64_t без переполнения. Произведение сначала
 * считается в double: если точное произведение не больше 2^53 - 1, double
 * его не округляет, а если больше — округлённое тоже больше 2^53 - 1
 * (округление монотонно, 2^53 представимо). Так выход за предел виден без
 * __builtin_*_overflow, и код остаётся C99. Деление округляет вниз, как и
 * медленный путь. Отвечает false, если действие уходит в разряды.
 */
typedef enum fl_small_op {
  FL_SMALL_ADD,
  FL_SMALL_SUB,
  FL_SMALL_MUL,
  FL_SMALL_DIV,
  FL_SMALL_MOD,
  FL_SMALL_NONE
} fl_small_op;

static bool fl_signed_small_do(fl_small_op op, fl_value left, fl_value right,
                               fl_value *out) {
  const int64_t a = fl_signed_small_int(left);
  const int64_t b = fl_signed_small_int(right);
  int64_t result = 0;
  switch (op) {
  case FL_SMALL_ADD:
    result = a + b;
    break;
  case FL_SMALL_SUB:
    result = a - b;
    break;
  case FL_SMALL_MUL: {
    const double product = (double)a * (double)b;
    if (product > 9007199254740991.0 || product < -9007199254740991.0) {
      return false;
    }
    result = a * b;
    break;
  }
  case FL_SMALL_DIV:
  case FL_SMALL_MOD: {
    int64_t quotient = 0;
    int64_t rest = 0;
    if (b == 0) {
      return false;
    }
    quotient = a / b;
    rest = a % b;
    if (rest != 0 && ((rest < 0) != (b < 0))) {
      quotient -= 1;
      rest += b;
    }
    result = op == FL_SMALL_DIV ? quotient : rest;
    break;
  }
  case FL_SMALL_NONE:
  default:
    return false;
  }
  if (!fl_signed_int_small(result)) {
    return false;
  }
  *out = fl_signed_of_int(result);
  return true;
}

static bool fl_signed_small_arith(const char *op, fl_value left, fl_value right,
                                  fl_value *out) {
  fl_small_op code = FL_SMALL_NONE;
  if (strcmp(op, "add") == 0) {
    code = FL_SMALL_ADD;
  } else if (strcmp(op, "sub") == 0) {
    code = FL_SMALL_SUB;
  } else if (strcmp(op, "mul") == 0) {
    code = FL_SMALL_MUL;
  } else if (strcmp(op, "div") == 0) {
    code = FL_SMALL_DIV;
  } else if (strcmp(op, "mod") == 0) {
    code = FL_SMALL_MOD;
  }
  return fl_signed_small_do(code, left, right, out);
}

/* Оба значения — малые точные целые со знаком: действие идёт сразу, без
   разбора имени действия и без цепочки вызовов через слова. */
static bool fl_signed_small_pair(fl_value left, fl_value right) {
  return left.tag == FL_WORD && right.tag == FL_WORD &&
         left.as.word.width == 0u && right.as.word.width == 0u &&
         left.as.word.digits == NULL && right.as.word.digits == NULL;
}

static fl_status fl_signed_arith(fl_ctx *ctx, const char *op, fl_value left,
                                 fl_value right, fl_value *out,
                                 fl_error *error) {
  double left_room[3];
  double right_room[3];
  fl_nat product;
  FL_TRY(fl_signed_pair(ctx, &left, &right, error));
  if (fl_signed_small(left) && fl_signed_small(right) &&
      fl_signed_small_arith(op, left, right, out)) {
    return FL_OK;
  }
  if (strcmp(op, "add") == 0) {
    return fl_signed_sum(ctx, left, right, false, out, error);
  }
  if (strcmp(op, "sub") == 0) {
    return fl_signed_sum(ctx, left, right, true, out, error);
  }
  if (strcmp(op, "mul") == 0) {
    FL_TRY(fl_nat_mul(ctx, fl_signed_nat(left, left_room),
                      fl_signed_nat(right, right_room), &product, error));
    *out = fl_signed_of_nat(product, left.as.word.sign != right.as.word.sign);
    return FL_OK;
  }
  if (strcmp(op, "div") == 0) {
    return fl_signed_divide(ctx, op, left, right, false, out, error);
  }
  if (strcmp(op, "mod") == 0) {
    return fl_signed_divide(ctx, op, left, right, true, out, error);
  }
  return fl_fail(ctx, error, FL_CODE_TYPE,
                 "над " FL_SIGNED_NAME " «%s» не определено", op);
}

static fl_status fl_signed_ordered(fl_ctx *ctx, fl_value left, fl_value right,
                                   int *order, fl_error *error) {
  FL_TRY(fl_signed_pair(ctx, &left, &right, error));
  *order = fl_signed_order(left, right);
  return FL_OK;
}

/* Равенство как у слов: с точным целым со знаком — по значению, с числом —
   только в пределах потолка точных чисел, с прочим — ложь. Запись однозначна:
   малое большому не равно никогда. */
static bool fl_signed_equal(fl_value left, fl_value right) {
  double number = 0.0;
  if (fl_signed_is(left) && fl_signed_is(right)) {
    size_t index = 0;
    if (left.as.word.sign != right.as.word.sign ||
        left.as.word.bits != right.as.word.bits ||
        fl_signed_small(left) != fl_signed_small(right)) {
      return false;
    }
    if (fl_signed_small(left)) {
      return true;
    }
    for (index = 0; index < (size_t)left.as.word.bits; index += 1u) {
      if (left.as.word.digits[index] != right.as.word.digits[index]) {
        return false;
      }
    }
    return true;
  }
  if (left.tag == FL_NUMBER) {
    return fl_signed_exact(right, &number) && number == left.as.number;
  }
  if (right.tag == FL_NUMBER) {
    return fl_signed_exact(left, &number) && number == right.as.number;
  }
  return false;
}

static bool fl_exact_fraction(fl_value value) {
  return value.tag == FL_LIST && value.as.list.count == 2 &&
         fl_exact_digits(value.as.list.items[0]) &&
         fl_exact_digits(value.as.list.items[1]);
}

static fl_status fl_frac_parts(fl_ctx *ctx, fl_value value, fl_nat *top,
                               fl_nat *bottom, fl_error *error) {
  FL_TRY(fl_nat_canon(ctx, value.as.list.items[0], top, error));
  return fl_nat_canon(ctx, value.as.list.items[1], bottom, error);
}

static fl_status fl_frac_value(fl_ctx *ctx, fl_nat top, fl_nat bottom,
                               fl_value *out, fl_error *error) {
  fl_value *items = NULL;
  fl_nat common;
  fl_nat reduced_top;
  fl_nat reduced_bottom;
  fl_nat rest;
  FL_TRY(fl_list_alloc(ctx, 2, &items, error));
  if (top.n == 0) {
    FL_TRY(fl_nat_room(ctx, 1, &reduced_bottom, error));
    reduced_bottom.d[0] = 1.0;
    reduced_bottom.n = 1;
    FL_TRY(fl_nat_value(ctx, top, &items[0], error));
    FL_TRY(fl_nat_value(ctx, reduced_bottom, &items[1], error));
    *out = fl_list(items, 2);
    return FL_OK;
  }
  FL_TRY(fl_nat_gcd(ctx, top, bottom, &common, error));
  FL_TRY(fl_nat_divmod(ctx, top, common, &reduced_top, &rest, error));
  FL_TRY(fl_nat_divmod(ctx, bottom, common, &reduced_bottom, &rest, error));
  FL_TRY(fl_nat_value(ctx, reduced_top, &items[0], error));
  FL_TRY(fl_nat_value(ctx, reduced_bottom, &items[1], error));
  *out = fl_list(items, 2);
  return FL_OK;
}

static const char *fl_frac_text(fl_ctx *ctx, fl_nat top, fl_nat bottom) {
  const char *upper = fl_nat_text(ctx, top);
  const char *lower = fl_nat_text(ctx, bottom);
  char *text =
      (char *)fl_arena_alloc(ctx->arena, strlen(upper) + strlen(lower) + 16);
  if (text == NULL) {
    return upper;
  }
  sprintf(text, "%s над %s", upper, lower);
  return text;
}

static fl_status fl_exact_add(fl_ctx *ctx, fl_value left, fl_value right,
                              fl_value *out, fl_error *error) {
  fl_nat a;
  fl_nat b;
  fl_nat sum;
  FL_TRY(fl_nat_canon(ctx, left, &a, error));
  FL_TRY(fl_nat_canon(ctx, right, &b, error));
  FL_TRY(fl_nat_add(ctx, a, b, &sum, error));
  return fl_nat_value(ctx, sum, out, error);
}

static fl_status fl_exact_sub(fl_ctx *ctx, fl_value left, fl_value right,
                              fl_value *out, fl_error *error) {
  fl_nat a;
  fl_nat b;
  fl_nat difference;
  FL_TRY(fl_nat_canon(ctx, left, &a, error));
  FL_TRY(fl_nat_canon(ctx, right, &b, error));
  if (fl_nat_cmp(a, b) < 0) {
    return fl_fail(ctx, error, FL_CODE_PROPERTY,
                   "точное целое ниже нуля значений не имеет: %s минус %s; "
                   "молчаливый ноль запрещён",
                   fl_nat_text(ctx, a), fl_nat_text(ctx, b));
  }
  FL_TRY(fl_nat_sub(ctx, a, b, &difference, error));
  return fl_nat_value(ctx, difference, out, error);
}

static fl_status fl_exact_mul(fl_ctx *ctx, fl_value left, fl_value right,
                              fl_value *out, fl_error *error) {
  fl_nat a;
  fl_nat b;
  fl_nat product;
  FL_TRY(fl_nat_canon(ctx, left, &a, error));
  FL_TRY(fl_nat_canon(ctx, right, &b, error));
  FL_TRY(fl_nat_mul(ctx, a, b, &product, error));
  return fl_nat_value(ctx, product, out, error);
}

static fl_status fl_exact_mod(fl_ctx *ctx, fl_value left, fl_value right,
                              fl_value *out, fl_error *error) {
  fl_nat a;
  fl_nat b;
  fl_nat quotient;
  fl_nat rest;
  FL_TRY(fl_nat_canon(ctx, left, &a, error));
  FL_TRY(fl_nat_canon(ctx, right, &b, error));
  if (b.n == 0) {
    return fl_fail(
        ctx, error, FL_CODE_PROPERTY,
        "остаток от нулевого точного целого не определён: %s остаток от 0",
        fl_nat_text(ctx, a));
  }
  FL_TRY(fl_nat_divmod(ctx, a, b, &quotient, &rest, error));
  return fl_nat_value(ctx, rest, out, error);
}

static fl_status fl_exact_compare(fl_ctx *ctx, fl_value left, fl_value right,
                                  int *out, fl_error *error) {
  fl_nat a;
  fl_nat b;
  FL_TRY(fl_nat_canon(ctx, left, &a, error));
  FL_TRY(fl_nat_canon(ctx, right, &b, error));
  *out = fl_nat_cmp(a, b);
  return FL_OK;
}

static fl_status fl_frac_add(fl_ctx *ctx, fl_value left, fl_value right,
                             fl_value *out, fl_error *error) {
  fl_nat a, b, c, d, ad, cb, top, bottom;
  FL_TRY(fl_frac_parts(ctx, left, &a, &b, error));
  FL_TRY(fl_frac_parts(ctx, right, &c, &d, error));
  FL_TRY(fl_nat_mul(ctx, a, d, &ad, error));
  FL_TRY(fl_nat_mul(ctx, c, b, &cb, error));
  FL_TRY(fl_nat_add(ctx, ad, cb, &top, error));
  FL_TRY(fl_nat_mul(ctx, b, d, &bottom, error));
  return fl_frac_value(ctx, top, bottom, out, error);
}

static fl_status fl_frac_sub(fl_ctx *ctx, fl_value left, fl_value right,
                             fl_value *out, fl_error *error) {
  fl_nat a, b, c, d, ad, cb, top, bottom;
  FL_TRY(fl_frac_parts(ctx, left, &a, &b, error));
  FL_TRY(fl_frac_parts(ctx, right, &c, &d, error));
  FL_TRY(fl_nat_mul(ctx, a, d, &ad, error));
  FL_TRY(fl_nat_mul(ctx, c, b, &cb, error));
  if (fl_nat_cmp(ad, cb) < 0) {
    return fl_fail(ctx, error, FL_CODE_PROPERTY,
                   "точное дробное ниже нуля значений не имеет: %s минус %s; "
                   "молчаливый ноль запрещён",
                   fl_frac_text(ctx, a, b), fl_frac_text(ctx, c, d));
  }
  FL_TRY(fl_nat_sub(ctx, ad, cb, &top, error));
  FL_TRY(fl_nat_mul(ctx, b, d, &bottom, error));
  return fl_frac_value(ctx, top, bottom, out, error);
}

static fl_status fl_frac_mul(fl_ctx *ctx, fl_value left, fl_value right,
                             fl_value *out, fl_error *error) {
  fl_nat a, b, c, d, top, bottom;
  FL_TRY(fl_frac_parts(ctx, left, &a, &b, error));
  FL_TRY(fl_frac_parts(ctx, right, &c, &d, error));
  FL_TRY(fl_nat_mul(ctx, a, c, &top, error));
  FL_TRY(fl_nat_mul(ctx, b, d, &bottom, error));
  return fl_frac_value(ctx, top, bottom, out, error);
}

static fl_status fl_frac_div(fl_ctx *ctx, fl_value left, fl_value right,
                             fl_value *out, fl_error *error) {
  fl_nat a, b, c, d, top, bottom;
  FL_TRY(fl_frac_parts(ctx, left, &a, &b, error));
  FL_TRY(fl_frac_parts(ctx, right, &c, &d, error));
  if (c.n == 0) {
    return fl_fail(ctx, error, FL_CODE_PROPERTY,
                   "деление на нулевую дробь не определено: %s делить на %s",
                   fl_frac_text(ctx, a, b), fl_frac_text(ctx, c, d));
  }
  FL_TRY(fl_nat_mul(ctx, a, d, &top, error));
  FL_TRY(fl_nat_mul(ctx, b, c, &bottom, error));
  return fl_frac_value(ctx, top, bottom, out, error);
}

static fl_status fl_frac_compare(fl_ctx *ctx, fl_value left, fl_value right,
                                 int *out, fl_error *error) {
  fl_nat a, b, c, d, ad, cb;
  FL_TRY(fl_frac_parts(ctx, left, &a, &b, error));
  FL_TRY(fl_frac_parts(ctx, right, &c, &d, error));
  FL_TRY(fl_nat_mul(ctx, a, d, &ad, error));
  FL_TRY(fl_nat_mul(ctx, c, b, &cb, error));
  *out = fl_nat_cmp(ad, cb);
  return FL_OK;
}

static fl_status fl_exact_order(fl_ctx *ctx, fl_value left, fl_value right,
                                bool *exact, int *out, fl_error *error) {
  *exact = true;
  if (fl_signed_small_pair(left, right)) {
    *out = fl_signed_order(left, right);
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_ordered(ctx, left, right, out, error);
  }
  if (fl_exact_fraction(left) && fl_exact_fraction(right)) {
    return fl_frac_compare(ctx, left, right, out, error);
  }
  if (fl_exact_digits(left) && fl_exact_digits(right)) {
    return fl_exact_compare(ctx, left, right, out, error);
  }
  *exact = false;
  return fl_order(ctx, left, right, error);
}

fl_status fl_b_integer_part(fl_ctx *ctx, fl_value value, fl_value *out,
                            fl_error *error) {
  fl_nat top;
  fl_nat bottom;
  fl_nat quotient;
  fl_nat rest;
  if (!fl_exact_fraction(value)) {
    return fl_fail(
        ctx, error, FL_CODE_BUILTIN_ARGS,
        "«целая часть»: аргумент должен быть точным дробным, получено %s",
        fl_type_name(ctx, value));
  }
  FL_TRY(fl_frac_parts(ctx, value, &top, &bottom, error));
  FL_TRY(fl_nat_divmod(ctx, top, bottom, &quotient, &rest, error));
  return fl_nat_value(ctx, quotient, out, error);
}

fl_status fl_add(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  if (fl_signed_small_pair(left, right) &&
      fl_signed_small_do(FL_SMALL_ADD, left, right, out)) {
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "add", left, right, out, error);
  }
  if (fl_exact_fraction(left) && fl_exact_fraction(right)) {
    return fl_frac_add(ctx, left, right, out, error);
  }
  if (fl_exact_digits(left) && fl_exact_digits(right)) {
    return fl_exact_add(ctx, left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "add", left, right, error));
  *out = fl_number(left.as.number + right.as.number);
  return FL_OK;
}

fl_status fl_sub(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  if (fl_signed_small_pair(left, right) &&
      fl_signed_small_do(FL_SMALL_SUB, left, right, out)) {
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "sub", left, right, out, error);
  }
  if (fl_exact_fraction(left) && fl_exact_fraction(right)) {
    return fl_frac_sub(ctx, left, right, out, error);
  }
  if (fl_exact_digits(left) && fl_exact_digits(right)) {
    return fl_exact_sub(ctx, left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "sub", left, right, error));
  *out = fl_number(left.as.number - right.as.number);
  return FL_OK;
}

fl_status fl_mul(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  if (fl_signed_small_pair(left, right) &&
      fl_signed_small_do(FL_SMALL_MUL, left, right, out)) {
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "mul", left, right, out, error);
  }
  if (fl_exact_fraction(left) && fl_exact_fraction(right)) {
    return fl_frac_mul(ctx, left, right, out, error);
  }
  if (fl_exact_digits(left) && fl_exact_digits(right)) {
    return fl_exact_mul(ctx, left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "mul", left, right, error));
  /* + 0.0: нулевое произведение, частное и остаток — +0, а не -0 (как у
     вычислителя flang и всех целей печати); прочие значения не меняются. */
  *out = fl_number(left.as.number * right.as.number + 0.0);
  return FL_OK;
}

fl_status fl_div(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  if (fl_signed_small_pair(left, right) &&
      fl_signed_small_do(FL_SMALL_DIV, left, right, out)) {
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "div", left, right, out, error);
  }
  if (fl_exact_fraction(left) && fl_exact_fraction(right)) {
    return fl_frac_div(ctx, left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "div", left, right, error));
  *out = fl_number(left.as.number / right.as.number + 0.0);
  return FL_OK;
}

fl_status fl_mod(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  if (fl_signed_small_pair(left, right) &&
      fl_signed_small_do(FL_SMALL_MOD, left, right, out)) {
    return FL_OK;
  }
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "mod", left, right, out, error);
  }
  if (fl_exact_digits(left) && fl_exact_digits(right)) {
    return fl_exact_mod(ctx, left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "mod", left, right, error));
  *out = fl_number(fmod(left.as.number, right.as.number) + 0.0);
  return FL_OK;
}

/* Порядок операций ядра: (процент / 100) * значение. Переставить множители
   нельзя — меняется последний бит мантиссы. */
fl_status fl_percent(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                     fl_error *error) {
  if (fl_word_any(left, right)) {
    return fl_word_arith(ctx, "percent", left, right, out, error);
  }
  FL_TRY(fl_numbers(ctx, "percent", left, right, error));
  *out = fl_number((left.as.number / 100.0) * right.as.number + 0.0);
  return FL_OK;
}

fl_status fl_gt(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                fl_error *error) {
  bool exact = false;
  int order = 0;
  FL_TRY(fl_exact_order(ctx, left, right, &exact, &order, error));
  *out = fl_flag(exact ? order > 0 : left.as.number > right.as.number);
  return FL_OK;
}

fl_status fl_lt(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                fl_error *error) {
  bool exact = false;
  int order = 0;
  FL_TRY(fl_exact_order(ctx, left, right, &exact, &order, error));
  *out = fl_flag(exact ? order < 0 : left.as.number < right.as.number);
  return FL_OK;
}

fl_status fl_gte(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  bool exact = false;
  int order = 0;
  FL_TRY(fl_exact_order(ctx, left, right, &exact, &order, error));
  *out = fl_flag(exact ? order >= 0 : left.as.number >= right.as.number);
  return FL_OK;
}

fl_status fl_lte(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                 fl_error *error) {
  bool exact = false;
  int order = 0;
  FL_TRY(fl_exact_order(ctx, left, right, &exact, &order, error));
  *out = fl_flag(exact ? order <= 0 : left.as.number <= right.as.number);
  return FL_OK;
}

/*
 * Слипнутся ли на стыке два знака в один. Правая строка, начинающаяся октетом
 * продолжения, прирастает к последнему знаку левой: два знака на входе, один на
 * выходе, и `длина (соединить а с б)` перестала бы равняться сумме длин.
 * Показать разницу представление не умеет, поэтому склейка ОТКАЗЫВАЕТ — тем же
 * видом отказа и по той же причине, по какой отказывает склейка половин
 * суррогатной пары у целей с UTF-16 (SPEC, раздел 5).
 */
static bool fl_shov_sliyaet_s(bool est_levoe, fl_value right) {
  return est_levoe && right.as.string.bytes > 0 &&
         ((unsigned char)right.as.string.utf8[0] & 0xC0u) == 0x80u;
}

static bool fl_shov_sliyaet(fl_value left, fl_value right) {
  return fl_shov_sliyaet_s(left.as.string.bytes > 0, right);
}

static fl_status fl_join_two(fl_ctx *ctx, fl_value left, fl_value right,
                             fl_value *out, fl_error *error) {
  char *data = NULL;
  const size_t bytes = left.as.string.bytes + right.as.string.bytes;
  if (fl_shov_sliyaet(left, right)) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                   "«соединить»: на стыке октет продолжения прирос бы к "
                   "последнему знаку левой "
                   "строки — два знака слились бы в один");
  }
  /* Склейка копирует оба слагаемых целиком: столько октетов и стоит. */
  fl_charge(ctx, bytes);
  data = (char *)fl_arena_alloc(ctx->arena, bytes + 1);
  if (data == NULL) {
    return fl_no_memory(error);
  }
  if (left.as.string.bytes > 0) {
    memcpy(data, left.as.string.utf8, left.as.string.bytes);
  }
  if (right.as.string.bytes > 0) {
    memcpy(data + left.as.string.bytes, right.as.string.utf8,
           right.as.string.bytes);
  }
  data[bytes] = '\0';
  *out = fl_text_borrow(data, bytes,
                        left.as.string.points + right.as.string.points);
  return FL_OK;
}

fl_status fl_concat(fl_ctx *ctx, fl_value left, fl_value right, fl_value *out,
                    fl_error *error) {
  if (left.tag != FL_STRING || right.tag != FL_STRING) {
    const char *left_name = fl_type_name(ctx, left);
    return fl_fail(ctx, error, FL_CODE_TYPE,
                   "«соединить» допустимо только для строк, получено %s и %s",
                   left_name, fl_type_name(ctx, right));
  }
  return fl_join_two(ctx, left, right, out, error);
}

/* ═════════════════════════ проверка аргументов ═════════════════════════ */

static fl_status fl_expect_string(fl_ctx *ctx, const char *name, fl_value value,
                                  const char *role, fl_error *error) {
  if (value.tag != FL_STRING) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: %s должна быть строкой, получено %s", name, role,
                   fl_type_name(ctx, value));
  }
  return FL_OK;
}

static fl_status fl_expect_number(fl_ctx *ctx, const char *name, fl_value value,
                                  const char *role, fl_error *error) {
  if (value.tag != FL_NUMBER) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: %s должно быть числом, получено %s", name, role,
                   fl_type_name(ctx, value));
  }
  return FL_OK;
}

static fl_status fl_expect_integer(fl_ctx *ctx, const char *name,
                                   fl_value value, const char *role,
                                   fl_error *error) {
  char text[FL_NUMBER_TEXT_MAX];
  FL_TRY(fl_expect_number(ctx, name, value, role, error));
  /* Number.isInteger: конечное и без дробной части. */
  if (!isfinite(value.as.number) || floor(value.as.number) != value.as.number) {
    fl_number_text(value.as.number, text);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: %s должно быть целым числом, получено %s", name, role,
                   text);
  }
  return FL_OK;
}

static fl_status fl_expect_list(fl_ctx *ctx, const char *name, fl_value value,
                                const char *role, fl_error *error) {
  if (value.tag != FL_LIST) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«%s»: %s должен быть списком, получено %s", name, role,
                   fl_type_name(ctx, value));
  }
  return FL_OK;
}

/* ═════════════════════════ встроенные формы ═════════════════════════ */

fl_status fl_b_dlina(fl_ctx *ctx, fl_value value, fl_value *out,
                     fl_error *error) {
  if (value.tag == FL_STRING) {
    *out = fl_number((double)value.as.string.points);
    return FL_OK;
  }
  if (value.tag == FL_LIST) {
    *out = fl_number((double)value.as.list.count);
    return FL_OK;
  }
  return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                 "«длина»: ожидается строка или список, получено %s",
                 fl_type_name(ctx, value));
}

fl_status fl_b_simvol(fl_ctx *ctx, fl_value index, fl_value text, fl_value *out,
                      fl_error *error) {
  double at = 0.0;
  size_t start = 0;
  size_t stop = 0;
  FL_TRY(fl_expect_integer(ctx, "символ", index, "индекс", error));
  FL_TRY(fl_expect_string(ctx, "символ", text, "строка", error));
  at = index.as.number - (double)FL_INDEX_BASE;
  if (at < 0.0 || at >= (double)text.as.string.points) {
    char number[FL_NUMBER_TEXT_MAX];
    fl_number_text(index.as.number, number);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«символ»: индекс %s вне строки длиной %lu", number,
                   (unsigned long)text.as.string.points);
  }
  /* `fl_utf8_offset` идёт по знакам от начала: до N-го знака ровно N шагов. */
  fl_charge(ctx, (size_t)at + 1);
  start = fl_utf8_offset(text.as.string.utf8, text.as.string.bytes, (size_t)at);
  stop =
      fl_utf8_offset(text.as.string.utf8, text.as.string.bytes, (size_t)at + 1);
  *out = fl_text_borrow(text.as.string.utf8 + start, stop - start, 1);
  return FL_OK;
}

fl_status fl_b_podstroka(fl_ctx *ctx, fl_value text, fl_value from, fl_value to,
                         fl_value *out, fl_error *error) {
  double start = 0.0;
  double end = 0.0;
  size_t first = 0;
  size_t last = 0;
  FL_TRY(fl_expect_string(ctx, "подстрока", text, "строка", error));
  FL_TRY(fl_expect_integer(ctx, "подстрока", from, "начало", error));
  FL_TRY(fl_expect_integer(ctx, "подстрока", to, "конец", error));
  start = from.as.number - (double)FL_INDEX_BASE;
  end = to.as.number;
  if (start < 0.0 || start > (double)text.as.string.points) {
    char number[FL_NUMBER_TEXT_MAX];
    fl_number_text(from.as.number, number);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«подстрока»: начало %s вне строки длиной %lu", number,
                   (unsigned long)text.as.string.points);
  }
  if (end < start || end > (double)text.as.string.points) {
    char first_text[FL_NUMBER_TEXT_MAX];
    char last_text[FL_NUMBER_TEXT_MAX];
    fl_number_text(to.as.number, last_text);
    fl_number_text(from.as.number, first_text);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«подстрока»: конец %s вне диапазона [%s, %lu]", last_text,
                   first_text, (unsigned long)text.as.string.points);
  }
  /* Оба края ищутся обходом от начала строки; дальний и определяет цену. */
  fl_charge(ctx, (size_t)end);
  first =
      fl_utf8_offset(text.as.string.utf8, text.as.string.bytes, (size_t)start);
  last = fl_utf8_offset(text.as.string.utf8, text.as.string.bytes, (size_t)end);
  *out = fl_text_borrow(text.as.string.utf8 + first, last - first,
                        (size_t)(end - start));
  return FL_OK;
}

fl_status fl_b_soedinit(fl_ctx *ctx, fl_value left, fl_value right,
                        fl_value *out, fl_error *error) {
  /* Две формы: «соединить строку с строкой» и «соединить список с
     разделителем». Различаем по типу первого аргумента — как builtins.mjs. */
  if (left.tag == FL_LIST) {
    size_t index = 0;
    size_t bytes = 0;
    size_t points = 0;
    char *data = NULL;
    size_t offset = 0;
    bool est_levoe = false;
    FL_TRY(fl_expect_string(ctx, "соединить", right, "разделитель", error));
    for (index = 0; index < left.as.list.count; index += 1) {
      const fl_value item = left.as.list.items[index];
      if (item.tag != FL_STRING) {
        return fl_fail(
            ctx, error, FL_CODE_BUILTIN_ARGS,
            "«соединить»: элемент %lu списка должен быть строкой, получено %s",
            (unsigned long)(index + 1), fl_type_name(ctx, item));
      }
      /* Проверяется КАЖДЫЙ стык, и разделитель — такой же стык, как элемент:
         иначе сумма длин перестала бы быть длиной склейки посередине списка. */
      if (index > 0 && fl_shov_sliyaet_s(est_levoe, right)) {
        return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                       "«соединить»: на стыке октет продолжения прирос бы к "
                       "последнему знаку "
                       "левой строки — два знака слились бы в один");
      }
      if (index > 0 && right.as.string.bytes > 0) {
        est_levoe = true;
      }
      if (fl_shov_sliyaet_s(est_levoe, item)) {
        return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                       "«соединить»: на стыке октет продолжения прирос бы к "
                       "последнему знаку "
                       "левой строки — два знака слились бы в один");
      }
      if (item.as.string.bytes > 0) {
        est_levoe = true;
      }
      bytes += item.as.string.bytes;
      points += item.as.string.points;
    }
    if (left.as.list.count > 1) {
      bytes += right.as.string.bytes * (left.as.list.count - 1);
      points += right.as.string.points * (left.as.list.count - 1);
    }
    /* Два прохода: по элементам (проверка стыков и сумма длин) и по октетам
       (копия). Заряд снимается один раз, за оба. */
    fl_charge(ctx, left.as.list.count + bytes);
    data = (char *)fl_arena_alloc(ctx->arena, bytes + 1);
    if (data == NULL) {
      return fl_no_memory(error);
    }
    for (index = 0; index < left.as.list.count; index += 1) {
      const fl_value item = left.as.list.items[index];
      if (index > 0 && right.as.string.bytes > 0) {
        memcpy(data + offset, right.as.string.utf8, right.as.string.bytes);
        offset += right.as.string.bytes;
      }
      if (item.as.string.bytes > 0) {
        memcpy(data + offset, item.as.string.utf8, item.as.string.bytes);
        offset += item.as.string.bytes;
      }
    }
    data[offset] = '\0';
    *out = fl_text_borrow(data, offset, points);
    return FL_OK;
  }
  FL_TRY(fl_expect_string(ctx, "соединить", left, "первая строка", error));
  FL_TRY(fl_expect_string(ctx, "соединить", right, "вторая строка", error));
  return fl_join_two(ctx, left, right, out, error);
}

static size_t fl_next_first(const char *haystack, size_t from, size_t limit,
                            const char *needle, size_t needle_bytes) {
  const char *hit = NULL;
  if (from >= limit) {
    return limit;
  }
  if (needle_bytes == 0 || haystack[from] == needle[0]) {
    return from;
  }
  hit = (const char *)memchr(haystack + from, (unsigned char)needle[0],
                             limit - from);
  return hit == NULL ? limit : (size_t)(hit - haystack);
}

/*
 * Поиск подстроки — ПО ЗНАКАМ, а не по октетам.
 *
 * Здесь стояло «UTF-8 самосинхронизирующийся, ложных срабатываний нет», и это
 * верно ровно до тех пор, пока обе строки — правильный UTF-8. Правильности
 * никто не обещал: октеты приезжают снаружи (`--args`, файл, процесс, кусок
 * TCP), и тогда байтовый поиск находит вхождение ПОСРЕДИ знака. Замер на
 * стволе: «мама» содержит октеты BC D0 — «да», хотя ни один знак «мамы» им не
 * равен и ни одна подстрока его не даёт; «мама» начинается с октета D0 — «да»,
 * хотя её первый знак «м»; «разделить» резало четырёхзначную «маму» на пять
 * кусков по половинке знака.
 *
 * Лекарство то же, каким целям с UTF-16 запретили резать суррогатную пару
 * (`$isBoundary` в печати JS): совпадение засчитывается, только если оба его
 * края стоят на границе знака. Два сравнения октета на найденное вхождение —
 * дешевле, чем обход строки, и включаются они только после удачного memcmp.
 */
static const char *fl_find(const char *haystack, size_t haystack_bytes,
                           const char *needle, size_t needle_bytes,
                           size_t *scanned) {
  size_t index = 0;
  size_t limit = 0;
  if (scanned != NULL) {
    *scanned = 0;
  }
  if (needle_bytes == 0) {
    return haystack;
  }
  if (needle_bytes > haystack_bytes) {
    return NULL;
  }
  limit = haystack_bytes - needle_bytes + 1;
  for (index = fl_next_first(haystack, 0, limit, needle, needle_bytes);
       index < limit; index = fl_next_first(haystack, index + 1, limit, needle,
                                            needle_bytes)) {
    if (memcmp(haystack + index, needle, needle_bytes) == 0 &&
        fl_utf8_starts(haystack, index) &&
        fl_utf8_boundary(haystack, haystack_bytes, index + needle_bytes)) {
      if (scanned != NULL) {
        /* Цена — не длина стога, а пройденная его часть: на раннем совпадении
           поиск обрывается, и заряжать за весь стог значило бы врать вверх. */
        *scanned = index + 1;
      }
      return haystack + index;
    }
  }
  if (scanned != NULL) {
    *scanned = limit;
  }
  return NULL;
}

/* Стоит ли разделитель на этом месте — та же мера, что у «содержит»: оба края
   вхождения обязаны стоять на границе знака, иначе кусок начинался бы половиной
   знака. Без этого «разделить» резало «маму» по одинокому октету D0 на пять
   кусков вместо одного. */
static bool fl_razdelit_zdes(fl_value text, fl_value separator, size_t index) {
  return memcmp(text.as.string.utf8 + index, separator.as.string.utf8,
                separator.as.string.bytes) == 0 &&
         fl_utf8_starts(text.as.string.utf8, index) &&
         fl_utf8_boundary(text.as.string.utf8, text.as.string.bytes,
                          index + separator.as.string.bytes);
}

/* Само разделение, без единой проверки: обе внешние формы («разделить» и её
   доказанный путь) проверяют своё и зовут это. Общее тело здесь потому, что
   расхождение двух копий алгоритма было бы расхождением ОТВЕТА, а не только
   сторожа. */
static fl_status fl_razdelit_kuski(fl_ctx *ctx, fl_value text,
                                   fl_value separator, fl_value *out,
                                   fl_error *error) {
  size_t count = 1;
  size_t index = 0;
  size_t start = 0;
  fl_value *items = NULL;
  const char *utf8 = text.as.string.utf8;
  const char *first = separator.as.string.utf8;
  const size_t step = separator.as.string.bytes;
  const size_t limit =
      step <= text.as.string.bytes ? text.as.string.bytes - step + 1 : 0;

  /* Строка читается ДВАЖДЫ: сперва счёт кусков, потом их нарезка. Заряд снят
     за оба прохода сразу — числа витков это не меняет, а места экономит. */
  fl_charge(ctx, text.as.string.bytes * 2);
  for (index = fl_next_first(utf8, 0, limit, first, step); index < limit;
       index = fl_next_first(utf8, index, limit, first, step)) {
    if (fl_razdelit_zdes(text, separator, index)) {
      count += 1;
      index += step;
    } else {
      index += 1;
    }
  }

  FL_TRY(fl_list_alloc(ctx, count, &items, error));
  count = 0;
  start = 0;
  for (index = fl_next_first(utf8, 0, limit, first, step); index < limit;
       index = fl_next_first(utf8, index, limit, first, step)) {
    if (fl_razdelit_zdes(text, separator, index)) {
      const char *piece = text.as.string.utf8 + start;
      const size_t bytes = index - start;
      items[count] = fl_text_borrow(piece, bytes, fl_utf8_points(piece, bytes));
      count += 1;
      index += separator.as.string.bytes;
      start = index;
    } else {
      index += 1;
    }
  }
  {
    const char *piece = text.as.string.utf8 + start;
    const size_t bytes = text.as.string.bytes - start;
    items[count] = fl_text_borrow(piece, bytes, fl_utf8_points(piece, bytes));
    count += 1;
  }
  *out = fl_list(items, count);
  return FL_OK;
}

fl_status fl_b_razdelit(fl_ctx *ctx, fl_value text, fl_value separator,
                        fl_value *out, fl_error *error) {
  FL_TRY(fl_expect_string(ctx, "разделить", text, "строка", error));
  FL_TRY(fl_expect_string(ctx, "разделить", separator, "разделитель", error));
  if (separator.as.string.bytes == 0) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                   "«разделить»: разделитель не может быть пустым");
  }
  return fl_razdelit_kuski(ctx, text, separator, out, error);
}

fl_status fl_b_razdelit_dokazano(fl_ctx *ctx, fl_value text, fl_value separator,
                                 fl_value *out, fl_error *error) {
  FL_TRY(fl_expect_string(ctx, "разделить", text, "строка", error));
  FL_TRY(fl_expect_string(ctx, "разделить", separator, "разделитель", error));
  return fl_razdelit_kuski(ctx, text, separator, out, error);
}

/*
 * Разложение строки в список односимвольных строк — по кодовым точкам.
 *
 * Куски не копируются: каждая строка списка одалживает байты исходной
 * (`fl_text_borrow`), потому что исходная строка живёт в той же арене и до
 * конца вызова никуда не денется. Список из n символов стоит поэтому одного
 * выделения на массив, а не n выделений на строки.
 *
 * Пустая строка даёт пустой список — так же, как в свидетеле.
 */
fl_status fl_b_simvoly(fl_ctx *ctx, fl_value text, fl_value *out,
                       fl_error *error) {
  size_t count = 0;
  size_t index = 0;
  size_t start = 0;
  fl_value *items = NULL;
  FL_TRY(fl_expect_string(ctx, "символы", text, "строка", error));

  /* Тоже два прохода по октетам: счёт кодовых точек и нарезка по ведущим. */
  fl_charge(ctx, text.as.string.bytes * 2);
  count = fl_utf8_points(text.as.string.utf8, text.as.string.bytes);
  if (count == 0) {
    *out = fl_list(NULL, 0);
    return FL_OK;
  }

  FL_TRY(fl_list_alloc(ctx, count, &items, error));
  count = 0;
  /* Ведущий байт кодовой точки — тот, у которого старшие два бита не 10.
     Встретив следующий ведущий, закрываем предыдущий символ. */
  for (index = 1; index <= text.as.string.bytes; index += 1) {
    const bool at_end = index == text.as.string.bytes;
    const bool leading =
        !at_end && ((unsigned char)text.as.string.utf8[index] & 0xC0u) != 0x80u;
    if (at_end || leading) {
      items[count] =
          fl_text_borrow(text.as.string.utf8 + start, index - start, 1);
      count += 1;
      start = index;
    }
  }
  *out = fl_list(items, count);
  return FL_OK;
}

/* «код символа»: кодовая точка первого символа строки.

   Декодер уже есть — тот же `fl_utf8_decode`, каким считаются пробелы в «к
   числу»; байт utf8[0] отдал бы первую восьмёрку бит, а не символ. */
fl_status fl_b_kod_simvola(fl_ctx *ctx, fl_value text, fl_value *out,
                           fl_error *error) {
  size_t width = 0;
  FL_TRY(fl_expect_string(ctx, "код символа", text, "строка", error));
  if (text.as.string.bytes == 0) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                   "«код символа»: строка пуста");
  }
  *out = fl_number((double)fl_utf8_decode(text.as.string.utf8,
                                          text.as.string.bytes, 0, &width));
  return FL_OK;
}

fl_status fl_b_kod_simvola_dokazano(fl_ctx *ctx, fl_value text, fl_value *out,
                                    fl_error *error) {
  size_t width = 0;
  FL_TRY(fl_expect_string(ctx, "код символа", text, "строка", error));
  *out = fl_number((double)fl_utf8_decode(text.as.string.utf8,
                                          text.as.string.bytes, 0, &width));
  return FL_OK;
}

/* «символ по коду»: строка ровно из одного символа.
 *
 * Обратной к `fl_utf8_decode` в рантайме не было, и здесь она выписана — четыре
 * ветки по длине записи, ровно те же границы, по которым декодер читает. Больше
 * ей нигде не нужно, поэтому она стоит внутри формы, а не рядом с декодером.
 *
 * Суррогат отвергается ДО кодирования. Записать его в UTF-8 технически можно —
 * три байта лягут, — но это была бы не UTF-8, а WTF-8, и строка перестала бы
 * быть тем, чем её объявляет `flang_runtime.h`: «строка — UTF-8, длина в байтах
 * и в кодовых точках». Тот же отказ дают все восемь целей.
 */
fl_status fl_b_simvol_po_kodu(fl_ctx *ctx, fl_value code, fl_value *out,
                              fl_error *error) {
  char buffer[4];
  size_t bytes = 0;
  unsigned long point = 0;
  FL_TRY(fl_expect_integer(ctx, "символ по коду", code, "код", error));
  if (code.as.number < 0.0 || code.as.number > 1114111.0) {
    char number[FL_NUMBER_TEXT_MAX];
    fl_number_text(code.as.number, number);
    return fl_fail(
        ctx, error, FL_CODE_BUILTIN_ARGS,
        "«символ по коду»: код %s вне диапазона Unicode [0, 1114111]", number);
  }
  if (code.as.number >= 55296.0 && code.as.number <= 57343.0) {
    char number[FL_NUMBER_TEXT_MAX];
    fl_number_text(code.as.number, number);
    return fl_fail(
        ctx, error, FL_CODE_BUILTIN_ARGS,
        "«символ по коду»: код %s — половина суррогатной пары, а не символ",
        number);
  }
  point = (unsigned long)code.as.number;
  if (point < 0x80ul) {
    buffer[0] = (char)point;
    bytes = 1;
  } else if (point < 0x800ul) {
    buffer[0] = (char)(0xC0ul | (point >> 6));
    buffer[1] = (char)(0x80ul | (point & 0x3Ful));
    bytes = 2;
  } else if (point < 0x10000ul) {
    buffer[0] = (char)(0xE0ul | (point >> 12));
    buffer[1] = (char)(0x80ul | ((point >> 6) & 0x3Ful));
    buffer[2] = (char)(0x80ul | (point & 0x3Ful));
    bytes = 3;
  } else {
    buffer[0] = (char)(0xF0ul | (point >> 18));
    buffer[1] = (char)(0x80ul | ((point >> 12) & 0x3Ful));
    buffer[2] = (char)(0x80ul | ((point >> 6) & 0x3Ful));
    buffer[3] = (char)(0x80ul | (point & 0x3Ful));
    bytes = 4;
  }
  return fl_text(ctx, buffer, bytes, out, error);
}

/* ─────────────────────────── «хеш256»: SHA-256 текста ───────────────────────
 *
 * FIPS 180-4, тот же алгоритм, что уже стоит в оболочке (`flang_repl.c`) для
 * адреса модуля и для отпечатка проверяльщика. Здесь он повторён потому, что
 * рантайм и оболочка — разные файлы печати: рантайм едет в КАЖДУЮ напечатанную
 * программу, а оболочка только в компилятор. Общего места для них нет, и
 * заводить его значило бы тянуть оболочку во всякую напечатанную программу.
 *
 * Что эта форма даёт языку: криптографический отпечаток БЕЗ битовых операций,
 * которых в языке нет вовсе. На flang тот же счёт написан
 * (`flang/stdlib/sha256.flang`, 889 строк) и стоит 21,6 мкс на байт —
 * в 31 000 раз дороже этого. Замер задачи 6754.
 *
 * Считается на `unsigned long`, а не на `uint32_t`: <stdint.h> в C99
 * обязателен, но точная ширина — нет. Отсюда маска `& 0xffffffffUL` после
 * каждого сложения и сдвига: на машине с 64-битным `long` перенос ушёл бы в
 * старшие биты и отпечаток разошёлся бы с `sha256sum` молча.
 */
static const unsigned long FL_SHA256_K[64] = {
    0x428a2f98UL, 0x71374491UL, 0xb5c0fbcfUL, 0xe9b5dba5UL, 0x3956c25bUL,
    0x59f111f1UL, 0x923f82a4UL, 0xab1c5ed5UL, 0xd807aa98UL, 0x12835b01UL,
    0x243185beUL, 0x550c7dc3UL, 0x72be5d74UL, 0x80deb1feUL, 0x9bdc06a7UL,
    0xc19bf174UL, 0xe49b69c1UL, 0xefbe4786UL, 0x0fc19dc6UL, 0x240ca1ccUL,
    0x2de92c6fUL, 0x4a7484aaUL, 0x5cb0a9dcUL, 0x76f988daUL, 0x983e5152UL,
    0xa831c66dUL, 0xb00327c8UL, 0xbf597fc7UL, 0xc6e00bf3UL, 0xd5a79147UL,
    0x06ca6351UL, 0x14292967UL, 0x27b70a85UL, 0x2e1b2138UL, 0x4d2c6dfcUL,
    0x53380d13UL, 0x650a7354UL, 0x766a0abbUL, 0x81c2c92eUL, 0x92722c85UL,
    0xa2bfe8a1UL, 0xa81a664bUL, 0xc24b8b70UL, 0xc76c51a3UL, 0xd192e819UL,
    0xd6990624UL, 0xf40e3585UL, 0x106aa070UL, 0x19a4c116UL, 0x1e376c08UL,
    0x2748774cUL, 0x34b0bcb5UL, 0x391c0cb3UL, 0x4ed8aa4aUL, 0x5b9cca4fUL,
    0x682e6ff3UL, 0x748f82eeUL, 0x78a5636fUL, 0x84c87814UL, 0x8cc70208UL,
    0x90befffaUL, 0xa4506cebUL, 0xbef9a3f7UL, 0xc67178f2UL};

static unsigned long fl_sha256_rotr(unsigned long value, unsigned by) {
  return ((value >> by) | (value << (32u - by))) & 0xffffffffUL;
}

static void fl_sha256_block(unsigned long *state, const unsigned char *block) {
  unsigned long w[64];
  unsigned long a = state[0];
  unsigned long b = state[1];
  unsigned long c = state[2];
  unsigned long d = state[3];
  unsigned long e = state[4];
  unsigned long f = state[5];
  unsigned long g = state[6];
  unsigned long h = state[7];
  size_t i = 0;
  for (i = 0; i < 16; i += 1) {
    w[i] = ((unsigned long)block[i * 4] << 24) |
           ((unsigned long)block[i * 4 + 1] << 16) |
           ((unsigned long)block[i * 4 + 2] << 8) |
           (unsigned long)block[i * 4 + 3];
  }
  for (i = 16; i < 64; i += 1) {
    const unsigned long s0 = fl_sha256_rotr(w[i - 15], 7) ^
                             fl_sha256_rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
    const unsigned long s1 = fl_sha256_rotr(w[i - 2], 17) ^
                             fl_sha256_rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
    w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffffUL;
  }
  for (i = 0; i < 64; i += 1) {
    const unsigned long S1 =
        fl_sha256_rotr(e, 6) ^ fl_sha256_rotr(e, 11) ^ fl_sha256_rotr(e, 25);
    const unsigned long ch = (e & f) ^ ((e ^ 0xffffffffUL) & g);
    const unsigned long t1 =
        (h + S1 + ch + FL_SHA256_K[i] + w[i]) & 0xffffffffUL;
    const unsigned long S0 =
        fl_sha256_rotr(a, 2) ^ fl_sha256_rotr(a, 13) ^ fl_sha256_rotr(a, 22);
    const unsigned long maj = (a & b) ^ (a & c) ^ (b & c);
    const unsigned long t2 = (S0 + maj) & 0xffffffffUL;
    h = g;
    g = f;
    f = e;
    e = (d + t1) & 0xffffffffUL;
    d = c;
    c = b;
    b = a;
    a = (t1 + t2) & 0xffffffffUL;
  }
  state[0] = (state[0] + a) & 0xffffffffUL;
  state[1] = (state[1] + b) & 0xffffffffUL;
  state[2] = (state[2] + c) & 0xffffffffUL;
  state[3] = (state[3] + d) & 0xffffffffUL;
  state[4] = (state[4] + e) & 0xffffffffUL;
  state[5] = (state[5] + f) & 0xffffffffUL;
  state[6] = (state[6] + g) & 0xffffffffUL;
  state[7] = (state[7] + h) & 0xffffffffUL;
}

/* «хеш256»: SHA-256 байтов строки, шестнадцатеричной записью строчными
   буквами — знак в знак то, что печатает `sha256sum` и `digest("hex")`.

   Строка языка — уже UTF-8 (`flang_runtime.h`), поэтому перекодировать нечего:
   хешируются ровно те байты, которыми строка и лежит. Оттого все девять целей
   и дают один отпечаток — каждая берёт UTF-8-байты своей строки. */
/* Сам счёт — отдельной функцией по УКАЗАТЕЛЮ И ДЛИНЕ, а не по полям значения:
   проверка вида здесь, арифметика там.
   Беду цели C++ это НЕ лечит, и врать об этом не надо: `g++ -flto -Werror`
   прослеживает поля аргумента до неинициализированного `fl_value
   args[FL_MAX_ARGS]` в прогонщике и валит сборку своим
   `-Wmaybe-uninitialized`. Встаёт она и на СУЩЕСТВУЮЩЕЙ форме `разделить`
   (проверено отдельной пробой), то есть заведена не здесь; обход назван самим
   напечатанным Makefile — `make CXXFLAGS='-std=c++20 -O2'`. */
static void fl_sha256_hex(const unsigned char *data, size_t bytes, char *hex) {
  unsigned long state[8];
  unsigned char block[64];
  size_t at = 0;
  size_t filled = 0;
  const unsigned long long bits = (unsigned long long)bytes * 8u;
  state[0] = 0x6a09e667UL;
  state[1] = 0xbb67ae85UL;
  state[2] = 0x3c6ef372UL;
  state[3] = 0xa54ff53aUL;
  state[4] = 0x510e527fUL;
  state[5] = 0x9b05688cUL;
  state[6] = 0x1f83d9abUL;
  state[7] = 0x5be0cd19UL;
  for (at = 0; at < bytes; at += 1) {
    block[filled] = data[at];
    filled += 1;
    if (filled == 64) {
      fl_sha256_block(state, block);
      filled = 0;
    }
  }
  block[filled] = 0x80u;
  filled += 1;
  if (filled > 56) {
    while (filled < 64) {
      block[filled] = 0u;
      filled += 1;
    }
    fl_sha256_block(state, block);
    filled = 0;
  }
  while (filled < 56) {
    block[filled] = 0u;
    filled += 1;
  }
  for (at = 0; at < 8; at += 1) {
    block[56 + at] = (unsigned char)((bits >> (8 * (7 - at))) & 0xffu);
  }
  fl_sha256_block(state, block);
  for (at = 0; at < 8; at += 1) {
    sprintf(hex + at * 8, "%08lx", state[at]);
  }
  hex[64] = '\0';
}

fl_status fl_b_hesh256(fl_ctx *ctx, fl_value text, fl_value *out,
                       fl_error *error) {
  char hex[65];
  const unsigned char *data = (const unsigned char *)"";
  size_t bytes = 0;
  FL_TRY(fl_expect_string(ctx, "хеш256", text, "строка", error));
  if (text.as.string.utf8 != NULL) {
    data = (const unsigned char *)text.as.string.utf8;
    bytes = text.as.string.bytes;
  }
  /* Работа пропорциональна длине входа, и счётчик шагов обязан это видеть:
     иначе предел шагов перестал бы ловить программу, которая хеширует мегабайты
     в цикле. */
  fl_charge(ctx, bytes + 1);
  fl_sha256_hex(data, bytes, hex);
  return fl_text(ctx, hex, 64, out, error);
}

fl_status fl_b_soderzhit(fl_ctx *ctx, fl_value left, fl_value right,
                         fl_value *out, fl_error *error) {
  if (left.tag == FL_LIST) {
    size_t index = 0;
    for (index = 0; index < left.as.list.count; index += 1) {
      if (fl_equal(left.as.list.items[index], right)) {
        fl_charge(ctx, index + 1);
        *out = fl_flag(true);
        return FL_OK;
      }
    }
    fl_charge(ctx, left.as.list.count);
    *out = fl_flag(false);
    return FL_OK;
  }
  {
    size_t scanned = 0;
    FL_TRY(fl_expect_string(ctx, "содержит", left, "строка или список", error));
    FL_TRY(
        fl_expect_string(ctx, "содержит", right, "искомая подстрока", error));
    *out = fl_flag(fl_find(left.as.string.utf8, left.as.string.bytes,
                           right.as.string.utf8, right.as.string.bytes,
                           &scanned) != NULL);
    fl_charge(ctx, scanned);
  }
  return FL_OK;
}

fl_status fl_b_nachinaetsya_s(fl_ctx *ctx, fl_value text, fl_value prefix,
                              fl_value *out, fl_error *error) {
  FL_TRY(fl_expect_string(ctx, "начинается с", text, "строка", error));
  FL_TRY(fl_expect_string(ctx, "начинается с", prefix, "префикс", error));
  /* Начало у префикса и у строки одно, поэтому левый край на границе знака
     всегда; сторожится правый — иначе «мама» начиналась бы с одинокого октета
     D0, то есть с половины своего первого знака. */
  /* Сравнивается ровно префикс, дальше строка не читается. */
  fl_charge(ctx, prefix.as.string.bytes);
  *out = fl_flag(prefix.as.string.bytes <= text.as.string.bytes &&
                 (prefix.as.string.bytes == 0 ||
                  (memcmp(text.as.string.utf8, prefix.as.string.utf8,
                          prefix.as.string.bytes) == 0 &&
                   fl_utf8_boundary(text.as.string.utf8, text.as.string.bytes,
                                    prefix.as.string.bytes))));
  return FL_OK;
}

/*
 * «к числу» — строгий разбор. Регулярное выражение интерпретатора
 * /^[+-]?(\d+(\.\d+)?|\.\d+)([eE][+-]?\d+)?$/u развёрнуто в проверку вручную:
 * тянуть regex.h ради одной строки нельзя (POSIX-регулярки не знают ни \d,
 * ни якорей в том же смысле), а «просто strtod» пропустил бы «0x10», «Infinity»
 * и «12abc» — то есть молча превратил бы мусор в значение.
 */
static bool fl_looks_like_number(const char *text, size_t bytes) {
  size_t index = 0;
  size_t digits = 0;
  if (bytes == 0) {
    return false;
  }
  if (text[0] == '+' || text[0] == '-') {
    index = 1;
  }
  while (index < bytes && text[index] >= '0' && text[index] <= '9') {
    index += 1;
    digits += 1;
  }
  if (index < bytes && text[index] == '.') {
    size_t fraction = 0;
    index += 1;
    while (index < bytes && text[index] >= '0' && text[index] <= '9') {
      index += 1;
      fraction += 1;
    }
    /* «1.» недопустимо: у целой части обязана быть дробная, если точка есть. */
    if (fraction == 0) {
      return false;
    }
    digits += fraction;
  }
  if (digits == 0) {
    return false;
  }
  if (index < bytes && (text[index] == 'e' || text[index] == 'E')) {
    size_t exponent = 0;
    index += 1;
    if (index < bytes && (text[index] == '+' || text[index] == '-')) {
      index += 1;
    }
    while (index < bytes && text[index] >= '0' && text[index] <= '9') {
      index += 1;
      exponent += 1;
    }
    if (exponent == 0) {
      return false;
    }
  }
  return index == bytes;
}

fl_status fl_b_k_chislu(fl_ctx *ctx, fl_value text, fl_value *out,
                        fl_error *error) {
  size_t start = 0;
  size_t stop = 0;
  size_t width = 0;
  char *copy = NULL;
  double number = 0.0;
  if (text.tag == FL_WORD) {
    return fl_word_to_number(ctx, text, out, error);
  }
  FL_TRY(fl_expect_string(ctx, "к числу", text, "строка", error));

  /* Пробелы с краёв и сама проверка вида числа читают строку целиком. */
  fl_charge(ctx, text.as.string.bytes);
  stop = text.as.string.bytes;
  while (start < stop) {
    const unsigned long code =
        fl_utf8_decode(text.as.string.utf8, stop, start, &width);
    if (!fl_js_space(code)) {
      break;
    }
    start += width;
  }
  while (stop > start) {
    /* Отступаем на начало последней кодовой точки. */
    size_t back = stop - 1;
    while (back > start &&
           ((unsigned char)text.as.string.utf8[back] & 0xC0u) == 0x80u) {
      back -= 1;
    }
    if (!fl_js_space(fl_utf8_decode(text.as.string.utf8, stop, back, &width))) {
      break;
    }
    stop = back;
  }

  if (!fl_looks_like_number(text.as.string.utf8 + start, stop - start)) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«к числу»: строка %s не является числом",
                   fl_quoted(ctx, text));
  }
  copy = (char *)fl_arena_alloc(ctx->arena, (stop - start) + 1);
  if (copy == NULL) {
    return fl_no_memory(error);
  }
  memcpy(copy, text.as.string.utf8 + start, stop - start);
  copy[stop - start] = '\0';
  errno = 0;
  number = strtod(copy, NULL);
  if (!isfinite(number)) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«к числу»: строка %s не является конечным числом",
                   fl_quoted(ctx, text));
  }
  *out = fl_number(number);
  return FL_OK;
}

/*
 * Отказ «к числу», ставший значением (builtins.mjs, «отказ, ставший
 * значением»).
 *
 * Разбор не повторяется: он один и тот же, и вызывается прямо здесь. Иначе
 * пришлось бы держать вторую копию правил разбора и второй набор текстов, и
 * первое же расхождение оказалось бы незамеченным — сравнивать было бы не с
 * чем. Здесь же текст отказа приходит ровно из `fl_b_k_chislu`.
 *
 * `inner` — свой fl_error, а не тот, что дан вызывающим: отказ разбора наружу
 * не идёт вовсе, эта форма отказать не может. Сообщение живёт в арене (его
 * строит fl_vformat), поэтому borrow-строкой брать его безопасно — арена та же.
 */
fl_status fl_b_k_chislu_ili_beda(fl_ctx *ctx, fl_value text, fl_value *out,
                                 fl_error *error) {
  static const char *const parsed_names[] = {"значение"};
  static const char *const failed_names[] = {"код", "сообщение"};
  fl_error inner;
  fl_value number = fl_nothing();
  fl_value failure[2];
  inner.code = NULL;
  inner.message = NULL;
  if (fl_b_k_chislu(ctx, text, &number, &inner) == FL_OK) {
    return fl_variant_new(ctx, "Разобрано", parsed_names, &number, 1, out,
                          error);
  }
  failure[0] =
      fl_text_static(inner.code == NULL ? FL_CODE_BUILTIN_ARGS : inner.code);
  failure[1] = fl_text_static(inner.message == NULL ? "" : inner.message);
  return fl_variant_new(ctx, "Не разобрано", failed_names, failure, 2, out,
                        error);
}

fl_status fl_b_k_stroke(fl_ctx *ctx, fl_value value, fl_value *out,
                        fl_error *error) {
  char text[FL_NUMBER_TEXT_MAX];
  switch (value.tag) {
  case FL_STRING:
    *out = value;
    return FL_OK;
  case FL_NUMBER: {
    /* Кратчайшая запись ищется пробами: snprintf плюс strtod на пробу. Это
       самая дорогая встроенная работа на один вызов, и до сих пор она шла
       счётчику бесплатно. */
    size_t probes = 0;
    fl_number_text_cost(value.as.number, text, &probes);
    fl_charge(ctx, probes);
    return fl_text(ctx, text, strlen(text), out, error);
  }
  case FL_FLAG:
    /* Признак печатается по-русски: поверхность языка знает «да» и «нет». */
    *out = fl_text_static(value.as.flag ? "да" : "нет");
    return FL_OK;
  case FL_NOTHING:
    *out = fl_text_static("ничто");
    return FL_OK;
  case FL_WORD:
    return fl_word_to_text(ctx, value, out, error);
  default:
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«к строке»: ожидается скаляр, получено %s",
                   fl_type_name(ctx, value));
  }
}

fl_status fl_b_pusto(fl_ctx *ctx, fl_value value, fl_value *out,
                     fl_error *error) {
  if (value.tag == FL_LIST) {
    *out = fl_flag(value.as.list.count == 0);
    return FL_OK;
  }
  if (value.tag == FL_STRING) {
    *out = fl_flag(value.as.string.points == 0);
    return FL_OK;
  }
  return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                 "«пусто»: ожидается строка или список, получено %s",
                 fl_type_name(ctx, value));
}

fl_status fl_b_golova(fl_ctx *ctx, fl_value value, fl_value *out,
                      fl_error *error) {
  FL_TRY(fl_expect_list(ctx, "голова", value, "аргумент", error));
  if (value.as.list.count == 0) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                   "«голова»: список пуст");
  }
  *out = value.as.list.items[0];
  return FL_OK;
}

fl_status fl_b_golova_dokazano(fl_ctx *ctx, fl_value value, fl_value *out,
                               fl_error *error) {
  FL_TRY(fl_expect_list(ctx, "голова", value, "аргумент", error));
  *out = value.as.list.items[0];
  return FL_OK;
}

/*
 * «элемент N в СПИСОК»: обращение к массиву, без обхода.
 *
 * Список в C — указатель на массив плюс счётчик (`fl_value.as.list`), поэтому
 * N-й элемент стоит одного сложения — столько же, сколько первый. Проверка
 * границ и текст отказа повторяют вычислитель дословно: они сверяются
 * дифференциально, и «похоже» тут не годится.
 */
fl_status fl_b_element(fl_ctx *ctx, fl_value index, fl_value list,
                       fl_value *out, fl_error *error) {
  double at = 0.0;
  FL_TRY(fl_expect_integer(ctx, "элемент", index, "индекс", error));
  FL_TRY(fl_expect_list(ctx, "элемент", list, "список", error));
  at = index.as.number - (double)FL_INDEX_BASE;
  if (at < 0.0 || at >= (double)list.as.list.count) {
    char number[FL_NUMBER_TEXT_MAX];
    fl_number_text(index.as.number, number);
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS,
                   "«элемент»: индекс %s вне списка длиной %lu", number,
                   (unsigned long)list.as.list.count);
  }
  *out = list.as.list.items[(size_t)at];
  return FL_OK;
}

fl_status fl_b_hvost(fl_ctx *ctx, fl_value value, fl_value *out,
                     fl_error *error) {
  FL_TRY(fl_expect_list(ctx, "хвост", value, "аргумент", error));
  if (value.as.list.count == 0) {
    return fl_fail(ctx, error, FL_CODE_BUILTIN_ARGS, "%s",
                   "«хвост»: список пуст");
  }
  *out = fl_list_slice(value, 1);
  return FL_OK;
}

fl_status fl_b_hvost_dokazano(fl_ctx *ctx, fl_value value, fl_value *out,
                              fl_error *error) {
  FL_TRY(fl_expect_list(ctx, "хвост", value, "аргумент", error));
  *out = fl_list_slice(value, 1);
  return FL_OK;
}

/*
 * ── «добавить»: удлинение списка за постоянное время ───────────────────────
 *
 * Прямая запись — выделить n+1 значений и скопировать n — верна, но в арене,
 * которая ничего не отдаёт до конца вызова, стоит ~16·n² байт на список,
 * собранный n вызовами: живёт не только последняя копия, а все. Под сборщиком
 * мусора этого не видно (`[...list, x]` в JS копирует ровно так же, но
 * промежуточные копии умирают сразу), здесь — видно: лексер компилятора на
 * 35 тысячах токенов требовал 19 ГБ.
 *
 * ── Почему одного `fl_arena_extend` мало ───────────────────────────────────
 * Напрашивается решение проще: раз арена умеет продлить последнюю выдачу,
 * пусть «добавить» её и продлевает. Померено — не работает, и вот числа
 * (20 000 «добавить», байт арены на элемент):
 *
 *   между «добавить» ничего не выделяется:  321 018 → 316 691  (−1.3%)
 *   между «добавить» выделяется значение:   379 882 → 379 882  (0%)
 *
 * Две причины, и обе неустранимы в рамках «продлить последнее». Первая —
 * последним оно почти никогда не бывает: список из чего-то состоит, и это
 * что-то строится перед тем, как попасть в список. Ровно так работает лексер,
 * и ровно поэтому вторая строка не сдвинулась ни на байт. Вторая — как только
 * массив перерастает кусок арены (64 КБ, то есть 2048 значений), он получает
 * кусок ровно по себе, и продлевать его некуда; поэтому и первая строка дала
 * процент, а не порядок.
 *
 * Работает другое: не продлевать по одной ячейке в конце, а брать запас
 * заранее — тогда между двумя «добавить» арена может выдать сколько угодно
 * чужого, ячейка всё равно наша. Продление на месте осталось, но как приятное
 * дополнение к запасу, а не как замена ему.
 *
 * ── Как это не ломает неизменяемость ───────────────────────────────────────
 * Массив выделяется с запасом, а «добавить» пишет в запас на месте.
 * Всё держится на одном инварианте, и он же — доказательство неизменяемости:
 *
 *   у массива с запасом есть общая на всех запись `fl_grow`, и занятая часть
 *   массива в ней — полуинтервал `[head, filled)`: `filled` только растёт,
 *   `head` только убывает.
 *
 * Занять ячейку `filled` разрешено единственному — тому списку, который в этом
 * массиве кончается ровно на ней (`начало + длина == filled`); после записи
 * `filled` становится больше на один. Ячейку `head − 1` занимает «приписать», и
 * тоже единственному — тому, кто в этом массиве НАЧИНАЕТСЯ ровно на `head`.
 * Значит:
 *
 *   • ячейка за концом списка пишется не более одного раза за всю жизнь
 *     арены — второе «добавить» к тому же значению видит `filled` дальше своего
 *     конца и уходит на копию; то же у «приписать» с `head`;
 *   • ячейки `head…filled−1` не трогаются вовсе.
 *
 * Отсюда старый список после «добавить» — тот же самый: та же длина, те же
 * элементы. Разветвление
 *
 *     пусть «а» равно (добавить 1 к «с»)   ← занимает ячейку n, filled = n+1
 *     пусть «б» равно (добавить 2 к «с»)   ← count = n ≠ filled → копия
 *
 * даёт два независимых списка, и ни один не портит «с».
 *
 * Запас удваивается, поэтому за все перевыделения арена отдаёт около 4n ячеек
 * вместо n²/2 — линейно по длине. А если массив ещё и последнее, что арена
 * выдала, запас продлевается прямо на месте (`fl_arena_extend`), и копий нет
 * вовсе: так идёт накопление в свёртке, где между двумя «добавить» не
 * выделяется ничего.
 */

/* Запас первого массива: списки чаще коротки, и платить за них страницей ни к
   чему. Дальше запас равен длине, то есть удваивается. */
#define FL_GROW_FIRST (size_t)4

fl_status fl_b_dobavit(fl_ctx *ctx, fl_value item, fl_value list, fl_value *out,
                       fl_error *error) {
  const size_t limit = ((size_t)-1) / sizeof(fl_value);
  fl_grow *grow = NULL;
  fl_value *items = NULL;
  size_t count = 0;
  size_t capacity = 0;
  size_t start = 0;

  FL_TRY(fl_expect_list(ctx, "добавить", list, "второй аргумент", error));
  count = list.as.list.count;
  grow = list.as.list.grow;
  /* Начало списка внутри массива: ноль у всех, кого собрал «добавить», и
     сдвинутое вперёд у тех, кого собрал «приписать». */
  if (grow != NULL) {
    start = (size_t)(list.as.list.items - grow->items);
  }

  /* Быстрый путь: ячейка за концом принадлежит этому массиву и свободна. */
  if (grow != NULL && grow->owner == ctx->arena &&
      start + count == grow->filled) {
    bool room = grow->filled < grow->capacity;
    if (!room && grow->capacity <= limit / 2) {
      /* Запас исчерпан, но массив может оказаться последней выдачей арены. */
      const size_t taken = grow->capacity * sizeof(fl_value);
      if (fl_arena_extend(ctx->arena, grow->items, taken, taken)) {
        grow->capacity += grow->capacity;
        room = true;
      }
    }
    if (room) {
      grow->items[grow->filled] = item;
      grow->filled += 1;
      *out = fl_list_grown(grow->items + start, count + 1, grow);
      return FL_OK;
    }
  }

  /* Медленный путь: копия с запасом — чтобы следующие «добавить» шли на месте.
     Запись запаса выделяется ПЕРЕД массивом, тогда массив остаётся последней
     выдачей арены и его ещё можно будет продлить, не копируя. */
  if (count >= limit) {
    return fl_no_memory(error);
  }
  capacity = count < FL_GROW_FIRST ? FL_GROW_FIRST : count;
  if (capacity > limit - count) {
    capacity = limit - count;
  }
  capacity += count; /* не меньше count + 1: выше count < limit */
  grow = (fl_grow *)fl_arena_alloc(ctx->arena, sizeof(fl_grow));
  if (grow == NULL) {
    return fl_no_memory(error);
  }
  FL_TRY(fl_list_alloc(ctx, capacity, &items, error));
  if (count > 0) {
    /* Заряд стоит ТОЛЬКО на медленном пути. Быстрый путь пишет одну ячейку за
       концом и стоит постоянного времени — зарядить его длиной значило бы
       оболгать «добавить» вверх и вернуть тот самый квадрат, ради снятия
       которого запас и заведён. */
    fl_charge_copy(ctx, count);
    memcpy(items, list.as.list.items, count * sizeof(fl_value));
  }
  items[count] = item;
  grow->owner = ctx->arena;
  grow->items = items;
  grow->head = 0;
  grow->filled = count + 1;
  grow->capacity = capacity;
  *out = fl_list_grown(items, count + 1, grow);
  return FL_OK;
}

/*
 * ── «приписать»: то же за постоянное время, только с другого конца ─────────
 *
 * Приписывание в начало — зеркало «добавить», и держится оно на той же записи
 * `fl_grow`: у массива есть запас СПЕРЕДИ, а `head` не даёт двум разным
 * спискам занять одну и ту же ячейку перед началом.
 *
 * Занять ячейку `head − 1` разрешено единственному — тому списку, который
 * начинается ровно на `head`; после записи `head` становится меньше на один.
 * Разветвление
 *
 *     пусть «а» равно (приписать 1 к «с»)   ← занимает ячейку head−1, head−−
 *     пусть «б» равно (приписать 2 к «с»)   ← начало «с» уже не равно head →
 * копия
 *
 * даёт два независимых списка, и ни один не портит «с» — доказательство то же,
 * что у «добавить», и другой половиной того же инварианта.
 *
 * ЧЕМ ЭТО ОТЛИЧАЕТСЯ ОТ «ДОБАВИТЬ». Ровно одним: продлить массив на месте
 * (`fl_arena_extend`) вперёд нельзя — арена умеет отменить только последнюю
 * выдачу, и растёт та в сторону старших адресов. Поэтому весь запас
 * «приписать» берёт заранее: копия кладётся в КОНЕЦ свежего массива, и всё
 * свободное место остаётся перед ней. Запас равен длине, то есть удваивается,
 * поэтому за все перевыделения арена отдаёт около 4n ячеек вместо n²/2.
 *
 * ЗАЧЕМ ЭТО ВООБЩЕ. До появления формы приписывание в начало писалось
 * свёрткой, дописывающей КАЖДЫЙ элемент хвоста в свежий накопитель. У неё
 * своя цена — линейная по длине на каждый вызов, — и на построении списка
 * спереди назад это давало квадрат там, где нужен один проход. Числа: в SPEC,
 * раздел «Стоимость встроенных форм», и в комментарии над проверкой
 * «приписывание в начало не стоит длины списка» (flang/test/builtins.test.mjs).
 */
fl_status fl_b_pripisat(fl_ctx *ctx, fl_value item, fl_value list,
                        fl_value *out, fl_error *error) {
  const size_t limit = ((size_t)-1) / sizeof(fl_value);
  fl_grow *grow = NULL;
  fl_value *items = NULL;
  size_t count = 0;
  size_t capacity = 0;
  size_t slack = 0;

  FL_TRY(fl_expect_list(ctx, "приписать", list, "второй аргумент", error));
  count = list.as.list.count;
  grow = list.as.list.grow;

  /* Быстрый путь: ячейка перед началом принадлежит этому массиву и свободна. */
  if (grow != NULL && grow->owner == ctx->arena && grow->head > 0 &&
      list.as.list.items == grow->items + grow->head) {
    grow->head -= 1;
    grow->items[grow->head] = item;
    *out = fl_list_grown(grow->items + grow->head, count + 1, grow);
    return FL_OK;
  }

  /* Медленный путь: копия в конец массива, весь запас — перед ней. */
  if (count >= limit) {
    return fl_no_memory(error);
  }
  slack = count < FL_GROW_FIRST ? FL_GROW_FIRST : count;
  if (slack > limit - count) {
    slack = limit - count;
  }
  capacity =
      count + slack; /* не меньше count + 1: выше count < limit, slack >= 1 */
  grow = (fl_grow *)fl_arena_alloc(ctx->arena, sizeof(fl_grow));
  if (grow == NULL) {
    return fl_no_memory(error);
  }
  FL_TRY(fl_list_alloc(ctx, capacity, &items, error));
  if (count > 0) {
    /* Как и у «добавить»: платит копия, а не запись в занятый заранее запас. */
    fl_charge_copy(ctx, count);
    memcpy(items + slack, list.as.list.items, count * sizeof(fl_value));
  }
  items[slack - 1] = item;
  grow->owner = ctx->arena;
  grow->items = items;
  grow->head = slack - 1;
  grow->filled = capacity;
  grow->capacity = capacity;
  *out = fl_list_grown(items + grow->head, count + 1, grow);
  return FL_OK;
}

fl_status fl_b_ostatok_ot(fl_ctx *ctx, fl_value left, fl_value right,
                          fl_value *out, fl_error *error) {
  FL_TRY(fl_expect_number(ctx, "остаток от", left, "делимое", error));
  FL_TRY(fl_expect_number(ctx, "остаток от", right, "делитель", error));
  *out = fl_number(fmod(left.as.number, right.as.number) + 0.0);
  return FL_OK;
}

fl_status fl_b_procentov_ot(fl_ctx *ctx, fl_value left, fl_value right,
                            fl_value *out, fl_error *error) {
  FL_TRY(fl_expect_number(ctx, "процентов от", left, "процент", error));
  FL_TRY(fl_expect_number(ctx, "процентов от", right, "значение", error));
  *out = fl_number((left.as.number / 100.0) * right.as.number + 0.0);
  return FL_OK;
}

/* ═════════════════════════ батут ═════════════════════════ */

/*
 * ── Область на ВИТОК батута ────────────────────────────────────────────────
 *
 * Без неё батут был дырой ровно того же вида, какую у свёртки закрывает
 * `fl_region_recycle`, и дырой куда крупнее. Свёртка печатается циклом C, и
 * область на вызов ей не помогала; батут — ТОЖЕ цикл C, а область у него одна
 * на всю раскрутку: её открывает обёртка компоненты сильной связности
 * («Печать батута» в flang/self/emit-c.flang) ПЕРЕД вызовом батута и закрывает
 * ПОСЛЕ. Значит мусор всех витков доживал до конца последнего.
 *
 * ── Улика, снятая замером, а не рассуждением ───────────────────────────────
 * Хвостовая рекурсия на самом языке, прогнанная интерпретатором:
 *
 *     тотальная функция «Счёт» принимает «сколько», «сумма» … убывает «сколько»
 *       если «сколько» равен 0 то «сумма» иначе «Счёт» от («сколько» минус 1) …
 *
 *   витков    пик до                 пик после     время до → после
 *   100 000    7,99 ГиБ               0,0135 ГиБ    12,7 с → 6,9 с
 *   200 000   15,98 ГиБ               0,0135 ГиБ    25,3 с → 13,5 с
 *   400 000   снят пределом 20 ГиБ    0,0135 ГиБ         — → 27,2 с
 *
 * То есть 84 килобайта на виток и рост строго линейный: считать в
 * интерпретаторе миллион витков было нельзя ни на какой машине. После правки
 * пик от числа витков НЕ ЗАВИСИТ ВОВСЕ — одно и то же число на всех четырёх
 * замерах, — а время вдвое МЕНЬШЕ: арена перестала покупать у malloc гигабайты
 * кусков. Пик снимался ядром (`memory.peak` контрольной группы), а не `ps`: тот
 * на этих же прогонах занижал вдвое.
 *
 * Обход стека при пике `flang check flang/stdlib/scram.flang` показывал ровно
 * это место: `fl_record_new` ← «Положить» ← «Вычислить пусть» ← «Шаг машины» ←
 * «Виток»(шаг) ← `fl_trampoline`. Интерпретатор — сам батут, и каждый его виток
 * складывал в арену новую обстановку.
 *
 * ── Довод законности ───────────────────────────────────────────────────────
 * Тот же, что у свёртки, и виден он прямо в цикле ниже. После отскока живы
 * РОВНО `bounce.args`: значения flang неизменяемы, замыканий нет, ссылок наружу
 * нет, а `buffer` перед откатом уже переписан отскоком. Входные `args`
 * вызывающего лежат НИЖЕ отметки, снятой на входе в батут, и откат их не
 * трогает. `*result` на витке с отскоком не читает никто: значение отдаёт тот
 * шаг, который отскока не поставил, и после него отката уже нет.
 *
 * Отметка своя, а не обёрточная: обёртке её не передать, не поменяв подписи
 * батута у всех 144 компонент. Вложенность безобидна — `fl_region_open`
 * запоминает границу объемлющей области и возвращает её `fl_region_close`,
 * который здесь стоит на КАЖДОМ выходе, включая отказ (на отказе он не трогает
 * арену: текст диагностики лежит выше отметки).
 *
 * Бюджет витка — тот же `FL_REGION_LOOP_GAIN`, и по той же причине: хвостовая
 * рекурсия, накапливающая список через «добавить», обязана отказаться от
 * отката, иначе она потеряет хвостовой запас и выродится в копию на каждом
 * витке.
 *
 * ── ЛЕСТНИЦА ПОРОГА, И ОНА ЗАМЕРЕНА, А НЕ ПРИДУМАНА ────────────────────────
 * Первая редакция звала откат на КАЖДОМ витке, как это делает свёртка. Замер
 * той редакции (10 000 витков интерпретатором, 1 830 171 отскок): память
 * 0,80 ГиБ → 0,0084 ГиБ, а время 2,9 с → 20,4 с, то есть в семь раз дороже.
 * Счётчик показал, куда ушло: обмер обошёл 2 578 225 252 узла на 1 820 650
 * переложенных, — 1 400 узлов обмера на один отскок.
 *
 * Причина видна из устройства обмера: он бросает счёт, когда живое перерастает
 * бюджет (наросшее/16), НО наросшее после неудачи никуда не девается, и
 * следующий виток мерит то же самое ещё раз. Пока живое больше бюджета, обмер
 * повторяется на каждом отскоке и каждый раз доходит до бюджета.
 *
 * Поэтому порог ходит лестницей: промах — вдвое выше, попадание — вдвое ниже
 * сработавшего. Тогда обмер идёт геометрически редко, а порог сам садится туда,
 * где откат окупается (наросшее ≈ 16 × живое), — без единой новой постоянной.
 */
fl_status fl_trampoline(fl_ctx *ctx, fl_step step, const fl_value *args,
                        size_t count, const char *function, fl_value *result,
                        fl_error *error) {
  fl_arena *arena = ctx == NULL ? NULL : ctx->arena;
  fl_bounce bounce;
  fl_value buffer[FL_MAX_TAIL_ARGS];
  fl_value carried = fl_nothing();
  fl_mark mark;
  fl_status status = FL_OK;
  size_t index = 0;
  size_t grown = 0;
  size_t before = 0;
  /* Когда пробовать откат в следующий раз; про лестницу — над функцией. */
  size_t porog = (size_t)FL_REGION_MIN;
  for (index = 0; index < FL_MAX_TAIL_ARGS; index += 1) {
    buffer[index] = index < count ? args[index] : fl_nothing();
  }
  mark = fl_region_open(ctx);
  for (;;) {
    bounce.next = NULL;
    for (index = 0; index < FL_MAX_TAIL_ARGS; index += 1) {
      bounce.args[index] = fl_nothing();
    }
    status = step(ctx, buffer, &bounce, result, error);
    if (status != FL_OK) {
      fl_memory_guest(buffer, FL_MAX_TAIL_ARGS);
      break;
    }
    if (bounce.next == NULL) {
      break;
    }
    /* Отскок — виток: «Чётное»/«Нечётное» друг на друге идут в постоянной
       глубине, и без этого счётчика незавершающаяся пара крутилась бы вечно. */
    status = fl_tick(ctx, function, error);
    if (status != FL_OK) {
      break;
    }
    step = bounce.next;
    for (index = 0; index < FL_MAX_TAIL_ARGS; index += 1) {
      buffer[index] = bounce.args[index];
    }
    if (arena == NULL) {
      continue;
    }
    grown = arena->handed - mark.handed;
    if (grown < porog) {
      continue;
    }
    /*
     * Доводы витка перекладываются ОДНИМ значением: список поверх `buffer` без
     * единого выделения — обмер и перекладка читают его как всякий список, а
     * лежит он на стеке, то есть переживает откат по построению.
     */
    before = arena->handed;
    carried = fl_list(buffer, FL_MAX_TAIL_ARGS);
    status = fl_region_recycle(ctx, mark, &carried, error);
    if (status != FL_OK) {
      break;
    }
    if (arena->handed < before) {
      /* Откат состоялся: доводы теперь лежат копией, её и берём. Порог вниз —
         вдвое ниже сработавшего, чтобы следующий цикл нашёл своё место за один
         промах, а не за всю лестницу снизу. */
      if (carried.tag == FL_LIST && carried.as.list.count == FL_MAX_TAIL_ARGS) {
        for (index = 0; index < FL_MAX_TAIL_ARGS; index += 1) {
          buffer[index] = carried.as.list.items[index];
        }
      }
      porog =
          grown / 2 < (size_t)FL_REGION_MIN ? (size_t)FL_REGION_MIN : grown / 2;
    } else {
      /* Область отказалась: живого больше бюджета. Пробовать на следующем витке
         снова значит платить обмером за тот же отказ — порог вверх вдвое. */
      porog = grown > ((size_t)-1) / 2 ? (size_t)-1 : grown * 2;
    }
  }
  return fl_region_close(ctx, mark, status, result, error);
}

#ifndef FL_MEMO_BIG
#define FL_MEMO_BIG (size_t)4096
#endif
#ifndef FL_MEMO_PINS
#define FL_MEMO_PINS 64
#endif
#ifndef FL_MEMO_PIN_MIN
#define FL_MEMO_PIN_MIN (size_t)(1024u * 1024u)
#endif
#ifndef FL_MEMO_BLOCK
#define FL_MEMO_BLOCK (size_t)(4u * 1024u * 1024u)
#endif
#ifndef FL_MEMO_CAP
#define FL_MEMO_CAP                                                            \
  ((size_t)-1 / 2u > (size_t)0xFFFFFFFFul ? (size_t)4u * 1024u * 1024u * 1024u \
                                          : (size_t)512u * 1024u * 1024u)
#endif
#define FL_MEMO_TALLIES 16
#define FL_MEMO_OFF 0
#define FL_MEMO_STORE 1
#define FL_MEMO_AUDIT 2
#define FL_MEMO_PASS 3

typedef struct fl_memo_entry {
  unsigned long long hash;
  const unsigned char *key;
  size_t key_bytes;
  fl_value value;
  size_t steps;
  size_t copied;
  size_t span;
  bool counted;
} fl_memo_entry;

typedef struct fl_memo_blob {
  unsigned long long hash;
  const unsigned char *bytes;
  size_t size;
  size_t id;
} fl_memo_blob;

typedef struct fl_memo_pin {
  const fl_arena *arena;
  fl_tag tag;
  const void *address;
  size_t count;
  size_t id;
  size_t size;
} fl_memo_pin;

typedef struct fl_memo_carry {
  fl_memo_pin pin;
  const void *staged;
  const void *settled;
} fl_memo_carry;

typedef struct fl_memo_name {
  unsigned long long hash;
  const char *text;
} fl_memo_name;

typedef struct fl_memo_tally {
  const char *function;
  unsigned long long calls;
  unsigned long long hits;
  unsigned long long misses;
  unsigned long long kept;
  unsigned long long over_steps;
  unsigned long long over_depth;
  unsigned long long unkept;
  unsigned long long audited;
} fl_memo_tally;

typedef struct fl_memo_buffer {
  unsigned char *data;
  size_t size;
  size_t capacity;
  bool failed;
} fl_memo_buffer;

typedef struct fl_memo_state {
  int ready;
  const fl_arena *owner;
  bool enabled;
  bool audit;
  bool full;
  size_t cap;
  size_t spent;
  char *block;
  size_t block_used;
  size_t block_size;
  fl_memo_entry *entries;
  size_t entry_slots;
  size_t entry_count;
  fl_memo_blob *blobs;
  size_t blob_slots;
  size_t blob_count;
  fl_memo_name *names;
  size_t name_slots;
  size_t name_count;
  fl_memo_pin pins[FL_MEMO_PINS];
  fl_memo_carry carries[FL_MEMO_PINS];
  size_t carry_count;
  fl_memo_tally tallies[FL_MEMO_TALLIES];
  size_t tally_count;
  fl_memo_buffer key;
  fl_memo_buffer left;
  fl_memo_buffer right;
  const char *stats;
  unsigned long long pins_made;
  unsigned long long pins_used;
  unsigned long long pins_dropped;
} fl_memo_state;

static fl_memo_state fl_memo;

static unsigned long long fl_memo_hash(const unsigned char *bytes,
                                       size_t size) {
  unsigned long long hash = 14695981039346656037ULL ^ (unsigned long long)size;
  size_t index = 0;
  while (index + 8u <= size) {
    unsigned long long word = 0;
    memcpy(&word, bytes + index, 8u);
    hash = (hash ^ word) * 1099511628211ULL;
    hash ^= hash >> 29;
    index += 8u;
  }
  while (index < size) {
    hash = (hash ^ bytes[index]) * 1099511628211ULL;
    index += 1u;
  }
  hash ^= hash >> 32;
  hash *= 0x9E3779B97F4A7C15ULL;
  hash ^= hash >> 29;
  return hash;
}

static void fl_memo_reserve(fl_memo_buffer *buffer, size_t more) {
  size_t want = 0;
  unsigned char *grown = NULL;
  if (buffer->failed) {
    return;
  }
  if (more > (size_t)-1 - buffer->size) {
    buffer->failed = true;
    return;
  }
  want = buffer->size + more;
  if (want <= buffer->capacity) {
    return;
  }
  if (want < 4096u) {
    want = 4096u;
  }
  if (want < buffer->capacity * 2u) {
    want = buffer->capacity * 2u;
  }
  grown = (unsigned char *)realloc(buffer->data, want);
  if (grown == NULL) {
    buffer->failed = true;
    return;
  }
  buffer->data = grown;
  buffer->capacity = want;
}

static void fl_memo_put(fl_memo_buffer *buffer, const void *bytes,
                        size_t size) {
  fl_memo_reserve(buffer, size);
  if (buffer->failed || size == 0) {
    return;
  }
  memcpy(buffer->data + buffer->size, bytes, size);
  buffer->size += size;
}

static void fl_memo_put_byte(fl_memo_buffer *buffer, unsigned char byte) {
  fl_memo_put(buffer, &byte, 1u);
}

static void fl_memo_put_size(fl_memo_buffer *buffer, size_t size) {
  unsigned long long wide = (unsigned long long)size;
  fl_memo_put(buffer, &wide, sizeof wide);
}

static void fl_memo_put_text(fl_memo_buffer *buffer, const char *text) {
  const size_t size = text == NULL ? 0 : strlen(text);
  fl_memo_put_size(buffer, size);
  fl_memo_put(buffer, text, size);
}

static void fl_memo_write(fl_memo_buffer *buffer, fl_value value) {
  size_t index = 0;
  fl_memo_put_byte(buffer, (unsigned char)value.tag);
  switch (value.tag) {
  case FL_NUMBER:
    fl_memo_put(buffer, &value.as.number, sizeof value.as.number);
    break;
  case FL_FLAG:
    fl_memo_put_byte(buffer, value.as.flag ? 1u : 0u);
    break;
  case FL_STRING:
    fl_memo_put_size(buffer, value.as.string.bytes);
    fl_memo_put(buffer, value.as.string.utf8, value.as.string.bytes);
    break;
  case FL_LIST:
    fl_memo_put_size(buffer, value.as.list.count);
    for (index = 0; index < value.as.list.count && !buffer->failed;
         index += 1) {
      fl_memo_write(buffer, value.as.list.items[index]);
    }
    break;
  case FL_RECORD:
    fl_memo_put_size(buffer, value.as.record->count);
    for (index = 0; index < value.as.record->count && !buffer->failed;
         index += 1) {
      fl_memo_put_text(buffer, value.as.record->fields[index].name);
      fl_memo_write(buffer, value.as.record->fields[index].value);
    }
    break;
  case FL_VARIANT:
    fl_memo_put_text(buffer, value.as.variant->name);
    fl_memo_put_size(buffer, value.as.variant->count);
    for (index = 0; index < value.as.variant->count && !buffer->failed;
         index += 1) {
      fl_memo_put_text(buffer, value.as.variant->fields[index].name);
      fl_memo_write(buffer, value.as.variant->fields[index].value);
    }
    break;
  case FL_WORD:
    fl_memo_put_byte(buffer, value.as.word.width);
    fl_memo_put_byte(buffer, value.as.word.sign ? 1u : 0u);
    if (value.as.word.width == 0u) {
      /* Точное целое со знаком: число разрядов, за ним сами разряды. Малое
         значение пишется теми же разрядами, что и до быстрого пути: ключ
         кеша и запись на диске от записи значения в памяти не зависят. */
      double room[3];
      const fl_nat nat = fl_signed_nat(value, room);
      const uint64_t count = (uint64_t)nat.n;
      fl_memo_put(buffer, &count, sizeof count);
      if (nat.n > 0u) {
        fl_memo_put(buffer, nat.d, nat.n * sizeof(double));
      }
      break;
    }
    fl_memo_put(buffer, &value.as.word.bits, sizeof value.as.word.bits);
    break;
  case FL_NOTHING:
  default:
    break;
  }
}

static void *fl_memo_take(size_t size) {
  void *block = NULL;
  size = fl_round_up(size == 0 ? 1u : size);
  if (fl_memo.full) {
    return NULL;
  }
  if (fl_memo.block == NULL || fl_memo.block_size - fl_memo.block_used < size) {
    size_t fresh = size > FL_MEMO_BLOCK ? size : FL_MEMO_BLOCK;
    if (fl_memo.spent > fl_memo.cap || fresh > fl_memo.cap - fl_memo.spent ||
        !fl_memory_buy(fresh)) {
      fl_memo.full = true;
      return NULL;
    }
    fl_memo.block = (char *)malloc(fresh);
    if (fl_memo.block == NULL) {
      fl_memory_sell(fresh);
      fl_memo.full = true;
      return NULL;
    }
    fl_memo.spent += fresh;
    fl_memo.block_size = fresh;
    fl_memo.block_used = 0;
  }
  block = fl_memo.block + fl_memo.block_used;
  fl_memo.block_used += size;
  return block;
}

static void *fl_memo_table(size_t slots, size_t width) {
  void *table = NULL;
  const size_t bytes = slots * width;
  if (fl_memo.spent > fl_memo.cap || bytes > fl_memo.cap - fl_memo.spent ||
      !fl_memory_buy(bytes)) {
    fl_memo.full = true;
    return NULL;
  }
  table = calloc(slots, width);
  if (table == NULL) {
    fl_memory_sell(bytes);
    fl_memo.full = true;
    return NULL;
  }
  fl_memo.spent += bytes;
  return table;
}

static void fl_memo_untable(void *table, size_t slots, size_t width) {
  if (table == NULL) {
    return;
  }
  free(table);
  fl_memo.spent -= slots * width;
  fl_memory_sell(slots * width);
}

static size_t fl_memo_env_size(const char *name, size_t fallback) {
  const char *text = getenv(name);
  char *end = NULL;
  unsigned long long parsed = 0;
  if (text == NULL || text[0] == '\0') {
    return fallback;
  }
  parsed = strtoull(text, &end, 10);
  if (end == text) {
    return fallback;
  }
  return (size_t)parsed;
}

static void fl_memo_report(void) {
  FILE *out = NULL;
  size_t index = 0;
  if (fl_memo.stats == NULL) {
    return;
  }
  out = fopen(fl_memo.stats, "a");
  if (out == NULL) {
    return;
  }
  for (index = 0; index < fl_memo.tally_count; index += 1) {
    const fl_memo_tally *tally = &fl_memo.tallies[index];
    fprintf(out,
            "memo\t%s\tcalls %llu\thits %llu\tmisses %llu\tkept "
            "%llu\tover-steps %llu\tover-depth %llu\tunkept %llu"
            "\taudited %llu\n",
            tally->function, tally->calls, tally->hits, tally->misses,
            tally->kept, tally->over_steps, tally->over_depth, tally->unkept,
            tally->audited);
  }
  fprintf(out,
          "memo-bytes\t%llu\tcap %llu\tfull %d\tentries %llu\tblobs %llu\tpins "
          "%llu\tpin-hits %llu\tpin-drops %llu\n",
          (unsigned long long)fl_memo.spent, (unsigned long long)fl_memo.cap,
          fl_memo.full ? 1 : 0, (unsigned long long)fl_memo.entry_count,
          (unsigned long long)fl_memo.blob_count, fl_memo.pins_made,
          fl_memo.pins_used, fl_memo.pins_dropped);
  fclose(out);
}

void fl_memo_setup(int enabled, int audit, size_t cap) {
  fl_memo.ready = 1;
  fl_memo.enabled = enabled != 0;
  fl_memo.audit = audit != 0;
  fl_memo.cap = cap;
}

static void fl_memo_ready(void) {
  const char *on = NULL;
  const char *audit = NULL;
  size_t cap = FL_MEMO_CAP;
  if (fl_memo.ready) {
    return;
  }
  fl_memo.ready = 1;
  on = getenv("FLANG_MEMO");
  audit = getenv("FLANG_MEMO_AUDIT");
  fl_memo.enabled = !(on != NULL && strcmp(on, "0") == 0);
  fl_memo.audit = audit != NULL && strcmp(audit, "1") == 0;
  if (fl_memory_limit() != 0 && fl_memory_limit() / 8u < cap) {
    cap = fl_memory_limit() / 8u;
  }
  fl_memo.cap = fl_memo_env_size("FLANG_MEMO_BYTES", cap);
  fl_memo.stats = getenv("FLANG_MEMO_STATS");
  if (fl_memo.stats != NULL && fl_memo.stats[0] != '\0') {
    atexit(fl_memo_report);
  } else {
    fl_memo.stats = NULL;
  }
}

static size_t fl_memo_tally_of(const char *function) {
  size_t index = 0;
  for (index = 0; index < fl_memo.tally_count; index += 1) {
    if (fl_memo.tallies[index].function == function ||
        strcmp(fl_memo.tallies[index].function, function) == 0) {
      return index;
    }
  }
  if (fl_memo.tally_count < FL_MEMO_TALLIES) {
    memset(&fl_memo.tallies[fl_memo.tally_count], 0, sizeof(fl_memo_tally));
    fl_memo.tallies[fl_memo.tally_count].function = function;
    fl_memo.tally_count += 1;
    return fl_memo.tally_count - 1u;
  }
  return FL_MEMO_TALLIES - 1u;
}

static const void *fl_memo_address(fl_value value, size_t *count) {
  switch (value.tag) {
  case FL_STRING:
    *count = value.as.string.bytes;
    return value.as.string.utf8;
  case FL_LIST:
    *count = value.as.list.count;
    return value.as.list.items;
  case FL_RECORD:
    *count = value.as.record->count;
    return value.as.record;
  case FL_VARIANT:
    *count = value.as.variant->count;
    return value.as.variant;
  case FL_NOTHING:
  case FL_NUMBER:
  case FL_FLAG:
  default:
    *count = 0;
    return NULL;
  }
}

static bool fl_memo_owned(const fl_arena *arena, const void *address) {
  const fl_chunk *chunk = NULL;
  const char *point = (const char *)address;
  if (arena == NULL || address == NULL) {
    return false;
  }
  for (chunk = arena->chunks; chunk != NULL; chunk = chunk->next) {
    const char *base = fl_chunk_data((fl_chunk *)chunk);
    if (point >= base && point < base + chunk->used) {
      return true;
    }
  }
  return false;
}

static size_t fl_memo_pinned_id(const fl_arena *arena, fl_value value) {
  size_t count = 0;
  size_t index = 0;
  const void *address = NULL;
  if (arena == NULL || arena->memo_pins == 0) {
    return 0;
  }
  address = fl_memo_address(value, &count);
  if (address == NULL) {
    return 0;
  }
  for (index = 0; index < FL_MEMO_PINS; index += 1) {
    const fl_memo_pin *pin = &fl_memo.pins[index];
    if (pin->id != 0 && pin->arena == arena && pin->address == address &&
        pin->tag == value.tag && pin->count == count) {
      fl_memo.pins_used += 1;
      return pin->id;
    }
  }
  return 0;
}

static void fl_memo_pin_value(fl_arena *arena, fl_value value, size_t id,
                              size_t size) {
  size_t count = 0;
  size_t index = 0;
  const void *address = NULL;
  fl_memo_pin *pin = NULL;
  if (size < FL_MEMO_PIN_MIN) {
    return;
  }
  for (index = 0; index < FL_MEMO_PINS; index += 1) {
    fl_memo_pin *other = &fl_memo.pins[index];
    if (other->id == 0) {
      pin = other;
      break;
    }
    if (pin == NULL || other->size < pin->size) {
      pin = other;
    }
  }
  if (pin->id != 0 && (pin->size >= size || pin->arena != arena)) {
    return;
  }
  address = fl_memo_address(value, &count);
  if (address == NULL || !fl_memo_owned(arena, address)) {
    return;
  }
  if (pin->id == 0) {
    arena->memo_pins += 1;
  }
  pin->arena = arena;
  pin->tag = value.tag;
  pin->address = address;
  pin->count = count;
  pin->id = id;
  pin->size = size;
  fl_memo.pins_made += 1;
}

static void fl_memo_unpin(fl_arena *arena, const fl_chunk *from, size_t used) {
  size_t index = 0;
  if (arena == NULL || arena->memo_pins == 0) {
    return;
  }
  for (index = 0; index < FL_MEMO_PINS; index += 1) {
    fl_memo_pin *pin = &fl_memo.pins[index];
    bool drop = false;
    const fl_chunk *chunk = NULL;
    const char *point = (const char *)pin->address;
    if (pin->id == 0 || pin->arena != arena) {
      continue;
    }
    if (from == NULL) {
      drop = true;
    } else {
      const char *base = fl_chunk_data((fl_chunk *)from);
      if (point >= base + used && point < base + from->capacity) {
        drop = true;
      }
      for (chunk = from->next; chunk != NULL && !drop; chunk = chunk->next) {
        base = fl_chunk_data((fl_chunk *)chunk);
        if (point >= base && point < base + chunk->capacity) {
          drop = true;
        }
      }
    }
    if (drop) {
      pin->id = 0;
      pin->address = NULL;
      arena->memo_pins -= 1;
      fl_memo.pins_dropped += 1;
    }
  }
}

static bool fl_memo_carry_begin(const fl_arena *arena) {
  size_t index = 0;
  if (arena == NULL || arena->memo_pins == 0) {
    return false;
  }
  fl_memo.carry_count = 0;
  for (index = 0; index < FL_MEMO_PINS; index += 1) {
    const fl_memo_pin *pin = &fl_memo.pins[index];
    if (pin->id != 0 && pin->arena == arena) {
      fl_memo_carry *carry = &fl_memo.carries[fl_memo.carry_count];
      carry->pin = *pin;
      carry->staged = NULL;
      carry->settled = NULL;
      fl_memo.carry_count += 1;
    }
  }
  return fl_memo.carry_count != 0;
}

static void fl_memo_carry_note(int phase, fl_tag tag, const void *from,
                               const void *to) {
  size_t index = 0;
  for (index = 0; index < fl_memo.carry_count; index += 1) {
    fl_memo_carry *carry = &fl_memo.carries[index];
    if (carry->pin.tag != tag) {
      continue;
    }
    if (phase == 1 && carry->staged == NULL && carry->pin.address == from) {
      carry->staged = to;
    } else if (phase == 2 && carry->settled == NULL && carry->staged == from) {
      carry->settled = to;
    }
  }
}

static void fl_memo_carry_end(fl_arena *arena) {
  size_t index = 0;
  for (index = 0; index < fl_memo.carry_count; index += 1) {
    const fl_memo_carry *carry = &fl_memo.carries[index];
    fl_memo_pin *slot = NULL;
    size_t at = 0;
    if (carry->settled == NULL) {
      continue;
    }
    for (at = 0; at < FL_MEMO_PINS; at += 1) {
      fl_memo_pin *other = &fl_memo.pins[at];
      if (other->id == 0) {
        slot = other;
        break;
      }
      if (other->size < carry->pin.size &&
          (slot == NULL || other->size < slot->size)) {
        slot = other;
      }
    }
    if (slot == NULL) {
      continue;
    }
    if (slot->id == 0) {
      arena->memo_pins += 1;
    } else if (slot->arena != arena) {
      continue;
    }
    *slot = carry->pin;
    slot->arena = arena;
    slot->address = carry->settled;
  }
  fl_memo.carry_count = 0;
}

static bool fl_memo_grow_blobs(void) {
  fl_memo_blob *fresh = NULL;
  const size_t slots =
      fl_memo.blob_slots == 0 ? 1024u : fl_memo.blob_slots * 2u;
  size_t index = 0;
  fresh = (fl_memo_blob *)fl_memo_table(slots, sizeof(fl_memo_blob));
  if (fresh == NULL) {
    return false;
  }
  for (index = 0; index < fl_memo.blob_slots; index += 1) {
    const fl_memo_blob *old = &fl_memo.blobs[index];
    size_t at = 0;
    if (old->id == 0) {
      continue;
    }
    at = (size_t)(old->hash & (unsigned long long)(slots - 1u));
    while (fresh[at].id != 0) {
      at = (at + 1u) & (slots - 1u);
    }
    fresh[at] = *old;
  }
  fl_memo_untable(fl_memo.blobs, fl_memo.blob_slots, sizeof(fl_memo_blob));
  fl_memo.blobs = fresh;
  fl_memo.blob_slots = slots;
  return true;
}

static size_t fl_memo_intern(const unsigned char *bytes, size_t size,
                             bool *seen) {
  const unsigned long long hash = fl_memo_hash(bytes, size);
  size_t at = 0;
  unsigned char *copy = NULL;
  *seen = false;
  if (fl_memo.blob_slots != 0) {
    at = (size_t)(hash & (unsigned long long)(fl_memo.blob_slots - 1u));
    while (fl_memo.blobs[at].id != 0) {
      const fl_memo_blob *blob = &fl_memo.blobs[at];
      if (blob->hash == hash && blob->size == size &&
          memcmp(blob->bytes, bytes, size) == 0) {
        *seen = true;
        return blob->id;
      }
      at = (at + 1u) & (fl_memo.blob_slots - 1u);
    }
  }
  if ((fl_memo.blob_count + 1u) * 2u > fl_memo.blob_slots) {
    if (!fl_memo_grow_blobs()) {
      return 0;
    }
  }
  copy = (unsigned char *)fl_memo_take(size);
  if (copy == NULL) {
    return 0;
  }
  memcpy(copy, bytes, size);
  at = (size_t)(hash & (unsigned long long)(fl_memo.blob_slots - 1u));
  while (fl_memo.blobs[at].id != 0) {
    at = (at + 1u) & (fl_memo.blob_slots - 1u);
  }
  fl_memo.blob_count += 1;
  fl_memo.blobs[at].hash = hash;
  fl_memo.blobs[at].bytes = copy;
  fl_memo.blobs[at].size = size;
  fl_memo.blobs[at].id = fl_memo.blob_count;
  return fl_memo.blob_count;
}

static bool fl_memo_key(fl_arena *arena, const char *function,
                        const fl_value *args, size_t count) {
  size_t index = 0;
  fl_memo_buffer *key = &fl_memo.key;
  key->size = 0;
  key->failed = false;
  fl_memo_put_text(key, function);
  fl_memo_put_size(key, count);
  for (index = 0; index < count && !key->failed; index += 1) {
    size_t id = fl_memo_pinned_id(arena, args[index]);
    if (id == 0) {
      const size_t start = key->size;
      fl_memo_write(key, args[index]);
      if (key->failed) {
        return false;
      }
      if (key->size - start >= FL_MEMO_BIG) {
        bool seen = false;
        id = fl_memo_intern(key->data + start, key->size - start, &seen);
        if (id == 0) {
          return false;
        }
        fl_memo_pin_value(arena, args[index], id, key->size - start);
        key->size = start;
      }
    }
    if (id != 0) {
      fl_memo_put_byte(key, 0xFFu);
      fl_memo_put_size(key, id);
    }
  }
  return !key->failed;
}

static size_t fl_memo_lookup(unsigned long long hash, const unsigned char *key,
                             size_t size) {
  size_t at = 0;
  if (fl_memo.entry_slots == 0) {
    return (size_t)-1;
  }
  at = (size_t)(hash & (unsigned long long)(fl_memo.entry_slots - 1u));
  while (fl_memo.entries[at].key != NULL) {
    const fl_memo_entry *entry = &fl_memo.entries[at];
    if (entry->hash == hash && entry->key_bytes == size &&
        memcmp(entry->key, key, size) == 0) {
      return at;
    }
    at = (at + 1u) & (fl_memo.entry_slots - 1u);
  }
  return (size_t)-1;
}

static const char *fl_memo_name_of(const char *name) {
  size_t size = 0;
  unsigned long long hash = 0;
  size_t at = 0;
  char *copy = NULL;
  if (name == NULL) {
    return NULL;
  }
  size = strlen(name);
  hash = fl_memo_hash((const unsigned char *)name, size);
  if ((fl_memo.name_count + 1u) * 2u > fl_memo.name_slots) {
    const size_t slots =
        fl_memo.name_slots == 0 ? 256u : fl_memo.name_slots * 2u;
    fl_memo_name *fresh =
        (fl_memo_name *)fl_memo_table(slots, sizeof(fl_memo_name));
    size_t index = 0;
    if (fresh == NULL) {
      return NULL;
    }
    for (index = 0; index < fl_memo.name_slots; index += 1) {
      if (fl_memo.names[index].text != NULL) {
        at = (size_t)(fl_memo.names[index].hash &
                      (unsigned long long)(slots - 1u));
        while (fresh[at].text != NULL) {
          at = (at + 1u) & (slots - 1u);
        }
        fresh[at] = fl_memo.names[index];
      }
    }
    fl_memo_untable(fl_memo.names, fl_memo.name_slots, sizeof(fl_memo_name));
    fl_memo.names = fresh;
    fl_memo.name_slots = slots;
  }
  at = (size_t)(hash & (unsigned long long)(fl_memo.name_slots - 1u));
  while (fl_memo.names[at].text != NULL) {
    if (fl_memo.names[at].hash == hash &&
        strcmp(fl_memo.names[at].text, name) == 0) {
      return fl_memo.names[at].text;
    }
    at = (at + 1u) & (fl_memo.name_slots - 1u);
  }
  copy = (char *)fl_memo_take(size + 1u);
  if (copy == NULL) {
    return NULL;
  }
  memcpy(copy, name, size + 1u);
  fl_memo.names[at].hash = hash;
  fl_memo.names[at].text = copy;
  fl_memo.name_count += 1;
  return copy;
}

static bool fl_memo_copy_fields(const fl_field *fields, size_t count,
                                const fl_field **out);

static bool fl_memo_copy(fl_value value, fl_value *out) {
  size_t index = 0;
  *out = value;
  switch (value.tag) {
  case FL_STRING: {
    char *text = NULL;
    if (value.as.string.bytes == 0) {
      out->as.string.utf8 = "";
      return true;
    }
    text = (char *)fl_memo_take(value.as.string.bytes);
    if (text == NULL) {
      return false;
    }
    memcpy(text, value.as.string.utf8, value.as.string.bytes);
    out->as.string.utf8 = text;
    return true;
  }
  case FL_LIST: {
    fl_value *items = NULL;
    out->as.list.grow = NULL;
    if (value.as.list.count == 0) {
      out->as.list.items = NULL;
      return true;
    }
    if (value.as.list.count > ((size_t)-1) / sizeof(fl_value)) {
      return false;
    }
    items = (fl_value *)fl_memo_take(value.as.list.count * sizeof(fl_value));
    if (items == NULL) {
      return false;
    }
    for (index = 0; index < value.as.list.count; index += 1) {
      if (!fl_memo_copy(value.as.list.items[index], &items[index])) {
        return false;
      }
    }
    out->as.list.items = items;
    return true;
  }
  case FL_RECORD: {
    fl_record *record = (fl_record *)fl_memo_take(sizeof(fl_record));
    if (record == NULL) {
      return false;
    }
    record->count = value.as.record->count;
    if (!fl_memo_copy_fields(value.as.record->fields, value.as.record->count,
                             &record->fields)) {
      return false;
    }
    out->as.record = record;
    return true;
  }
  case FL_VARIANT: {
    fl_variant *variant = (fl_variant *)fl_memo_take(sizeof(fl_variant));
    if (variant == NULL) {
      return false;
    }
    variant->name = fl_memo_name_of(value.as.variant->name);
    if (variant->name == NULL && value.as.variant->name != NULL) {
      return false;
    }
    variant->count = value.as.variant->count;
    if (!fl_memo_copy_fields(value.as.variant->fields, value.as.variant->count,
                             &variant->fields)) {
      return false;
    }
    out->as.variant = variant;
    return true;
  }
  case FL_WORD: {
    double *digits = NULL;
    if (value.as.word.width != 0u || fl_signed_small(value)) {
      return true;
    }
    /* Разряды точного целого со знаком — в память кеша, как строки. */
    digits =
        (double *)fl_memo_take((size_t)value.as.word.bits * sizeof(double));
    if (digits == NULL) {
      return false;
    }
    memcpy(digits, value.as.word.digits,
           (size_t)value.as.word.bits * sizeof(double));
    out->as.word.digits = digits;
    return true;
  }
  case FL_NOTHING:
  case FL_NUMBER:
  case FL_FLAG:
  default:
    return true;
  }
}

static bool fl_memo_copy_fields(const fl_field *fields, size_t count,
                                const fl_field **out) {
  fl_field *copy = NULL;
  size_t index = 0;
  *out = NULL;
  if (count == 0) {
    return true;
  }
  if (count > ((size_t)-1) / sizeof(fl_field)) {
    return false;
  }
  copy = (fl_field *)fl_memo_take(count * sizeof(fl_field));
  if (copy == NULL) {
    return false;
  }
  for (index = 0; index < count; index += 1) {
    copy[index].name = fl_memo_name_of(fields[index].name);
    if (copy[index].name == NULL && fields[index].name != NULL) {
      return false;
    }
    if (!fl_memo_copy(fields[index].value, &copy[index].value)) {
      return false;
    }
  }
  *out = copy;
  return true;
}

static bool fl_memo_insert(unsigned long long hash, const unsigned char *key,
                           size_t size, fl_value value, size_t steps,
                           size_t copied, size_t span, bool counted) {
  unsigned char *stored = NULL;
  fl_value copy = fl_nothing();
  size_t at = 0;
  if ((fl_memo.entry_count + 1u) * 2u > fl_memo.entry_slots) {
    const size_t slots =
        fl_memo.entry_slots == 0 ? 4096u : fl_memo.entry_slots * 2u;
    fl_memo_entry *fresh =
        (fl_memo_entry *)fl_memo_table(slots, sizeof(fl_memo_entry));
    size_t index = 0;
    if (fresh == NULL) {
      return false;
    }
    for (index = 0; index < fl_memo.entry_slots; index += 1) {
      if (fl_memo.entries[index].key != NULL) {
        at = (size_t)(fl_memo.entries[index].hash &
                      (unsigned long long)(slots - 1u));
        while (fresh[at].key != NULL) {
          at = (at + 1u) & (slots - 1u);
        }
        fresh[at] = fl_memo.entries[index];
      }
    }
    fl_memo_untable(fl_memo.entries, fl_memo.entry_slots,
                    sizeof(fl_memo_entry));
    fl_memo.entries = fresh;
    fl_memo.entry_slots = slots;
  }
  stored = (unsigned char *)fl_memo_take(size);
  if (stored == NULL || !fl_memo_copy(value, &copy)) {
    return false;
  }
  memcpy(stored, key, size);
  at = (size_t)(hash & (unsigned long long)(fl_memo.entry_slots - 1u));
  while (fl_memo.entries[at].key != NULL) {
    at = (at + 1u) & (fl_memo.entry_slots - 1u);
  }
  fl_memo.entries[at].hash = hash;
  fl_memo.entries[at].key = stored;
  fl_memo.entries[at].key_bytes = size;
  fl_memo.entries[at].value = copy;
  fl_memo.entries[at].steps = steps;
  fl_memo.entries[at].copied = copied;
  fl_memo.entries[at].span = span;
  fl_memo.entries[at].counted = counted;
  fl_memo.entry_count += 1;
  return true;
}

typedef struct fl_memo_lasting_state {
  bool on;
  const char *salt;
  size_t salt_bytes;
  const char *const *functions;
  size_t function_count;
  fl_memo_lasting_record *entries;
  size_t slots;
  size_t count;
  fl_memo_lasting_record *fresh;
  size_t fresh_count;
  size_t fresh_slots;
  fl_memo_buffer stable;
  fl_memo_buffer result;
  unsigned long long hits;
  unsigned long long lost;
} fl_memo_lasting_state;

static fl_memo_lasting_state fl_lasting;

static bool fl_memo_lasting_wanted(const char *function) {
  size_t index = 0;
  if (!fl_lasting.on || function == NULL) {
    return false;
  }
  for (index = 0; index < fl_lasting.function_count; index += 1) {
    if (strcmp(fl_lasting.functions[index], function) == 0) {
      return true;
    }
  }
  return false;
}

static void fl_memo_lasting_hex_bytes(const char *hex, unsigned char *out) {
  size_t at = 0;
  for (at = 0; at < 32; at += 1) {
    const char high = hex[at * 2];
    const char low = hex[at * 2 + 1];
    const unsigned value_high =
        (unsigned)(high <= '9' ? high - '0' : high - 'a' + 10);
    const unsigned value_low =
        (unsigned)(low <= '9' ? low - '0' : low - 'a' + 10);
    out[at] = (unsigned char)((value_high << 4) | value_low);
  }
}

static bool fl_memo_lasting_digest(const char *function, const fl_value *args,
                                   size_t count, unsigned char *digest) {
  fl_memo_buffer *buffer = &fl_lasting.stable;
  char hex[65];
  size_t index = 0;
  buffer->size = 0;
  buffer->failed = false;
  fl_memo_put(buffer, fl_lasting.salt, fl_lasting.salt_bytes);
  fl_memo_put_byte(buffer, 0u);
  fl_memo_put_text(buffer, function);
  fl_memo_put_size(buffer, count);
  for (index = 0; index < count && !buffer->failed; index += 1) {
    fl_memo_write(buffer, args[index]);
  }
  if (buffer->failed) {
    return false;
  }
  fl_sha256_hex(buffer->data, buffer->size, hex);
  fl_memo_lasting_hex_bytes(hex, digest);
  return true;
}

static size_t fl_memo_lasting_at(const unsigned char *digest) {
  size_t at = 0;
  unsigned long long start = 0;
  if (fl_lasting.slots == 0) {
    return (size_t)-1;
  }
  memcpy(&start, digest, sizeof start);
  at = (size_t)(start & (unsigned long long)(fl_lasting.slots - 1u));
  while (fl_lasting.entries[at].bytes != NULL) {
    if (memcmp(fl_lasting.entries[at].digest, digest, 32) == 0) {
      return at;
    }
    at = (at + 1u) & (fl_lasting.slots - 1u);
  }
  return (size_t)-1;
}

typedef struct fl_memo_reader {
  const unsigned char *bytes;
  size_t size;
  size_t at;
  bool failed;
} fl_memo_reader;

static bool fl_memo_read_raw(fl_memo_reader *reader, void *out, size_t size) {
  if (reader->failed || size > reader->size - reader->at) {
    reader->failed = true;
    return false;
  }
  memcpy(out, reader->bytes + reader->at, size);
  reader->at += size;
  return true;
}

/* Разряды точного целого со знаком из записи кеша. Разряд вне [0, 2^22) или
   дробный — порча записи. Значение, которое помещается в малую запись,
   кладётся малым: запись однозначна. */
static bool fl_memo_read_signed(fl_memo_reader *reader, fl_value *out) {
  fl_nat nat;
  size_t index = 0;
  nat.d = (double *)out->as.word.digits;
  nat.n = (size_t)out->as.word.bits;
  if (!fl_memo_read_raw(reader, nat.d, nat.n * sizeof(double))) {
    return false;
  }
  for (index = 0; index < nat.n; index += 1u) {
    if (!(nat.d[index] >= 0.0 && nat.d[index] < FL_EXACT_BASE) ||
        nat.d[index] != floor(nat.d[index])) {
      reader->failed = true;
      return false;
    }
  }
  *out = fl_signed_of_nat(nat, out->as.word.sign);
  return true;
}

static bool fl_memo_read_size(fl_memo_reader *reader, size_t *out) {
  unsigned long long wide = 0;
  if (!fl_memo_read_raw(reader, &wide, sizeof wide)) {
    return false;
  }
  if (wide > (unsigned long long)(reader->size - reader->at)) {
    reader->failed = true;
    return false;
  }
  *out = (size_t)wide;
  return true;
}

static const char *fl_memo_read_name(fl_memo_reader *reader) {
  size_t size = 0;
  char *text = NULL;
  const char *name = NULL;
  if (!fl_memo_read_size(reader, &size) || size > reader->size - reader->at) {
    reader->failed = true;
    return NULL;
  }
  text = (char *)malloc(size + 1u);
  if (text == NULL) {
    reader->failed = true;
    return NULL;
  }
  memcpy(text, reader->bytes + reader->at, size);
  text[size] = '\0';
  reader->at += size;
  name = fl_memo_name_of(text);
  free(text);
  if (name == NULL) {
    reader->failed = true;
  }
  return name;
}

static bool fl_memo_read_fields(fl_memo_reader *reader, size_t count,
                                const fl_field **out);

static bool fl_memo_read_value(fl_memo_reader *reader, fl_value *out,
                               size_t depth) {
  unsigned char tag = 0;
  size_t count = 0;
  size_t index = 0;
  *out = fl_nothing();
  if (depth > 100000u || !fl_memo_read_raw(reader, &tag, 1u)) {
    reader->failed = true;
    return false;
  }
  out->tag = (fl_tag)tag;
  switch ((fl_tag)tag) {
  case FL_NOTHING:
    return true;
  case FL_NUMBER:
    return fl_memo_read_raw(reader, &out->as.number, sizeof out->as.number);
  case FL_FLAG: {
    unsigned char flag = 0;
    if (!fl_memo_read_raw(reader, &flag, 1u) || flag > 1u) {
      reader->failed = true;
      return false;
    }
    out->as.flag = flag == 1u;
    return true;
  }
  case FL_STRING: {
    char *text = NULL;
    if (!fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    if (count == 0) {
      out->as.string.utf8 = "";
      out->as.string.bytes = 0;
      out->as.string.points = 0;
      return true;
    }
    text = (char *)fl_memo_take(count);
    if (text == NULL) {
      reader->failed = true;
      return false;
    }
    memcpy(text, reader->bytes + reader->at, count);
    reader->at += count;
    out->as.string.utf8 = text;
    out->as.string.bytes = count;
    out->as.string.points = fl_utf8_points(text, count);
    return true;
  }
  case FL_LIST: {
    fl_value *items = NULL;
    out->as.list.grow = NULL;
    out->as.list.items = NULL;
    out->as.list.count = 0;
    if (!fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    if (count == 0) {
      return true;
    }
    items = (fl_value *)fl_memo_take(count * sizeof(fl_value));
    if (items == NULL) {
      reader->failed = true;
      return false;
    }
    for (index = 0; index < count; index += 1) {
      if (!fl_memo_read_value(reader, &items[index], depth + 1u)) {
        return false;
      }
    }
    out->as.list.items = items;
    out->as.list.count = count;
    return true;
  }
  case FL_RECORD: {
    fl_record *record = (fl_record *)fl_memo_take(sizeof(fl_record));
    if (record == NULL || !fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    record->count = count;
    if (!fl_memo_read_fields(reader, count, &record->fields)) {
      return false;
    }
    out->as.record = record;
    return true;
  }
  case FL_VARIANT: {
    fl_variant *variant = (fl_variant *)fl_memo_take(sizeof(fl_variant));
    if (variant == NULL) {
      reader->failed = true;
      return false;
    }
    variant->name = fl_memo_read_name(reader);
    if (variant->name == NULL || !fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    variant->count = count;
    if (!fl_memo_read_fields(reader, count, &variant->fields)) {
      return false;
    }
    out->as.variant = variant;
    return true;
  }
  case FL_WORD: {
    unsigned char width = 0;
    unsigned char sign = 0;
    if (!fl_memo_read_raw(reader, &width, 1u) ||
        !fl_memo_read_raw(reader, &sign, 1u) || sign > 1u ||
        (width != 0u && width != 8u && width != 16u && width != 32u &&
         width != 64u)) {
      reader->failed = true;
      return false;
    }
    out->as.word.width = width;
    out->as.word.sign = sign == 1u;
    out->as.word.digits = NULL;
    if (!fl_memo_read_raw(reader, &out->as.word.bits,
                          sizeof out->as.word.bits)) {
      return false;
    }
    if (width == 0u && out->as.word.bits > 0u) {
      double *digits = NULL;
      if (out->as.word.bits > (reader->size - reader->at) / sizeof(double)) {
        reader->failed = true;
        return false;
      }
      digits =
          (double *)fl_memo_take((size_t)out->as.word.bits * sizeof(double));
      if (digits == NULL) {
        reader->failed = true;
        return false;
      }
      out->as.word.digits = digits;
      return fl_memo_read_signed(reader, out);
    }
    return true;
  }
  default:
    reader->failed = true;
    return false;
  }
}

static bool fl_memo_read_fields(fl_memo_reader *reader, size_t count,
                                const fl_field **out) {
  fl_field *fields = NULL;
  size_t index = 0;
  *out = NULL;
  if (count == 0) {
    return true;
  }
  fields = (fl_field *)fl_memo_take(count * sizeof(fl_field));
  if (fields == NULL) {
    reader->failed = true;
    return false;
  }
  for (index = 0; index < count; index += 1) {
    fields[index].name = fl_memo_read_name(reader);
    if (fields[index].name == NULL ||
        !fl_memo_read_value(reader, &fields[index].value, 0u)) {
      reader->failed = true;
      return false;
    }
  }
  *out = fields;
  return true;
}

bool fl_memo_lasting_setup(const char *salt, size_t salt_bytes,
                           const char *const *functions, size_t count) {
  fl_memory_lock();
  fl_memo_ready();
  fl_memory_unlock();
  if (!fl_memo.enabled || salt == NULL || functions == NULL || count == 0) {
    return false;
  }
  fl_lasting.salt = salt;
  fl_lasting.salt_bytes = salt_bytes;
  fl_lasting.functions = functions;
  fl_lasting.function_count = count;
  fl_lasting.on = true;
  return true;
}

bool fl_memo_lasting_add(const unsigned char *digest,
                         const unsigned char *bytes, size_t size, size_t steps,
                         size_t copied, size_t span, bool counted) {
  size_t at = 0;
  unsigned long long start = 0;
  unsigned char *copy = NULL;
  if (!fl_lasting.on || bytes == NULL || size == 0) {
    return false;
  }
  if (fl_memo_lasting_at(digest) != (size_t)-1) {
    return true;
  }
  if ((fl_lasting.count + 1u) * 2u > fl_lasting.slots) {
    const size_t slots = fl_lasting.slots == 0 ? 4096u : fl_lasting.slots * 2u;
    fl_memo_lasting_record *fresh =
        (fl_memo_lasting_record *)calloc(slots, sizeof(fl_memo_lasting_record));
    size_t index = 0;
    if (fresh == NULL) {
      return false;
    }
    for (index = 0; index < fl_lasting.slots; index += 1) {
      if (fl_lasting.entries[index].bytes != NULL) {
        memcpy(&start, fl_lasting.entries[index].digest, sizeof start);
        at = (size_t)(start & (unsigned long long)(slots - 1u));
        while (fresh[at].bytes != NULL) {
          at = (at + 1u) & (slots - 1u);
        }
        fresh[at] = fl_lasting.entries[index];
      }
    }
    free(fl_lasting.entries);
    fl_lasting.entries = fresh;
    fl_lasting.slots = slots;
  }
  copy = (unsigned char *)malloc(size);
  if (copy == NULL) {
    return false;
  }
  memcpy(copy, bytes, size);
  memcpy(&start, digest, sizeof start);
  at = (size_t)(start & (unsigned long long)(fl_lasting.slots - 1u));
  while (fl_lasting.entries[at].bytes != NULL) {
    at = (at + 1u) & (fl_lasting.slots - 1u);
  }
  memcpy(fl_lasting.entries[at].digest, digest, 32);
  fl_lasting.entries[at].bytes = copy;
  fl_lasting.entries[at].size = size;
  fl_lasting.entries[at].steps = steps;
  fl_lasting.entries[at].copied = copied;
  fl_lasting.entries[at].span = span;
  fl_lasting.entries[at].counted = counted;
  fl_lasting.entries[at].used = false;
  fl_lasting.count += 1;
  return true;
}

static void fl_memo_lasting_remember(const unsigned char *digest,
                                     fl_value value, size_t steps,
                                     size_t copied, size_t span, bool counted) {
  fl_memo_lasting_record *entry = NULL;
  unsigned char *bytes = NULL;
  fl_memo_buffer *buffer = &fl_lasting.result;
  if (fl_lasting.fresh_count == fl_lasting.fresh_slots) {
    const size_t slots =
        fl_lasting.fresh_slots == 0 ? 256u : fl_lasting.fresh_slots * 2u;
    fl_memo_lasting_record *grown = (fl_memo_lasting_record *)realloc(
        fl_lasting.fresh, slots * sizeof(fl_memo_lasting_record));
    if (grown == NULL) {
      fl_lasting.lost += 1;
      return;
    }
    fl_lasting.fresh = grown;
    fl_lasting.fresh_slots = slots;
  }
  buffer->size = 0;
  buffer->failed = false;
  fl_memo_write(buffer, value);
  if (buffer->failed || buffer->size == 0) {
    fl_lasting.lost += 1;
    return;
  }
  bytes = (unsigned char *)malloc(buffer->size);
  if (bytes == NULL) {
    fl_lasting.lost += 1;
    return;
  }
  memcpy(bytes, buffer->data, buffer->size);
  entry = &fl_lasting.fresh[fl_lasting.fresh_count];
  memcpy(entry->digest, digest, 32);
  entry->bytes = bytes;
  entry->size = buffer->size;
  entry->steps = steps;
  entry->copied = copied;
  entry->span = span;
  entry->counted = counted;
  entry->used = true;
  fl_lasting.fresh_count += 1;
}

size_t fl_memo_lasting_fresh(const fl_memo_lasting_record **out) {
  *out = fl_lasting.fresh;
  return fl_lasting.fresh_count;
}

size_t fl_memo_lasting_used(size_t index, const fl_memo_lasting_record **out) {
  size_t at = index;
  *out = NULL;
  while (at < fl_lasting.slots) {
    if (fl_lasting.entries[at].bytes != NULL && fl_lasting.entries[at].used) {
      *out = &fl_lasting.entries[at];
      return at + 1u;
    }
    at += 1u;
  }
  return 0;
}

void fl_memo_lasting_counts(unsigned long long *loaded,
                            unsigned long long *hits, unsigned long long *fresh,
                            unsigned long long *lost) {
  *loaded = (unsigned long long)fl_lasting.count;
  *hits = fl_lasting.hits;
  *fresh = (unsigned long long)fl_lasting.fresh_count;
  *lost = fl_lasting.lost;
}

static bool fl_memo_lasting_take(const unsigned char *digest, fl_value *value,
                                 size_t *steps, size_t *copied, size_t *span,
                                 bool *counted) {
  const size_t at = fl_memo_lasting_at(digest);
  fl_memo_reader reader;
  fl_memo_lasting_record *entry = NULL;
  if (at == (size_t)-1) {
    return false;
  }
  entry = &fl_lasting.entries[at];
  reader.bytes = entry->bytes;
  reader.size = entry->size;
  reader.at = 0;
  reader.failed = false;
  if (!fl_memo_read_value(&reader, value, 0u) || reader.at != reader.size) {
    return false;
  }
  entry->used = true;
  *steps = entry->steps;
  *copied = entry->copied;
  *span = entry->span;
  *counted = entry->counted;
  return true;
}

static void fl_memo_mismatch(const fl_memo_call *call, const char *what);

static void fl_memo_disown(fl_arena *arena) {
  if (!arena->memo_owner) {
    return;
  }
  fl_memory_lock();
  if (fl_memo.owner == arena) {
    fl_memo.owner = NULL;
  }
  fl_memory_unlock();
  arena->memo_owner = false;
}

static bool fl_memo_mine(fl_arena *arena) {
  bool mine = false;
  if (arena == NULL) {
    return false;
  }
  fl_memory_lock();
  fl_memo_ready();
  if (fl_memo.enabled) {
    if (fl_memo.owner == NULL) {
      fl_memo.owner = arena;
      arena->memo_owner = true;
    }
    mine = fl_memo.owner == arena;
  }
  fl_memory_unlock();
  return mine;
}

static void fl_memo_open(fl_ctx *ctx, fl_memo_call *call) {
  call->copied = ctx->copied;
  call->steps = ctx->steps;
  call->depth = ctx->depth;
  call->peak = ctx->depth_peak;
  ctx->depth_peak = ctx->depth;
}

static bool fl_memo_answer(fl_ctx *ctx, fl_memo_call *call,
                           fl_memo_tally *tally, const fl_memo_entry *entry,
                           fl_value *result) {
  const bool counting = ctx->max_steps != 0;
  if (counting && !entry->counted) {
    tally->over_steps += 1;
    call->mode = FL_MEMO_PASS;
  } else if (counting && (entry->steps > ctx->max_steps ||
                          ctx->steps > ctx->max_steps - entry->steps)) {
    tally->over_steps += 1;
    call->mode = FL_MEMO_PASS;
  } else if (entry->span > ctx->max_depth ||
             ctx->depth > ctx->max_depth - entry->span) {
    tally->over_depth += 1;
    call->mode = FL_MEMO_PASS;
  } else if (fl_memo.audit) {
    call->key =
        (unsigned char *)malloc(fl_memo.key.size == 0 ? 1u : fl_memo.key.size);
    if (call->key == NULL) {
      fl_memo_mismatch(call, "no memory to keep the key for the audit");
    }
    memcpy(call->key, fl_memo.key.data, fl_memo.key.size);
    call->key_bytes = fl_memo.key.size;
    tally->audited += 1;
    call->mode = FL_MEMO_AUDIT;
  } else {
    tally->hits += 1;
    if (counting) {
      ctx->steps += entry->steps;
      ctx->copied += entry->copied;
    }
    if (ctx->depth + entry->span > ctx->depth_peak) {
      ctx->depth_peak = ctx->depth + entry->span;
    }
    *result = entry->value;
    return true;
  }
  fl_memo_open(ctx, call);
  return false;
}

static size_t fl_memo_from_lasting(fl_memo_call *call) {
  fl_value value = fl_nothing();
  size_t steps = 0;
  size_t copied = 0;
  size_t span = 0;
  bool counted = false;
  if (!fl_memo_lasting_take(call->digest, &value, &steps, &copied, &span,
                            &counted)) {
    return (size_t)-1;
  }
  if (!fl_memo_insert(call->hash, fl_memo.key.data, fl_memo.key.size, value,
                      steps, copied, span, counted)) {
    return (size_t)-1;
  }
  fl_lasting.hits += 1;
  return fl_memo_lookup(call->hash, fl_memo.key.data, fl_memo.key.size);
}

bool fl_memo_find(fl_ctx *ctx, const char *function, const fl_value *args,
                  size_t count, fl_memo_call *call, fl_value *result) {
  fl_memo_tally *tally = NULL;
  size_t at = 0;
  call->mode = FL_MEMO_OFF;
  call->key = NULL;
  call->key_bytes = 0;
  call->tally = 0;
  call->lasting = false;
  if (ctx == NULL || result == NULL || function == NULL) {
    return false;
  }
  if (!fl_memo_mine(ctx->arena)) {
    return false;
  }
  call->tally = fl_memo_tally_of(function);
  tally = &fl_memo.tallies[call->tally];
  tally->calls += 1;
  if (!fl_memo_key(ctx->arena, function, args, count)) {
    tally->unkept += 1;
    return false;
  }
  call->hash = fl_memo_hash(fl_memo.key.data, fl_memo.key.size);
  at = fl_memo_lookup(call->hash, fl_memo.key.data, fl_memo.key.size);
  if (at == (size_t)-1 && fl_memo_lasting_wanted(function)) {
    call->lasting = fl_memo_lasting_digest(function, args, count, call->digest);
    if (call->lasting) {
      at = fl_memo_from_lasting(call);
    }
  }
  if (at != (size_t)-1) {
    return fl_memo_answer(ctx, call, tally, &fl_memo.entries[at], result);
  }
  tally->misses += 1;
  if (fl_memo.full && !call->lasting) {
    tally->unkept += 1;
    return false;
  }
  call->key =
      (unsigned char *)malloc(fl_memo.key.size == 0 ? 1u : fl_memo.key.size);
  if (call->key == NULL) {
    tally->unkept += 1;
    return false;
  }
  memcpy(call->key, fl_memo.key.data, fl_memo.key.size);
  call->key_bytes = fl_memo.key.size;
  call->mode = FL_MEMO_STORE;
  fl_memo_open(ctx, call);
  return false;
}

static void fl_memo_mismatch(const fl_memo_call *call, const char *what) {
  fprintf(stderr, "FLANG_MEMO_AUDIT: «%s»: %s\n",
          fl_memo.tallies[call->tally].function, what);
  fflush(stderr);
  abort();
}

fl_status fl_memo_keep(fl_ctx *ctx, fl_memo_call *call, fl_status status,
                       fl_value *result) {
  size_t span = 0;
  size_t steps = 0;
  size_t copied = 0;
  if (call->mode == FL_MEMO_OFF || ctx == NULL) {
    return status;
  }
  span = ctx->depth_peak > call->depth ? ctx->depth_peak - call->depth : 0;
  if (call->peak > ctx->depth_peak) {
    ctx->depth_peak = call->peak;
  }
  steps = ctx->steps - call->steps;
  copied = ctx->copied - call->copied;
  if (call->mode == FL_MEMO_AUDIT) {
    const size_t at = fl_memo_lookup(call->hash, call->key, call->key_bytes);
    const fl_memo_entry *entry = NULL;
    free(call->key);
    call->key = NULL;
    if (at == (size_t)-1) {
      fl_memo_mismatch(call, "the remembered call is gone");
    }
    entry = &fl_memo.entries[at];
    if (status != FL_OK) {
      fl_memo_mismatch(call,
                       "the remembered call succeeded, the fresh one failed");
    }
    if (ctx->max_steps != 0 && steps - copied != entry->steps - entry->copied) {
      fl_memo_mismatch(call,
                       "the fresh call charged a different number of steps");
    }
    if (span != entry->span) {
      fl_memo_mismatch(call, "the fresh call reached a different depth");
    }
    fl_memo.left.size = 0;
    fl_memo.left.failed = false;
    fl_memo.right.size = 0;
    fl_memo.right.failed = false;
    fl_memo_write(&fl_memo.left, entry->value);
    fl_memo_write(&fl_memo.right, *result);
    if (fl_memo.left.failed || fl_memo.right.failed) {
      fl_memo_mismatch(call, "no memory to compare the results");
    }
    if (fl_memo.left.size != fl_memo.right.size ||
        memcmp(fl_memo.left.data, fl_memo.right.data, fl_memo.left.size) != 0) {
      fl_memo_mismatch(call,
                       "the fresh result differs from the remembered one");
    }
    return status;
  }
  if (call->mode == FL_MEMO_STORE) {
    if (status == FL_OK && result != NULL && call->lasting) {
      fl_memo_lasting_remember(call->digest, *result, steps, copied, span,
                               ctx->max_steps != 0);
    }
    if (status == FL_OK && result != NULL) {
      if (fl_memo_insert(call->hash, call->key, call->key_bytes, *result, steps,
                         copied, span, ctx->max_steps != 0)) {
        fl_memo.tallies[call->tally].kept += 1;
      } else {
        fl_memo.tallies[call->tally].unkept += 1;
      }
    }
    free(call->key);
    call->key = NULL;
  }
  return status;
}

#ifndef FL_PAR_MAX_THREADS
#define FL_PAR_MAX_THREADS 256
#endif
#ifndef FL_PAR_DEFAULT_THREADS
#define FL_PAR_DEFAULT_THREADS 64
#endif
#ifndef FL_PAR_CHUNKS_PER_THREAD
#define FL_PAR_CHUNKS_PER_THREAD 4
#endif
#ifndef FL_PAR_WAIT_NS
#define FL_PAR_WAIT_NS 20000L
#endif
#ifndef FL_PAR_WORTH_NS
#define FL_PAR_WORTH_NS 100000L
#endif

#ifdef FL_POSIX_STACK

typedef struct fl_par_lane {
  char before[128];
  fl_arena arena;
  fl_ctx ctx;
  fl_error error;
  size_t index;
  char after[128];
} fl_par_lane;

typedef struct fl_par_job {
  bool fold;
  fl_par_item item;
  fl_par_pair pair;
  const fl_value *env;
  const fl_value *source;
  fl_value *target;
  size_t count;
  size_t chunk;
  size_t chunks;
  fl_ctx shape;
} fl_par_job;

static struct {
  size_t threads;
  size_t workers;
  fl_par_lane lanes[FL_PAR_MAX_THREADS];
  const fl_par_job *job;
  unsigned long round;
  size_t next;
  size_t running;
  bool failed;
} fl_par;

static pthread_once_t fl_par_counted = PTHREAD_ONCE_INIT;
static pthread_once_t fl_par_started = PTHREAD_ONCE_INIT;
static pthread_mutex_t fl_par_busy = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t fl_par_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t fl_par_wake = PTHREAD_COND_INITIALIZER;
static pthread_cond_t fl_par_done = PTHREAD_COND_INITIALIZER;
static size_t fl_par_wanted = 1;

static void fl_par_count(void) {
  const char *told = getenv("FLANG_THREADS");
  long online = 0;
  if (told != NULL && told[0] != '\0') {
    char *end = NULL;
    const unsigned long asked = strtoul(told, &end, 10);
    if (end != told && *end == '\0' && asked > 0) {
      fl_par_wanted =
          asked > FL_PAR_MAX_THREADS ? FL_PAR_MAX_THREADS : (size_t)asked;
      return;
    }
  }
  online = sysconf(_SC_NPROCESSORS_ONLN);
  fl_par_wanted = online < 1 ? 1
                  : (size_t)online > FL_PAR_DEFAULT_THREADS
                      ? FL_PAR_DEFAULT_THREADS
                      : (size_t)online;
}

size_t fl_par_threads(void) {
  pthread_once(&fl_par_counted, fl_par_count);
  return fl_par_wanted;
}

static long fl_par_clock(void) {
  struct timespec now;
  if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) {
    return 0;
  }
  return (long)now.tv_sec * 1000000000L + (long)now.tv_nsec;
}

static bool fl_par_take(const fl_par_job *job, size_t *chunk) {
  bool taken = false;
  pthread_mutex_lock(&fl_par_lock);
  if (!fl_par.failed && fl_par.next < job->chunks) {
    *chunk = fl_par.next;
    fl_par.next += 1;
    taken = true;
  }
  pthread_mutex_unlock(&fl_par_lock);
  return taken;
}

static void fl_par_fail(void) {
  pthread_mutex_lock(&fl_par_lock);
  fl_par.failed = true;
  pthread_mutex_unlock(&fl_par_lock);
}

static bool fl_par_chunk(fl_par_lane *lane, const fl_par_job *job,
                         size_t chunk) {
  const size_t from = chunk * job->chunk;
  const size_t to =
      from + job->chunk < job->count ? from + job->chunk : job->count;
  size_t index = 0;
  if (job->fold) {
    fl_value acc = job->source[from];
    for (index = from + 1; index < to; index += 1) {
      if (job->pair(&lane->ctx, acc, job->source[index], job->env, &acc,
                    &lane->error) != FL_OK) {
        return false;
      }
    }
    job->target[chunk] = acc;
    return true;
  }
  for (index = from; index < to; index += 1) {
    if (job->item(&lane->ctx, job->source[index], job->env, &job->target[index],
                  &lane->error) != FL_OK) {
      return false;
    }
  }
  return true;
}

static void fl_par_lane_run(fl_par_lane *lane, const fl_par_job *job) {
  char here = 0;
  size_t chunk = 0;
  lane->ctx = job->shape;
  lane->ctx.arena = &lane->arena;
  lane->ctx.stack_base = &here;
  lane->ctx.lane = lane->index + 1;
  lane->error.code = NULL;
  lane->error.message = NULL;
  while (fl_par_take(job, &chunk)) {
    if (!fl_par_chunk(lane, job, chunk)) {
      fl_par_fail();
      return;
    }
  }
}

static void *fl_par_worker(void *raw) {
  fl_par_lane *lane = (fl_par_lane *)raw;
  unsigned long seen = 0;
  for (;;) {
    const fl_par_job *job = NULL;
    pthread_mutex_lock(&fl_par_lock);
    while (fl_par.round == seen) {
      pthread_cond_wait(&fl_par_wake, &fl_par_lock);
    }
    seen = fl_par.round;
    job = fl_par.job;
    pthread_mutex_unlock(&fl_par_lock);
    fl_par_lane_run(lane, job);
    pthread_mutex_lock(&fl_par_lock);
    fl_par.running -= 1;
    if (fl_par.running == 0) {
      pthread_cond_signal(&fl_par_done);
    }
    pthread_mutex_unlock(&fl_par_lock);
  }
  return NULL;
}

static void fl_par_start(void) {
  const size_t wanted = fl_par_threads();
  size_t stack = fl_stack_room() + FL_STACK_MARGIN;
  size_t index = 0;
  for (index = 0; index < FL_PAR_MAX_THREADS; index += 1) {
    fl_arena_init(&fl_par.lanes[index].arena);
    fl_par.lanes[index].index = index;
  }
  fl_par.threads = 1;
  if (stack < FL_STACK_MIN) {
    stack = FL_STACK_MIN;
  }
  for (index = 1; index < wanted; index += 1) {
    pthread_attr_t attr;
    pthread_t worker;
    bool made = false;
    while (!made) {
      if (pthread_attr_init(&attr) != 0) {
        break;
      }
      made = pthread_attr_setstacksize(&attr, stack) == 0 &&
             pthread_create(&worker, &attr, fl_par_worker,
                            &fl_par.lanes[index]) == 0;
      pthread_attr_destroy(&attr);
      if (made || stack <= FL_STACK_MIN) {
        break;
      }
      stack /= 2;
      if (stack < FL_STACK_MIN) {
        stack = FL_STACK_MIN;
      }
    }
    if (!made) {
      break;
    }
    pthread_detach(worker);
    fl_par.threads += 1;
  }
  fl_par.workers = fl_par.threads - 1;
}

static bool fl_par_copy(fl_ctx *ctx, fl_ctx *probe, fl_value value,
                        fl_value *out);

static bool fl_par_copy_fields(fl_ctx *ctx, fl_ctx *probe,
                               const fl_field *fields, size_t count,
                               const fl_field **out) {
  fl_field *copy = NULL;
  size_t index = 0;
  if (count == 0) {
    *out = NULL;
    return true;
  }
  if (count > ((size_t)-1) / sizeof(fl_field)) {
    return false;
  }
  copy = (fl_field *)fl_arena_alloc(ctx->arena, count * sizeof(fl_field));
  if (copy == NULL) {
    return false;
  }
  for (index = 0; index < count; index += 1) {
    copy[index].name = fields[index].name;
    if (!fl_par_copy(ctx, probe, fields[index].value, &copy[index].value)) {
      return false;
    }
  }
  *out = copy;
  return true;
}

static bool fl_par_copy(fl_ctx *ctx, fl_ctx *probe, fl_value value,
                        fl_value *out) {
  if (fl_stack_spent(probe)) {
    return false;
  }
  switch (value.tag) {
  case FL_NOTHING:
  case FL_NUMBER:
  case FL_FLAG:
    *out = value;
    return true;
  case FL_WORD:
    *out = value;
    if (value.as.word.width == 0u && !fl_signed_small(value)) {
      /* Разряды точного целого со знаком живут в арене — копируются. */
      const size_t size = (size_t)value.as.word.bits * sizeof(double);
      double *digits = (double *)fl_arena_alloc(ctx->arena, size);
      if (digits == NULL) {
        return false;
      }
      memcpy(digits, value.as.word.digits, size);
      out->as.word.digits = digits;
    }
    return true;
  case FL_STRING: {
    char *text = (char *)fl_arena_alloc(ctx->arena, value.as.string.bytes + 1);
    if (text == NULL) {
      return false;
    }
    if (value.as.string.bytes > 0) {
      memcpy(text, value.as.string.utf8, value.as.string.bytes);
    }
    text[value.as.string.bytes] = '\0';
    *out = fl_text_borrow(text, value.as.string.bytes, value.as.string.points);
    return true;
  }
  case FL_LIST: {
    fl_value *items = NULL;
    size_t index = 0;
    if (value.as.list.count == 0) {
      *out = fl_list(NULL, 0);
      return true;
    }
    if (value.as.list.count > ((size_t)-1) / sizeof(fl_value)) {
      return false;
    }
    items = (fl_value *)fl_arena_alloc(ctx->arena,
                                       value.as.list.count * sizeof(fl_value));
    if (items == NULL) {
      return false;
    }
    for (index = 0; index < value.as.list.count; index += 1) {
      if (!fl_par_copy(ctx, probe, value.as.list.items[index], &items[index])) {
        return false;
      }
    }
    *out = fl_list(items, value.as.list.count);
    return true;
  }
  case FL_RECORD: {
    fl_record *record =
        (fl_record *)fl_arena_alloc(ctx->arena, sizeof(fl_record));
    if (record == NULL) {
      return false;
    }
    record->count = value.as.record->count;
    if (!fl_par_copy_fields(ctx, probe, value.as.record->fields,
                            value.as.record->count, &record->fields)) {
      return false;
    }
    out->tag = FL_RECORD;
    out->as.record = record;
    return true;
  }
  case FL_VARIANT: {
    fl_variant *variant =
        (fl_variant *)fl_arena_alloc(ctx->arena, sizeof(fl_variant));
    if (variant == NULL) {
      return false;
    }
    variant->name = value.as.variant->name;
    variant->count = value.as.variant->count;
    if (!fl_par_copy_fields(ctx, probe, value.as.variant->fields,
                            value.as.variant->count, &variant->fields)) {
      return false;
    }
    out->tag = FL_VARIANT;
    out->as.variant = variant;
    return true;
  }
  }
  return false;
}

static void fl_par_release(void) {
  size_t index = 0;
  for (index = 0; index < fl_par.threads; index += 1) {
    fl_arena_release(&fl_par.lanes[index].arena);
    fl_arena_init(&fl_par.lanes[index].arena);
  }
}

static bool fl_par_shape(fl_ctx *ctx, fl_ctx *shape) {
  char here = 0;
  const char *point = &here;
  size_t used = 0;
  *shape = *ctx;
  shape->steps = 0;
  shape->copied = 0;
  shape->depth_peak = ctx->depth;
  shape->stack_seen = 0;
  if (ctx->max_steps != 0) {
    if (ctx->steps >= ctx->max_steps) {
      return false;
    }
    shape->max_steps = ctx->max_steps - ctx->steps;
  }
  if (ctx->stack_room != 0 && ctx->stack_base != NULL) {
    used = point < ctx->stack_base ? (size_t)(ctx->stack_base - point)
                                   : (size_t)(point - ctx->stack_base);
    if (used >= ctx->stack_room) {
      return false;
    }
    shape->stack_room = ctx->stack_room - used;
  }
  return true;
}

static bool fl_par_dispatch(fl_par_job *job) {
  bool failed = false;
  pthread_mutex_lock(&fl_par_lock);
  fl_par.job = job;
  fl_par.next = 0;
  fl_par.failed = false;
  fl_par.running = fl_par.workers;
  fl_par.round += 1;
  pthread_cond_broadcast(&fl_par_wake);
  pthread_mutex_unlock(&fl_par_lock);
  fl_par_lane_run(&fl_par.lanes[0], job);
  pthread_mutex_lock(&fl_par_lock);
  while (fl_par.running > 0) {
    pthread_cond_wait(&fl_par_done, &fl_par_lock);
  }
  failed = fl_par.failed;
  fl_par.job = NULL;
  pthread_mutex_unlock(&fl_par_lock);
  return !failed;
}

static bool fl_par_tally(fl_ctx *ctx, const fl_par_job *job, size_t *steps,
                         size_t *copied, size_t *peak) {
  size_t index = 0;
  *steps = 0;
  *copied = 0;
  *peak = ctx->depth_peak;
  for (index = 0; index < fl_par.threads; index += 1) {
    const fl_ctx *lane = &fl_par.lanes[index].ctx;
    if (lane->lane == 0) {
      continue;
    }
    if (lane->steps > (size_t)-1 - *steps) {
      return false;
    }
    *steps += lane->steps;
    *copied += lane->copied;
    if (lane->depth_peak > *peak) {
      *peak = lane->depth_peak;
    }
  }
  return job->shape.max_steps == 0 || *steps <= job->shape.max_steps;
}

static bool fl_par_begin(fl_ctx *ctx, size_t rest) {
  if (ctx->lane != 0 || rest < 2 || fl_spread_child) {
    return false;
  }
  if (pthread_mutex_trylock(&fl_par_busy) != 0) {
    return false;
  }
  pthread_once(&fl_par_started, fl_par_start);
  if (fl_par.threads < 2) {
    pthread_mutex_unlock(&fl_par_busy);
    return false;
  }
  for (rest = 0; rest < fl_par.threads; rest += 1) {
    fl_par.lanes[rest].ctx.lane = 0;
  }
  return true;
}

static void fl_par_end(void) {
  fl_par_release();
  pthread_mutex_unlock(&fl_par_busy);
}

static void fl_par_split(fl_par_job *job, size_t count) {
  size_t chunks = fl_par.threads * FL_PAR_CHUNKS_PER_THREAD;
  if (chunks > count) {
    chunks = count;
  }
  job->count = count;
  job->chunk = (count + chunks - 1) / chunks;
  job->chunks = (count + job->chunk - 1) / job->chunk;
}

static bool fl_par_map_rest(fl_ctx *ctx, fl_value list, size_t from,
                            fl_par_item body, const fl_value *env,
                            fl_value *items) {
  fl_par_job job;
  fl_ctx probe;
  size_t steps = 0;
  size_t copied = 0;
  size_t peak = 0;
  size_t index = 0;
  bool done = false;
  if (!fl_par_begin(ctx, list.as.list.count - from)) {
    return false;
  }
  memset(&job, 0, sizeof(job));
  job.fold = false;
  job.item = body;
  job.env = env;
  job.source = list.as.list.items + from;
  job.target = items + from;
  fl_par_split(&job, list.as.list.count - from);
  if (fl_par_shape(ctx, &job.shape) && fl_par_dispatch(&job) &&
      fl_par_tally(ctx, &job, &steps, &copied, &peak)) {
    done = true;
    probe = *ctx;
    for (index = from; done && index < list.as.list.count; index += 1) {
      done = fl_par_copy(ctx, &probe, items[index], &items[index]);
    }
  }
  if (done) {
    ctx->steps += steps;
    ctx->copied += copied;
    ctx->depth_peak = peak;
  }
  fl_par_end();
  return done;
}

static bool fl_par_fold_rest(fl_ctx *ctx, fl_value list, size_t from,
                             fl_par_pair step, const fl_value *env,
                             fl_value *acc) {
  fl_par_job job;
  fl_ctx probe;
  fl_value *partial = NULL;
  fl_value total = *acc;
  size_t steps = 0;
  size_t copied = 0;
  size_t peak = 0;
  size_t index = 0;
  const fl_ctx saved = *ctx;
  bool done = false;
  if (!fl_par_begin(ctx, list.as.list.count - from)) {
    return false;
  }
  memset(&job, 0, sizeof(job));
  job.fold = true;
  job.pair = step;
  job.env = env;
  job.source = list.as.list.items + from;
  fl_par_split(&job, list.as.list.count - from);
  partial = (fl_value *)malloc(job.chunks * sizeof(fl_value));
  job.target = partial;
  if (partial != NULL && fl_par_shape(ctx, &job.shape) &&
      fl_par_dispatch(&job) &&
      fl_par_tally(ctx, &job, &steps, &copied, &peak)) {
    fl_error ignored;
    done = true;
    probe = *ctx;
    ctx->steps += steps;
    ctx->copied += copied;
    ctx->depth_peak = peak;
    for (index = 0; done && index < job.chunks; index += 1) {
      fl_value part = fl_nothing();
      done = fl_par_copy(ctx, &probe, partial[index], &part) &&
             step(ctx, total, part, env, &total, &ignored) == FL_OK;
    }
    if (!done) {
      *ctx = saved;
    }
  }
  free(partial);
  fl_par_end();
  if (done) {
    *acc = total;
  }
  return done;
}

static bool fl_par_offer(size_t index, size_t count, long started,
                         size_t *next) {
  long spent = 0;
  if (index != *next) {
    return false;
  }
  *next = *next * 2;
  spent = fl_par_clock() - started;
  if (spent < FL_PAR_WAIT_NS) {
    return false;
  }
  *next = (size_t)-1;
  return (double)spent / (double)index * (double)(count - index) >=
         (double)FL_PAR_WORTH_NS;
}

fl_status fl_par_map(fl_ctx *ctx, fl_value list, fl_par_item body,
                     const fl_value *env, fl_value *items, fl_error *error) {
  const size_t count = list.as.list.count;
  const bool may = ctx->lane == 0 && count > 2 && fl_par_threads() > 1;
  const long started = may ? fl_par_clock() : 0;
  size_t next = may ? 1 : (size_t)-1;
  size_t index = 0;
  for (index = 0; index < count; index += 1) {
    if (fl_par_offer(index, count, started, &next) &&
        fl_par_map_rest(ctx, list, index, body, env, items)) {
      return FL_OK;
    }
    FL_TRY(body(ctx, list.as.list.items[index], env, &items[index], error));
  }
  return FL_OK;
}

fl_status fl_par_fold(fl_ctx *ctx, fl_value list, fl_value start,
                      fl_par_pair step, const fl_value *env, fl_value *result,
                      fl_error *error) {
  const size_t count = list.as.list.count;
  const bool may = ctx->lane == 0 && count > 2 && fl_par_threads() > 1;
  const long started = may ? fl_par_clock() : 0;
  size_t next = may ? 1 : (size_t)-1;
  size_t index = 0;
  fl_value acc = start;
  const fl_mark mark = fl_region_open(ctx);
  for (index = 0; index < count; index += 1) {
    if (fl_par_offer(index, count, started, &next) &&
        fl_par_fold_rest(ctx, list, index, step, env, &acc)) {
      break;
    }
    FL_TRY(step(ctx, acc, list.as.list.items[index], env, &acc, error));
    FL_TRY(fl_region_recycle(ctx, mark, &acc, error));
  }
  FL_TRY(fl_region_close(ctx, mark, FL_OK, &acc, error));
  *result = acc;
  return FL_OK;
}

#else

size_t fl_par_threads(void) { return 1; }

fl_status fl_par_map(fl_ctx *ctx, fl_value list, fl_par_item body,
                     const fl_value *env, fl_value *items, fl_error *error) {
  size_t index = 0;
  for (index = 0; index < list.as.list.count; index += 1) {
    FL_TRY(body(ctx, list.as.list.items[index], env, &items[index], error));
  }
  return FL_OK;
}

fl_status fl_par_fold(fl_ctx *ctx, fl_value list, fl_value start,
                      fl_par_pair step, const fl_value *env, fl_value *result,
                      fl_error *error) {
  size_t index = 0;
  fl_value acc = start;
  const fl_mark mark = fl_region_open(ctx);
  for (index = 0; index < list.as.list.count; index += 1) {
    FL_TRY(step(ctx, acc, list.as.list.items[index], env, &acc, error));
    FL_TRY(fl_region_recycle(ctx, mark, &acc, error));
  }
  FL_TRY(fl_region_close(ctx, mark, FL_OK, &acc, error));
  *result = acc;
  return FL_OK;
}

#endif

#ifndef FL_SPREAD_MAX_JOBS
#define FL_SPREAD_MAX_JOBS 256
#endif
#ifndef FL_SPREAD_DEFAULT_JOBS
#define FL_SPREAD_DEFAULT_JOBS 64
#endif
#ifndef FL_SPREAD_WAIT_NS
#define FL_SPREAD_WAIT_NS 20000000L
#endif
#ifndef FL_SPREAD_WORTH_NS
#define FL_SPREAD_WORTH_NS 2000000000L
#endif
#ifndef FL_SPREAD_SHARE_NS
#define FL_SPREAD_SHARE_NS 250000000L
#endif
#ifndef FL_SPREAD_SAY_NS
#define FL_SPREAD_SAY_NS 30000000000L
#endif

static size_t fl_spread_wanted = 0;

size_t fl_spread_jobs(void) {
  if (fl_spread_wanted == 0) {
    const char *told = getenv("FLANG_JOBS");
    size_t jobs = 0;
    if (told != NULL && told[0] != '\0') {
      char *end = NULL;
      const unsigned long asked = strtoul(told, &end, 10);
      if (end != told && *end == '\0' && asked > 0) {
        jobs = asked > FL_SPREAD_MAX_JOBS ? FL_SPREAD_MAX_JOBS : (size_t)asked;
      }
    }
    if (jobs == 0) {
#ifdef FL_POSIX_STACK
      const long online = sysconf(_SC_NPROCESSORS_ONLN);
      jobs = online < 1                                ? 1
             : (size_t)online > FL_SPREAD_DEFAULT_JOBS ? FL_SPREAD_DEFAULT_JOBS
                                                       : (size_t)online;
#else
      jobs = 1;
#endif
    }
    fl_spread_wanted = jobs;
  }
  return fl_spread_wanted;
}

#ifdef FL_POSIX_STACK

#include <poll.h>
#include <sys/types.h>
#include <sys/wait.h>

typedef struct fl_spread_head {
  unsigned long long index;
  unsigned long long status;
  unsigned long long steps;
  unsigned long long copied;
  unsigned long long span;
  unsigned long long bytes;
} fl_spread_head;

typedef struct fl_spread_worker {
  pid_t pid;
  int task;
  int result;
  unsigned char *bytes;
  size_t size;
  size_t capacity;
  size_t parsed;
  bool busy;
  bool open;
} fl_spread_worker;

typedef struct fl_spread_slot {
  size_t worker;
  size_t offset;
  size_t bytes;
  bool done;
} fl_spread_slot;

static bool fl_spread_told(const char *name) {
  const char *value = getenv(name);
  return value != NULL && value[0] != '\0';
}

static bool fl_spread_allowed(const fl_ctx *ctx) {
  return ctx->lane == 0 && !fl_spread_child && !fl_lasting.on &&
         !fl_spread_told("FLANG_TIME_OUT") && fl_spread_jobs() > 1;
}

static bool fl_spread_write(int fd, const void *bytes, size_t size) {
  const unsigned char *at = (const unsigned char *)bytes;
  while (size > 0) {
    const ssize_t wrote = write(fd, at, size);
    if (wrote < 0 && errno == EINTR) {
      continue;
    }
    if (wrote <= 0) {
      return false;
    }
    at += wrote;
    size -= (size_t)wrote;
  }
  return true;
}

static bool fl_spread_read(int fd, void *bytes, size_t size) {
  unsigned char *at = (unsigned char *)bytes;
  while (size > 0) {
    const ssize_t got = read(fd, at, size);
    if (got < 0 && errno == EINTR) {
      continue;
    }
    if (got <= 0) {
      return false;
    }
    at += got;
    size -= (size_t)got;
  }
  return true;
}

static void fl_spread_ticks_clear(void) {
  memset(fl_ticks_table, 0, sizeof fl_ticks_table);
  memset(fl_enters_table, 0, sizeof fl_enters_table);
  memset(fl_charge_table, 0, sizeof fl_charge_table);
  fl_ticks_total = 0;
  fl_enters_total = 0;
  fl_charge_total = 0;
  fl_ticks_lost = 0;
  fl_charge_lost = 0;
}

static void fl_spread_ticks_put(fl_memo_buffer *out, unsigned long long kind,
                                const char *name, unsigned long long count) {
  const unsigned long long row[3] = {kind, (unsigned long long)(size_t)name,
                                     count};
  fl_memo_put(out, row, sizeof row);
}

static bool fl_spread_ticks_send(int result) {
  static const struct fl_ticks_slot *const tables[3] = {
      fl_ticks_table, fl_enters_table, fl_charge_table};
  fl_memo_buffer out;
  fl_spread_head head;
  unsigned table = 0;
  unsigned index = 0;
  bool sent = false;
  memset(&out, 0, sizeof out);
  memset(&head, 0, sizeof head);
  head.status = 2u;
  fl_memo_put(&out, &head, sizeof head);
  fl_spread_ticks_put(&out, 3u, NULL, fl_ticks_total);
  fl_spread_ticks_put(&out, 4u, NULL, fl_enters_total);
  fl_spread_ticks_put(&out, 5u, NULL, fl_charge_total);
  fl_spread_ticks_put(&out, 6u, NULL, fl_ticks_lost);
  fl_spread_ticks_put(&out, 7u, NULL, fl_charge_lost);
  for (table = 0; table < 3u; table += 1) {
    for (index = 0; index < FL_TICKS_SLOTS; index += 1) {
      if (tables[table][index].name != NULL) {
        fl_spread_ticks_put(&out, table, tables[table][index].name,
                            tables[table][index].count);
      }
    }
  }
  if (!out.failed) {
    head.bytes = (unsigned long long)(out.size - sizeof head);
    memcpy(out.data, &head, sizeof head);
    sent = fl_spread_write(result, out.data, out.size);
  }
  free(out.data);
  return sent;
}

static bool fl_spread_ticks_take(const unsigned char *bytes, size_t size) {
  static struct fl_ticks_slot *const tables[3] = {
      fl_ticks_table, fl_enters_table, fl_charge_table};
  size_t at = 0;
  if (size % (3u * sizeof(unsigned long long)) != 0) {
    return false;
  }
  for (at = 0; at < size; at += 3u * sizeof(unsigned long long)) {
    unsigned long long row[3];
    memcpy(row, bytes + at, sizeof row);
    switch (row[0]) {
    case 0u:
    case 1u:
    case 2u:
      if (!fl_ticks_add(tables[row[0]], (const char *)(size_t)row[1], row[2])) {
        if (row[0] == 2u) {
          fl_charge_lost += row[2];
        } else {
          fl_ticks_lost += row[2];
        }
      }
      break;
    case 3u:
      fl_ticks_total += row[2];
      break;
    case 4u:
      fl_enters_total += row[2];
      break;
    case 5u:
      fl_charge_total += row[2];
      break;
    case 6u:
      fl_ticks_lost += row[2];
      break;
    case 7u:
      fl_charge_lost += row[2];
      break;
    default:
      return false;
    }
  }
  return true;
}

static void fl_spread_work(fl_ctx *ctx, fl_value list, size_t from, size_t rest,
                           fl_par_item body, const fl_value *env, int task,
                           int result, size_t workers) {
  const size_t steps = ctx->steps;
  const size_t copied = ctx->copied;
  const size_t depth = ctx->depth;
  fl_memo_buffer out;
  fl_spread_child = true;
  fl_ticks_open();
  if (fl_ticks_path != NULL) {
    fl_spread_ticks_clear();
  }
  fl_memo_ready();
  if (workers > 1 && fl_memo.cap > fl_memo.spent) {
    fl_memo.cap = fl_memo.spent + (fl_memo.cap - fl_memo.spent) / workers;
  }
  memset(&out, 0, sizeof out);
  for (;;) {
    unsigned long long index = 0;
    fl_spread_head head;
    fl_value value = fl_nothing();
    fl_value none = fl_nothing();
    fl_error error;
    fl_mark mark;
    fl_status status = FL_OK;
    if (!fl_spread_read(task, &index, sizeof index)) {
      if (fl_ticks_path != NULL && !fl_spread_ticks_send(result)) {
        _exit(5);
      }
      _exit(0);
    }
    if (index >= rest) {
      _exit(3);
    }
    error.code = NULL;
    error.message = NULL;
    ctx->steps = steps;
    ctx->copied = copied;
    ctx->depth_peak = depth;
    mark = fl_region_open(ctx);
    status = body(ctx, list.as.list.items[from + (size_t)index], env, &value,
                  &error);
    memset(&head, 0, sizeof head);
    head.index = index;
    head.status = status == FL_OK ? 0u : 1u;
    head.steps = ctx->steps - steps;
    head.copied = ctx->copied - copied;
    head.span = ctx->depth_peak > depth ? ctx->depth_peak - depth : 0u;
    out.size = 0;
    out.failed = false;
    fl_memo_put(&out, &head, sizeof head);
    if (status == FL_OK) {
      fl_memo_write(&out, value);
    }
    if (out.failed) {
      _exit(4);
    }
    head.bytes = (unsigned long long)(out.size - sizeof head);
    memcpy(out.data, &head, sizeof head);
    if (!fl_spread_write(result, out.data, out.size)) {
      _exit(5);
    }
    if (status != FL_OK) {
      _exit(0);
    }
    (void)fl_region_close(ctx, mark, FL_OK, &none, NULL);
  }
}

typedef struct fl_spread_name {
  unsigned long long hash;
  const char *text;
} fl_spread_name;

static fl_spread_name *fl_spread_names = NULL;
static size_t fl_spread_name_slots = 0;
static size_t fl_spread_name_count = 0;

static const char *fl_spread_name_of(const unsigned char *text, size_t size) {
  const unsigned long long hash = fl_memo_hash(text, size);
  size_t at = 0;
  char *copy = NULL;
  if ((fl_spread_name_count + 1u) * 2u > fl_spread_name_slots) {
    const size_t slots =
        fl_spread_name_slots == 0 ? 256u : fl_spread_name_slots * 2u;
    fl_spread_name *fresh = (fl_spread_name *)calloc(slots, sizeof *fresh);
    size_t index = 0;
    if (fresh == NULL) {
      return NULL;
    }
    for (index = 0; index < fl_spread_name_slots; index += 1) {
      if (fl_spread_names[index].text != NULL) {
        at = (size_t)(fl_spread_names[index].hash &
                      (unsigned long long)(slots - 1u));
        while (fresh[at].text != NULL) {
          at = (at + 1u) & (slots - 1u);
        }
        fresh[at] = fl_spread_names[index];
      }
    }
    free(fl_spread_names);
    fl_spread_names = fresh;
    fl_spread_name_slots = slots;
  }
  at = (size_t)(hash & (unsigned long long)(fl_spread_name_slots - 1u));
  while (fl_spread_names[at].text != NULL) {
    if (fl_spread_names[at].hash == hash &&
        strlen(fl_spread_names[at].text) == size &&
        memcmp(fl_spread_names[at].text, text, size) == 0) {
      return fl_spread_names[at].text;
    }
    at = (at + 1u) & (fl_spread_name_slots - 1u);
  }
  copy = (char *)malloc(size + 1u);
  if (copy == NULL) {
    return NULL;
  }
  memcpy(copy, text, size);
  copy[size] = '\0';
  fl_spread_names[at].hash = hash;
  fl_spread_names[at].text = copy;
  fl_spread_name_count += 1;
  return copy;
}

static const char *fl_spread_take_name(fl_memo_reader *reader) {
  size_t size = 0;
  const char *name = NULL;
  if (!fl_memo_read_size(reader, &size) || size > reader->size - reader->at) {
    reader->failed = true;
    return NULL;
  }
  name = fl_spread_name_of(reader->bytes + reader->at, size);
  reader->at += size;
  if (name == NULL) {
    reader->failed = true;
  }
  return name;
}

static bool fl_spread_take(fl_ctx *ctx, fl_memo_reader *reader, fl_value *out,
                           size_t depth);

static bool fl_spread_take_fields(fl_ctx *ctx, fl_memo_reader *reader,
                                  size_t count, const fl_field **out,
                                  size_t depth) {
  fl_field *fields = NULL;
  size_t index = 0;
  *out = NULL;
  if (count == 0) {
    return true;
  }
  if (count > ((size_t)-1) / sizeof(fl_field)) {
    reader->failed = true;
    return false;
  }
  fields = (fl_field *)fl_arena_alloc(ctx->arena, count * sizeof(fl_field));
  if (fields == NULL) {
    reader->failed = true;
    return false;
  }
  for (index = 0; index < count; index += 1) {
    fields[index].name = fl_spread_take_name(reader);
    if (fields[index].name == NULL ||
        !fl_spread_take(ctx, reader, &fields[index].value, depth + 1u)) {
      reader->failed = true;
      return false;
    }
  }
  *out = fields;
  return true;
}

static bool fl_spread_take(fl_ctx *ctx, fl_memo_reader *reader, fl_value *out,
                           size_t depth) {
  unsigned char tag = 0;
  size_t count = 0;
  size_t index = 0;
  *out = fl_nothing();
  if (depth > 1000000u || !fl_memo_read_raw(reader, &tag, 1u)) {
    reader->failed = true;
    return false;
  }
  switch ((fl_tag)tag) {
  case FL_NOTHING:
    return true;
  case FL_NUMBER:
    out->tag = FL_NUMBER;
    return fl_memo_read_raw(reader, &out->as.number, sizeof out->as.number);
  case FL_FLAG: {
    unsigned char flag = 0;
    if (!fl_memo_read_raw(reader, &flag, 1u) || flag > 1u) {
      reader->failed = true;
      return false;
    }
    out->tag = FL_FLAG;
    out->as.flag = flag == 1u;
    return true;
  }
  case FL_STRING: {
    char *text = NULL;
    if (!fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    text = (char *)fl_arena_alloc(ctx->arena, count + 1u);
    if (text == NULL) {
      reader->failed = true;
      return false;
    }
    if (count > 0) {
      memcpy(text, reader->bytes + reader->at, count);
    }
    text[count] = '\0';
    reader->at += count;
    *out = fl_text_borrow(text, count, fl_utf8_points(text, count));
    return true;
  }
  case FL_LIST: {
    fl_value *items = NULL;
    if (!fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    if (count == 0) {
      *out = fl_list(NULL, 0);
      return true;
    }
    items = (fl_value *)fl_arena_alloc(ctx->arena, count * sizeof(fl_value));
    if (items == NULL) {
      reader->failed = true;
      return false;
    }
    for (index = 0; index < count; index += 1) {
      if (!fl_spread_take(ctx, reader, &items[index], depth + 1u)) {
        return false;
      }
    }
    *out = fl_list(items, count);
    return true;
  }
  case FL_RECORD: {
    fl_record *record =
        (fl_record *)fl_arena_alloc(ctx->arena, sizeof(fl_record));
    if (record == NULL || !fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    record->count = count;
    if (!fl_spread_take_fields(ctx, reader, count, &record->fields, depth)) {
      return false;
    }
    out->tag = FL_RECORD;
    out->as.record = record;
    return true;
  }
  case FL_VARIANT: {
    fl_variant *variant =
        (fl_variant *)fl_arena_alloc(ctx->arena, sizeof(fl_variant));
    if (variant == NULL) {
      reader->failed = true;
      return false;
    }
    variant->name = fl_spread_take_name(reader);
    if (variant->name == NULL || !fl_memo_read_size(reader, &count) ||
        count > reader->size - reader->at) {
      reader->failed = true;
      return false;
    }
    variant->count = count;
    if (!fl_spread_take_fields(ctx, reader, count, &variant->fields, depth)) {
      return false;
    }
    out->tag = FL_VARIANT;
    out->as.variant = variant;
    return true;
  }
  case FL_WORD: {
    unsigned char width = 0;
    unsigned char sign = 0;
    if (!fl_memo_read_raw(reader, &width, 1u) ||
        !fl_memo_read_raw(reader, &sign, 1u) || sign > 1u ||
        (width != 0u && width != 8u && width != 16u && width != 32u &&
         width != 64u)) {
      reader->failed = true;
      return false;
    }
    out->tag = FL_WORD;
    out->as.word.width = width;
    out->as.word.sign = sign == 1u;
    out->as.word.digits = NULL;
    if (!fl_memo_read_raw(reader, &out->as.word.bits,
                          sizeof out->as.word.bits)) {
      return false;
    }
    if (width == 0u && out->as.word.bits > 0u) {
      double *digits = NULL;
      if (out->as.word.bits > (reader->size - reader->at) / sizeof(double)) {
        reader->failed = true;
        return false;
      }
      digits = (double *)fl_arena_alloc(ctx->arena, (size_t)out->as.word.bits *
                                                        sizeof(double));
      if (digits == NULL) {
        reader->failed = true;
        return false;
      }
      out->as.word.digits = digits;
      return fl_memo_read_signed(reader, out);
    }
    return true;
  }
  default:
    reader->failed = true;
    return false;
  }
}

static void fl_spread_say(size_t workers, size_t done, size_t rest,
                          long started) {
  const char *path = getenv("FLANG_WATCH");
  FILE *pulse = NULL;
  long spent = 0;
  if (path == NULL || path[0] == '\0') {
    return;
  }
  pulse = fopen(path, "a");
  if (pulse == NULL) {
    return;
  }
  spent = (fl_par_clock() - started) / 1000000000L;
  fprintf(pulse,
          "%4ld:%02ld  раздача: работников %lu, готово %lu из %lu, сейчас "
          "«%s»\n",
          spent / 60, spent % 60, (unsigned long)workers, (unsigned long)done,
          (unsigned long)rest, fl_now != NULL ? fl_now : "раздача");
  fclose(pulse);
}

#ifndef FL_SPREAD_FLOOR_BYTES
#define FL_SPREAD_FLOOR_BYTES ((unsigned long long)16u << 30)
#endif
#ifndef FL_SPREAD_WORKER_BYTES
#define FL_SPREAD_WORKER_BYTES ((unsigned long long)1u << 30)
#endif

static unsigned long long fl_spread_room(void) {
  FILE *info = fopen("/proc/meminfo", "r");
  char line[256];
  unsigned long long room = 0;
  if (info == NULL) {
    return 0;
  }
  while (fgets(line, sizeof line, info) != NULL) {
    if (strncmp(line, "MemAvailable:", 13) == 0) {
      room = strtoull(line + 13, NULL, 10) * 1024ull;
      break;
    }
  }
  fclose(info);
  return room;
}

static bool fl_spread_give(fl_spread_worker *worker, size_t *next,
                           size_t rest) {
  if (*next >= rest) {
    if (worker->task >= 0) {
      close(worker->task);
      worker->task = -1;
    }
    return true;
  }
  {
    const unsigned long long index = (unsigned long long)*next;
    if (!fl_spread_write(worker->task, &index, sizeof index)) {
      return false;
    }
  }
  *next += 1;
  worker->busy = true;
  return true;
}

static bool fl_spread_parse(fl_spread_worker *worker, size_t self,
                            fl_spread_slot *slots, size_t rest, size_t *done) {
  while (worker->size - worker->parsed >= sizeof(fl_spread_head)) {
    fl_spread_head head;
    memcpy(&head, worker->bytes + worker->parsed, sizeof head);
    if (head.bytes > worker->size - worker->parsed - sizeof head) {
      return true;
    }
    if (head.status == 2u) {
      if (!fl_spread_ticks_take(worker->bytes + worker->parsed + sizeof head,
                                (size_t)head.bytes)) {
        return false;
      }
      worker->parsed += sizeof head + (size_t)head.bytes;
      continue;
    }
    if (head.status != 0u || head.index >= rest || slots[head.index].done) {
      return false;
    }
    slots[head.index].worker = self;
    slots[head.index].offset = worker->parsed;
    slots[head.index].bytes = (size_t)head.bytes;
    slots[head.index].done = true;
    worker->parsed += sizeof head + (size_t)head.bytes;
    worker->busy = false;
    *done += 1;
  }
  return true;
}

static bool fl_spread_drain(fl_spread_worker *worker) {
  if (worker->capacity - worker->size < 65536u) {
    const size_t grown =
        worker->capacity < 65536u ? 131072u : worker->capacity * 2u;
    unsigned char *fresh = (unsigned char *)realloc(worker->bytes, grown);
    if (fresh == NULL) {
      return false;
    }
    worker->bytes = fresh;
    worker->capacity = grown;
  }
  for (;;) {
    const ssize_t got = read(worker->result, worker->bytes + worker->size,
                             worker->capacity - worker->size);
    if (got < 0 && errno == EINTR) {
      continue;
    }
    if (got < 0) {
      return false;
    }
    if (got == 0) {
      worker->open = false;
      return true;
    }
    worker->size += (size_t)got;
    return true;
  }
}

static bool fl_spread_rest(fl_ctx *ctx, fl_value list, size_t from,
                           fl_par_item body, const fl_value *env,
                           fl_value *items, long projected) {
  const size_t rest = list.as.list.count - from;
  size_t workers = fl_spread_jobs();
  size_t started = 0;
  size_t next = 0;
  size_t done = 0;
  size_t index = 0;
  bool failed = false;
  fl_spread_worker *crew = NULL;
  fl_spread_slot *slots = NULL;
  struct pollfd *watch = NULL;
  struct sigaction quiet;
  struct sigaction saved;
  const long began = fl_par_clock();
  long said = began;
  long looked = began;
  bool tight = false;
  fl_ticks_open();
  {
    const long by_time = projected / FL_SPREAD_SHARE_NS;
    if (by_time < (long)workers) {
      workers = by_time < 2 ? 2u : (size_t)by_time;
    }
  }
  if (workers > rest) {
    workers = rest;
  }
  {
    const unsigned long long room = fl_spread_room();
    if (room != 0) {
      const unsigned long long fit =
          room > FL_SPREAD_FLOOR_BYTES
              ? (room - FL_SPREAD_FLOOR_BYTES) / FL_SPREAD_WORKER_BYTES
              : 0u;
      if (fit < (unsigned long long)workers) {
        workers = (size_t)fit;
      }
    }
  }
  if (workers < 2) {
    return false;
  }
  crew = (fl_spread_worker *)calloc(workers, sizeof *crew);
  slots = (fl_spread_slot *)calloc(rest, sizeof *slots);
  watch = (struct pollfd *)calloc(workers, sizeof *watch);
  if (crew == NULL || slots == NULL || watch == NULL) {
    free(crew);
    free(slots);
    free(watch);
    return false;
  }
  memset(&quiet, 0, sizeof quiet);
  quiet.sa_handler = SIG_IGN;
  sigemptyset(&quiet.sa_mask);
  sigaction(SIGPIPE, &quiet, &saved);
  fflush(NULL);
  for (started = 0; started < workers; started += 1) {
    int down[2];
    int up[2];
    pid_t pid = 0;
    if (pipe(down) != 0) {
      break;
    }
    if (pipe(up) != 0) {
      close(down[0]);
      close(down[1]);
      break;
    }
    pid = fork();
    if (pid == 0) {
      for (index = 0; index < started; index += 1) {
        close(crew[index].task);
        close(crew[index].result);
      }
      close(down[1]);
      close(up[0]);
      fl_spread_work(ctx, list, from, rest, body, env, down[0], up[1], workers);
      _exit(6);
    }
    close(down[0]);
    close(up[1]);
    if (pid < 0) {
      close(down[1]);
      close(up[0]);
      break;
    }
    crew[started].pid = pid;
    crew[started].task = down[1];
    crew[started].result = up[0];
    crew[started].open = true;
  }
  if (started < 2) {
    failed = true;
  }
  for (index = 0; index < started && !failed; index += 1) {
    failed = !fl_spread_give(&crew[index], &next, rest);
  }
  while (!failed && done < rest) {
    size_t count = 0;
    int ready = 0;
    for (index = 0; index < started; index += 1) {
      if (crew[index].open) {
        watch[count].fd = crew[index].result;
        watch[count].events = POLLIN;
        watch[count].revents = 0;
        count += 1;
      }
    }
    if (count == 0) {
      failed = true;
      break;
    }
    ready = poll(watch, (nfds_t)count, 1000);
    if (ready < 0 && errno != EINTR) {
      failed = true;
      break;
    }
    if (fl_par_clock() - said >= FL_SPREAD_SAY_NS) {
      said = fl_par_clock();
      fl_spread_say(started, done, rest, began);
    }
    if (fl_par_clock() - looked >= 1000000000L) {
      const unsigned long long room = fl_spread_room();
      looked = fl_par_clock();
      tight = room != 0 && room < FL_SPREAD_FLOOR_BYTES;
    }
    if (ready <= 0) {
      continue;
    }
    count = 0;
    for (index = 0; index < started && !failed; index += 1) {
      fl_spread_worker *worker = &crew[index];
      if (!worker->open) {
        continue;
      }
      if ((watch[count].revents & (POLLIN | POLLHUP | POLLERR)) != 0) {
        if (!fl_spread_drain(worker) ||
            !fl_spread_parse(worker, index, slots, rest, &done)) {
          failed = true;
        } else if (!worker->open && worker->busy) {
          failed = true;
        } else if (!worker->busy && worker->open) {
          size_t others = 0;
          size_t look = 0;
          for (look = 0; look < started; look += 1) {
            if (look != index && crew[look].task >= 0) {
              others += 1;
            }
          }
          if (tight && others > 0 && worker->task >= 0) {
            close(worker->task);
            worker->task = -1;
          } else {
            failed = !fl_spread_give(worker, &next, rest);
          }
        }
      }
      count += 1;
    }
  }
  for (index = 0; index < started; index += 1) {
    if (crew[index].task >= 0) {
      close(crew[index].task);
      crew[index].task = -1;
    }
    if (failed) {
      kill(crew[index].pid, SIGKILL);
    }
  }
  for (index = 0; index < started && !failed && fl_ticks_path != NULL;
       index += 1) {
    while (!failed && crew[index].open) {
      failed = !fl_spread_drain(&crew[index]) ||
               !fl_spread_parse(&crew[index], index, slots, rest, &done);
    }
  }
  for (index = 0; index < started; index += 1) {
    int how = 0;
    while (waitpid(crew[index].pid, &how, 0) < 0 && errno == EINTR) {
    }
    close(crew[index].result);
  }
  sigaction(SIGPIPE, &saved, NULL);
  if (!failed) {
    unsigned long long steps = 0;
    unsigned long long copied = 0;
    unsigned long long span = 0;
    for (index = 0; index < rest && !failed; index += 1) {
      fl_spread_head head;
      memcpy(&head, crew[slots[index].worker].bytes + slots[index].offset,
             sizeof head);
      if (head.steps > (unsigned long long)-1 - steps) {
        failed = true;
      }
      steps += head.steps;
      copied += head.copied;
      if (head.span > span) {
        span = head.span;
      }
    }
    if (!failed && ctx->max_steps != 0 &&
        (ctx->steps > ctx->max_steps ||
         steps > (unsigned long long)(ctx->max_steps - ctx->steps))) {
      failed = true;
    }
    for (index = 0; index < rest && !failed; index += 1) {
      fl_memo_reader reader;
      reader.bytes = crew[slots[index].worker].bytes + slots[index].offset +
                     sizeof(fl_spread_head);
      reader.size = slots[index].bytes;
      reader.at = 0;
      reader.failed = false;
      if (!fl_spread_take(ctx, &reader, &items[from + index], 0u) ||
          reader.failed || reader.at != reader.size) {
        failed = true;
      }
    }
    if (!failed) {
      ctx->steps += (size_t)steps;
      ctx->copied += (size_t)copied;
      if (ctx->depth + (size_t)span > ctx->depth_peak) {
        ctx->depth_peak = ctx->depth + (size_t)span;
      }
    }
  }
  for (index = 0; index < started; index += 1) {
    free(crew[index].bytes);
  }
  free(crew);
  free(slots);
  free(watch);
  return !failed;
}

fl_status fl_spread_map(fl_ctx *ctx, fl_value list, fl_par_item body,
                        const fl_value *env, fl_value *items, fl_error *error) {
  const size_t count = list.as.list.count;
  bool may = count > 1 && fl_spread_allowed(ctx);
  const long started = may ? fl_par_clock() : 0;
  size_t next = 1;
  size_t index = 0;
  for (index = 0; index < count; index += 1) {
    if (may && index == next) {
      const long spent = fl_par_clock() - started;
      next *= 2;
      if (spent >= FL_SPREAD_WAIT_NS) {
        const double projected =
            (double)spent / (double)index * (double)(count - index);
        if (projected >= (double)FL_SPREAD_WORTH_NS) {
          may = false;
          if (fl_spread_rest(ctx, list, index, body, env, items,
                             projected > 9.0e18 ? 9000000000000000000L
                                                : (long)projected)) {
            return FL_OK;
          }
        }
      }
    }
    FL_TRY(body(ctx, list.as.list.items[index], env, &items[index], error));
  }
  return FL_OK;
}

#else

fl_status fl_spread_map(fl_ctx *ctx, fl_value list, fl_par_item body,
                        const fl_value *env, fl_value *items, fl_error *error) {
  size_t index = 0;
  for (index = 0; index < list.as.list.count; index += 1) {
    FL_TRY(body(ctx, list.as.list.items[index], env, &items[index], error));
  }
  return FL_OK;
}

#endif
