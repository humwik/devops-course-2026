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

# Проверка работы Docker
check_docker() {
    [[ "$(systemctl is-active docker)" == "active" ]]
}

# Проверка состояния контейнера PostgreSQL
check_db_health() {
    [[ "$(docker inspect -f '{{.State.Health.Status}}' app-db-1 2>/dev/null)" == "healthy" ]]
}

# Проверка, что порты приложения и PostgreSQL не открыты наружу
check_ports() {
    ss -tln | awk '
        $4 ~ /:(5000|5432)$/ &&
        $4 !~ /^127\.0\.0\.1:(5000|5432)$/ {
            bad = 1
        }
        END {
            exit bad
        }
    '
}

# Проверка прав доступа к файлу с секретами
check_env_permissions() {
    local permissions
    permissions=$(stat -c '%a' /home/devops/app/.env) || return 1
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

# 6. Docker запущен
check "Docker запущен" check_docker

# 7. PostgreSQL работает и здоров
check "Контейнер PostgreSQL healthy" check_db_health

# 8. Порты 5000 и 5432 не открыты наружу
check "Порты приложения и БД защищены" check_ports

# 9. Файл .env имеет права 600
check "Права файла .env равны 600" check_env_permissions

echo "=========================="

if [[ "$FAIL" -eq 0 ]]; then
    echo "Аудит завершён: все проверки пройдены"
    exit 0
else
    echo "Аудит завершён: обнаружены проблемы"
    exit 1
fi