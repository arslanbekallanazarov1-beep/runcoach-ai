# AI_STATE

Создан: 2026-11-20

## Метрики

| Проверка | 2026-11-20 baseline (2a19cfc) | 2026-12-10 текущее |
|---|---|---|
| Backend `PYTHONPATH=src python -m unittest discover -s tests` | ✅ 48 OK | ✅ 66 OK (+5 нагрузочных/конкурентных тестов, удалён временный DEBUG_IP_LOG) |
| `flutter analyze` | ⚠️ 1 warning (unused import) | ✅ No issues found |
| `flutter test` | ❌ 53 passed, 2 failed | ✅ 78 passed (+12 мультидевайсных тестов 320×568..430×932, 640×360 landscape, 1.25x font RU/EN) |
| Python lint / types | не настроены | не настроены |

## Backlog

### HIGH
- **H9. Неиспользуемый экран `screens/gear_tracker_screen.dart` (307 строк):** оставлен, т.к. покрыт `test/gear_tracker_test.dart`; остальные 6 мёртвых файлов удалены.
- **H2b. JWT без отзыва, срок 30 дней.** `auth_service.py:38,72-117`. Логаут/смена пароля не инвалидирует токен.
- **H3. Два конфиг-слоя, мёртвый код** (`settings.py`, `llm_client.py` не используются; `os.getenv` напрямую в `ai_service.py`, `auth_service.py`, `database.py`, `main.py`). Отложено по указанию Арсена.
- **H5. Схема БД через ALTER TABLE на старте** (`src/runcoach_ai/database.py`); создание `training_plans` вложено под `if "runs" in tables`. Решение Арсена: Alembic — отдельной задачей позже.

### MEDIUM
- **M1. `pyproject.toml` невалиден по смыслу:** `python = ">=3.11"` в dependencies, poetry-синтаксис в `[project.dependencies]`, устаревшие пакеты (`psycopg2-binary`, `python-jose`), расхождение с `requirements.txt`.
- **M2. Зависимости без верхних границ/lock** (`requirements.txt`: `fastapi>=0.110.0` и т.д.) — невоспроизводимые сборки. venv на Python 3.15, Docker на 3.12.
- **M3. Дублирование Pydantic-моделей:** `TrainingPlanRequest` ≡ `CreateTrainingPlanRequest`; одинаковые email-валидаторы в `RegisterRequest`/`LoginRequest` (`main.py:42-112`).
- **M4. `main.py` 787 строк** — роуты, схемы, сериализация в одном файле. Фронт: `analyze_run_screen.dart` 1157, `profile_screen.dart` 1010 строк.
- **M6. `HTTPException` в `get_heart_rate_zones` без `from error`** (`main.py:664`); ветка `except ValueError` фактически недостижима при валидации max_hr 120-240.
- **M7. Остатки удалённой функции «друзья»** в `lib/l10n/app_strings.dart:438,492-493` после удаления `friend_service.dart`.
- **M8. Неиспользуемый файл `frontend/lib/theme/app_theme.dart`** после перевода приложения только на тёмную `EliteTheme.dark`.

### LOW
- **L1. Доступность:** Semantics/semanticLabel/tooltip встречаются только в 5 файлах `frontend/lib` из 49.
- **L2. Python-линтер и type-checker не настроены.**

## In progress

