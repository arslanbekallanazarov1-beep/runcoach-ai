# AI_STATE

Создан: 2026-11-20

## Метрики

| Проверка | 2026-11-20 baseline (2a19cfc) | 2026-11-20 текущее |
|---|---|---|
| Backend `PYTHONPATH=src python -m unittest discover -s tests` | ✅ 48 OK | ✅ 55 OK (+1 на суточные лимиты LLM 3/10/10) |
| `flutter analyze` | ⚠️ 1 warning (unused import) | ✅ No issues found |
| `flutter test` | ❌ 53 passed, 2 failed | ✅ 61 passed (+2 на обработку HTTP 429) |
| Python lint / types | не настроены | не настроены |

## Backlog

### HIGH
- **H8. Горизонтальный overflow на `DashboardScreen` при ширине ≤400dp.** `frontend/lib/screens/dashboard_screen.dart:304` (`overflowed by 12px`) и `539` (`overflowed by 14px`) — воспроизведено в `flutter test` при `Size(400, 1200)`. На большинстве Android-телефонов (360–393dp) ломает вёрстку.
- **H9. Мёртвые экраны и виджеты во `frontend/lib/` (0 импортов в приложении):** `screens/maps_screen.dart` (570 строк), `screens/gear_tracker_screen.dart` (307 строк), `screens/challenges_screen.dart` (151 строка), `widgets/elevation_profile_card.dart` (157 строк), `widgets/elite_metric_card.dart` (208 строк), `theme/app_theme.dart`. Либо подключить в UI (маршруты КЗ, карточки метрик), либо удалить.
- **H7. IP-лимит отложен: нужно проверить по документации Render, как формируется `X-Forwarded-For`; риск: блокировка входа чужому email.** Сейчас `/login` лимитируется только по email (10 неудач / 15 мин).
- **H2b. JWT без отзыва, срок 30 дней.** `auth_service.py:38,72-117`. Логаут/смена пароля не инвалидирует токен.
- **H3. Два конфиг-слоя, мёртвый код** (`settings.py`, `llm_client.py` не используются; `os.getenv` напрямую в `ai_service.py:114,121`, `auth_service.py:23`, `database.py:34`, `main.py:234`; `LLM_PROVIDER` в docker-compose никто не читает). Отложено по указанию Арсена.
- **H4. Мёртвый корневой `database.py` и пустая `app/`.** Отложено по указанию Арсена (п.5).
- **H5. Схема БД через ALTER TABLE на старте** (`src/runcoach_ai/database.py:44-141`); создание `training_plans` вложено под `if "runs" in tables` (82-83). Решение Арсена: Alembic — отдельной задачей позже.
- **H6. `list_runs` пересчитывает метрики без `max_hr` пользователя** (`main.py` list_runs vs analyze_run).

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
- **Новые функции для MVP перед релизом в Google Play (запрос от 2026-11-21):**
  1. **Record Run (живой GPS-трекер по кнопке Старт/Пауза/Финиш):** код уже есть в `main:frontend/lib/screens/record_run_screen.dart`. Рекомендация: **ДЕЛАТЬ сейчас** — вернуть GPS-таймер (убрав фейковую формулу дистанции `_elapsedSeconds / 360.0` при отсутствии GPS), добавить переключатель «GPS / Вручную (дорожка)» и вернуть `ACCESS_FINE_LOCATION` в `AndroidManifest.xml`.
  2. **Маршруты городов Казахстана:** `maps_screen.dart`, `almaty_route.dart` и `elevation_profile_card.dart` уже есть в коде, но нигде не подключены. Рекомендация: **ДЕЛАТЬ сейчас** — объединить в каталог маршрутов КЗ (Алматы, Астана, Шымкент, Караганда), перекрасить Canvas из старого зелёного в `EliteColors`, подключить `ElevationProfileChart` и вывести переход с `DashboardScreen`.
  3. **«Реальные друзья локально как на Strava»:** техническое противоречие (локально на одном устройстве реальных друзей быть не может; прежний `friend_service.dart` создавал 8 фейковых ботов, что рискует отказом в Google Play за Deceptive Behavior, а настоящие друзья через сервер требуют изменения схемы БД и обязательной для Google Play UGC-модерации — жалобы/блокировки). Рекомендация: **НЕ ДЕЛАТЬ в v1.0** (для MVP оставить готовый `ShareableRunCard` шеринг в мессенджеры/соцсети, а серверных друзей вынести в v1.1). Если настаиваете на включении сейчас — выберите: (а) серверные друзья по email/имени + таблица `friendships` + кнопка блокировки/жалобы; (б) локальный список беговых напарников/контактов без фейковых ботов.
