CREATE TABLE IF NOT EXISTS group_staff(group_id BIGINT UNSIGNED NOT NULL,user_id BIGINT UNSIGNED NOT NULL,created_at VARCHAR(40) NOT NULL,PRIMARY KEY(group_id,user_id),INDEX group_staff_user(user_id),FOREIGN KEY(group_id) REFERENCES `groups`(id) ON DELETE CASCADE,FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS media_kinds(file_id VARCHAR(36) PRIMARY KEY,kind VARCHAR(20) NOT NULL,FOREIGN KEY(file_id) REFERENCES media_files(id) ON DELETE CASCADE) ENGINE=InnoDB;
INSERT IGNORE INTO media_kinds(file_id,kind) SELECT DISTINCT f.id,'photo' FROM media_files f JOIN event_photos p ON p.url=CONCAT('/media/photos/',f.filename);
INSERT IGNORE INTO media_kinds(file_id,kind) SELECT id,'public' FROM media_files;
INSERT IGNORE INTO schema_migrations(version) VALUES(16);
