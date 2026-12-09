#!/bin/bash
set -euo pipefail
umask 077
folder=/var/backups/numie/$(date -u +%Y%m%dT%H%M%SZ)
mkdir -p "$folder"
mysqldump --defaults-extra-file=/root/numie-migration/mysql-admin.cnf --single-transaction --no-tablespaces --set-gtid-purged=OFF --hex-blob numie_prod_live | gzip > "$folder/database.sql.gz"
tar -czf "$folder/files.tar.gz" -C /var/lib/numie uploads exports private
tar -czf "$folder/config.tar.gz" /etc/numie /etc/systemd/system/numie.service /etc/nginx/conf.d/numie.nginx.conf /etc/letsencrypt 2> "$folder/tar.log"
sha256sum "$folder"/*.gz > "$folder/SHA256SUMS"
printf 'Backup completed: %s\n' "$folder"
