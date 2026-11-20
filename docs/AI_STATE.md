# AI_STATE

Создан: 2026-11-20

## Метрики

| Проверка | 2026-11-20 baseline (2a19cfc) | 2026-11-20 после исправлений |
|---|---|---|
| Backend `PYTHONPATH=src python -m unittest discover -s tests` | ✅ 48 OK | ✅ 53 OK |
| `flutter analyze` | ⚠️ 1 warning (unused import) | ✅ No issues found |
| `flutter test` | ❌ 53 passed, 2 failed | ✅ 55 passed |
| Python lint / types | не настроены | не настроены |

## Backlog

### HIGH (следующий запуск)
- **H2a. Токен в `shared_preferences` открытым текстом** (`frontend/lib/services/auth_service.dart:18,34`). Решение Арсена: `flutter_secure_storage` для Android/iOS. **Web:** у веба нет защищённого хранилища — `flutter_secure_storage` на web шифрует WebCrypto-ключом, который сам лежит в браузере (localStorage/IndexedDB); от XSS и от доступа к профилю браузера это НЕ защищает. Защита на web ограничена; реальная мера — короткий срок жизни токена / httpOnly cookie (изменение архитектуры, отдельное решение).
- **H2b. JWT без отзыва, срок 30 дней.** `auth_service.py:38,72-117`. Логаут/смена пароля не инвалидирует токен.
- **H3. Два конфиг-слоя, мёртвый код** (`settings.py`, `llm_client.py` не используются; `os.getenv` напрямую в `ai_service.py:114,121`, `auth_service.py:23`, `database.py:34`, `main.py:234`; `LLM_PROVIDER` в docker-compose никто не читает). Отложено по указанию Арсена.
- **H4. Мёртвый корневой `database.py` и пустая `app/`.** Отложено по указанию Арсена (п.5).
- **H5. Схема БД через ALTER TABLE на старте** (`src/runcoach_ai/database.py:44-141`); создание `training_plans` вложено под `if "runs" in tables` (82-83). Решение Арсена: Alembic — отдельной задачей позже.
- **H6. `list_runs` пересчитывает метрики без `max_hr` пользователя** (`main.py` list_runs vs analyze_run).

### MEDIUM
- **M1. `pyproject.toml` невалиден по смыслу:** `python = ">=3.11"` в dependencies, poetry-синтаксис в `[project.dependencies]`, устаревшие пакеты (`psycopg2-binary`, `python-jose`), расхождение с `requirements.txt`.
- **M2. Зависимости без верхних границ/lock** (`requirements.txt`: `fastapi>=0.110.0` и т.д.) — невоспроизводимые сборки. venv на Python 3.15, Docker на 3.12.
- **M3. Дублирование Pydantic-моделей:** `TrainingPlanRequest` ≡ `CreateTrainingPlanRequest`; одинаковые email-валидаторы в `RegisterRequest`/`LoginRequest` (`main.py:42-112`).
- **M4. `main.py` 787 строк** — роуты, схемы, сериализация в одном файле. Фронт: `analyze_run_screen.dart` 1157, `profile_screen.dart` 1014 строк.
- **M6. `HTTPException` в `get_heart_rate_zones` без `from error`** (`main.py:664`); ветка `except ValueError` фактически недостижима при валидации max_hr 120-240.
- **M7. Остатки удалённой функции «друзья»** в `lib/l10n/app_strings.dart:438,492-493` после удаления `friend_service.dart`.

### LOW
- **L1. Доступность:** Semantics/semanticLabel/tooltip встречаются только в 5 файлах `frontend/lib` из 49.
- **L2. Python-линтер и type-checker не настроены.**
- **L3. Release-сборка Android молча подписывается debug-ключом**, если нет keystore (`android/app/build.gradle.kts:49-52`).

## In progress

