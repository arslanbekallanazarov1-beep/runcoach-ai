# RunCoach AI — Google Play Store Listing Copy & Data Safety Guide

Ready-to-paste texts for Google Play Console (`com.runcoach.ai`, version `1.0.0+1`).

---

## 1. Store Listing — English (Default)

- **App name (≤30 chars):** `RunCoach AI`
- **Short description (≤80 chars, actual: 76 chars):**
  `AI running coach: GPS run tracker, personalized plans, HR zones & KZ routes.`
- **Full description:**
  ```text
  RunCoach AI is your personal running tracker and AI coach designed to help beginner and intermediate runners train smarter, stay consistent, and avoid overtraining.

  KEY FEATURES
  • Live GPS Run Tracking & Manual Logging: Track distance, duration, and pace in real time with GPS, or log treadmill and indoor workouts manually.
  • AI Coach Run Analysis: Get clear post-run feedback combining deterministic pace, training load, and heart-rate intensity metrics with personalized AI coaching recommendations.
  • Personalized Training Plans: Generate structured multi-week running plans (5K, 10K, half marathon, or general fitness) with weekly focus and workout check-offs.
  • Heart Rate Zones (Z1–Z5): Configure your age and maximum heart rate in your profile to calculate personalized training zones.
  • Curated City Routes: Explore interactive OpenStreetMap running routes across Almaty, Astana, and Shymkent with street names, parks, and elevation profiles.
  • Weather & Clothing Advice: Check current local weather conditions and get practical recommendations on what to wear before heading out.
  • Shoe Mileage Tracker: Track kilometers on your running shoes and receive timely alerts at 700 km.
  • Bilingual Interface: Switch seamlessly between English and Russian.

  PRIVACY & CONTROL
  No ads and no third-party behavioral tracking SDKs. You can permanently delete your account and all server + local data directly inside the app (Profile → Delete account).
  ```

---

## 2. Store Listing — Russian (`ru-RU`)

- **Название (≤30 символов):** `RunCoach AI`
- **Краткое описание (≤80 символов, фактически: 74 символа):**
  `ИИ-тренер по бегу: GPS-трекер, планы тренировок, зоны пульса и маршруты.`
- **Полное описание:**
  ```text
  RunCoach AI — мобильный трекер пробежек и персональный ИИ-тренер для начинающих и опытных бегунов. Помогает тренироваться системно, контролировать нагрузку и прогрессировать без перетренированности.

  ОСНОВНЫЕ ВОЗМОЖНОСТИ
  • Живой GPS-трекер и ручной ввод: записывайте дистанцию, время и темп пробежки по GPS или добавляйте тренировки на беговой дорожке вручную.
  • Разбор пробежек с ИИ-тренером: точный расчёт темпа, тренировочной нагрузки и пульсовой зоны дополняется персональными рекомендациями ИИ.
  • Персональные планы тренировок: создавайте многонедельные планы подготовки (5 км, 10 км, полумарафон или поддержание формы) и отмечайте выполненные тренировки.
  • Пульсовые зоны (Z1–Z5): настройте максимальный пульс и возраст в профиле для автоматического расчёта тренировочных зон.
  • Интерактивные маршруты: карты беговых маршрутов Алматы, Астаны и Шымкента на базе OpenStreetMap с улицами, парками и профилем высот.
  • Погода и экипировка: прогноз погоды для вашей локации и советы, во что одеться на пробежку.
  • Трекер кроссовок: контролируйте пробег беговой обуви с предупреждением о замене после 700 км.
  • Русский и английский интерфейс.

  ПРИВАТНОСТЬ
  Без рекламы и сторонних рекламных трекеров. Удалить аккаунт и все связанные данные можно в любой момент прямо в приложении (Профиль → Удалить аккаунт).
  ```

---

## 3. Release Notes (for `1.0.0+1`)

- **en-US:**
  ```text
  Initial MVP release of RunCoach AI: live GPS run tracking, AI run analysis, personalized training plans, heart rate zones, interactive Kazakhstan city routes, weather clothing advice, and shoe mileage tracking.
  ```
- **ru-RU:**
  ```text
  Первый релиз RunCoach AI: живой GPS-трекер пробежек, анализ тренировок с ИИ-тренером, персональные планы, пульсовые зоны, интерактивные маршруты городов Казахстана, советы по погоде и трекер кроссовок.
  ```

---

## 4. Required Play Console URLs & Assets

- **Privacy Policy URL:** `https://arslanbekallanazarov1-beep.github.io/runcoach-ai/privacy.html`
- **Account Deletion URL:** `https://arslanbekallanazarov1-beep.github.io/runcoach-ai/delete-account.html`
- **App Icon (512×512 PNG):** `store-assets/icon-512x512.png`
- **Feature Graphic (1024×500 PNG):** `store-assets/feature-graphic-1024x500.png`
- **Signed Release Bundle:** `frontend/build/app/outputs/bundle/release/app-release.aab`

---

## 5. Play Console App Content Quick Answers

- **Category:** Health & Fitness
- **Ads:** No, my app does not contain ads
- **Target audience:** 13+ (Not designed for children)
- **Health apps declaration:** Activity and fitness
- **Data Safety:**
  - Collects data: **Yes**; Encrypted in transit (HTTPS): **Yes**; Account deletion available: **Yes** (in-app + web URL).
  - **Personal info:** Name, Email address (Account management, App functionality — required).
  - **Health and fitness:** Fitness info (run distance, pace, heart rate, RPE, optional sleep & resting HR — App functionality).
  - **Location:** Approximate location (weather, optional, not stored in DB) & Precise location (live GPS tracking on-device, optional, raw GPS track not stored on server).
  - **Shared with third parties:** Workout metrics/profile context (without email/password) sent to OpenRouter for AI coaching text; approximate coordinates sent to Open-Meteo for weather.
- **App Access (for Google reviewers):** Create one dedicated test account in the app (e.g. `reviewer@runcoach-demo.com`) and enter its email + password in Play Console → *App access* so reviewers can sign in.
