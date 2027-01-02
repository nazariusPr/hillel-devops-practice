#!/usr/bin/env bash
# ДЗ 06 — Мережі 2: адресація, NAT і IPv6.
# R — файли в репозиторії (docs/hw-06.md, AGENTS.md), перевіряє і GitHub Actions (модуль Python ipaddress);
# E — стан VM (ipcalc, IPv4-адреса, глобальна IPv6 і link-local). Запускати всередині VM: make check HW=06
source "$(dirname "$0")/lib.sh"
header "ДЗ 06 · Мережі 2: адресація, NAT і IPv6"

DOC=docs/hw-06.md
export DOC

# Спільний парсер для розділів docs/hw-06.md (Python 3 + ipaddress).
_py_check() {
  python3 - "$DOC" "$1" <<'PY'
import ipaddress, re, sys

doc_path, mode = sys.argv[1], sys.argv[2]
try:
    text = open(doc_path, encoding="utf-8").read()
except FileNotFoundError:
    print(f"немає файлу {doc_path}")
    sys.exit(1)

def strip_comments(s):
    return re.sub(r"<!--.*?-->", "", s, flags=re.S)

def strip_code(s):
    return re.sub(r"(?m)^[ \t]*```.*?^[ \t]*```[ \t]*$", "", s, flags=re.S)

def get_section(n):
    m = re.search(rf"(?m)^##[ \t]+{n}(?:[.):\s]|$).*$", text)
    if not m:
        return ""
    rest = text[m.end():]
    m2 = re.search(r"(?m)^##[ \t]+", rest)
    return rest[:m2.start()] if m2 else rest

def get_kv(sec_text, key_pat):
    cleaned = strip_code(strip_comments(sec_text))
    for line in cleaned.splitlines():
        m = re.match(rf"^[ \t]*[-*][ \t]*(?:\*\*)?{key_pat}(?:\*\*)?[ \t]*:[ \t]*(.+?)[ \t]*$", line, flags=re.I)
        if m:
            return m.group(1).strip().strip("`").strip()
    return ""

def prose_without_kv(sec_text):
    cleaned = strip_code(strip_comments(sec_text))
    lines = []
    for line in cleaned.splitlines():
        if re.match(r"^[ \t]*(?:-[ \t]+|\*[ \t]+)[^:]{1,40}:", line):
            continue
        s = re.sub(r"\*\*[^*]+:\*\*", "", line).strip()
        if s:
            lines.append(s)
    return " ".join(lines)

def parse_ip_or_net_addr(val):
    val = val.split()[0].strip("`,;.")
    if "/" in val:
        return str(ipaddress.ip_interface(val).ip)
    return str(ipaddress.ip_address(val))

if mode == "sec1":
    s = get_section(1)
    net = ipaddress.ip_network("172.20.0.0/22")
    got_net = get_kv(s, r"Адреса мережі")
    got_bc = get_kv(s, r"Broadcast")
    got_first = get_kv(s, r"Перший хост")
    got_last = get_kv(s, r"Останній хост")
    got_cnt = get_kv(s, r"Кількість хостів")
    errs = []
    try:
        if parse_ip_or_net_addr(got_net) != str(net.network_address):
            errs.append(f"Адреса мережі={got_net!r} (очікується {net.network_address})")
    except Exception:
        errs.append(f"Адреса мережі={got_net!r}")
    try:
        if parse_ip_or_net_addr(got_bc) != str(net.broadcast_address):
            errs.append(f"Broadcast={got_bc!r} (очікується {net.broadcast_address})")
    except Exception:
        errs.append(f"Broadcast={got_bc!r}")
    try:
        if parse_ip_or_net_addr(got_first) != str(net.network_address + 1):
            errs.append(f"Перший хост={got_first!r} (очікується {net.network_address + 1})")
    except Exception:
        errs.append(f"Перший хост={got_first!r}")
    try:
        if parse_ip_or_net_addr(got_last) != str(net.broadcast_address - 1):
            errs.append(f"Останній хост={got_last!r} (очікується {net.broadcast_address - 1})")
    except Exception:
        errs.append(f"Останній хост={got_last!r}")
    cnt_digits = re.sub(r"[\s,_]", "", got_cnt)
    m_num = re.match(r"^(\d+)", cnt_digits)
    if not m_num or int(m_num.group(1)) != net.num_addresses - 2:
        errs.append(f"Кількість хостів={got_cnt!r} (очікується {net.num_addresses - 2})")
    steps = prose_without_kv(s)
    if len(steps) < 30:
        errs.append("додайте кроки розрахунку (двійковий запис / AND / розмір блоку)")
    if errs:
        print("; ".join(errs))
        sys.exit(1)

elif mode == "sec2":
    s = get_section(2)
    expected = list(ipaddress.ip_network("172.20.0.0/22").subnets(new_prefix=24))
    errs = []
    for idx, exp in enumerate(expected, 1):
        val = get_kv(s, rf"Підмережа[ \t]+{idx}")
        if not val:
            errs.append(f"немає рядка «- Підмережа {idx}: ...»")
            continue
        cidrs = re.findall(r"\b\d{1,3}(?:\.\d{1,3}){3}/\d{1,2}\b", val)
        ips = re.findall(r"\b\d{1,3}(?:\.\d{1,3}){3}\b", val)
        ok_net = any(str(ipaddress.ip_network(c, strict=True)) == str(exp) for c in cidrs) if cidrs else False
        ok_bc = str(exp.broadcast_address) in ips
        if not (ok_net and ok_bc):
            errs.append(f"Підмережа {idx}: очікується {exp}, broadcast {exp.broadcast_address} (отримано: {val!r})")
    if len(prose_without_kv(s)) < 25:
        errs.append("додайте пояснення (2–3 речення), звідки беруться межі")
    if errs:
        print("; ".join(errs))
        sys.exit(1)

elif mode == "sec3":
    s = get_section(3)
    raw_addr = get_kv(s, r"Адреса з префіксом")
    raw_net = get_kv(s, r"Мережа")
    raw_bc = get_kv(s, r"Broadcast")
    raw_priv = get_kv(s, r"Приватний діапазон")
    m_cidr = re.search(r"\b\d{1,3}(?:\.\d{1,3}){3}/\d{1,2}\b", raw_addr)
    if not m_cidr:
        print(f"немає коректної адреси з префіксом (напр. 10.1.2.3/24): {raw_addr!r}")
        sys.exit(1)
    iface = ipaddress.ip_interface(m_cidr.group(0))
    net = iface.network
    errs = []
    try:
        if parse_ip_or_net_addr(raw_net) != str(net.network_address):
            errs.append(f"Мережа={raw_net!r}, а для {iface} це {net.network_address}")
    except Exception:
        errs.append(f"Мережа={raw_net!r}")
    try:
        if parse_ip_or_net_addr(raw_bc) != str(net.broadcast_address):
            errs.append(f"Broadcast={raw_bc!r}, а для {iface} це {net.broadcast_address}")
    except Exception:
        errs.append(f"Broadcast={raw_bc!r}")
    if not raw_priv:
        errs.append("не заповнено «Приватний діапазон»")
    else:
        known = [
            ("10.0.0.0/8", ["10.0.0.0/8", "10/8"]),
            ("172.16.0.0/12", ["172.16.0.0/12", "172.16/12"]),
            ("192.168.0.0/16", ["192.168.0.0/16", "192.168/16"]),
            ("100.64.0.0/10", ["100.64.0.0/10", "100.64/10"]),
        ]
        for cidr_k, aliases in known:
            if iface.ip in ipaddress.ip_network(cidr_k):
                if not any(a in raw_priv for a in aliases):
                    errs.append(f"для {iface.ip} приватний діапазон — {cidr_k} (вказано: {raw_priv!r})")
                break
    if errs:
        print("; ".join(errs))
        sys.exit(1)

elif mode == "sec3_addr":
    s = get_section(3)
    raw_addr = get_kv(s, r"Адреса з префіксом")
    m_cidr = re.search(r"\b\d{1,3}(?:\.\d{1,3}){3}/\d{1,2}\b", raw_addr)
    if not m_cidr:
        sys.exit(1)
    print(str(ipaddress.ip_interface(m_cidr.group(0))))

elif mode == "sec4":
    s = get_section(4)
    parent = ipaddress.ip_network("10.20.0.0/23")
    req = [("web", 200, 24), ("app", 100, 25), ("db", 50, 26), ("mgmt", 10, 28)]
    nets = {}
    errs = []
    for name, hosts, exp_pfx in req:
        val = get_kv(s, name)
        m_cidr = re.search(r"\b\d{1,3}(?:\.\d{1,3}){3}/\d{1,2}\b", val)
        if not m_cidr:
            errs.append(f"немає CIDR для «- {name}: ...»")
            continue
        try:
            n = ipaddress.ip_network(m_cidr.group(0), strict=True)
        except ValueError as e:
            errs.append(f"{name}: блок не на своїй межі ({e})")
            continue
        if not n.subnet_of(parent):
            errs.append(f"{name}: {n} поза блоком {parent}")
        if n.prefixlen != exp_pfx:
            errs.append(f"{name}: для {hosts} хостів найменша маска /{exp_pfx} (вказано /{n.prefixlen})")
        nets[name] = n
    names = list(nets)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if nets[a].overlaps(nets[b]):
                errs.append(f"{a} ({nets[a]}) і {b} ({nets[b]}) перекриваються")
    if len(prose_without_kv(s)) < 25:
        errs.append("додайте пояснення (2–3 речення) про вибір масок і порядок")
    if errs:
        print("; ".join(errs))
        sys.exit(1)

elif mode == "sec5_short":
    s = get_section(5)
    got = get_kv(s, r"Скорочено")
    exp = str(ipaddress.IPv6Address("2001:0db8:00a0:0000:0000:0000:0b00:0001"))
    if got.lower() != exp:
        print(f"отримано {got!r}, канонічне скорочення — {exp}")
        sys.exit(1)

elif mode == "sec5_fields":
    s = get_section(5)
    glob = get_kv(s, r"Глобальна IPv6").lower()
    ll = get_kv(s, r"Link-local")
    errs = []
    if not re.match(r"^(так|ні)\b", glob):
        errs.append(f"Глобальна IPv6 має починатися з «так» або «ні» (отримано: {glob!r})")
    if "/" in ll:
        errs.append(f"Link-local запишіть без /64 (отримано: {ll!r})")
    else:
        try:
            addr = ipaddress.IPv6Address(ll.split("%")[0])
            if addr not in ipaddress.ip_network("fe80::/10"):
                errs.append(f"Link-local має бути з fe80::/10 (отримано: {ll!r})")
        except Exception:
            errs.append(f"некоректна Link-local адреса: {ll!r}")
    if len(prose_without_kv(s)) < 25:
        errs.append("додайте коментар про наявність або відсутність глобальної IPv6 (SLAAC)")
    if errs:
        print("; ".join(errs))
        sys.exit(1)

elif mode == "sec5_global":
    s = get_section(5)
    glob = get_kv(s, r"Глобальна IPv6").lower()
    m = re.match(r"^(так|ні)\b", glob)
    if not m:
        sys.exit(1)
    print(m.group(1))

elif mode == "sec5_ll":
    s = get_section(5)
    ll = get_kv(s, r"Link-local").split("/")[0].split("%")[0]
    try:
        print(str(ipaddress.IPv6Address(ll)))
    except Exception:
        sys.exit(1)
PY
}
export -f _py_check