## Done
- **C4. Два падающих Flutter-теста** — `0f7cc42`. Восстановлена светлая тема и выровнен локальный расчёт зон с бэкендом. Проверено: `flutter analyze` чисто, `flutter test` 55/55.
- **C1. Атомарная замена плана** — `5b54370`. Удаление старого и вставка нового плана в одной транзакции.
- **C2. DELETE активного плана** — `84a01cd`. Возвращает `409` вместо фальшивого `200 {"status":"deleted"}`.
- **H1. Порядок тренировок по дню недели** — `8009d1f`. Календарная сортировка для en/ru.
- **C3. Rate-limit `/login`** — `0dd16e6`, обновлено: 10 неудач по email за 15 мин → `429` + `Retry-After` (без IP).
- **Защита данных в `.gitignore`** — `a7f6e63`. Добавлены правила для `*.bak`, `*.backup`, `*.orig`, `*~`, `*.db.*`, `*.db-journal/-wal/-shm`, `*.sqlite-*`, `*.dump`, `*.jks`, `*.keystore`, `*.p12`, `*.pem`, `*.key`, `**/android/key.properties`. Проверено `git ls-files -ci` (отслеживаемые файлы не затронуты), `git ls-files` и `git log --all` (секреты, бэкапы и БД в историю не попадали).
- **Только тёмная тема (вариант b)** — `711f801`. Убран переключатель темы из `ProfileScreen`, хранение `theme_mode` из `RunCoachApp` и строки `switchToLight/switchToDark`; зафиксированы `EliteTheme.dark` и `ThemeMode.dark`. Тест переключателя явно удалён, тест восстановления локали обновлён. Проверено: `flutter analyze` чисто, `flutter test` 54/54.
- **H2a. Хранение токена в `flutter_secure_storage`** — добавлен `flutter_secure_storage` (`^10.3.4`), введён `AuthTokenStorage` (`SecureAuthTokenStorage` / `MemoryAuthTokenStorage`), при `restoreSession()` выполняется прозрачная миграция старого plaintext-токена из `SharedPreferences` с последующим удалением.
  - **Честная пометка про Web:** на Android (Android Keystore) и iOS (Keychain) токен защищён системным хранилищем. На **Web** полноценного защищённого хранилища в браузере нет: `flutter_secure_storage_web` шифрует значение через WebCrypto, но ключ хранится в том же браузере (localStorage/IndexedDB), поэтому от XSS и локального доступа к профилю браузера это **не защищает**. Реальная защита на web потребует httpOnly cookie и/или короткого срока жизни токена.

- **Визуальные дефекты (6 пунктов)** — убрано дублирование `min/km min/km` и приведён единый формат `m:ss /km` (`duration_format.dart`, `workout_history_screen.dart`, `dashboard_screen.dart`, `ai_coach_insights_card.dart`), убран дублирующийся заголовок `Recent runs`, в `RecordRunScreen` добавлены единицы (`км`, `уд/мин`), подсказки и поддержка `чч:мм:сс`, названия зон пульса на главной приведены к профилю/бэкенду (`Very Light`..`Maximum` / `Очень лёгкая`..`Максимум`), заглушка процентов зон в `HeartRateZonesChart` заменена на реальный расчёт доли времени тренировок по `averageHeartRate` и `maxHr`, убрана захардкоженная подпись «Алматы Маршрут • GPS Track» и скрыт `+0 m` при нулевом наборе высоты. Проверено: `flutter analyze` чисто, `flutter test` 58/58.

