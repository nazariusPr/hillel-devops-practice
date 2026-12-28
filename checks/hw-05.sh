#!/usr/bin/env bash
# ДЗ 05 — Мережі 1: моделі та шлях пакета.
# R — файли в репозиторії (docs/hw-05.md, AGENTS.md), перевіряє і GitHub Actions;
# E — стан VM (утиліти, default-шлюз, MAC шлюзу в ip neigh). Запускати всередині VM: make check HW=05
source "$(dirname "$0")/lib.sh"
header "ДЗ 05 · Мережі 1: моделі та шлях пакета"

DOC=docs/hw-05.md
export DOC

# Витягує тіло розділу "## N..." без заголовка (до наступного "## ").
_sec() {
  awk -v n="$1" '
    $0 ~ "^##[[:space:]]+" n "([.):[:space:]]|$)" { flag=1; next }
    /^##[[:space:]]/ && flag { exit }
    flag { print }
  ' "$DOC" 2>/dev/null
}

# Видаляє HTML-коментарі та блоки коду ```...``` для перевірки текстових коментарів.
_prose() {
  sed -e 's/<!--.*-->//g' -e '/<!--/,/-->/d' -e '/^[[:space:]]*```/,/^[[:space:]]*```/d'
}

# Витягує IPv4 після "via " з розділу 1.
_gw_sec1() {
  _sec 1 | grep -oE '\bvia[[:space:]]+([0-9]{1,3}\.){3}[0-9]{1,3}\b' | head -n 1 | awk '{print $2}'
}

# Витягує IPv4 першого хопа traceroute з розділу 1.
_hop1_sec1() {
  _sec 1 | sed -nE 's/^[[:space:]]*1[[:space:]]+(([0-9]{1,3}\.){3}[0-9]{1,3})([[:space:]]|$).*/\1/p' | head -n 1
}

# Витягує IPv4 шлюзу з розділу 3.
_gw_sec3() {
  _sec 3 | _prose | grep -i 'шлюз' | grep -iv 'mac' | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -n 1
}

# Витягує MAC шлюзу з розділу 3 (у нижньому регістрі).
_mac_sec3() {
  _sec 3 | _prose | grep -i 'mac' | grep -oE '([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}' | head -n 1 | tr 'A-F' 'a-f'
}

export -f _sec _prose _gw_sec1 _hop1_sec1 _gw_sec3 _mac_sec3

section "Репозиторій (R)"
check R "робоча гілка hw-05" "git switch main && git pull && git switch -c hw-05 && git merge --no-edit lessons/05-start" \
  'b=$(git branch --show-current); [[ $b == hw-05* ]] || [[ ${GITHUB_REF_NAME:-} == hw-05* ]]'
check R "$DOC існує і без TODO" "cp lessons/05-networks-1/hw-05-template.md $DOC і замініть кожне TODO" \
  'test -s "$DOC" && ! sed -e "s/<!--.*-->//g" -e "/<!--/,/-->/d" "$DOC" | grep -n "TODO"'
check R "$DOC містить усі 5 розділів (## 1 .. ## 5)" "не видаляйте заголовки ## 1. .. ## 5. із шаблону lessons/05-networks-1/hw-05-template.md" \
  'test -s "$DOC" || exit 1; for n in 1 2 3 4 5; do grep -qE "^##[[:space:]]+${n}([.):[:space:]]|$)" "$DOC" || { echo "немає розділу ## $n"; exit 1; }; done'
check R "розділ 1: є виводи dig, ip route get (via) і traceroute (хоп 1)" "додайте в розділ 1 вивід dig +short, ip route get <IPv4> і traceroute -4 -n <сайт>" \
  's=$(_sec 1); gw=$(_gw_sec1); h1=$(_hop1_sec1); echo "via=${gw:-—} hop1=${h1:-—}"; grep -qi "dig" <<<"$s" && [[ -n $gw && -n $h1 ]]'
check R "розділ 1: шлюз після via збігається з хопом 1 traceroute" "запустіть traceroute з ключем -4 (IPv4): traceroute -4 -n <сайт>, щоб перший хоп збігся з via з ip route get" \
  'gw=$(_gw_sec1); h1=$(_hop1_sec1); echo "via=${gw:-—} hop1=${h1:-—}"; [[ -n $gw && $gw == "$h1" ]]'
check R "розділ 2: є Flags [S], Flags [S.], Flags [.] і коментар про час" "вставте в розділ 2 рядки tcpdump від [S] до [P.] та допишіть коментар про час між ними" \
  's=$(_sec 2); grep -qF "Flags [S]" <<<"$s" && grep -qF "Flags [S.]" <<<"$s" && grep -qF "Flags [.]" <<<"$s" && p=$(_prose <<<"$s" | grep -v "^[[:space:]]*$"); (( ${#p} >= 30 )) && grep -qiE "мс|ms|мілісек|сек|час" <<<"$p"'
