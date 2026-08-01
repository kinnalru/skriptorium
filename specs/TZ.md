# Техническое Задание

## Общие сведения

- **Название проекта:** `Skiptorium`
- **Язык реализации:** Ruby >= 3.0
- **Тип проекта:** CLI-утилита (Ruby gem)
- **Назначение:** Автоматическая публикация статей из одного источника в несколько платформ

---

## Функциональные требования

### 1. Источники (Sources)

Должна быть поддержка **одного** источника на запуск:
- **Dev.to** — забор статей через API в формате Markdown
- **RSS** — забор статей через RSS-ленту в формате HTML

### 2. Destinations (куда публиковать)

Должна быть поддержка **нескольких** destinations одновременно:
- **dev.to** — публикация по REST API
- **hashnode.com** — публикация через браузерную автоматизацию (Playwright)
- **GitHub Pages** — публикация через push в Git-репозиторий (структура Jekyll)
- **Blogger** — публикация по REST API с OAuth2
- **Local** — сохранение в локальную директорию (MD / HTML)

### 3. Идемпотентность

Повторный запуск не должен приводить к дублированию публикаций. Для каждой статьи в каждом destination должна выполняться проверка `exists?`.

### 4. Конфигурация

- Формат: YAML
- Поддержка интерполяции переменных окружения: `${VAR_NAME}`
- Путь к файлу задаётся через `--config` (по умолчанию `config.yml`)
- API-ключи и токены передаются **только** через env-переменные

### 5. CLI

- Команды: `sync`, `validate`, `version`, `help`
- Флаги: `--config`, `--dry-run`, `--verbose`, `--help`
- Обработка ошибок с ненулевым exit code

---

## Архитектурные решения

### 1. Плагиновая архитектура

Новые source и destination добавляются через наследование от `BaseSource` / `BaseDestination`, а не через изменение основного модуля.

```ruby
class MySource < Skiptorium::BaseSource
  def fetch_latest
    # implementation
  end
end
```

### 2. Модель статьи

Единая модель `Skiptorium::Article` с полями:
- `id`, `title`, `content`, `tags`, `canonical_url`, `published_at`, `cover_image`, `slug`
- Конвертация Markdown <-> HTML
- Front matter parsing
- Стабильный `stable_slug` для идентификации

### 3. Отсутствие постоянного хранилища

Состояние не хранится в БД или файлах. Идемпотентность достигается через проверку `exists?` в каждом destination (по slug / URL / API).

### 4. Playwright как опциональная зависимость

Gem должен собираться без `playwright-ruby-client`. При отсутствии гема `hashnode` destination недоступен, но остальные работают.

---

## Нефункциональные требования

- **Тестирование:** RSpec 3.x + WebMock, покрытие всех source и destination
- **Фикстуры:** реально скачанные данные для тестов (RSS, dev.to API)
- **Линтинг:** rubocop (опционально)
- **CI:** GitLab CI (при наличии `.gitlab-ci.yml`)
- **Лицензия:** MIT

---

## Текущее состояние

- ✅ Dev.to source + destination
- ✅ RSS source
- ✅ Local destination
- ✅ GitHub Pages destination
- ✅ Blogger destination
- ✅ Hashnode destination (Playwright)
- ✅ CLI (`sync`, `validate`, `version`, `help`)
- ✅ Gem packaging
