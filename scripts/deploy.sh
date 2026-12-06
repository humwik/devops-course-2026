#!/usr/bin/env bash

# Доставка статического ресурса на devops-vm
# Использование: scripts/deploy.sh [--dry-run]

set -euo pipefail

REMOTE="devops@devops.local"
REMOTE_DIR="/var/www/devops-site"
SITE_URL="https://devops.local"
CA_CERT="${HOME}/devops.crt"

LOCAL_DIR="$(cygpath -u "$(git rev-parse --show-toplevel)/site/")"

# 1. Разбор аргументов
DRY_RUN=false

if [[ $# -eq 1 && "$1" == "--dry-run" ]]; then
    DRY_RUN=true
elif [[ $# -ne 0 ]]; then
    echo "Ошибка: неизвестный аргумент" >&2
    exit 1
fi

# 2. Проверка главной страницы
if [[ ! -f "${LOCAL_DIR}index.html" ]]; then
    echo "Ошибка: site/index.html отсутствует" >&2
    exit 1
fi

# 3. Проверка незакоммиченных изменений
if [[ -n "$(git -C "$(dirname "$LOCAL_DIR")" status --porcelain)" ]]; then
    echo "Ошибка: в репозитории есть незакоммиченные изменения" >&2
    exit 1
fi

# 4. Подготовка параметров rsync
RSYNC_ARGS=(-av --delete --chmod=Du=rwx,Dgo=rx,Fu=rw,Fgo=r)

if [[ "$DRY_RUN" == true ]]; then
    RSYNC_ARGS+=(--dry-run)
fi

# 5. Доставка файлов
if ! MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' "/c/msys64/usr/bin/rsync.exe" "${RSYNC_ARGS[@]}" \
    -e "C:/msys64/usr/bin/ssh.exe -i C:/Users/Тимоха/.ssh/devops_vm -F /dev/null -p 2222 -o BatchMode=yes -o ConnectTimeout=5" \
    "$LOCAL_DIR" "$REMOTE:$REMOTE_DIR/"; then

    echo "Ошибка: доставка не выполнена" >&2
    exit 1
fi

# 6. Завершение режима dry-run
if [[ "$DRY_RUN" == true ]]; then
    echo "План доставки сформирован"
    exit 0
fi

# 7. Проверка доступности сайта
if ! curl -fsS --cacert "$CA_CERT" \
    --connect-timeout 5 "$SITE_URL" -o /dev/null; then

    echo "Ошибка: сайт недоступен" >&2
    exit 1
fi

# 8. Успешное завершение
echo "Доставка успешно выполнена. Коммит: $(git rev-parse --short HEAD)"
exit 0