section "Репозиторій (R)"
check R "робоча гілка hw-06" "git switch main && git pull && git switch -c hw-06 && git merge --no-edit lessons/06-start" \
  'b=$(git branch --show-current); [[ $b == hw-06* ]] || [[ ${GITHUB_REF_NAME:-} == hw-06* ]]'
check R "$DOC існує і без TODO" "cp lessons/06-networks-2/hw-06-template.md $DOC і замініть кожне TODO" \
  'test -s "$DOC" && ! sed -e "s/<!--.*-->//g" -e "/<!--/,/-->/d" "$DOC" | grep -n "TODO"'
check R "$DOC містить усі 5 розділів (## 1 .. ## 5)" "не видаляйте заголовки ## 1. .. ## 5. із шаблону lessons/06-networks-2/hw-06-template.md" \
  'test -s "$DOC" || exit 1; for n in 1 2 3 4 5; do grep -qE "^##[[:space:]]+${n}([.):[:space:]]|$)" "$DOC" || { echo "немає розділу ## $n"; exit 1; }; done'
check R "розділ 1: блок 172.20.0.0/22 (мережа, broadcast, хости, кроки)" "перевірте розрахунки для 172.20.0.0/22 (ipcalc 172.20.0.0/22) і додайте кроки" \
  '_py_check sec1'