check R "розділ 3: заповнено хопи (число), шлюз (= розділ 1) і MAC шлюзу" "заповніть у розділі 3 рядки «- Кількість хопів: ...», «- Шлюз: ...», «- MAC шлюзу: aa:bb:cc:dd:ee:ff»" \
  's=$(_sec 3 | _prose); hops=$(grep -i "хоп" <<<"$s" | grep -oE "[0-9]+" | head -n 1); gw1=$(_gw_sec1); gw3=$(_gw_sec3); mac=$(_mac_sec3); echo "хопи=${hops:-—} шлюз=${gw3:-—} (р.1: ${gw1:-—}) mac=${mac:-—}"; [[ $hops =~ ^[0-9]+$ && $hops -gt 0 && -n $gw3 && $gw3 == "$gw1" && -n $mac ]]'
check R "розділ 4: є «Connection refused», «timed out» і коментар" "вставте в розділ 4 виводи обох команд nc -zv і поясніть, де шукати причину (сервер vs мережа)" \
  's=$(_sec 4); grep -qi "Connection refused" <<<"$s" && grep -qi "timed out" <<<"$s" && p=$(_prose <<<"$s" | grep -v "^[[:space:]]*$"); (( ${#p} >= 40 ))'
check R "розділ 5: щонайменше 5 речень, згадано MAC і IP" "напишіть у розділі 5 щонайменше 5 речень своїми словами про MAC (L2) і IP (L3)" \
  'p=$(_sec 5 | _prose); grep -qiE "\bMAC\b" <<<"$p" && grep -qiE "\bIP(v4|v6)?\b" <<<"$p" || { echo "не згадано MAC або IP"; exit 1; }; cleaned=$(sed -E "s/[0-9]+(\.[0-9]+)+/NUM/g" <<<"$p"); n=$(grep -oE "[.!?]+([[:space:]]|$)" <<<"$cleaned" | wc -l | tr -d " "); echo "речень: $n"; (( n >= 5 ))'
check R "AGENTS.md (Відомі пастки) згадує refused і timeout" "додайте в розділ «## Відомі пастки» AGENTS.md пункти з розділу «AI у цій темі» конспекту" \
  'sec=$(awk "/^## Відомі пастки/{f=1;next} /^## /&&f{exit} f{print}" AGENTS.md 2>/dev/null); grep -qi "refused" <<<"$sec" && grep -qi "timeout" <<<"$sec"'

section "Середовище VM (E)"
check E "запуск без sudo (не від root)" "запускайте make check HW=05 від звичайного користувача (ubuntu), без sudo" \
  '[[ $(id -u) -ne 0 ]]'
check E "встановлено dig, traceroute, tcpdump і nc" "sudo apt update && sudo apt install -y dnsutils traceroute tcpdump netcat-openbsd" \
  'for c in dig traceroute tcpdump nc; do command -v "$c" >/dev/null || { echo "немає $c"; exit 1; }; done'
check E "шлюз у $DOC збігається з default-маршрутом VM" "зніміть виводи на своїй VM devops і впишіть її шлюз із ip route show default" \
  'vm_gw=$(ip -4 route show default | awk "{for(i=1;i<=NF;i++) if(\$i==\"via\"){print \$(i+1); exit}}"); doc_gw=$(_gw_sec3); echo "VM=${vm_gw:-—} doc=${doc_gw:-—}"; [[ -n $vm_gw && $vm_gw == "$doc_gw" ]]'
check E "MAC шлюзу у $DOC збігається з кешем сусідів VM (ip neigh)" "якщо кеш протух: ping -c1 <шлюз> > /dev/null && ip neigh show <шлюз>, і впишіть цей MAC у розділ 3" \
  'vm_gw=$(ip -4 route show default | awk "{for(i=1;i<=NF;i++) if(\$i==\"via\"){print \$(i+1); exit}}"); vm_mac=$(ip neigh show "$vm_gw" 2>/dev/null | awk "{for(i=1;i<=NF;i++) if(\$i==\"lladdr\"){print tolower(\$(i+1)); exit}}"); doc_mac=$(_mac_sec3); echo "VM=${vm_mac:-—} doc=${doc_mac:-—}"; [[ -n $vm_mac && $vm_mac == "$doc_mac" ]]'

if test -f "$DOC" && grep -qiE '^##[[:space:]].*MTU' "$DOC"; then
  section "Завдання з зірочкою (MTU)"
  check R "у розділі MTU є ping -M do і числове значення MTU/розміру" "додайте вивід ping -c1 -M do -s ... і зафіксуйте знайдений MTU" \
    's=$(awk "BEGIN{IGNORECASE=1} /^##[[:space:]].*MTU/{f=1;next} /^##[[:space:]]/&&f{exit} f{print}" "$DOC"); grep -qE "ping.*-M[[:space:]]+do" <<<"$s" && grep -qE "[0-9]{3,4}" <<<"$s"'
fi

finish
