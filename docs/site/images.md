# Image comparison and colour

## Finding similar images

A catalog contains copies of the same photo at several sizes. To find likely matches,
encode the pattern of light and dark areas as a 1024-bit **perceptual fingerprint**.

Start with decoded pixels. Specify the width (`ширина`) and height (`высота`) in pixels.
In `rgb`, list pixels from left to right, row by row from the top.
Each pixel has three integer channels from 0 to 255. For example, `[255,0,0]` is red.

1. Resize to 32 × 32 using [nearest neighbor](https://pillow.readthedocs.io/en/stable/handbook/concepts.html#filters).
   For output column `x` from 0 to 31, use source column `floor((2x + 1) × width / 64)`.
   For rows, substitute the row number and height. In flang, list indices start at 1.
2. Compute the [gray level](https://pillow.readthedocs.io/en/stable/reference/Image.html#PIL.Image.Image.convert)
   as `0.299R + 0.587G + 0.114B`. Multiply the weights by 1000 to use integer arithmetic.
3. Write `1` for pixels brighter than the frame average and `0` for the rest.
   Comparing `level × 1024 > sum` avoids division.
4. Count positions where the fingerprints disagree. This **Hamming distance** ranges from 0 to 1024.

In `image.flang`, `«Сравнить»` checks the dimensions and channels of both frames.
`«Числа до»` from [Lists](https://github.com/digitable-lol/flang/blob/main/flang/stdlib/lists.flang)
gives the indices 1 through 32 for both axes. `«Отпечаток»` returns a string of 1024 zeros and ones.

```flang
модуль «Picture»
  использует «Lists» только «Числа до»

объект «Кадр»
  ширина: неотрицательное
  высота: неотрицательное
  rgb: список список неотрицательное

функция «Пиксель»
  принимает цвет: список неотрицательное
  возвращает признак
  пример «слишком ярко»
    дано цвет равно [256,0,0]
    ожидается нет
  ((длина цвет) равно 3) и притом (пусто (отфильтровать цвет где канал → канал больше 255))

функция «Координата»
  принимает место: число, размер: число
  возвращает число
  пусть центр равно ((2 умножить на место) плюс 1) умножить на размер
  (центр минус (центр остаток от 64)) делить на 64

функция «Серый»
  принимает кадр: «Кадр», х: число, ряд: число
  возвращает число
  пусть столбец равно «Координата» от (х минус 1) и кадр.ширина
  пусть линия равно «Координата» от (ряд минус 1) и кадр.высота
  пусть индекс равно (линия умножить на кадр.ширина) плюс столбец плюс 1
  пусть ц равно элемент индекс в кадр.rgb
  (299 умножить на (элемент 1 в ц)) плюс (587 умножить на (элемент 2 в ц)) плюс (114 умножить на (элемент 3 в ц))

функция «Верный размер»
  принимает кадр: «Кадр»
  возвращает признак
  пусть количество равно кадр.ширина умножить на кадр.высота
  пусть размер равно (количество больше 0) и притом ((длина кадр.rgb) равно количество)
  размер и притом (пусто (отфильтровать кадр.rgb где ц → не («Пиксель» от ц)))

функция «Отпечаток»
  принимает кадр: «Кадр»
  возвращает строка
  пусть ось равно «Числа до» от 32
  пусть ряды равно (отобразить ось как ряд →
    отобразить ось как х → «Серый» от кадр и х и ряд)
  пусть сумма равно (свёртка ряды начиная с 0 как всего и ряд →
    свёртка ряд начиная с всего как итог и тон → итог плюс тон)
  пусть биты равно (отобразить ряды как ряд → соединить (отобразить ряд как тон →
    если (тон умножить на 1024) больше сумма то "1" иначе "0") по "")
  соединить биты по ""

функция «Различия в строке»
  принимает первая: строка, вторая: строка, сдвиг: число, ось: список числа
  возвращает число
  длина (отфильтровать ось где х →
    (символ (х плюс сдвиг) в первая) не равен (символ (х плюс сдвиг) в вторая))

функция «Сравнить»
  принимает а: «Кадр», б: «Кадр»
  возвращает число
  требует «есть все пиксели» («Верный размер» от а) и притом («Верный размер» от б)
  пусть первая равно «Отпечаток» от а
  пусть вторая равно «Отпечаток» от б
  пусть ось равно «Числа до» от 32
  свёртка ось начиная с 0 как всего и ряд → всего плюс («Различия в строке»
    от первая и вторая и ((ряд минус 1) умножить на 32) и ось)
```

:::cost-image

Compare two 2 × 2 frames. In the second one, replace the white pixel with black.

```bash
flang run image.flang --function Сравнить --args '{"а":{"ширина":2,"высота":2,"rgb":[[255,0,0],[0,255,0],[0,0,255],[255,255,255]]},"б":{"ширина":2,"высота":2,"rgb":[[255,0,0],[0,255,0],[0,0,255],[0,0,0]]}}'
```

```text title="Differing bits out of 1024"
512
```

Why did half the bits change? The average gray level fell from 127.5 to 63.75.
The red pixel, with a gray level of 76.245, is now brighter than average too.

| Region | First frame | Second frame | Bit before and after |
| --- | --- | --- | --- |
| Top left | Red | Red | 0 → 1 |
| Top right | Green | Green | 1 → 1 |
| Bottom left | Blue | Blue | 0 → 0 |
| Bottom right | White | Black | 1 → 0 |

One source pixel fills a 16 × 16 square here. Two squares changed, for a total of `2 × 16 × 16 = 512` bits.
Set the last pixel of the second frame back to white `[255,255,255]`. The distance drops to zero.

Rank candidates by increasing distance and check the originals.
All solid colors yield the same fingerprint. Downsampling can lose detail,
and shifting or cropping the image changes the positions of bright areas.

## The HSV color wheel

The [HSV model](https://docs.python.org/3/library/colorsys.html#colorsys.hsv_to_rgb)
represents color by hue, saturation and value. Keep saturation and value at 100%.
Give the hue as an integer angle in degrees, increasing clockwise.
Red starts on the right at 0°, green sits at 120° and blue at 240°.

In `wheel.flang`, `«Канал»` finds the shortest angular distance to a primary color.
The channel stays at 255 up to 60° and at zero from 120° on.
Between those angles it decreases linearly. Adding 30 before integer division by 60
rounds to the nearest integer, with ties rounded up.

```flang
модуль «Wheel»

тотальная функция «Канал»
  принимает фаза: число
  возвращает число
  пусть д равно если фаза не больше 180 то фаза иначе 360 минус фаза
  пусть н равно (255 умножить на (120 минус д)) плюс 30
  если д не больше 60
    то 255
    иначе если д не меньше 120 то 0 иначе (н минус (н остаток от 60)) делить на 60

тотальная функция «Цвет»
  принимает угол: неотрицательное
  возвращает список числа
  пример «оранжевый»
    дано угол равно 30
    ожидается [255, 128, 0]
  пример «полный оборот»
    дано угол равно 360
    ожидается [255, 0, 0]
  пусть градус равно угол остаток от 360
  [«Канал» от градус,
   «Канал» от ((градус плюс 240) остаток от 360),
   «Канал» от ((градус плюс 120) остаток от 360)]

тотальная функция «Палитра»
  принимает углы: список неотрицательное
  возвращает список список числа
  отобразить углы как угол → «Цвет» от угол
```

:::cost-wheel

```bash
flang run wheel.flang --function Цвет --args '{"угол":30}'
```

```text title="RGB at 30°"
[255,128,0]
```

### Drawing the wheel in a browser

Run these commands in Bash in the directory containing `wheel.flang`.
The `seq` command lists all 360 angles. The resulting `palette.js` contains an array of 360 RGB triples.

```bash
printf 'const palette = ' > palette.js
flang run wheel.flang --function Палитра --args "{\"углы\":[$(seq -s , 0 359)]}" >> palette.js
```

Save `wheel.html` in the same directory and open it in a browser.
For each point in the ring, `Math.atan2` gives the angle from the center in radians.
Convert it to degrees to look up the color in the array.
The fourth value, `255`, makes the pixel opaque.

```html
<!doctype html>
<meta charset="utf-8">
<title>HSV</title>
<canvas width="320" height="320"></canvas>
<script src="palette.js"></script>
<script>
  const ctx = document.querySelector("canvas").getContext("2d");
  const ring = ctx.createImageData(320, 320);
  for (let y = 0; y < 320; y++) {
    for (let x = 0; x < 320; x++) {
      const dx = x - 159.5, dy = y - 159.5;
      const r = Math.hypot(dx, dy);
      if (r < 100 || r > 150) continue;
      const h = Math.round(Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
      ring.data.set([...palette[h], 255], 4 * (y * 320 + x));
    }
  }
  ctx.putImageData(ring, 0, 0);
</script>
```
