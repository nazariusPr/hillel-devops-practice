# Заняття 5 · Мережі 1: моделі та шлях пакета — стартові файли ДЗ 5

| Файл | Що з ним робити |
|---|---|
| `hw-05-template.md` | скопіювати в `docs/hw-05.md` і заповнити всі `TODO` реальним виводом із VM та коментарями |

Старт ДЗ (усередині VM `devops`, у клоні вашого форку):

```bash
cd ~/hillel-devops-practice
git switch main && git pull
git fetch upstream --tags
git switch -c hw-05
git merge --no-edit lessons/05-start
cp lessons/05-networks-1/hw-05-template.md docs/hw-05.md
```

Перевірка: `make check HW=05` — **усередині VM `devops`, без `sudo`** (перевірки середовища звіряють шлюз і MAC із вашою VM).
Повний покроковий опис ДЗ — у конспекті заняття 5 (у LMS).
