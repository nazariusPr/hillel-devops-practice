# Runbook: сервіси shop на VM devops


## Сервіси

| Сервіс | Юніт | Користувач / група | Де логи | Примітки |
|---|---|---|---|---|
| `nginx` | /usr/lib/systemd/system/nginx.service | root (master) / www-data (workers) | /var/log/nginx/access.log, /var/log/nginx/error.log + journalctl -u nginx | /etc/nginx/sites-available/shop |
| `shop-status` | /etc/systemd/system/shop-status.service | shop / shop-dev | journalctl -u shop-status | `/usr/local/bin/shop-status` |

## Алгоритм діагностики, коли сервіс не працює

Перевірити статус сервісу, переглянути логи, перевірити конфігурацію юніта, права доступу та наявність виконуваного файлу, виправити помилки й перезапустити сервіс..

## Інциденти

### Інцидент 1: процес убито (SIGKILL)

- **Симптом:** процес сервісу був примусово завершений, але через деякий час сервіс автоматично запустився знову.
- **Діагностика (реальний вивід `systemctl status` / `journalctl`):**
  ```text
  Dec 20 17:31:40 devops systemd[1]: shop-status.service: Sent signal SIGKILL to main process 3439 (bash) on clie>
  Dec 20 17:31:40 devops systemd[1]: shop-status.service: Killed unit cgroup '/system.slice/shop-status.service' >
  Dec 20 17:31:40 devops systemd[1]: shop-status.service: Main process exited, code=killed, status=9/KILL
  Dec 20 17:31:40 devops systemd[1]: shop-status.service: Failed with result 'signal'.
  Dec 20 17:31:40 devops systemd[1]: shop-status.service: Consumed 2.109s CPU time over 35min 4.542s wall clock t>
  Dec 20 17:31:43 devops systemd[1]: shop-status.service: Scheduled restart job, restart counter is at 1.
  Dec 20 17:31:43 devops systemd[1]: Started shop-status.service - shop status writer.
  Dec 20 17:31:43 devops shop-status[4308]: shop-status: старт (user=shop, pid=4308, root=/srv/shop/www, interval
  ```
- **Причина (хто підняв сервіс і чому):** сервіс був примусово завершений сигналом SIGKILL. Systemd виявив аварійне завершення процесу та автоматично перезапустив його завдяки налаштуванням Restart=on-failure і RestartSec=2s.
- **Виправлення:** додаткове виправлення не потрібне, оскільки systemd самостійно відновив роботу сервісу.

### Інцидент 2: опечатка в ExecStart (203/EXEC)

- **Симптом:** сервіс не може запуститися, має статус failed, оскільки systemd не знаходить виконуваний файл.
- **Діагностика (реальний вивід `systemctl status` / `journalctl` з `203/EXEC`):**
  ```text
  Dec 20 17:38:46 devops systemd[1]: Started shop-status.service - shop status writer.
  Dec 20 17:38:46 devops (shop-statuss)[4525]: shop-status.service: Unable to locate executable '/usr/local/bin/s>
  Dec 20 17:38:46 devops (shop-statuss)[4525]: shop-status.service: Failed at step EXEC spawning /usr/local/bin/s>
  Dec 20 17:38:46 devops systemd[1]: shop-status.service: Main process exited, code=exited, status=203/EXEC
  Dec 20 17:38:46 devops systemd[1]: shop-status.service: Failed with result 'exit-code'.
  ```
- **Причина:** у файлі shop-status.service була допущена помилка в параметрі ExecStart: замість /usr/local/bin/shop-status було вказано /usr/local/bin/shop-statuss. Через неправильний шлях systemd не зміг знайти виконуваний файл.
- **Виправлення:** відновлено правильний файл юніта з репозиторію.

### Інцидент 3: втрата права запису в /srv/shop/www

- **Симптом (що бачить користувач сайту і `systemctl status`):** скрипт shop-status не може записувати дані в /srv/shop/www, завершується з кодом 1/FAILURE.
- **Діагностика (реальний вивід `journalctl`, `namei -l`, `sudo -u shop test -w`):**
  ```text
  Dec 20 17:43:17 devops shop-status[4775]: shop-status: немає права запису в /srv/shop/www для користувача shop
  Dec 20 17:43:17 devops systemd[1]: shop-status.service: Main process exited, code=exited, status=1/FAILURE
  Dec 20 17:43:17 devops systemd[1]: shop-status.service: Failed with result 'exit-code'.
  Dec 20 17:43:19 devops systemd[1]: shop-status.service: Scheduled restart job, restart counter is at 1.
  Dec 20 17:43:19 devops systemd[1]: Started shop-status.service - shop status writer.
  Dec 20 17:43:19 devops shop-status[4906]: shop-status: старт (user=shop, pid=4906, root=/srv/shop/www, interval=30s)
  ```
- **Причина:**  користувач shop, від імені якого працює сервіс, втратив право запису в каталог /srv/shop/www. Через це скрипт не зміг виконати свою роботу.
- **Виправлення та як не допустити знову:** перевірити права доступу та власника каталогу, відновити необхідні права для користувача shop або групи shopdev.
