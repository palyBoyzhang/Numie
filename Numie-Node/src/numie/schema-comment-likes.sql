CREATE TABLE IF NOT EXISTS event_comment_likes(comment_id INTEGER NOT NULL REFERENCES event_comments(id) ON DELETE CASCADE,user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,created_at TEXT NOT NULL,PRIMARY KEY(comment_id,user_id));
CREATE INDEX IF NOT EXISTS event_comment_likes_user ON event_comment_likes(user_id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(20);
