# Практикум по flang

Разберём три решения интернет-магазина. Сначала решим, можно ли
отправить заказ. Затем вычислим возврат и докажем, что сумма верна
при любом допустимом запросе. В конце запишем правило скидки
в виде пользовательской истории и вызовем её на кассе.

Новичку стоит начать с коробок. Если вы уже пишете функции, откройте
[пример с возвратом](playground.html#text=0LzQvtC00YPQu9GMIMKr0JLQvtC30LLRgNCw0YLCuwoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0JLQtdGA0L3Rg9GC0YzCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQvtC_0LvQsNGH0LXQvdC-OiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDQv9GA0L7RiNC10L3Qvjog0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0LLQvtC30LLRgNCw0YnQsNC10YIg0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0L7QsdC10YHQv9C10YfQuNCy0LDQtdGCIMKr0L3QtSDQsdC-0LvRjNGI0LUg0L_Qu9Cw0YLQtdC20LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0L7Qv9C70LDRh9C10L3QvgogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9C90LUg0LHQvtC70YzRiNC1INC30LDRj9Cy0LrQuMK7INGA0LXQt9GD0LvRjNGC0LDRgiDQvdC1INCx0L7Qu9GM0YjQtSDQt9Cw0L_RgNC-0YjQtdC90L4KICDQvtCx0LXRgdC_0LXRh9C40LLQsNC10YIgwqvQvNC40L3QuNC80YPQvMK7INC10YHQu9C4INC30LDQv9GA0L7RiNC10L3QviDQvdC1INCx0L7Qu9GM0YjQtSDQvtC_0LvQsNGH0LXQvdC-INGC0L4g0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0LfQsNC_0YDQvtGI0LXQvdC-INC40L3QsNGH0LUg0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0L7Qv9C70LDRh9C10L3QvgogINC_0YDQuNC80LXRgCDCq9GH0LDRgdGC0Ywg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gMzAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMzAwCiAg0L_RgNC40LzQtdGAIMKr0LLRi9GI0LUg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gOTAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gODAwCiAg0LXRgdC70Lgg0LfQsNC_0YDQvtGI0LXQvdC-INC90LUg0LHQvtC70YzRiNC1INC-0L_Qu9Cw0YfQtdC90L4g0YLQviDQt9Cw0L_RgNC-0YjQtdC90L4g0LjQvdCw0YfQtSDQvtC_0LvQsNGH0LXQvdC-Cg) и попробуйте оставить только
два первых постусловия. Что помешает всегда возвращать ноль?

## Можно ли отправить заказ

В [задаче с коробками](category-map.html#associations/quantifiers)
расставьте отметки курьера. Прочитайте выражение на TypeScript рядом с
задачей. Что вернёт `every` для пустого массива? Уберите мысленно
проверку длины и найдите заказ, для которого ответ изменится. Потом откройте
[таблицу заказов](category-map.html#practice/quantifiers?v=001110100).
В строке `f` номер заказа, в `P` готовность позиции, в `S` решение курьера.
Строки `f` и `P` читают по позициям, строку `S` по заказам.

| Заказ | Готовность позиций | Все готовы | Можно отправить |
| --- | --- | --- | --- |
| 0 | `[да, да]` | да | да |
| 1 | `[нет]` | нет | нет |
| 2 | `[]` | да | нет |

Чтобы опровергнуть «все готовы», надо предъявить неготовую позицию.
В пустом заказе таких позиций нет. Курьеру нужно ещё одно условие — хотя
бы одна позиция. Перенесите вторую книгу в заказ 2, задав `f(1) = 2`.
До проверки выпишите новые решения. Должно получиться `[1, 0, 1]`.

## От таблицы к первой функции

Пусть магазин уже сгруппировал позиции по заказам. Для одного заказа
достаточно списка признаков. Сначала напишите тесты для пустого списка,
единственной готовой позиции и задержки в конце. Последний тест ловит
ошибку, когда программа смотрит только на первый элемент.

Сохраните `ship.flang` или [откройте его в песочнице](playground.html#text=0LzQvtC00YPQu9GMIMKr0J7RgtCz0YDRg9C30LrQsMK7CgrRgtC-0YLQsNC70YzQvdCw0Y8g0YTRg9C90LrRhtC40Y8gwqvQktGB0LUg0LPQvtGC0L7QstGLwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0YHRgtCw0YLRg9GB0Ys6INGB0L_QuNGB0L7QuiDQv9GA0LjQt9C90LDQugogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC_0YDQuNC30L3QsNC6CiAg0L_RgNC40LzQtdGAIMKr0L3QtdGCINC30LDQtNC10YDQttC10LrCuwogICAg0LTQsNC90L4g0YHRgtCw0YLRg9GB0Ysg0YDQsNCy0L3QviBbXQogICAg0L7QttC40LTQsNC10YLRgdGPINC00LAKICDRgNCw0LfQsdC-0YAg0YHRgtCw0YLRg9GB0YsKICAgINGB0LvRg9GH0LDQuSDQv9GD0YHRgtC-CiAgICAgINGC0L4g0LTQsAogICAg0YHQu9GD0YfQsNC5INCz0L7Qu9C-0LLQsCDQuCDRhdCy0L7RgdGCCiAgICAgINGC0L4g0LPQvtC70L7QstCwINC4INC_0YDQuNGC0L7QvCAowqvQktGB0LUg0LPQvtGC0L7QstGLwrsg0L7RgiDRhdCy0L7RgdGCKQoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0J7RgtCz0YDRg9C30LjRgtGMwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0YHRgtCw0YLRg9GB0Ys6INGB0L_QuNGB0L7QuiDQv9GA0LjQt9C90LDQugogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC_0YDQuNC30L3QsNC6CiAg0L_RgNC40LzQtdGAIMKr0L3QtdGCINC_0L7Qt9C40YbQuNC5wrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW10KICAgINC-0LbQuNC00LDQtdGC0YHRjyDQvdC10YIKICDQv9GA0LjQvNC10YAgwqvQtdC00LjQvdGB0YLQstC10L3QvdCw0Y8g0LPQvtGC0L7QstCwwrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW9C00LBdCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8g0LTQsAogINC_0YDQuNC80LXRgCDCq9C_0L7RgdC70LXQtNC90Y_RjyDQt9Cw0LTQtdGA0LbQsNC70LDRgdGMwrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW9C00LAsINC90LXRgl0KICAgINC-0LbQuNC00LDQtdGC0YHRjyDQvdC10YIKICDRgNCw0LfQsdC-0YAg0YHRgtCw0YLRg9GB0YsKICAgINGB0LvRg9GH0LDQuSDQv9GD0YHRgtC-CiAgICAgINGC0L4g0L3QtdGCCiAgICDRgdC70YPRh9Cw0Lkg0LPQvtC70L7QstCwINC4INGF0LLQvtGB0YIKICAgICAg0YLQviDQs9C-0LvQvtCy0LAg0Lgg0L_RgNC40YLQvtC8ICjCq9CS0YHQtSDQs9C-0YLQvtCy0YvCuyDQvtGCINGF0LLQvtGB0YIpCg).

```flang
модуль «Отгрузка»

тотальная функция «Все готовы»
  принимает статусы: список признак
  возвращает признак
  пример «нет задержек»
    дано статусы равно []
    ожидается да
  разбор статусы
    случай пусто
      то да
    случай голова и хвост
      то голова и притом («Все готовы» от хвост)

тотальная функция «Отгрузить»
  принимает статусы: список признак
  возвращает признак
  пример «нет позиций»
    дано статусы равно []
    ожидается нет
  пример «единственная готова»
    дано статусы равно [да]
    ожидается да
  пример «последняя задержалась»
    дано статусы равно [да, нет]
    ожидается нет
  разбор статусы
    случай пусто
      то нет
    случай голова и хвост
      то голова и притом («Все готовы» от хвост)
```

В `разбор` первая ветка задаёт ответ для пустого списка. Во второй
`голова` — статус первой позиции, `хвост` — остальные статусы.
Вызов `«Все готовы»` получает более короткий список. Каждый шаг
уменьшает длину, поэтому проверка заканчивается.

```bash
flang check ship.flang --proof
flang test ship.flang
flang run ship.flang --function Отгрузить --args '{"статусы":[true,true]}'
```

```text
модуль «Отгрузка»: функций 2, завершение доказано у 2
…
ship.flang: примеров 4, прошло 4, не прошло 0
доказано: утверждений 0
true
```

Обе функции завершаются. Четыре примера прошли. Проверяемых постусловий
пока нет. Последняя строка разрешает отправку. На входе команды
`run` используйте `true` и `false` из JSON, а в программе — `да` и `нет`.

## Найдите две разные ошибки

1. В `«Отгрузить»` замените `то нет` на `то да`. Запустите `flang test ship.flang`.
   Тест «нет позиций» даст `ожидалось false, получено true`, код возврата 1.
   Верните `нет`.
2. Теперь замените вызов `«Все готовы»` в последней строке на `«Отгрузить»`.
   Проследите `[да]` вручную. Хвост пуст, значит рекурсивный вызов запретит
   отправку. Верните `«Все готовы»` и проверьте, что снова проходят все примеры.
3. Допишите пример для `[нет, да]`. Он должен запретить отправку. Вместе с
   тестом `[да, нет]` он обнаружит проверку только одного края списка.

Для новой задачи сначала спросите, что должно происходить на пустом входе.
Затем проверьте, действует ли то же правило для хвоста. Например, на собрании
все присутствующие могут проголосовать «за», а кворума всё равно нет.
Что надо изменить, если кворум равен двум? Проверку голосов
можно оставить прежней. Вторая функция должна проверить длину списка.

## Как вернуть деньги за покупку

Пусть магазин хранит суммы в копейках. Заказчик просит вернуть 900,
но заплатил 800. Возвращаем 800. Если он просит 300, вернём ровно 300.
Возврат всегда равен меньшей из двух сумм.

Сохраните `refund.flang` или [откройте пример](playground.html#text=0LzQvtC00YPQu9GMIMKr0JLQvtC30LLRgNCw0YLCuwoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0JLQtdGA0L3Rg9GC0YzCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQvtC_0LvQsNGH0LXQvdC-OiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDQv9GA0L7RiNC10L3Qvjog0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0LLQvtC30LLRgNCw0YnQsNC10YIg0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0L7QsdC10YHQv9C10YfQuNCy0LDQtdGCIMKr0L3QtSDQsdC-0LvRjNGI0LUg0L_Qu9Cw0YLQtdC20LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0L7Qv9C70LDRh9C10L3QvgogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9C90LUg0LHQvtC70YzRiNC1INC30LDRj9Cy0LrQuMK7INGA0LXQt9GD0LvRjNGC0LDRgiDQvdC1INCx0L7Qu9GM0YjQtSDQt9Cw0L_RgNC-0YjQtdC90L4KICDQvtCx0LXRgdC_0LXRh9C40LLQsNC10YIgwqvQvNC40L3QuNC80YPQvMK7INC10YHQu9C4INC30LDQv9GA0L7RiNC10L3QviDQvdC1INCx0L7Qu9GM0YjQtSDQvtC_0LvQsNGH0LXQvdC-INGC0L4g0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0LfQsNC_0YDQvtGI0LXQvdC-INC40L3QsNGH0LUg0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0L7Qv9C70LDRh9C10L3QvgogINC_0YDQuNC80LXRgCDCq9GH0LDRgdGC0Ywg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gMzAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMzAwCiAg0L_RgNC40LzQtdGAIMKr0LLRi9GI0LUg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gOTAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gODAwCiAg0LXRgdC70Lgg0LfQsNC_0YDQvtGI0LXQvdC-INC90LUg0LHQvtC70YzRiNC1INC-0L_Qu9Cw0YfQtdC90L4g0YLQviDQt9Cw0L_RgNC-0YjQtdC90L4g0LjQvdCw0YfQtSDQvtC_0LvQsNGH0LXQvdC-Cg).

```flang
модуль «Возврат»

тотальная функция «Вернуть»
  принимает оплачено: неотрицательное, запрошено: неотрицательное
  возвращает неотрицательное
  обеспечивает «не больше платежа» результат не больше оплачено
  обеспечивает «не больше заявки» результат не больше запрошено
  обеспечивает «минимум» если запрошено не больше оплачено то результат равен запрошено иначе результат равен оплачено
  пример «часть платежа»
    дано оплачено равно 800
    дано запрошено равно 300
    ожидается 300
  пример «выше платежа»
    дано оплачено равно 800
    дано запрошено равно 900
    ожидается 800
  если запрошено не больше оплачено то запрошено иначе оплачено
```

```bash
flang check refund.flang --proof
flang test refund.flang
flang run refund.flang --function Вернуть --args '{"оплачено":800,"запрошено":900}'
```

```text
…
постусловие «минимум» функции «Вернуть» — доказано
…
refund.flang: примеров 2, прошло 2, не прошло 0
доказано: утверждений 3
800
```

Все три условия доказаны, независимая проверка повторила три доказательства.
Оба примера прошли. Последняя строка показывает возврат. Тип `неотрицательное` задаёт целые
числа от нуля до 2⁵³ − 1. Поэтому можно работать с копейками без округления.

Замените 900 в команде на −1, набрав `-1`. Получите `FLANG_TYPE` и код
возврата 1 до вычисления. Верните 900. Теперь замените последнюю строку
программы на `0` с тем же отступом и повторите `check`. Среди ошибок
`FLANG_PROPERTY` будет пара `оплачено = 1, запрошено = 1`. Обе верхние
границы соблюдены, но вернуть надо единицу. Восстановите последнюю строку.

## Если возвратов несколько

Два вызова с платежом 800 и заявками 600 и 500 вернут в сумме 1100.
Каждый вызов удовлетворяет доказанным условиям. Как изменить вход?

Передавайте остаток. После первого возврата остаётся 200. Второй вызов
вернёт 200, остаток станет нулём. Выполните второй шаг сами.

```bash
flang run refund.flang --function Вернуть --args '{"оплачено":200,"запрошено":500}'
```

```text
доказано: утверждений 3
200
```

Для последовательности заявок храните пару из остатка и уже выданной
суммы. Изначально это `(800, 0)`. Шаг с возвратом `r` переводит `(b, s)`
в `(b − r, s + r)`. Из `0 ≤ r ≤ b` следует неотрицательность нового
остатка. Равенство `(b − r) + (s + r) = b + s` сохраняет исходную сумму.

## Обработайте список за один проход

Если кассе нужен только остаток, достаточно хранить одно число.
[Свёртка](tour-lists-and-strings.html) начинает с лимита и передаёт
результат шага следующей заявке. Для каждой строки спросите, сколько
останется после выдачи меньшей из двух сумм.

Сохраните `batch.flang` или [запустите пример](playground.html#text=0LzQvtC00YPQu9GMIMKr0JfQsNGP0LLQutC4wrsKCtGC0L7RgtCw0LvRjNC90LDRjyDRhNGD0L3QutGG0LjRjyDCq9Ch0L_QuNGB0LDRgtGMwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0LHQsNC70LDQvdGBOiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINGB0YPQvNC80LA6INC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9CyINC_0YDQtdC00LXQu9Cw0YUg0L7RgdGC0LDRgtC60LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0LHQsNC70LDQvdGBCiAg0LXRgdC70Lgg0YHRg9C80LzQsCDQvdC1INCx0L7Qu9GM0YjQtSDQsdCw0LvQsNC90YEg0YLQviDQsdCw0LvQsNC90YEg0LzQuNC90YPRgSDRgdGD0LzQvNCwINC40L3QsNGH0LUgMAoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0J7RgdGC0LDRgtC-0LrCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQu9C40LzQuNGCOiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDRj9Cy0LrQuDog0YHQv9C40YHQvtC6INC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINC_0YDQuNC80LXRgCDCq9Cx0LXQtyDQt9Cw0Y_QstC-0LrCuwogICAg0LTQsNC90L4g0LvQuNC80LjRgiDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNGP0LLQutC4INGA0LDQstC90L4gW10KICAgINC-0LbQuNC00LDQtdGC0YHRjyA4MDAKICDQv9GA0LjQvNC10YAgwqvRh9Cw0YHRgtC40YfQvdC-wrsKICAgINC00LDQvdC-INC70LjQvNC40YIg0YDQsNCy0L3QviA4MDAKICAgINC00LDQvdC-INC30LDRj9Cy0LrQuCDRgNCw0LLQvdC-IFs2MDAsIDUwXQogICAg0L7QttC40LTQsNC10YLRgdGPIDE1MAogINC_0YDQuNC80LXRgCDCq9Cy0LXRgdGMINC_0LvQsNGC0ZHQtsK7CiAgICDQtNCw0L3QviDQu9C40LzQuNGCINGA0LDQstC90L4gODAwCiAgICDQtNCw0L3QviDQt9Cw0Y_QstC60Lgg0YDQsNCy0L3QviBbNjAwLCA1MDBdCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMAogINGB0LLRkdGA0YLQutCwINC30LDRj9Cy0LrQuCDQvdCw0YfQuNC90LDRjyDRgSDQu9C40LzQuNGCINC60LDQuiDQsdCw0LvQsNC90YEg0Lgg0YHRg9C80LzQsCDihpIgwqvQodC_0LjRgdCw0YLRjMK7INC-0YIg0LHQsNC70LDQvdGBINC4INGB0YPQvNC80LAK).

```flang
модуль «Заявки»

тотальная функция «Списать»
  принимает баланс: неотрицательное, сумма: неотрицательное
  возвращает неотрицательное
  обеспечивает «в пределах остатка» результат не больше баланс
  если сумма не больше баланс то баланс минус сумма иначе 0

тотальная функция «Остаток»
  принимает лимит: неотрицательное, заявки: список неотрицательное
  возвращает неотрицательное
  пример «без заявок»
    дано лимит равно 800
    дано заявки равно []
    ожидается 800
  пример «частично»
    дано лимит равно 800
    дано заявки равно [600, 50]
    ожидается 150
  пример «весь платёж»
    дано лимит равно 800
    дано заявки равно [600, 500]
    ожидается 0
  свёртка заявки начиная с лимит как баланс и сумма → «Списать» от баланс и сумма
```

```bash
flang check batch.flang --proof
flang test batch.flang
flang run batch.flang --function Остаток --args '{"лимит":800,"заявки":[600,50]}'
```

```text
постусловие «в пределах остатка» функции «Списать» — доказано
…
batch.flang: примеров 3, прошло 3, не прошло 0
доказано: утверждений 1
150
```

Остаток меняется по шагам `800 → 200 → 150`. Примеры проверяют три списка.
Компилятор доказал, что один шаг не увеличивает остаток. В строке
`независимая проверка повторила 0 из 1` видно, что второе ядро
этот вывод не воспроизвело. У всей свёртки постусловия пока нет.

Замените 50 на 500. Остаток упадёт до нуля. Теперь поменяйте заявки местами.
Итог тот же, зато в первом порядке второй клиент получит 200, во втором —
первый по исходной очереди получит 300. Хранить один остаток достаточно
для отчёта о балансе. Для ответа клиенту нужны и суммы отдельных возвратов.

Докажите по [индукции](first-proof.html), что конечный остаток не превосходит
лимита. Пустой список оставляет лимит без изменения. Для непустого списка
примените предположение индукции к хвосту с **любым** начальным остатком.
Тогда итог не больше остатка после головы, а тот не больше лимита.
Где понадобится слово «любым», если первая заявка уже уменьшила лимит?

При параллельных запросах чтение и обновление остатка должны происходить
атомарно. Разберите, как два процесса могут прочитать одни и те же 800
в [программе с базой данных](database.html).

## От пользовательской истории к коду

[Разобрать User Story](user-stories.html) · [Проверить четыре покупки](playground.html#example=story-cases)

Кассир вводит скидку в процентах. Магазин разрешает скидку до 30%.
Что должна сделать касса, если ввести 40? Можно отклонить запрос или
уменьшить скидку. Последняя строка истории фиксирует выбор магазина.

```flang
модуль «Скидка по карте»

объект «Роль»
  «кассир»: признак

история «Ограничить скидку»
  как «кассир»
  хочу «скидка» не больше 30
  чтобы "скидка по карте не превышала тридцати процентов"
  при «скидка» не меньше 0
  тогда при «скидка» 40 ответ 30
```

Компилятор превращает историю в функцию с двумя параметрами. Строка
`как` задаёт право сотрудника, `при` задаёт область допустимых запросов.
Строка `хочу` задаёт верхнюю границу, а `тогда` даёт исполняемый пример.
Текст после `чтобы` объясняет решение человеку.

В [полном примере](https://github.com/digitable-lol/flang/blob/main/flang/experimental/discount-story.flang) функция «Скидка на кассе» вызывает историю.
Запустите команды из корня репозитория.

```sh
f=flang/experimental/discount-story.flang
flang test "$f"
flang check "$f" --proof --strict
flang run "$f" --function 'Скидка на кассе' --args '{"сотрудник":{"кассир":true},"запрос":40}'
```

1. В терминале вы увидите `Пройдено примеров   4/4`. Проверены запросы
   0, 15, 30 и 40. Последняя команда вернёт 30.
2. Строка `Доказано   2/2` относится к двум постусловиям о верхней границе,
   в истории и в вызывающей функции. Сама граница допускает даже
   постоянный ответ 0. Какой из четырёх примеров первым опровергнет
   такую реализацию?
3. Поменяйте в команде `true` на `false`. Затем верните `true` и
   запросите −1. В обоих случаях вы получите `FLANG_PRECONDITION`.
   Название нарушенного условия укажет, что исправить.

Для разбора доказательств добавьте `--explain` к `check --proof`.
При перенаправлении краткий отчёт можно включить через `FLANG_OUTPUT=human`.
Для обработки программой используйте `flang check "$f" --proof --json`.

### Как проверить три правила одновременно

В [истории с четырьмя примерами](https://github.com/digitable-lol/flang/blob/main/flang/experimental/discount-cases.flang) после строки `при скидке не меньше 0` идут
четыре строки `тогда`. Проверьте ноль, обычную скидку, сам предел и превышение.

```sh
bootstrap/flang test flang/experimental/discount-cases.flang
```

Теперь владелец карты получает хотя бы 5%. Магазин ограничивает скидку
30%. При запросе от 20% включается ещё одно правило акции.

| Набор | Что произойдёт |
|---|---|
| `checkout` | Акция требует минимум 20%. При запросе 25% подходят ответы от 20 до 30%. |
| `checkout-conflict` | Акция требует минимум 40%. Уже при запросе 20% ни один ответ не укладывается в лимит 30%. |
| `checkout-wrong-answer` | Условия совместимы. Во втором примере лимита ответ 3% нарушает минимум карты 5%. |

```sh
sets=flang/proof/probes/story-set/programs
bootstrap/flang io flang/experimental/story-set-check.fscript --plan Check \
  --max-steps 400000000 --timeout 600000 -- "$sets/checkout"
```

Замените `checkout` в команде именем второго или третьего набора.
Оба завершаются с кодом 1. В первом случае нужно пересмотреть правило,
во втором достаточно исправить ожидаемый ответ. Попробуйте поставить 5%
вместо 3% и повторить проверку.

## Как узнать знакомый приём

| Вопрос к задаче | Что сделать на бумаге | Что попробовать |
| --- | --- | --- |
| Что сломается при переносе позиции? | Снова выписать все позиции заказа | [Кванторы и замена базы](categories.html) |
| Что допустимо вернуть? | Найти наибольшую сумму под обеими границами | [Произведение в порядке](category-map.html#practice/limits/binary-product) |
| Можно ли обрабатывать заявки по частям? | Сравнить два порядка расстановки скобок при неизменном порядке заявок | [Моноиды и категории](categories.html) |
| Как сохранить сумму после каждого шага? | Проверить начальное состояние и один шаг | [Первое доказательство](first-proof.html) |

Завтра попробуйте решить без подсказки задачу про собрание и задачу про два
возврата. Через неделю замените заказы на группы доступа. У какой пустой
группы проверка «каждый участник подтвердил вход» пропустит действие?
Сформулируйте правило, найдите минимальный ошибочный вход и добавьте тест.

## Основной маршрут

| Шаг | Что читать | После шага вы умеете |
| --- | --- | --- |
| 1 | [Установка](install.html) | вызвать `flang --version` и получить версию |
| 2 | [Первая программа](getting-started.html) | написать функцию с тестом, проверить её (`flang check`) и запустить (`flang run`) |
| 3 | [Первое доказательство](first-proof.html) | записать предусловие и постусловие, прочитать контрпример, дописать доказательство по индукции |
| 4 | [Тур по языку](tour-functions.html), шесть страниц с упражнениями | писать функции со свёрткой, своими типами и `разбор`; исправить ошибку `FLANG_NOT_TOTAL` |
| 5 | [Какую конструкцию когда брать](which-construct.html), [Операции языка](operations.html) | перенести на flang задачу, которую решали на другом языке |

Вместо шага 4 можно пройти `flangtutor`: двенадцать уроков в терминале, ответ
проверяет компилятор. Программа входит в готовые сборки.

## Дальше по задаче

После шага 5 порядок свободный. Выбирайте по тому, что нужно программе.

| Задача | Что читать | После шага вы умеете |
| --- | --- | --- |
| привычные циклы и классы | [Во что переписываются циклы и классы](surface-sugar.html) | писать `цикл` и `класс` и знать, во что они переписываются |
| больше доказательств | [Как читать отчёт о доказательствах](how-proofs-work.html), [Теоремы по шагам](manual-proofs.html), [Компилятор отверг доказательство](proof-refused.html) | прочитать весь вывод `flang check --proof` и исправить теорему по сообщению `FLANG_PROOF_…` |
| файлы, сеть, процессы | [Граница между flang и хостом](host-boundary.html), [Процессы и надзор](processes.html), [Базы данных](database.html) | прочитать файл из программы командой `flang io` |
| код на другом языке | [Генерация кода на C и JavaScript](emit-walkthrough.html), [Встроить в чужую программу](embedding.html), [Модули и пакеты](packages.html) | сгенерировать проект командой `flang emit` и собрать его |

## Справочники

К этим страницам возвращаются по мере надобности:
[Конструкции языка](language.html), [Команды](cli.html),
[Коды ошибок](diagnostics.html), [Словарь языка](glossary.html),
[Известные ограничения](limits.html).

## Если застряли

| Что нужно | Команда |
| --- | --- |
| увидеть ошибки файла | `flang check файл.flang` |
| увидеть, что доказано | `flang check файл.flang --proof` |
| увидеть все команды | `flang --help` |

Сообщение об ошибке начинается с кода: `FLANG_TYPE`, `FLANG_NOT_TOTAL`,
`FLANG_PROOF_INDUCTION_STEP`. Коды с `FLANG_PROOF_` разобраны на странице
[Компилятор отверг доказательство](proof-refused.html), остальные — в
[справочнике кодов ошибок](diagnostics.html). Ошибки установки и запуска —
на странице [Если не работает](troubleshooting.html).
