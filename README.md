# STATS — Natural Language to SQL

В проекте две независимые версии одного приложения:

| Версия | Стек | Команда |
|--------|------|---------|
| **Node.js (SPA)** | HTML/CSS/JS + Express | `npm start` |
| **Flutter (Web)** | Dart/Flutter + Supabase | `flutter run -d chrome` |

Обе версии используют одну базу данных Supabase и общую папку `supabase/migrations/`.

---

## Версия 1: Node.js SPA (рекомендуется)

Современное одностраничное приложение на чистом HTML/CSS/JS.  
Серверная часть — Express, авторизация через `stats_users`, платежи через ЮKassa.

### Требования

- Node.js 18+
- npm
- Аккаунт Supabase (бесплатный)
- (Опционально) ЮKassa для приёма платежей

### Установка

```bash
# 1. Склонировать репозиторий
cd stats

# 2. Установить зависимости
npm install

# 3. Настроить окружение
cp .env.example .env
```

Заполните `.env`:

```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key

# ЮKassa (только если нужны платежи)
YOOKASSA_SHOP_ID=your-shop-id
YOOKASSA_SECRET_KEY=your-secret-key
```

### Настройка Supabase

1. Создайте проект в [supabase.com](https://supabase.com)
2. Откройте SQL Editor
3. Выполните миграции по порядку:
   - `supabase/migrations/001_initial_schema.sql`
   - `supabase/migrations/002_add_column_values_function.sql`
   - `supabase/migrations/003_create_stats_users.sql`
   - `supabase/migrations/004_add_paid_at.sql`

### Запуск

```bash
npm start
```

Сервер стартует на `http://localhost:3000`.

| URL | Назначение |
|-----|------------|
| `/` | Лендинг с ценами и формой оплаты |
| `/app` | SPA: логин и работа с STATS |
| `/purchase-success.html` | Страница после оплаты |
| `/subscription-success.html` | Страница после подписки |

### Платежи (ЮKassa)

Для тестирования используются цены 10₽ и 100₽.  
Реальные цены меняются в `index.html` (функция `openPayment`).

После оплаты:
1. Генерируется пароль
2. Пароль показывается на странице успеха
3. Пользователь переходит на `/app?login=1` и входит

### API endpoints

| Метод | Путь | Назначение |
|-------|------|------------|
| POST | `/api/auth/login` | Вход (email + password) |
| POST | `/api/auth/status` | Проверка сессии |
| POST | `/api/payment/create` | Создать платёж ЮKassa |
| GET | `/api/payment/success` | Callback после оплаты |
| POST | `/api/payment/webhook` | Webhook ЮKassa |
| POST | `/api/llm/proxy` | Прокси к LLM-провайдерам |
| GET | `/api/password/check` | Проверить наличие пароля |

### Структура (Node.js)

```
stats/
├── server.js                  # Express-сервер (все роуты)
├── index.html                 # Лендинг / продающая страница
├── purchase-success.html      # Страница успешной покупки
├── subscription-success.html  # Страница успешной подписки
├── .env                       # Переменные окружения
├── public/
│   ├── index.html             # SPA (интерфейс STATS)
│   ├── css/style.css          # Стили
│   └── js/
│       ├── main.js            # Инициализация
│       ├── ui.js              # Логин, сессия, UI
│       ├── llm.js             # Провайдеры LLM
│       ├── supabase.js        # Клиент Supabase
│       ├── schema.js          # Schema explorer
│       ├── query.js           # Выполнение запросов
│       ├── chart.js           # Графики
│       ├── pdf.js             # Экспорт PDF
│       └── saved-reports.js   # Сохранённые отчёты
└── supabase/migrations/       # SQL миграции
```

---

## Версия 2: Flutter (исходная)

Исходная версия на Flutter с компиляцией в веб.  
Папка `lib/` содержит Dart-код, `web/` — точки входа.

### Требования

- Flutter SDK 3.0+
- Dart SDK 3.0+
- Supabase проект

### Установка

```bash
flutter pub get
```

Настройка `.env` по примеру `.env.example`.

### Запуск

```bash
# Веб-версия
flutter run -d chrome

# Десктоп
flutter run -d windows
flutter run -d macos
flutter run -d linux

# Сборка для продакшена
flutter build web
flutter build windows
```

### Структура (Flutter)

```
lib/
├── main.dart                  # Точка входа
├── providers/                 # Состояние (Provider)
├── screens/                   # Экраны
├── services/                  # Сервисы (LLM, Supabase, PDF)
├── models/                    # Модели данных
├── templates/                 # Prompt-шаблоны
└── widgets/                   # Компоненты UI
```

---

## Настройка ЮKassa

1. Зарегистрируйтесь в [ЮKassa](https://yookassa.ru)
2. Получите `shopId` и `secretKey`
3. Укажите их в `.env`
4. В личном кабинете ЮKassa настройте webhook:
   - URL: `https://your-domain.com/api/payment/webhook`
   - События: `payment.succeeded`, `payment.waiting_for_capture`

---

## Безопасность

- Никогда не коммитьте `.env` с реальными ключами
- Supabase URL и key читаются из `.env` на сервере (не шлются с клиента)
- Пароли хешируются bcrypt
- Доступ к `/app` — только после оплаты (проверка `is_paid` и 30 дней)
- LLM API-ключи хранятся в localStorage браузера

---

## Лицензия

Проприетарное ПО. Все права защищены.  
Распространение, копирование и модификация без письменного разрешения автора запрещены.
