CREATE TABLE IF NOT EXISTS group_entries(id INTEGER PRIMARY KEY AUTOINCREMENT,group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE,user_id INTEGER REFERENCES users(id),kind VARCHAR(20) NOT NULL,body TEXT NOT NULL,url VARCHAR(250) NOT NULL DEFAULT '',client_id VARCHAR(80) NOT NULL,status VARCHAR(20) NOT NULL DEFAULT 'active',created_at VARCHAR(40) NOT NULL,UNIQUE(group_id,user_id,client_id));
CREATE INDEX IF NOT EXISTS group_entries_feed ON group_entries(group_id,kind,id);
CREATE TABLE IF NOT EXISTS notification_delivery(notification_id INTEGER PRIMARY KEY REFERENCES notifications(id) ON DELETE CASCADE,category VARCHAR(40) NOT NULL,push_status VARCHAR(30) NOT NULL,email_status VARCHAR(30) NOT NULL);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(22);
