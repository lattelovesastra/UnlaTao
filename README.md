# UnlaTao 1.0

Шутер для Linux x86-64 на основе [Untitled Momentum Game v0.1.1](https://github.com/narezy/UMG/tree/v0.1.1) от narezy.

## Чем UnlaTao отличается от оригинала

- **Мультиплеер** — кооператив на двоих по локальной сети (LAN).
- **Арсенал** — девять видов оружия, у каждого по две атаки.
- **Обновлённый интерфейс** — русский и английский языки, светлая и тёмная темы.
- **Сохранение прогресса** — можно продолжить одиночный или сетевой забег.
- **Новые боссы** — пять противников с уникальными атаками.
- **Новые карты** — «Прибой» и «Пинбол» для сражений, «Орбита» для песочницы.

## Скачать и запустить

Скачай [UnlaTao для Linux x86-64](https://github.com/lattelovesastra/UnlaTao/releases/latest/download/UnlaTao) и выполни в папке с файлом:

```bash
chmod +x UnlaTao
./UnlaTao
```

Для совместной игры запусти одну версию UnlaTao на двух компьютерах. Хост выбирает **Кооператив по LAN → Создать игру**, второй игрок вводит локальный IPv4-адрес хоста. Игра использует UDP-порт `24577`.

## Сборка из исходников

Понадобятся Python 3 и оригинальный Linux-экспорт UMG v0.1.1. Скрипт `build.py` проверяет SHA-256 исходного файла и собирает новый исполняемый файл из него и изменений в `src/`. Редактор Godot для этого не нужен.

1. Скачай `umg-0.1.1-linux.x86_64` со [страницы релиза UMG](https://github.com/narezy/UMG/releases/tag/v0.1.1).
2. Сохрани файл как `~/.local/opt/umg-0.1.1/umg.original`.
3. Из корня репозитория выполни:

```bash
python3 build.py
./build/UnlaTao
```

## Песочница

Выбери **Долину** или **Орбиту**. На обеих картах `Tab` открывает меню предметов, противников и физики. На «Орбите» голубые порталы соединяют центр с башнями и сохраняют скорость, оранжевые катапульты перебрасывают между станциями, а в фиолетовых полях можно прыгать выше и подбрасывать предметы в слабой гравитации.

## Тесты

Пример проверки улучшений, волн и сохранений в отдельном профиле:

```bash
python3 build.py --test runs
XDG_DATA_HOME="$(mktemp -d)/umg-test-data" ./build/umg-test --headless --audio-driver Dummy --fixed-fps 60 --quit-after 2300
```

Остальные сценарии находятся в [`tests/`](tests/). Доступные варианты сборки: `python3 build.py --help`.

## Лицензия

UnlaTao и исходный проект [narezy/UMG](https://github.com/narezy/UMG) распространяются по [GPL-3.0](LICENSE). Шрифт Pangolin — по [SIL Open Font License 1.1](src/fonts/OFL.txt).

Фото латте — [Blue coffee cup](https://commons.wikimedia.org/wiki/File:Blue_coffee_cup_%28Unsplash%29.jpg), rawpixel.com, [CC0](https://creativecommons.org/publicdomain/zero/1.0/). Фото Тилкайо предоставил latte.
