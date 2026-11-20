# AI_STATE

Создан: 2026-11-20

## Метрики

| Проверка | 2026-11-20 baseline (2a19cfc) | 2026-11-20 текущее |
|---|---|---|
| Backend `PYTHONPATH=src python -m unittest discover -s tests` | ✅ 48 OK | ✅ 53 OK |
| `flutter analyze` | ⚠️ 1 warning (unused import) | ✅ No issues found |
| `flutter test` | ❌ 53 passed, 2 failed | ✅ 55 passed (1 удалён с переключателем темы, +1 на миграцию токена) |
| Python lint / types | не настроены | не настроены |

## Backlog

### HIGH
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
- **L3. Release-сборка Android молча подписывается debug-ключом**, если нет keystore (`android/app/build.gradle.kts:49-52`).

## In progress

## Done
- **C4. Два падающих Flutter-теста** — `0f7cc42`. Восстановлена светлая тема и выровнен локальный расчёт зон с бэкендом. Проверено: `flutter analyze` чисто, `flutter test` 55/55.
- **C1. Атомарная замена плана** — `5b54370`. Удаление старого и вставка нового плана в одной транзакции.
- **C2. DELETE активного плана** — `84a01cd`. Возвращает `409` вместо фальшивого `200 {"status":"deleted"}`.
- **H1. Порядок тренировок по дню недели** — `8009d1f`. Календарная сортировка для en/ru.
- **C3. Rate-limit `/login`** — `0dd16e6`. 5 неудач на (IP + email) за 15 мин → `429` + `Retry-After`.
- **Защита данных в `.gitignore`** — `a7f6e63`. Добавлены правила для `*.bak`, `*.backup`, `*.orig`, `*~`, `*.db.*`, `*.db-journal/-wal/-shm`, `*.sqlite-*`, `*.dump`, `*.jks`, `*.keystore`, `*.p12`, `*.pem`, `*.key`, `**/android/key.properties`. Проверено `git ls-files -ci` (отслеживаемые файлы не затронуты), `git ls-files` и `git log --all` (секреты, бэкапы и БД в историю не попадали).
- **Только тёмная тема (вариант b)** — `711f801`. Убран переключатель темы из `ProfileScreen`, хранение `theme_mode` из `RunCoachApp` и строки `switchToLight/switchToDark`; зафиксированы `EliteTheme.dark` и `ThemeMode.dark`. Тест переключателя явно удалён, тест восстановления локали обновлён. Проверено: `flutter analyze` чисто, `flutter test` 54/54.
- **H2a. Хранение токена в `flutter_secure_storage`** — добавлен `flutter_secure_storage` (`^10.3.4`), введён `AuthTokenStorage` (`SecureAuthTokenStorage` / `MemoryAuthTokenStorage`), при `restoreSession()` выполняется прозрачная миграция старого plaintext-токена из `SharedPreferences` с последующим удалением.
  - **Честная пометка про Web:** на Android (Android Keystore) и iOS (Keychain) токен защищён системным хранилищем. На **Web** полноценного защищённого хранилища в браузере нет: `flutter_secure_storage_web` шифрует значение через WebCrypto, но ключ хранится в том же браузере (localStorage/IndexedDB), поэтому от XSS и локального доступа к профилю браузера это **не защищает**. Реальная защита на web потребует httpOnly cookie и/или короткого срока жизни токена.

## Blocked

## Решения
- 2026-11-20: незакоммиченная работа владельца сохранена отдельным коммитом `dde867f` в `ai/improvements`.
- 2026-11-20: старый `AGENTS.md` (правила MVP) заменён новым; прежний доступен в `main`.
- 2026-11-20: удаление активного плана — 409, а не удаление.
- 2026-11-20: лимитер `/login` ключуется по IP+email.
- 2026-11-20: `--forwarded-allow-ips='*'` в Dockerfile НЕ добавлен: проверка исходников `uvicorn 0.54.0` (`ProxyHeadersMiddleware.get_trusted_client_address`) показала, что при `*` берётся **первый** элемент `X-Forwarded-For`, поэтому клиент может подделывать заголовок и обходить лимитер.

## Комментарии Арсена
- 2026-11-20: Alembic — да, но позже, отдельной задачей после пунктов 1–4. Учтено (H5).
- 2026-11-20: /login — in-memory лимитер без зависимостей, при >1 воркере — не делать. Проверено: 1 воркер, сделано.
- 2026-11-20: flutter_secure_storage — да для Android/iOS, для web честная пометка. Сделано (H2a).
- 2026-11-20: п.5 (мёртвый код, конфигурация) пока не трогать. Учтено (H3, H4).
- 2026-11-20: Тема — вариант (b), убрать переключатель и оставить тёмную. Сделано (`711f801`).
- 2026-11-20: Forwarded IP — проверить, может ли клиент подделать `X-Forwarded-For`, при возможности обхода не коммитить и предложить безопасный вариант. Проверено, ждёт решения.

## Нужно решение
- **Лимитер `/login` за прокси Render (подделка `X-Forwarded-For`).**
  В `requirements.txt` указан `uvicorn>=0.27.0` (в venv `0.54.0`). При `--forwarded-allow-ips='*'` флаг `always_trust=True` заставляет `ProxyHeadersMiddleware` брать **первый** (самый левый) элемент `X-Forwarded-For` (`x_forwarded_for_hosts[0]`). Клиент может слать `X-Forwarded-For: <случайный IP>` в каждом запросе — Render допишет реальный IP в конец, но Uvicorn возьмёт поддельный первый и лимитер будет полностью обойдён.
  Варианты:
  - (a) **Рекомендую:** НЕ добавлять `--forwarded-allow-ips='*'`. Вместо этого в коде FastAPI (или тонком helper-е в `main.py`) брать **правый** доверенный элемент `X-Forwarded-For` (или заголовок `CF-Connecting-IP` / `True-Client-IP`, если Render/Cloudflare его гарантированно перезаписывает — Render использует Cloudflare и перезаписывает `CF-Connecting-IP` / добавляет реальный IP последним перед внутренним прокси), плюс добавить независимый per-email лимит (например, 20 неудач/15 мин) как страховку от распределённого перебора.
  - (b) Задать в `FORWARDED_ALLOW_IPS` конкретные приватные CIDR прокси Render (например, `10.0.0.0/8,100.64.0.0/10,127.0.0.1`), тогда Uvicorn идёт справа налево и берёт первый недоверенный IP (реальный IP клиента, который клиент подделать не может). Риск: если Render сменит подсеть прокси, снова сломается до обновления конфига.
  - (c) Оставить без изменений (лимит фактически по IP прокси + email).
