# Native Godot prototype
Separate local-only prototype. No production account migration or server writes. Existing Android client remains unchanged. Open project.godot in Godot 4. City art copied from existing assets in CI. Ranking, managers, full onboarding and server integration are pending.

## Migration decision
Start the Godot client with fresh local progress. No legacy save migration is required. Do not delete production Supabase data. Keep the prototype application ID until Android export and gameplay are verified.

## Быстрый браузерный предпросмотр

На ветке `ui-start-font-20261129` изменения Godot запускают
[Godot Web Preview](https://github.com/james95vu-ui/Ai/actions/workflows/godot-web-preview.yml).
В запуске доступны два артефакта:

- `godot-web-report` содержит PNG со всех семи вкладок и экрана энергии, отчёт
  `results.json` и журналы. Проверка использует касания Chromium на 360×640 и 412×915,
  проверяет границы кнопок, смену вкладок, начисление монет и покупку улучшения энергии.
- `godot-web-preview` содержит готовую браузерную сборку. Распакуйте её,
  запустите в этой папке `python3 -m http.server 8765` и откройте
  [локальный предпросмотр](http://127.0.0.1:8765/).

Для редактирования и запуска с компьютера нужны Godot 4.4.1, соответствующий
однопоточный шаблон экспорта Web и Python с пакетами `fonttools` и `Pillow`.

```bash
tools/godot-web-preview.sh --serve
```

Откройте [локальный предпросмотр](http://127.0.0.1:8765/). После изменений снова
запустите скрипт и обновите страницу. Можно оставить сервер запущенным и
повторить экспорт в другом терминале командой `tools/godot-web-preview.sh`.
Для автоматических касаний и новых PNG в другом терминале выполните
`node tools/godot-web-check.cjs` с установленным Playwright и Chromium.

Предпросмотр открывает тапалку с тестовым профилем в Урус-Мартане.
Состояние игровой сессии сбрасывается при обновлении страницы.
Для режима предусмотрены отключение запросов к игровому серверу, отключение
фоновой музыки и локальная конфигурация без Google-входа. Экран рейтинга
доступен для проверки вёрстки, его содержимое зависит от серверного API.
Полная нативная съёмка карты с 20 уровнями доступна в ручном
запуске `Godot visual preview`.

## Личный кошелёк и стройка

Тапалка начисляет личные монеты. Чтобы направить их на постройку, откройте
«Город» → «Выбрать стройку» и выберите объект. На тапалке появится карточка
с общим процентом завершения и суммой, собранной на следующий уровень.
Кнопка «Внести» списывает до 100 монет, учитывая баланс и остаток до
следующего уровня. Выбор и взносы хранятся в сохранении игрока для каждого
города. Значения на панели обновляются сразу после оплаты.
