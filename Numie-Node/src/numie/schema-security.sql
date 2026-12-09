CREATE TABLE IF NOT EXISTS account_security(user_id INTEGER PRIMARY KEY REFERENCES users(id),verified_email VARCHAR(254),verified_at VARCHAR(40),deleted_at VARCHAR(40));
CREATE TABLE IF NOT EXISTS account_codes(id VARCHAR(36) PRIMARY KEY,user_id INTEGER REFERENCES users(id),email VARCHAR(254) NOT NULL,purpose VARCHAR(30) NOT NULL,code_hash VARCHAR(64) NOT NULL,credential_hash VARCHAR(64) NOT NULL,expires_at INTEGER NOT NULL,attempts INTEGER NOT NULL DEFAULT 0,consumed_at INTEGER,created_at INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS account_codes_user ON account_codes(user_id,purpose,created_at);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(9);
