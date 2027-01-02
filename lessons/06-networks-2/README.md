# Заняття 6 · Мережі 2: адресація, NAT і IPv6 — стартові файли ДЗ 6

| Файл | Що з ним робити |
|---|---|
| `hw-06-template.md` | скопіювати в `docs/hw-06.md` і заповнити всі `TODO` (кроки розрахунків, виводи з VM, пояснення) |

Старт ДЗ (усередині VM `devops`, у клоні вашого форку):

```bash
cd ~/hillel-devops-practice
git switch main && git pull
git fetch upstream --tags
git switch -c hw-06
git merge --no-edit lessons/06-start
cp lessons/06-networks-2/hw-06-template.md docs/hw-06.md
sudo apt update && sudo apt install -y ipcalc
```

Перевірка: `make check HW=06` — **усередині VM `devops`, без `sudo`** (перевірки середовища звіряють IPv4 та IPv6 із вашою VM).
Повний покроковий опис ДЗ — у конспекті заняття 6 (у LMS).
