CREATE TABLE IF NOT EXISTS group_bans(group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE,user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,reason VARCHAR(500) NOT NULL,created_at VARCHAR(40) NOT NULL,PRIMARY KEY(group_id,user_id));
CREATE INDEX IF NOT EXISTS group_bans_user ON group_bans(user_id);
CREATE TABLE IF NOT EXISTS group_management_log(id INTEGER PRIMARY KEY AUTOINCREMENT,group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE,user_id INTEGER REFERENCES users(id),actor_user_id INTEGER REFERENCES users(id),actor_admin_id INTEGER REFERENCES admin_accounts(id),action VARCHAR(30) NOT NULL,detail_json TEXT NOT NULL,created_at VARCHAR(40) NOT NULL);
CREATE INDEX IF NOT EXISTS group_management_log_group ON group_management_log(group_id,id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(13);