check R "розділ 2: чотири /24 із 172.20.0.0/22, broadcast і пояснення" "випишіть чотири підмережі у форматі «- Підмережа 1: 172.20.0.0/24, broadcast 172.20.0.255» і додайте пояснення" \
  '_py_check sec2'
check R "розділ 3: мережа, broadcast і приватний діапазон пораховані правильно" "перевірте адресу з префіксом, мережу, broadcast і приватний діапазон (ipcalc <адреса/префікс>)" \
  '_py_check sec3'
check R "розділ 4: VLSM-план 10.20.0.0/23 (межі, мінімальні маски, без перекриттів)" "розкладіть 10.20.0.0/23 під web (200), app (100), db (50), mgmt (10) без перекриттів і перевірте python3 ipaddress" \
  '_py_check sec4'
check R "розділ 5: канонічне скорочення IPv6 (RFC 5952)" "скоротіть 2001:0db8:00a0:0000:0000:0000:0b00:0001 за двома правилами" \
  '_py_check sec5_short'
check R "розділ 5: заповнені факти IPv6 («так/ні», link-local без /64) і коментар" "заповніть «- Глобальна IPv6: так/ні», «- Link-local: fe80::...» (без /64) і коментар" \
  '_py_check sec5_fields'
check R "AGENTS.md (Відомі пастки) згадує ipcalc або ipaddress" "додайте в розділ «## Відомі пастки» AGENTS.md пункти з розділу «AI у цій темі» конспекту" \
  'sec=$(awk "/^## Відомі пастки/{f=1;next} /^## /&&f{exit} f{print}" AGENTS.md 2>/dev/null); grep -qiE "ipcalc|ipaddress" <<<"$sec"'

