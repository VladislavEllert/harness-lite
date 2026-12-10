# harness-lite

Лёгкая обвязка для Claude Code: память проекта, несколько полезных скиллов и защитные хуки. Ставится в любой проект одной командой.

Идея — дать агенту контекст и границы, а не расписывать за него процесс. Никаких обязательных ролей, советов из пяти агентов и ревью на каждом шаге: современные модели сами планируют, проверяют себя и решают, когда звать субагентов. Подход опирается на гайд Anthropic [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/).

## Установка

В новый или существующий проект:

```bash
curl -fsSL https://raw.githubusercontent.com/VladislavEllert/harness-lite/main/install.sh | bash -s -- ~/gitrepos/my-project
```

или из клона:

```bash
./install.sh ~/gitrepos/my-project
```

Потом `cd ~/gitrepos/my-project && claude` и `/kickoff` — агент расспросит о проекте и заполнит память.

Обновить скиллы и хуки до свежей версии (память и AGENTS.md не трогаются):

```bash
./install.sh ~/gitrepos/my-project --update
```

Нужны `git` и `python3`.

## Что ставится

```
AGENTS.md              # описание проекта, команды, «готово, когда», ограничения
CLAUDE.md              # @AGENTS.md — тот же файл читают Claude Code, Codex и другие агенты
.memory-bank/
  index.md             # оглавление
  product.md           # цель, пользователи, признак готовности
  tech.md              # стек, архитектура, команды
  progress.md          # где мы сейчас и что дальше
  decisions.md         # решения и почему
.claude/
  settings.json        # подключение хуков (свои настройки дописываются, не затираются)
  hooks/               # session-start, guard-bash, guard-secrets
  skills/              # kickoff, mb-update, final-check, plain-writing, transcribe
```

### Скиллы

| Скилл | Зачем |
|---|---|
| `/kickoff` | Первая настройка: цель, пользователи, признак готовности, стек → AGENTS.md и memory bank |
| `/mb-update` | Обновить память по итогам работы |
| `/final-check` | Одна проверка законченной задачи по признакам готовности: тесты, сборка, запуск |
| `/plain-writing` | Тексты для людей без канцелярита и штампов |
| `/transcribe` | Локальная транскрибация записи встречи с разметкой спикеров (mlx-whisper + FluidAudio на Apple Silicon) |

### Хуки

- **session-start** — в начале сессии показывает агенту `progress.md` и напоминает про `/kickoff`, если проект не настроен.
- **guard-bash** — перед необратимыми командами (force-push, `reset --hard`, `git clean`, `--no-verify`, `rm -rf` по корню или дому, `DROP TABLE`) спрашивает подтверждение у человека.
- **guard-secrets** — не даёт записать похожий на настоящий ключ или токен в файлы проекта, кроме `.env`.

## Общие правила — в глобальный CLAUDE.md

Правила, одинаковые для всех проектов (язык общения, стиль работы), держите в `~/.claude/CLAUDE.md`, а не в каждом репозитории. В `AGENTS.md` проекта — только то, что специфично для него.

## Лицензия

MIT
