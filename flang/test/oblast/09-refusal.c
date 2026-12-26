#include <stdio.h>
#include <string.h>
#include "flang_runtime.h"

static fl_arena arena;
static fl_ctx ctx;

void nachalo(void) {
  fl_arena_init(&arena);
  fl_ctx_init(&ctx, &arena);
}

/* Мусор: n выдач по 256 байт, ничем не связанных с результатом. */
void musor(size_t n) {
  size_t i = 0;
  for (i = 0; i < n; i += 1) {
    void *block = fl_arena_alloc(&arena, 256);
    if (block == NULL) { printf("НЕТ ПАМЯТИ\n"); }
  }
}

/* Список из n чисел в арене. */
fl_value spisok(size_t n) {
  fl_value *items = NULL;
  size_t i = 0;
  fl_error error;
  if (fl_list_alloc(&ctx, n, &items, &error) != FL_OK) { printf("НЕТ ПАМЯТИ\n"); }
  for (i = 0; i < n; i += 1) items[i] = fl_number((double)i);
  return fl_list(items, n);
}

/* The host can hand us an empty borrowed string with a null pointer.
   A nonempty span without storage cannot be moved or dereferenced. */
static int borrowed_string(size_t bytes) {
  fl_error error = {0};
  fl_value value = fl_text_borrow(NULL, bytes, bytes);
  fl_mark mark = fl_region_open(&ctx);
  size_t before;
  musor(10000);
  before = arena.handed;
  if (fl_region_close(&ctx, mark, FL_OK, &value, &error) != FL_OK)
    return 0;
  if (value.tag != FL_STRING || value.as.string.bytes != bytes ||
      value.as.string.points != bytes)
    return 0;
  if (bytes == 0)
    return arena.handed < before && value.as.string.utf8 != NULL &&
           value.as.string.utf8[0] == 0;
  return arena.handed == before && value.as.string.utf8 == NULL;
}

int main(void) {
  fl_mark region;
  fl_error error;
  fl_value result = fl_nothing();
  fl_status status = FL_OK;
  nachalo();
  if (!borrowed_string(1) || !borrowed_string(0)) {
    fl_arena_release(&arena);
    return 1;
  }
  error.code = NULL;
  error.message = NULL;
  region = fl_region_open(&ctx);
  musor(10000);
  /* Отказ строит текст в арене — ровно как это делает fl_fail изнутри. */
  status = fl_fail(&ctx, &error, FL_CODE_TYPE, "число %d не годится", 42);
  status = fl_region_close(&ctx, region, status, &result, &error);
  printf("статус: %d\n", (int)status);
  printf("текст: %s\n", error.message);
  fl_arena_release(&arena);
  return 0;
}
