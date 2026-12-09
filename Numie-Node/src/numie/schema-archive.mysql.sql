CREATE TABLE IF NOT EXISTS conversation_archives(user_id BIGINT UNSIGNED NOT NULL,person_id BIGINT UNSIGNED NOT NULL,created_at VARCHAR(40) NOT NULL,PRIMARY KEY(user_id,person_id),INDEX conversation_archives_person(person_id),FOREIGN KEY(user_id) REFERENCES users(id),FOREIGN KEY(person_id) REFERENCES users(id)) ENGINE=InnoDB;
INSERT IGNORE INTO schema_migrations(version) VALUES(11);
