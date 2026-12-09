CREATE TABLE IF NOT EXISTS group_staff(group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE,user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,created_at VARCHAR(40) NOT NULL,PRIMARY KEY(group_id,user_id));
CREATE INDEX IF NOT EXISTS group_staff_user ON group_staff(user_id);
CREATE TABLE IF NOT EXISTS media_kinds(file_id VARCHAR(36) PRIMARY KEY REFERENCES media_files(id) ON DELETE CASCADE,kind VARCHAR(20) NOT NULL);
INSERT OR IGNORE INTO media_kinds(file_id,kind) SELECT DISTINCT f.id,'photo' FROM media_files f JOIN event_photos p ON p.url='/media/photos/'||f.filename;
INSERT OR IGNORE INTO media_kinds(file_id,kind) SELECT id,'public' FROM media_files;
CREATE INDEX IF NOT EXISTS event_photos_url ON event_photos(url);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(16);
