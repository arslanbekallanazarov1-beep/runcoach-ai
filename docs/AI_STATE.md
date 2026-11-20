# AI_STATE

Создан: 2026-11-20

## Метрики (замер 2026-11-20, ветка ai/improvements, коммит 2a19cfc)

| Проверка | Команда | Результат |
|---|---|---|
| Backend тесты | `PYTHONPATH=src python -m unittest discover -s tests` | ✅ `Ran 48 tests in 0.934s — OK` (Python 3.15 из venv). В stderr шумные traceback-и от ожидаемых fallback-веток, это не падения. |
| Flutter analyze | `flutter analyze` | ⚠️ 1 issue: `warning • Unused import: 'theme/app_theme.dart' • lib/main.dart:19:8 • unused_import` |
| Flutter test | `flutter test` | ❌ `+53 -2: Some tests failed.` (2 из 55) |
| Python lint / types | — | не настроены |

Падающие Flutter-тесты:
1. `test/profile_screen_test.dart: edits max HR and age and displays calculated zones` — `Found 0 widgets with text "Range 171-190 bpm"` (строка 108). PATCH и `190 BPM` проходят, не находится текст зоны из `HeartRateZonesDisplay` (`lib/widgets/heart_rate_zones_display.dart:143`).
2. `test/widget_test.dart: switches between light and dark app themes from Profile` — `find.byTooltip('Switch to dark mode')` → 0 виджетов (строка 91). Tooltip задаётся в `lib/screens/profile_screen.dart:672`. Гипотеза (не проверена): после редизайна (`elite_theme.dart`) тема по умолчанию тёмная, либо виджет вне видимой области списка.

## Backlog

### CRITICAL
- **C1. Пересоздание плана теряет старый план при сбое.** `src/runcoach_ai/main.py:461-468` — старый активный план удаляется и коммитится (`session.commit()` на 468) ДО вставки нового. Падение на 470-495 → у пользователя нет плана. Нужна одна транзакция.
- **C2. `DELETE /api/v1/training-plan/{id}` врёт об удалении.** `main.py:631-635` — для активного плана ничего не удаляется, но возвращается `{"status": "deleted"}` с 200. Клиент считает план удалённым.
- **C3. Нет защиты от перебора паролей.** `main.py:381-392` `/login` без rate-limit/lockout; PBKDF2 310k итераций на каждый запрос — ещё и вектор CPU-DoS.
- **C4. Flutter test красный (2 падения)** — см. Метрики. Регрессия из коммита dde867f (незакоммиченная работа владельца).

### HIGH
- **H1. Сортировка тренировок по названию дня строкой.** `main.py:501-504, 543-546` — `order_by(day_of_week)` и `sorted(key=day_of_week)`: "Friday" < "Monday" < "Saturday", "Понедельник" < "Среда" < "Суббота" случайно. Порядок недели ломается для en.
- **H2. Самописный JWT без отзыва, срок 30 дней.** `auth_service.py:38,72-117`. Реализация аккуратная (compare_digest, проверка alg), но смена пароля/логаут не инвалидирует токен; токен хранится в `shared_preferences` открытым текстом (`frontend/lib/services/auth_service.dart:18,34`).
- **H3. Два конкурирующих конфиг-слоя, мёртвый код.** `settings.py` + `llm_client.py` (Pydantic Settings, `LLM_GATEWAY_URL`) нигде не используются основным кодом; `ai_service.py:114,121`, `auth_service.py:23`, `database.py:34`, `main.py:234` читают `os.getenv` напрямую. `docker-compose.yml` задаёт `LLM_PROVIDER: mock`, который никто не читает.
- **H4. Мёртвый/сломанный корневой `database.py`** (21 строка, переопределяет `DeclarativeBase` сам на себя, комментарий «остальной код оставляем прежним»). Не импортируется. Плюс пустая папка `app/`.
- **H5. Схема БД через самописные ALTER TABLE на старте** (`database.py:44-141`) вместо миграций. Ветка создания `training_plans` вложена под `if "runs" in tables` (82-83) — на БД без `runs` не выполнится. `pyproject.toml` ссылается на несуществующий alembic (`backend/app/alembic.ini`).
- **H6. Нерасчётная метрика в истории.** `main.py:734-743` — `list_runs` пересчитывает метрики без `max_hr` пользователя (default 195), а `analyze_run` (270) — с `user.max_hr`. Для старых записей без анализа зона может отличаться.

### MEDIUM
- **M1. `pyproject.toml` невалиден по смыслу:** `python = ">=3.11"` в dependencies, poetry-синтаксис в `[project.dependencies]`, устаревшие пакеты (`psycopg2-binary`, `python-jose`), расхождение с `requirements.txt`.
- **M2. Зависимости без верхних границ/lock** (`requirements.txt`: `fastapi>=0.110.0` и т.д.) — невоспроизводимые сборки. venv на Python 3.15, Docker на 3.12.
- **M3. Дублирование Pydantic-моделей:** `TrainingPlanRequest` ≡ `CreateTrainingPlanRequest`; одинаковые email-валидаторы в `RegisterRequest`/`LoginRequest` (`main.py:42-112`).
- **M4. `main.py` 787 строк** — роуты, схемы, сериализация в одном файле. Фронт: `analyze_run_screen.dart` 1157, `profile_screen.dart` 1014 строк.
- **M5. Неиспользуемый импорт** `lib/main.dart:19`.
- **M6. `HTTPException` в `get_heart_rate_zones` без `from error`** (`main.py:664`); ветка `except ValueError` фактически недостижима при валидации max_hr 120-240.
- **M7. Остатки удалённой функции «друзья»** в `lib/l10n/app_strings.dart:438,492-493` после удаления `friend_service.dart`.

### LOW
- **L1. Доступность:** Semantics/semanticLabel/tooltip встречаются только в 5 файлах `frontend/lib` из 49.
- **L2. Python-линтер и type-checker не настроены.**
- **L3. Release-сборка Android молча подписывается debug-ключом**, если нет keystore (`android/app/build.gradle.kts:49-52`).

## In progress

## Done

## Blocked

## Решения
- 2026-11-20: незакоммиченная работа владельца сохранена отдельным коммитом `dde867f` в `ai/improvements`, чтобы не терять её и не смешивать со служебными файлами.
- 2026-11-20: старый `AGENTS.md` (правила MVP) заменён новым; прежний доступен в `main`.

## Комментарии Арсена

## Нужно решение
- H5 / миграции: внедрить Alembic вместо ALTER TABLE на старте? Это изменение схемы/инфраструктуры БД. Рекомендация: да, начальная миграция = текущая схема.
- C3 / rate-limit: добавить зависимость (`slowapi`) или простой in-memory лимитер? Рекомендация: in-memory per-IP+email без новой зависимости, т.к. один инстанс.
- H2: переход хранения токена на `flutter_secure_storage` — новая зависимость. Рекомендация: да.
