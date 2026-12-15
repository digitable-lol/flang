[Back to README](../../README.md) · [Documentation index](../README.md)

# From a business rule to Python code

A library charges 50 for an overdue book, adds 150 for a delay of at
least 14 days and adds another 300 for an overdue rare book. The maximum
fine is 500.

In the [Fine module](../examples/library-api/lib/fine.flang), the function
«Рассчитать штраф» (calculate the fine) implements the fee schedule.
The postcondition sets the upper bound.

```flang
модуль «Fine»

объект «Просроченная выдача»
  «дней просрочки»: число
  «книга редкая»: признак

тотальная функция «Рассчитать штраф»
  принимает «выдача»: «Просроченная выдача»
  возвращает число
  обеспечивает «Штраф ограничен» результат не больше 500
  пример «Вернули вовремя»
    дано «выдача» равно (запись «Просроченная выдача» с «дней просрочки» равным 0 и «книга редкая» равным нет)
    ожидается 0
  пример «Вовремя, хотя книга редкая»
    дано «выдача» равно (запись «Просроченная выдача» с «дней просрочки» равным 0 и «книга редкая» равным да)
    ожидается 0
  пример «Просрочка на три дня»
    дано «выдача» равно (запись «Просроченная выдача» с «дней просрочки» равным 3 и «книга редкая» равным нет)
    ожидается 50
  пример «Просрочка на две недели»
    дано «выдача» равно (запись «Просроченная выдача» с «дней просрочки» равным 14 и «книга редкая» равным нет)
    ожидается 200
  пример «Две недели и редкая книга»
    дано «выдача» равно (запись «Просроченная выдача» с «дней просрочки» равным 14 и «книга редкая» равным да)
    ожидается 500
  пусть «дней» равно («выдача».«дней просрочки»)
  пусть «редкая» равно («выдача».«книга редкая»)
  пусть «за просрочку» равно если «дней» больше 0 то 50 иначе 0
  пусть «за долгую» равно если «дней» не меньше 14 то 150 иначе 0
  пусть «за редкую» равно если («редкая» равен да) и притом («дней» больше 0) то 300 иначе 0
  («за просрочку» плюс «за долгую») плюс «за редкую»
```

## Check the fee schedule

```sh
flang test docs/examples/library-api/lib/fine.flang
flang check docs/examples/library-api/lib/fine.flang --proof --explain
```

Examples check individual calculations. For a rare book returned 14 days
late, all three charges apply and the fine reaches 500. The postcondition
requires that the function never return more than 500. The compiler proves
this bound. The independent checker does not replay this particular proof.

In a copy of the file, try raising the rare book surcharge from 300 to 350.
The same input now produces 550, violating both the expected example result
and the upper bound.

## Compare the generated code

Run these commands from the repository root and compare the function in
the two output directories.

```sh
flang emit docs/examples/library-api/lib/fine.flang --target python --out out
flang emit docs/examples/library-api/lib/fine.flang --target python --out unchecked --no-check
```

By default the compiler omits the run-time check for this proved
postcondition. With `--no-check` the compiler skips source analysis.
The generated function in this version checks the bound at run time.

```python
    # постусловие «Штраф ограничен»
    if not rt.post(
        ctx, rt.lte(ctx, _t5, rt.number(500.0)), "Штраф ограничен", "Рассчитать штраф"
    ):
        raise rt.fail(
            "FLANG_PROPERTY",
            "нарушено свойство «Штраф ограничен» функции «Рассчитать штраф»",
        )
```

The call to `rt.post` checks the condition before returning the result.
A violation raises `FLANG_PROPERTY`. Run `flang test` separately in CI
because `emit` does not execute examples.

See also [termination checks](totality.md)
and [integration with other languages](../site/embedding.md).