- **Удаление аккаунта (Google Play)** — `20b185d`. На бэкенде включён `PRAGMA foreign_keys=ON` для SQLite (`database.py`), явное удаление `training_plan_workouts` в `DELETE /api/v1/profile`, тест `test_delete_profile_removes_user_runs_plans_and_workouts`. На фронте добавлены `WorkoutHistoryService.clear()` и `GearTrackerService.clear()`, после `deleteAccount()` локальные данные очищаются и выполняется прямой выход через `onAccountDeleted` без диалога «Выйти?». Проверено: backend 54/54, `profile_screen_test` 3/3.
- **Android `targetSdk = 36` и `compileSdk = 36`** — `5d94d74`. После установки `cmdline-tools;latest` и принятия лицензий Android SDK (`flutter doctor -v`: Android toolchain зелёный) проверена полная сборка с временным keystore в `/tmp`: `✓ Built build/app/outputs/bundle/release/app-release.aab (54.8MB)` за 56,4s, включая strip debug symbols. Временный keystore и `key.properties` удалены.
- **Подпись release-сборки** — `c5644ed`. `build.gradle.kts` падает с понятной ошибкой при `*Release` без `android/key.properties` вместо молчаливой debug-подписи; инструкция вынесена в `docs/RELEASE.md`.
- **Геолокация и черновики GitHub Pages** — `db6ab0f`. Убрано разрешение `ACCESS_FINE_LOCATION` (оставлено `ACCESS_COARSE_LOCATION` + `LocationAccuracy.low`, т.к. геолокация используется только для погоды); созданы черновики `docs/privacy.html` и `docs/delete-account.html` с пометками `TODO`.
- **Суточные лимиты LLM (3 плана / 10 анализов / 10 погода)** — `23dd5b8`. Реализован `DailyLLMQuota` (`src/runcoach_ai/llm_quota.py`) без изменения схемы БД (базовый подсчёт по `training_plans.created_at` и `runs.date` за UTC-сутки + in-memory счётчик для замен планов, legacy `/generate-plan` и погоды). При превышении — `429` + `Retry-After`. Во Flutter обработан `429` понятными RU/EN сообщениями для планов, анализа пробежки и погоды. Проверено: backend 55/55, `flutter analyze` чисто, `flutter test` 61/61.
- **Живой GPS Record Run** — `eaba5fe`. Добавлен GPS-трекер по кнопке Старт/Пауза/Продолжить/Финиш (без фейковой дистанции) + переключатель «Вручную» для зала; возвращён `ACCESS_FINE_LOCATION`. Проверено: `record_run_test` 5/5.
- **Маршруты мегаполисов Казахстана** — `ce68902`. `MapsScreen` и `ElevationProfileChart` подключены с главной (`DashboardScreen`), добавлены маршруты Алматы, Астаны и Шымкента в стиле `EliteColors`. Проверено: `maps_screen_test` OK.
- **Удаление пробежек в истории + Render Free таймауты** — `76d366b`. `WorkoutHistoryService.removeWorkout` теперь не падает при `404/422` от сервера (удаляет устаревшую запись локально); таймауты всех HTTP-сервисов увеличены до 65s под cold start Render Free.
- **Интерактивная карта маршрутов КЗ (`flutter_map` + OpenStreetMap)** — `c80ad09`. Вместо абстрактной линии в `MapsScreen` подключена настоящая карта с названиями улиц, парков и рек, зумом/панорамированием и реальными GPS-координатами маршрутов Алматы, Астаны и Шымкента.
- **Минималистичные зоны пульса только в Профиле** — `4ce027e`. Убран дубль блока «Зоны пульса» с `DashboardScreen`, `HeartRateZonesDisplay` в `ProfileScreen` сделан компактным в стиле `EliteColors`. Проверено: `flutter analyze` чисто, `flutter test` 65/65.
- **Render Free wake-up hint + Privacy Policy в приложении** — `244e744`. На `AuthScreen` после 5с ожидания показывается подсказка пробуждения сервера + обработка 429; добавлен диалог Privacy Policy на `AuthScreen` и `ProfileScreen`. Проверено: `auth_screen_test` 2/2.
- **Чистка мёртвого кода (H4, M8, часть H9)** — удалены 6 неиспользуемых файлов с 0 ссылками (`database.py`, `app_theme.dart`, `elite_metric_card.dart`, `challenges_screen.dart`, `local_challenge.dart`, `pacemaker_duel.dart`). Проверено: backend 55/55, `flutter analyze` чисто, `flutter test` 66/66.
- **Оптимизация бэкенда под высокую нагрузку + H6 (`729133a`)** — вынесены 310k-итераций PBKDF2 (`hash_password_async` / `verify_password_async`) в `asyncio.to_thread` (логины не блокируют event loop), настроен пул соединений PostgreSQL (`pool_size=10`, `max_overflow=20`, `pool_recycle=300`, `pool_timeout=30`) и SQLite `WAL` + `busy_timeout=5000`, внедрён общий пул `httpx.AsyncClient` в `lifespan` для OpenRouter и Open-Meteo, сделана `O(1)` суточная очистка `DailyLLMQuota` с лимитом `max_keys=50_000`, ускорен `GET /api/v1/runs` с передачей `user.max_hr` для старых записей без `RunAnalysis` (закрыт `H6`). Добавлен `tests/test_load_concurrency.py` (5 тестов).
- **Адаптивность UI под разные модели смартфонов + удаление `DEBUG_IP_LOG`** — добавлен `frontend/test/multi_device_responsive_test.dart` (6 профилей экранов: `320×568`, `360×640`, `360×640 @ 1.25x font`, `393×852`, `430×932`, `640×360` landscape × все вкладки и вторичные экраны). Пойманы и исправлены `RenderFlex overflow` в `HeartRateZonesDisplay`, `ProfileScreen` (двойной `Padding(all: 20)` внутри `AppSurfaceCard`, заголовок снаряжения и `_ShoeCard` при пробеге ≥ 700 км), `TrainingPlanScreen` и `AnalyzeRunScreen` (`isExpanded: true` в `DropdownButtonFormField`), а также `MapsScreen` (`ChoiceChip` без внутреннего чекмарка + `Wrap` для пиллов + `LayoutBuilder` со скроллом на низких/альбомных экранах). Удалён временный `DEBUG_IP_LOG` из `main.py`. Проверено: backend 66/66 OK, `flutter analyze` чисто, `flutter test` 78/78 OK.

