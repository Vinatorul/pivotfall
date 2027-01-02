# Разработка и проверки

Здесь описаны запуск Pivotfall из исходников, тесты, сборка для браузера
и [формат уровня в JSON](#формат-уровня-в-json).

Все команды ниже выполняются из корня репозитория.

## Окружение

`project.godot` требует Godot 4.6.x. Команды в этом документе проверены на
Godot 4.6.1, и эту же версию закрепляет CI. Для Web export нужны официальные
templates той же версии, что и запущенный Godot.

Проверить окружение и открыть главное меню:

```sh
godot --version
godot --path .
```

Полезные прямые точки входа:

```sh
godot --path . res://scenes/level_editor.tscn
godot --path . res://scenes/level_runtime_arena.tscn
```

Первая команда открывает встроенный редактор. Вторая запускает изолированный
standalone runtime Arena 01 и нужна в основном для диагностики; обычная игра
начинается с главного меню.

## Импорт после свежего checkout

Перед первым headless-тестом соберите импортированные ресурсы и реестр
`class_name`:

```sh
godot --headless --path . --import
```

Без этого шага свежий checkout может выдать parse/load errors при запуске
скрипта через `--script`, хотя исходники не повреждены. CI всегда выполняет
import до тестов.

## Smoke-тесты

### Полный runner

```sh
bash tests/run_smoke_tests.sh
```

Runner автоматически находит все `tests/*_smoke.gd`.
Для каждого теста он:

- запускает Godot в headless-режиме с фиксированной частотой 60 кадров;
- пишет отдельный лог в `builds/logs/smoke`;
- проверяет код завершения;
- считает `SCRIPT ERROR:` и `Failed to load script` ошибками;
- требует финальный маркер, составленный из имени теста, например
  `CAMPAIGN_SMOKE_OK` для `campaign_smoke.gd`;
- останавливается после первой ошибки.

### Выбранные тесты

Runner принимает один или несколько путей внутри `tests/`:

```sh
bash tests/run_smoke_tests.sh tests/campaign_smoke.gd
```

```sh
bash tests/run_smoke_tests.sh \
  tests/level_editor_smoke.gd \
  tests/level_import_export_smoke.gd
```

Тот же тест можно запустить напрямую, если нужен чистый вывод Godot без
проверок runner:

```sh
godot --headless --fixed-fps 60 --path . \
  --script res://tests/campaign_smoke.gd
```

### Настройки runner

Runner понимает переменные окружения:

- `GODOT_BIN` — путь к Godot; по умолчанию `godot`;
- `SMOKE_LOG_DIR` — каталог логов; по умолчанию
  `builds/logs/smoke`;
- `SMOKE_TEST_TIMEOUT_SECONDS` — лимит одного теста; по умолчанию 300 секунд,
  `0` отключает лимит.

Для timeout runner использует `timeout` или `gtimeout`. Если ни одной команды
нет, он печатает предупреждение и продолжает без локального лимита; в CI
`timeout` доступен.

Пример с другим бинарником и увеличенным лимитом:

```sh
GODOT_BIN=/path/to/godot \
SMOKE_TEST_TIMEOUT_SECONDS=600 \
bash tests/run_smoke_tests.sh tests/campaign_smoke.gd
```

### Карта покрытия

Источник истины — сами файлы `tests/*_smoke.gd`; runner не хранит отдельный
ручной список. Текущее покрытие удобно делить на четыре группы:

- кампания и оболочка: `arena_select`, `campaign`, `campaign_order_progress`,
  `campaign_progress`, `community_levels`, `level_foundation`, `main_menu`, `pause_menu`;
- данные и редактор: `level_editor`, `level_import_export`,
  `level_object_catalog`, `linked_mechanisms`;
- механики и арены: `catapult_platform`, `counterweight_arena`, `domino_arena`,
  `double_jump_arena`, `double_jump_pickup`, `exam_arena`, `gate_arena`,
  `pressure_plate`, `shooter_enemy`, `shove_enemy`, `spike_arena`,
  `spike_trap`, `toggle_wall`, `vertical_platform`;
- управление, feedback и анимации: `enemy_elimination_feedback`,
  `hazard_feedback`, `impact_feedback`, `lethal_enemy`, `mechanism_animation`,
  `mobile_controls`, `patrol_enemy_animation`, `player_attack_animation`,
  `player_locomotion_animation`, `shooter_enemy_animation`,
  `shove_enemy_animation`.

К имени из списка нужно добавить `tests/` и суффикс `_smoke.gd`.

## Локальный Web export

Установите официальные Web export templates, совпадающие с версией Godot, и
выполните:

```sh
mkdir -p builds/web
godot --headless --path . --export-release Web builds/web/index.html
python3 -m http.server 8060 --directory builds/web
```

Сборка будет доступна по адресу `http://localhost:8060`. Открывать
`builds/web/index.html` напрямую через `file://` нельзя: WebAssembly и
связанные файлы должны загружаться по HTTP.

Preset `Web`:

- включает JSON-уровни в export;
- исключает `tests/*` и `builds/*`;
- создаёт однопоточную сборку без GDExtension и PWA;
- не требует специальных cross-origin headers для thread support.

## CI и GitHub Pages

Workflow находится в
[`.github/workflows/deploy-pages.yml`](../.github/workflows/deploy-pages.yml).
Он закрепляет Godot и export templates версии 4.6.1 и проверяет контрольные
суммы загружаемых архивов.

Для pull request workflow выполняет:

1. checkout;
2. headless-import проекта;
3. полный `bash tests/run_smoke_tests.sh`;
4. Web export и проверку обязательных `index.html`, `index.js`, `index.pck` и
   `index.wasm`.

Push в `main` и ручной запуск после тех же проверок дополнительно загружают
Pages artifact и выполняют deploy. Pull request никогда не публикует Pages.
При ошибке workflow сохраняет import, smoke и Web-export logs как artifact.

Опубликованная сборка доступна по адресу
[vinatorul.github.io/pivotfall](https://vinatorul.github.io/pivotfall/).

## Архитектурные контракты

### Кампания и runtime

- `campaign.json` — единственный источник порядка, ID, путей и названий 17
  встроенных арен.
- До запуска кампания проверяет manifest и все перечисленные JSON-уровни.
  Частично загруженный каталог не передаётся в `CampaignRunner`.
- Во время игры runner держит один дочерний runtime. Переход, поражение и
  restart заменяют его целиком, поэтому состояние механик не протекает между
  попытками.
- Replay из `ВЫБОР АРЕН` и прямой debug-переход через `F1` не продвигают
  постоянное сохранение.
- Прогресс записывается через проверяемый временный файл и резервную копию;
  загрузчик валидирует данные до использования.

### Уровни и редактор

Путь данных остаётся общим для кампании, импортированных уровней и теста в
редакторе:

```text
JSON → codec → validator → builder → LevelRuntimeArena
```

- JSON использует закрытую версионированную схему и не может ссылаться на
  произвольные сцены, скрипты или ресурсы.
- Builder создаёт runtime только после успешной проверки данных и разрешает
  связи механизмов после регистрации стабильных ID.
- Embedded playtest получает неизменяемый снимок черновика. Restart тестирует
  тот же снимок, а состояние runtime не возвращается в модель редактора.
- Новый data-driven тип требует согласованных изменений каталога объектов,
  проверки и кодирования, builder, редактора и smoke-покрытия. Одна новая
  сцена не считается завершённой поддержкой типа.

### Формат уровня в JSON

Один файл описывает одну арену. Лимит в UTF-8 — 262 144 байта (256 КиБ).
Неизвестные поля и типы объектов не допускаются.

| Поле | Требования |
|---|---|
| `schema_version`, `level_id`, `title` | Все три поля обязательны. Поддерживается только версия `1`. Длина названия — от 1 до 80 символов. |
| `objective`, `clear_message` | Необязательны. Подсказка — до 160 символов, текст завершения — от 1 до 160. Пробелы по краям не входят в длину этих строк и названия. |
| `canvas` | Обязательный объект с тремя полями. Ширина `width` — 960, высота `height` — 540, шаг сетки `grid_size` — целое число от 1 до 512. |
| `objects` | Обязательный массив, не более 512 объектов. В нём обязательны ровно один `player_spawn` и хотя бы один враг (`patrol_enemy`, `shove_enemy` или `shooter_enemy`). |

У каждого объекта обязательны `type`, уникальный в пределах арены `id`
и координаты. Для `level_id` и `id` действует шаблон `[a-z][a-z0-9_]{0,63}`.
Для `level_id` запрещены имена `con`, `prn`, `aux`, `nul`, `com1`–`com9`
и `lpt1`–`lpt9`.

**Координаты и размеры** задаются в целых пикселях. Начало координат —
левый верхний угол, X растёт вправо, Y — вниз. Размеры положительны.
Координаты могут не совпадать с сеткой.

- Для `solid_rect`, `spike_trap`, `toggle_platform`, `toggle_wall` и
  `pressure_plate` обязателен `rect` — `[x, y, ширина, высота]`. Точка
  `[x, y]` задаёт левый верхний угол прямоугольника.
- Для остальных типов обязательно поле `position` со значением `[x, y]`.
  У `catapult_platform` это середина левого края, у остальных — центр.
  Размер можно задать отдельно в поле `size` — `[ширина, высота]`.

**Параметры объектов.** Дополнительные поля в таблице необязательны.

| Тип | Поля |
|---|---|
| `solid_rect` | `one_way` и `shoot_through` по умолчанию равны `false`. Включить оба сразу нельзя. |
| `spike_trap` | Шипы привязаны к опоре, если примыкают к ней сверху или снизу и целиком помещаются по ширине. ID опоры не задаётся. |
| `player_spawn`, `double_jump_pickup` | Кроме положения и размера, других параметров нет. |
| `patrol_enemy`, `shove_enemy` | `direction` равен `-1` или `1`. Скорость патрульного задаёт `speed`, толкача — `patrol_speed`. Оба значения лежат в диапазоне от 0 до 1000. |
| `shooter_enemy` | `line_length` задаёт дальность прицеливания от 0 до 10 000 пикселей. |
| `catapult_platform` | `launch_impulse` задаёт две составляющие импульса, `launch_direction` — направление (`-1` или `1`). `landing_y` — целая координата Y для расчёта места посадки, от 0 до 540. |
| `vertical_platform` | `travel_direction` — `up`, `down`, `left` или `right`. `travel_distance` — целое число от 1 до 960 пикселей. `travel_time` — время в пути в секундах. По умолчанию лифт едет на 136 пикселей вниз за секунду. Весь путь платформы должен помещаться в игровом поле от (32, 32) до (928, 540). |
| `toggle_platform`, `toggle_wall` | `starts_active` по умолчанию равен `true`. |

При загрузке старых арен `piston` превращается в `vertical_platform` с тем же
ID и временем в пути. При экспорте в JSON сохраняется только новый тип.

Параметры толкача, стрелка, лифта и катапульты со значениями по умолчанию
приведены в [каталоге объектов](../scripts/levels/level_object_catalog.gd).
Для полей `*_time` допустимы значения от 0,001 до 60 секунд.

**Связи.** У `hinge` и `pressure_plate` обязательно одно из двух полей —
`target_id` с одним ID или `target_ids` с массивом из 1–512 разных ID.
Указывать оба поля сразу нельзя. Все цели должны существовать на той же
арене, но могут идти дальше в массиве `objects`.

- Шарнир управляет `toggle_platform`, `toggle_wall`, `vertical_platform`
  и `catapult_platform`. Несколько шарниров могут управлять одной целью.
- Плита управляет теми же механизмами, кроме катапульты. Её цели
  нельзя подключать к другим плитам или шарнирам. У плиты обязательно
  логическое поле `active_while_pressed`. У каждой связанной платформы
  и ворот `starts_active` должно иметь противоположное значение. Если
  плита управляет лифтом, `active_while_pressed` должно быть `true`.

**Кампания.** В [campaign.json](../campaign.json) массив `levels` задаёт
порядок арен. Для каждой записи обязательны путь `path`, название в
каталоге `catalog_title` и `level_id`. ID должен совпадать с `level_id`
в файле арены. Например, [arena_07.json](../levels/arena_07.json) описывает
восьмую арену «Лифт».
При переходе на следующую арену игра показывает `advance_message`
из кампании вместо `clear_message` уровня. Поле `final_behavior` определяет,
что произойдёт после последней арены.

Примеры — [простая арена](../levels/arena_01.json),
[плита и мост](../levels/arena_16.json),
[настройки врагов и катапульты](../levels/arena_08.json).

## Диагностика

### Parse error на свежем checkout

Сначала выполните:

```sh
godot --headless --path . --import
```

Затем повторите выбранный smoke-тест через runner.

### Runner завершился без понятной ошибки

Откройте соответствующий файл в `builds/logs/smoke`. Runner отдельно проверяет
код завершения, script/load errors и success marker, поэтому строка `FAILED`
в терминале обычно указывает, какой из трёх контрактов нарушен.

### Нет локального timeout

Предупреждение об отсутствии `timeout` и `gtimeout` не означает падение теста.
Runner продолжит работу без лимита. Сам CI запускается в окружении с
`timeout` и дополнительно ограничен на уровне job.

### Web export не находит templates

Установите официальные templates той же версии, которую показывает
`godot --version`. CI использует пару Godot 4.6.1 + templates 4.6.1.

### Web-сборка не открывается с диска

Не используйте `file://`. Запустите локальный HTTP-сервер командой из раздела
«Локальный Web export» и откройте `http://localhost:8060`.

## Связанные документы

- [README проекта](../README.md)
- [Дизайн игры и планы развития](CONCEPT.md)
- [Редактор уровней](CONCEPT.md#редактор-уровней)
