# Numie deployment

Server: 43.166.176.101; domain: numieapi.numiesprout.store.

Each application has an independent /srv/apps/<project>/releases tree, system user, systemd unit, /etc/<project> environment, /var/lib/<project> uploads/private storage and a scoped database account. Nginx uses one domain-specific config per app. Numie listens only on 127.0.0.1:3401; MySQL listens on loopback and Numie uses a Unix socket. Only one Numie API process owns the export worker.

Numie: /srv/apps/numie/current -> releases/20261216-feedback. Runtime secrets: /etc/numie/runtime.env (root:numie 0640). MySQL administration credentials stay in /root/numie-migration/mysql-admin.cnf (0600). No secrets are in this directory or release archive.

Services: numie, nginx, mysqld. Certificate renewal: certbot-renew.timer. Backups: numie-backup.timer (07:15 UTC daily), /var/backups/numie; local copies only, off-server replication is still to be configured. Logs: journalctl -u numie. Current service memory cap: 800 MB.

Migration status: cutover completed to MySQL database numie_prod_live on 43.166.176.101. Final source snapshot matched all 51 table counts (11 users, 18 events). Upload references checked: 11 files, all present with matching sizes. Public HTTPS login, profile, bootstrap, notifications, wallet, seven live rooms and admin page passed. Cloud firewall TCP 443 allowed after explicit confirmation; 3306/3401 remain localhost only. Old database retained for rollback; old local API stopped and its .env replaced with a disabled configuration to prevent split writes. Previous local configuration is in the ignored private/deploy/env-before-remote-cutover file. App Debug and Release now use the HTTPS domain.

The source database was MySQL 5.7; this is a logical data restore into a new MySQL 8.4 instance, not an in-place upgrade. The preliminary restore database numie_prod is retained, but the runtime account has no access to it. Backup restoration was checked in numie_restore_check_20261209.

Next project: allocate another system user, /srv/apps/<name>, /var/lib/<name>, /etc/<name>, independent localhost port and database grants; add its own domain config. Do not replace global Nginx or reuse Numie secrets.


2026-12-15 production update: additive schema 22 (group_entries, notification_delivery), group settings/content and notification preferences deployed. Admin served from current/admin/dist; public design images from current/app-assets via the Node image-only route. Backup /var/backups/numie/20261215T053321Z was checksum-verified. Previous release remains 20261209-coins; schema-compatible rollback release is 20261215-pre-groups-rollback (old business code accepts schema 22). Do not restart the unmodified schema-21 binary against schema 22. Public health, authenticated admin group settings/content/notification preference reads, admin bundles and cover images passed. No APNs/SMTP delivery service was configured.

2026-12-16 production update: release 20261216-feedback active; previous 20261215-groups retained as the schema-22 rollback point. Backup /var/backups/numie/20261216T094141Z passed checksums. All 135 release files verified; seven changed source files were transferred as a 33,772-byte delta. Production MySQL read-only preflight and public HTTPS checks passed for blocked users/Live hosts, email category preferences, profile availability, matching member counts across seven groups, comment-like fields, App login, admin HTML/assets and the live catalog. Business table counts and coin totals matched before/after deployment. Numie active, zero restarts and zero error-priority journal entries since activation. No database migration, Nginx/other-project configuration changes or APNs/SMTP enablement. Native UI fixes require a fresh App build/install. See ../docs/previews/production-release-2026-12-16.json.