## Blocked
(пусто)

## Решения
- 2026-11-20: незакоммиченная работа владельца сохранена отдельным коммитом `dde867f` в `ai/improvements`.
- 2026-11-20: старый `AGENTS.md` (правила MVP) заменён новым; прежний доступен в `main`.
- 2026-11-20: удаление активного плана — 409, а не удаление.
- 2026-11-20: лимитер `/login` переведён на ключ только по email (10 неудач / 15 мин); `Dockerfile` и `FORWARDED_ALLOW_IPS` не менялись. Риск блокировки входа чужому email зафиксирован в Backlog (`H7`).
- 2026-11-20: `--forwarded-allow-ips='*'` в Dockerfile НЕ добавлен: проверка исходников `uvicorn 0.54.0` (`ProxyHeadersMiddleware.get_trusted_client_address`) показала, что при `*` берётся **первый** элемент `X-Forwarded-For`, поэтому клиент может подделывать заголовок и обходить лимитер.

## Комментарии Арсена
- 2026-11-20: Alembic — да, но позже, отдельной задачей после пунктов 1–4. Учтено (H5).
- 2026-11-20: /login — in-memory лимитер без зависимостей, при >1 воркере — не делать. Проверено: 1 воркер, сделано.
- 2026-11-20: flutter_secure_storage — да для Android/iOS, для web честная пометка. Сделано (H2a).
- 2026-11-20: п.5 (мёртвый код, конфигурация) пока не трогать. Учтено (H3, H4).
- 2026-11-20: Тема — вариант (b), убрать переключатель и оставить тёмную. Сделано (`711f801`).
- 2026-11-20: Forwarded IP — проверить, может ли клиент подделать `X-Forwarded-For`, при возможности обхода не коммитить и предложить безопасный вариант. Проверено; решение Арсена — не трогать `Dockerfile`/`FORWARDED_ALLOW_IPS`, перевести лимитер на email (10/15 мин) и отложить IP-лимит до проверки документации Render. Выполнено.
- 2026-11-21: Запрос Арсена на аудит приложения, улучшения дизайна, 3 функции (1: живая запись пробежки по кнопке в Record Run вместо ручного ввода; 2: маршруты разных городов КЗ; 3: добавление реальных друзей локально как в Strava) и план быстрейшего запуска MVP в Google Play. Выдан аудит и рекомендации; новые продуктовые фичи записаны в «Нужно решение» до подтверждения объёма работ.

## Нужно решение
- **Render тариф и имя сервиса:** реальный прогон `curl` показал: `runcoach-ai-backend.onrender.com/` упал по таймауту 65s (пробуждение), следующий запрос `/docs` ответил `200` за 7.5s; `runcoach-ai-api.onrender.com` вернул `404`. Это почти наверняка **бесплатный спящий тариф** (а не `plan: starter` из `render.yaml`), при котором SQLite стирается при редеплое/рестарте. Нужно проверить в панели Render.
