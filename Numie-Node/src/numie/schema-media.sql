CREATE TABLE IF NOT EXISTS media_files(id TEXT PRIMARY KEY,user_id INTEGER NOT NULL REFERENCES users(id),filename TEXT NOT NULL UNIQUE,mime TEXT NOT NULL,bytes INTEGER NOT NULL,created_at TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS media_user ON media_files(user_id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(7);
