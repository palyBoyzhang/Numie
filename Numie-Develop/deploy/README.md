# Numie deployment

Server: 43.166.176.101; domain: numieapi.numiesprout.store.

Each application has an independent /srv/apps/<project>/releases tree, system user, systemd unit, /etc/<project> environment, /var/lib/<project> uploads/private storage and a scoped database account. Nginx uses one domain-specific config per app. Numie listens only on 127.0.0.1:3401; MySQL listens on loopback and Numie uses a Unix socket. Only one Numie API process owns the export worker.

Numie: /srv/apps/numie/current -> releases/20261209. Runtime secrets: /etc/numie/runtime.env (root:numie 0640). MySQL administration credentials stay in /root/numie-migration/mysql-admin.cnf (0600). No secrets are in this directory or release archive.

Services: numie, nginx, mysqld. Certificate renewal: certbot-renew.timer. Backups: numie-backup.timer (07:15 UTC daily), /var/backups/numie; local copies only, off-server replication is still to be configured. Logs: journalctl -u numie. Current service memory cap: 800 MB.

Migration status: cutover completed to MySQL database numie_prod_live on 43.166.176.101. Final source snapshot matched all 51 table counts (11 users, 18 events). Upload references checked: 11 files, all present with matching sizes. Public HTTPS login, profile, bootstrap, notifications, wallet, seven live rooms and admin page passed. Cloud firewall TCP 443 allowed after explicit confirmation; 3306/3401 remain localhost only. Old database retained for rollback; old local API stopped and its .env replaced with a disabled configuration to prevent split writes. Previous local configuration is in the ignored private/deploy/env-before-remote-cutover file. App Debug and Release now use the HTTPS domain.

The source database was MySQL 5.7; this is a logical data restore into a new MySQL 8.4 instance, not an in-place upgrade. The preliminary restore database numie_prod is retained, but the runtime account has no access to it. Backup restoration was checked in numie_restore_check_20261209.

Next project: allocate another system user, /srv/apps/<name>, /var/lib/<name>, /etc/<name>, independent localhost port and database grants; add its own domain config. Do not replace global Nginx or reuse Numie secrets.
