# AI_STATE

Создан: 2026-11-20

## Метрики

| Проверка | 2026-11-20 baseline (2a19cfc) | 2026-11-20 текущее |
|---|---|---|
| Backend `PYTHONPATH=src python -m unittest discover -s tests` | ✅ 48 OK | ✅ 54 OK (+1 на каскадное удаление аккаунта и PRAGMA foreign_keys) |
| `flutter analyze` | ⚠️ 1 warning (unused import) | ✅ No issues found |
| `flutter test` | ❌ 53 passed, 2 failed | ✅ 59 passed (+1 на очистку данных и выход при удалении аккаунта) |
| Python lint / types | не настроены | не настроены |

## Backlog

### HIGH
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
- **Android `targetSdk = 36` и `compileSdk = 36`** — `5d94d74`. `flutter build appbundle --release` собрал `app-release.aab` (52M), но упал на этапе strip debug symbols из-за отсутствующего `cmdline-tools` / непринятых лицензий Android SDK (`flutter doctor`).
- **Подпись release-сборки** — `build.gradle.kts` падает с понятной ошибкой при `*Release` без `android/key.properties` вместо молчаливой debug-подписи; инструкция вынесена в `docs/RELEASE.md`.
- **Геолокация и черновики GitHub Pages** — убрано разрешение `ACCESS_FINE_LOCATION` (оставлено `ACCESS_COARSE_LOCATION` + `LocationAccuracy.low`, т.к. геолокация используется только для погоды); созданы черновики `docs/privacy.html` и `docs/delete-account.html` с пометками `TODO`.

## Blocked
- **Release AAB native symbol stripping:** `flutter build appbundle --release` выдал `Release app bundle failed to strip debug symbols from native libraries` (`flutter doctor`: отсутствует `cmdline-tools`, не приняты Android SDK licenses). Требуются действия владельца на машине.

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

## Нужно решение
- **Лимит расходов на LLM (OpenRouter):** 3 эндпоинта вызывают `_openrouter_completion`:
  1. `POST /api/v1/analyze_run` (`/api/v1/runs`) → `generate_coach_feedback`
  2. `POST /api/v1/training-plan` и `POST /api/v1/generate-plan` (`/generate-plan`) → `generate_training_plan` (самый тяжёлый по токенам)
  3. `POST /api/v1/weather` → `generate_clothing_advice` (вызывается при каждом открытии экрана погоды)
  Предложение (не внедрялось): per-user суточный лимит (например, в БД или in-memory с UTC-сбросом): `analyze_run` 10/сут, `training-plan` 3/сут, `weather` 10/сут (или кэш советов по температуре/условиям + общий лимит 20 LLM-запросов/сут на пользователя); при превышении — детерминированный fallback (для `analyze_run`/`weather`) или `429` с `Retry-After` (для `training-plan`), плюс жёсткий лимит расходов (credit limit) в панели OpenRouter. Ждёт одобрения Арсена.