## Done
- **C4. Два падающих Flutter-теста** — `0f7cc42`. Реальные причины, тесты не менялись:
  1. Переключатель темы не работал: `theme` и `darkTheme` оба = `EliteTheme.dark` (`frontend/lib/main.dart:169`), поэтому тёмный режим включён всегда. Светлая тема → `AppTheme.light`. Заодно ушёл warning unused import (M5).
  2. Локальный расчёт зон (`profile_screen.dart` `_calculateZones`) расходился с бэкендом `heart_rate.py`: другие названия и `round()+1` вместо целочисленного отбрасывания → после сохранения профиля Z5 «прыгала» 171→172. Формула приведена к бэкенду.
  Проверено: `flutter analyze` чисто, `flutter test` 55/55.
- **C1. Атомарная замена плана** — `5b54370`. Убран промежуточный commit между удалением старого и вставкой нового. Тест `test_failed_plan_replacement_keeps_existing_plan` до фикса: `404 != 200`, после — OK.
- **C2. DELETE активного плана** — `84a01cd`. Было `200 {"status":"deleted"}` без удаления, стало `409`. Фронт этот эндпоинт не вызывает (проверено grep). Тест `test_deleting_active_plan_is_rejected_not_faked`.
- **H1. Порядок тренировок по дню недели** — `8009d1f`. Тест воспроизводил `['Friday','Monday','Saturday','Wednesday']` и ru-аналог; теперь календарный порядок en/ru.
- **C3. Rate-limit `/login`** — 5 неудач на (IP + email) за 15 мин → `429` + `Retry-After`; успешный вход сбрасывает счётчик; память ограничена 10k ключей. `src/runcoach_ai/login_limiter.py`. Проверено: воркеров Uvicorn 1 (Dockerfile CMD без `--workers`, `WEB_CONCURRENCY` не задан, render.yaml без `numInstances`). Тесты: интеграционный + unit на окно и вытеснение.

## Blocked

## Решения
- 2026-11-20: незакоммиченная работа владельца сохранена отдельным коммитом `dde867f` в `ai/improvements`.
- 2026-11-20: старый `AGENTS.md` (правила MVP) заменён новым; прежний доступен в `main`.
- 2026-11-20: светлый режим использует старую `AppTheme.light`, т.к. у Elite-редизайна нет светлой палитры. Визуально светлый режим не в стиле редизайна.
- 2026-11-20: удаление активного плана — 409, а не удаление: активный план заменяется только созданием нового (сохраняет инвариант «у пользователя есть план»).
- 2026-11-20: лимитер ключуется по IP+email, а не только email — чтобы посторонний не мог заблокировать вход жертве.
- 2026-11-20: перед исправлениями сделан бэкап `runcoach.db.bak`. Он НЕ в `.gitignore` (виден как untracked) — в коммиты не добавлялся; не делайте `git add -A`, пока он лежит в корне.

## Комментарии Арсена
- 2026-11-20: Alembic — да, но позже, отдельной задачей после пунктов 1–4. Учтено (H5).
- 2026-11-20: /login — in-memory лимитер без зависимостей, при >1 воркере — не делать. Проверено: 1 воркер, сделано.
- 2026-11-20: flutter_secure_storage — да для Android/iOS, для web честная пометка. Учтено (H2a), реализация в следующем запуске (лимит 5 коммитов).
- 2026-11-20: п.5 (мёртвый код, конфигурация) пока не трогать. Учтено (H3, H4).

## Нужно решение
- **Лимитер за прокси Render.** На Render клиенты приходят через прокси; Uvicorn по умолчанию доверяет `X-Forwarded-For` только от 127.0.0.1, поэтому `request.client.host` может быть IP прокси у всех. Тогда лимит фактически становится «per email» → злоумышленник может заблокировать вход жертве на 15 мин. Варианты: (a) добавить `--forwarded-allow-ips='*'` в CMD Dockerfile (это деплой — нужно ваше «да»); (b) оставить как есть. Рекомендация: (a), Render всегда ставит свой прокси перед сервисом.
- **Светлая тема в стиле Elite?** Сейчас светлый режим — старая палитра. Варианты: (a) сделать `EliteTheme.light` (новая работа над дизайном); (b) убрать переключатель и оставить только тёмную (изменение продукта); (c) оставить как есть. Рекомендация: (b), если редизайн задуман тёмным.
