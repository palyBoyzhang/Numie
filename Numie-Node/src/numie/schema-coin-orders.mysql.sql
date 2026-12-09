CREATE TABLE IF NOT EXISTS coin_content_orders(
 user_id BIGINT UNSIGNED NOT NULL,
 request_id VARCHAR(80) NOT NULL,
 entity_type VARCHAR(16) NOT NULL,
 entity_id BIGINT UNSIGNED NOT NULL,
 request_hash CHAR(64) NOT NULL,
 coins INTEGER NOT NULL,
 created_at VARCHAR(40) NOT NULL,
 PRIMARY KEY(user_id,request_id),
 FOREIGN KEY(user_id) REFERENCES users(id)
) ENGINE=InnoDB;
INSERT IGNORE INTO schema_migrations(version) VALUES(21);
