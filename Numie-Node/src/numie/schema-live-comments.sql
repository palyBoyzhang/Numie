CREATE TABLE IF NOT EXISTS live_comments(id INTEGER PRIMARY KEY AUTOINCREMENT,room_id INTEGER NOT NULL REFERENCES live_rooms(id) ON DELETE CASCADE,user_id INTEGER NOT NULL REFERENCES users(id),client_id TEXT NOT NULL,text TEXT NOT NULL,created_at TEXT NOT NULL,hidden_at TEXT,UNIQUE(user_id,client_id));
CREATE INDEX IF NOT EXISTS live_comments_room ON live_comments(room_id,id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(19);
