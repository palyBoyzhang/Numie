CREATE TABLE IF NOT EXISTS conversation_archives(user_id INTEGER NOT NULL REFERENCES users(id),person_id INTEGER NOT NULL REFERENCES users(id),created_at VARCHAR(40) NOT NULL,PRIMARY KEY(user_id,person_id));
CREATE INDEX IF NOT EXISTS conversation_archives_person ON conversation_archives(person_id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(11);
