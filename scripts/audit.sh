
#!/usr/bin/env bash

# Автоматическая проверка веб-сервера
set -u

FAIL=0

# Функция проверки
check() {
    local description="$1"
    shift

    if "$@"; then
        echo "[OK] $description"
    else
        echo "[FAIL] $description"
        FAIL=1
    fi
}

# Проверка отсутствия файлов с правом записи для всех
check_no_world_writable() {
    local result
    result=$(find /var/www/devops-site -perm -o+w -print -quit)
    [[ -z "$result" ]]
}

# Проверка прав приватного ключа
check_key_permissions() {
    local permissions
    permissions=$(sudo stat -c '%a' /etc/ssl/private/devops.key) || return 1
    [[ "$permissions" == "600" ]]
}

echo "=== АУДИТ ВЕБ-СЕРВЕРА ==="

# 1. Nginx запущен
check "Nginx запущен" systemctl is-active --quiet nginx

# 2. Конфигурация Nginx корректна
check "Конфигурация Nginx корректна" sudo nginx -t

# 3. Сертификат действует ещё минимум 30 дней
check "SSL-сертификат действителен минимум 30 дней" \
    openssl x509 -in /etc/ssl/certs/devops.crt \
    -checkend 2592000 -noout

# 4. Нет файлов с правом записи для всех
check "Нет файлов с открытой записью для всех" check_no_world_writable

# 5. Приватный ключ имеет права 600
check "Права приватного ключа равны 600" check_key_permissions

echo "=========================="

if [[ "$FAIL" -eq 0 ]]; then
    echo "Аудит завершён: все проверки пройдены"
    exit 0
else
    echo "Аудит завершён: обнаружены проблемы"
    exit 1
fi