section "Середовище VM (E)"
check E "запуск без sudo (не від root)" "запускайте make check HW=06 від звичайного користувача (ubuntu), без sudo" \
  '[[ $(id -u) -ne 0 ]]'
check E "встановлено ipcalc" "sudo apt update && sudo apt install -y ipcalc" \
  'command -v ipcalc >/dev/null'
check E "адреса з розділу 3 є на VM" "виконайте ip route show default і ip -4 addr show <інтерфейс> на VM devops і впишіть свою адресу з префіксом" \
  'doc_addr=$(_py_check sec3_addr) || { echo "немає коректної адреси в розділі 3"; exit 1; }; vm_addrs=$(ip -4 -o addr show | awk "{print \$4}"); echo "doc=$doc_addr"; grep -qxF "$doc_addr" <<<"$vm_addrs" || { echo "на VM є: $(tr "\n" " " <<<"$vm_addrs")"; exit 1; }'
check E "глобальна IPv6 («так/ні») у розділі 5 збігається з VM" "перевірте ip -6 addr: якщо є рядки зі «scope global» — «так», якщо лише fe80:: — «ні»" \
  'doc_g=$(_py_check sec5_global) || exit 1; if ip -6 -o addr show scope global 2>/dev/null | grep -q "inet6"; then vm_g=так; else vm_g=ні; fi; echo "VM=$vm_g doc=$doc_g"; [[ $vm_g == "$doc_g" ]]'
check E "link-local IPv6 у розділі 5 збігається з інтерфейсом VM" "візьміть адресу fe80::... (без /64) інтерфейсу з default-маршрутом із ip -6 addr" \
  'doc_ll=$(_py_check sec5_ll) || exit 1; dev=$(ip -4 route show default | awk "{for(i=1;i<=NF;i++) if(\$i==\"dev\"){print \$(i+1); exit}}"); [[ -n $dev ]] || dev=$(ip -6 route show default | awk "{for(i=1;i<=NF;i++) if(\$i==\"dev\"){print \$(i+1); exit}}"); vm_lls=$(ip -6 -o addr show dev "$dev" scope link 2>/dev/null | awk "{split(\$4,a,\"/\"); print a[1]}" | python3 -c "import ipaddress,sys; print(\"\n\".join(str(ipaddress.IPv6Address(l.strip())) for l in sys.stdin if l.strip()))"); echo "dev=${dev:-—} VM=${vm_lls:-—} doc=$doc_ll"; grep -qxF "$doc_ll" <<<"$vm_lls"'

finish
