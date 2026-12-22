# Machine learning, OCR and audio

## Train a model on examples

A warehouse ships parcels in small and large boxes. For each past shipment we know its mass
in grams and the box size. Use those pairs to select a box for the next parcel.

The [nearest centroid method](https://scikit-learn.org/stable/modules/generated/sklearn.neighbors.NearestCentroid.html)
computes the mean mass of each group. Assign a new parcel to the group with the closer mean.
In a tie, choose the larger box.

| Box | Training masses, g | Mean mass, g |
| --- | --- | --- |
| S | `[100,110,120]` | 110 |
| L | `[300,310,320]` | 310 |

The boundary lies halfway between the means at `(110 + 310) / 2 = 210` g.
The function `«Обучить»` learns that parameter. The function `«Коробка»` uses it for new parcels.
Save these functions and the mean calculation in `parcel.flang`.

```flang
модуль «Parcel»

тотальная функция «Среднее»
  принимает ряд: список числа
  возвращает число
  пусть сумма равно свёртка ряд начиная с 0 как итог и х → итог плюс х
  если (длина ряд) равно 0 то 0 иначе сумма делить на (длина ряд)

тотальная функция «Обучить»
  принимает малые: список числа, большие: список числа
  возвращает число
  требует «есть обе группы» ((длина малые) больше 0) и притом ((длина большие) больше 0)
  требует «группы по возрастанию» («Среднее» от малые) меньше («Среднее» от большие)
  пример «между 110 и 310»
    дано малые равно [100, 110, 120]
    дано большие равно [300, 310, 320]
    ожидается 210
  ((«Среднее» от малые) плюс («Среднее» от большие)) делить на 2

тотальная функция «Коробка»
  принимает масса: число, порог: число
  возвращает строка
  пример «лёгкая посылка»
    дано масса равно 200
    дано порог равно 210
    ожидается "S"
  пример «ровно на границе»
    дано масса равно 210
    дано порог равно 210
    ожидается "L"
  если масса меньше порог то "S" иначе "L"
```

```bash
flang run parcel.flang --function Обучить --args '{"малые":[100,110,120],"большие":[300,310,320]}'
flang run parcel.flang --function Коробка --args '{"масса":200,"порог":210}'
```

```text title="The boundary in grams, then the box size for a 200 g parcel"
210
"S"
```

Change the masses of the large parcels to `[240,250,260]`. The new boundary is 180 g.
Pass that value to `«Коробка»` in place of 210. The same 200 g parcel now gets size `"L"`.

To measure accuracy, set some shipments aside before training and compare predictions to their actual boxes.
A bulky, lightweight parcel may need a large box. This model has no measurements of its dimensions.

The [Statistics](https://github.com/digitable-lol/flang/blob/main/flang/stdlib/stats.flang)
module provides `«Среднее»`. Some claims in its dependencies have only been tested on examples.
Using the built-in fold (`свёртка`) to compute the mean here lets you run this program without `--trust`.

## Recognize digits from pixels

In this small optical character recognition (OCR) example, compare a digit with two templates.
Each image has five rows of three pixels. A one marks a filled pixel and a zero marks the background.

```text title="Zero, one and a one with a missing pixel"
111   010   010
101   110   110
101   010   010
101   010   010
111   111   011
```

Read each row from left to right, starting at the top. The third image becomes `010110010010011`.
The Hamming distance counts the positions where two images differ.
Allow one mismatch. If both templates are further away, return `"?"`.

In `digits.flang`, the `«Числа до»` function from the
[Lists](https://github.com/digitable-lol/flang/blob/main/flang/stdlib/lists.flang)
standard library module generates pixel positions 1 through 15. The filter keeps positions that differ.

```flang
модуль «Digits»
  использует «Lists» только «Числа до»

функция «Расхождения»
  принимает кадр: строка, образец: строка
  возвращает число
  требует «одинаковый размер» (длина кадр) равно (длина образец)
  длина (отфильтровать («Числа до» от (длина кадр)) где н →
    (символ н в кадр) не равен (символ н в образец))

функция «Цифра»
  принимает кадр: строка
  возвращает строка
  требует «пять рядов по три точки» (длина кадр) равно 15
  требует «двоичные точки» (длина (отфильтровать (разложить кадр на символы) где х →
    (х не равен "0") и притом (х не равен "1"))) равен 0
  пример «ноль»
    дано кадр равно "111101101101111"
    ожидается "0"
  пример «пустой кадр»
    дано кадр равно "000000000000000"
    ожидается "?"
  пример «повреждена единица»
    дано кадр равно "010110010010011"
    ожидается "1"
  пусть ноль равно «Расхождения» от кадр и "111101101101111"
  пусть один равно «Расхождения» от кадр и "010110010010111"
  если ноль не больше 1 то "0" иначе если один не больше 1 то "1" иначе "?"
```

```bash
flang run digits.flang --function Цифра --args '{"кадр":"010110010010011"}'
```

```text title="A one with a missing pixel"
"1"
```

Try an empty image, `000000000000000`. The program returns `"?"`.
A string of the wrong length or containing other characters fails a precondition.
The program expects an aligned grid. A photograph would first require you to locate and align the digit.

## Analyze sound in windows with a fast Fourier transform

How could you find short, low sounds resembling snores in a recording?
Start with one feature, the fraction of energy in a chosen frequency band.
A tone generator or engine noise could also produce a high value.
This example uses synthetic samples. It cannot identify a sound source or assess anyone’s health.

A **window** is a stretch of signal analyzed as one unit. At 800 samples per second,
eight samples cover 10 ms. Adjacent frequencies are `800 / 8 = 100` Hz apart.

A [fast Fourier transform](https://www.dspguide.com/ch12/2.htm) (FFT) computes the frequency components.
In `audio.flang`, the `«Четыре»` function processes odd and even positions separately.
The fields `р` and `м` hold the real and imaginary parts of the coefficient at the first positive frequency.
The `«Объединить»` function rotates the coefficients of the second group and combines them with the first.
The factor `0.7071067811865476` approximates `1/√2`.

```flang
модуль «Audio»

объект «Четвёрка»
  ноль: число
  р: число
  м: число
  два: число

тотальная функция «Четыре»
  принимает а: число, б: число, ц: число, д: число
  возвращает «Четвёрка»
  пусть левая равно а плюс ц
  пусть правая равно б плюс д
  запись «Четвёрка» с ноль равным (левая плюс правая) и р равным (
    а минус ц) и м равным (д минус б) и два равным (левая минус правая)

тотальная функция «Мощность»
  принимает р: число, м: число
  возвращает число
  (р умножить на р) плюс (м умножить на м)

тотальная функция «Объединить»
  принимает ч: «Четвёрка», н: «Четвёрка»
  возвращает список числа
  пусть р равно (н.р плюс н.м) умножить на 0.7071067811865476
  пусть м равно (н.м минус н.р) умножить на 0.7071067811865476
  [«Мощность» от (ч.ноль плюс н.ноль) и 0,
   2 умножить на («Мощность» от (ч.р плюс р) и (ч.м плюс м)),
   2 умножить на («Мощность» от ч.два и н.два),
   2 умножить на («Мощность» от (ч.р минус р) и (ч.м минус м)),
   «Мощность» от (ч.ноль минус н.ноль) и 0]

функция «Спектр»
  принимает окно: список числа
  возвращает список числа
  пример «тон 200 Гц»
    дано окно равно [1, 0, -1, 0, 1, 0, -1, 0]
    ожидается [0, 0, 32, 0, 0]
  если (длина окно) равно 8
    то «Объединить» от (
      «Четыре» от (элемент 1 в окно) и (элемент 3 в окно) и (элемент 5 в окно) и (элемент 7 в окно)) и (
      «Четыре» от (элемент 2 в окно) и (элемент 4 в окно) и (элемент 6 в окно) и (элемент 8 в окно))
    иначе пустой список

функция «Доля»
  принимает спектр: список числа
  возвращает число
  пусть низ равно (элемент 2 в спектр) плюс (элемент 3 в спектр)
  пусть верх равно (элемент 4 в спектр) плюс (элемент 5 в спектр)
  если (низ плюс верх) равен 0 то 0 иначе низ делить на (низ плюс верх)

функция «Признаки»
  принимает окна: список список числа
  возвращает список числа
  пример «тишина, тон, высокие частоты»
    дано окна равно [[0,0,0,0,0,0,0,0], [1,0,-1,0,1,0,-1,0], [1,-1,1,-1,1,-1,1,-1]]
    ожидается [0,1,0]
  пример «неполное окно»
    дано окна равно [[1,0]]
    ожидается [-1]
  отобразить окна как окно → если (длина окно) равно 8 то «Доля» от («Спектр» от окно) иначе -1
```

:::cost-fft

```bash
flang run audio.flang --function Спектр --args '{"окно":[1,0,-1,0,1,0,-1,0]}'
```

```text title="Squared magnitudes with frequency pairs combined at 0, 100, 200, 300 and 400 Hz"
[0,0,32,0,0]
```

For a [real signal](https://numpy.org/doc/stable/reference/routines.fft.html), the negative frequencies
have the same squared magnitudes as their positive counterparts.
Doubling the contributions at 100, 200 and 300 Hz accounts for both halves.
The constant component (0 Hz) and the top frequency (400 Hz) each count once.

For each window, `«Доля»` divides the sum at 100 and 200 Hz by the sum of all four values from 100 to 400 Hz.
If the denominator is zero, return 0. For a window of the wrong length, `«Признаки»` returns −1.

```bash
flang run audio.flang --function Признаки --args '{"окна":[[0,0,0,0,0,0,0,0],[1,0,-1,0,1,0,-1,0],[1,-1,1,-1,1,-1,1,-1]]}'
```

```text title="Silence, a 200 Hz tone and a 400 Hz tone"
[0,1,0]
```

Distinguishing sounds would require labeled recordings and sequences of windows.
Hold out entire recordings for evaluation. Neighboring windows in one recording can be almost identical.

## Plotting a function

Save this module as `plot.flang`. Each x gives one value of f(x) = x².

```flang
модуль «График»

тотальная функция «Квадраты»
  принимает иксы: список числа
  возвращает список числа
  пример «Пять точек»
    дано иксы равно [0, 1, 2, 3, 4]
    ожидается [0, 1, 4, 9, 16]
  отобразить иксы как икс → икс умножить на икс
```

```bash
flang run plot.flang Квадраты 'иксы=[0,1,2,3,4]' > points.json
```

The plot uses the five values from `points.json`. Move the slider to inspect each point.

:::cost-squares

To plot a different set of values in the terminal, pipe the same file to Python 3. Each block represents one unit.

```bash
python3 -c 'import json, sys
for y in json.load(sys.stdin):
    print(str(y).rjust(3), "█" * int(y))' < points.json
```

```text title="f(x)"
  0
  1 █
  4 ████
  9 █████████
 16 ████████████████
```
