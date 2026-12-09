CREATE TABLE IF NOT EXISTS apple_security_challenges(id VARCHAR(36) PRIMARY KEY,user_id INTEGER NOT NULL REFERENCES users(id),purpose VARCHAR(10) NOT NULL,nonce_hash VARCHAR(64) NOT NULL,subject_hash VARCHAR(64) NOT NULL,credential_hash VARCHAR(64) NOT NULL,session_hash VARCHAR(64) NOT NULL,expires_at BIGINT NOT NULL,consumed_at BIGINT,created_at BIGINT NOT NULL);
CREATE INDEX IF NOT EXISTS apple_security_user ON apple_security_challenges(user_id);
CREATE TABLE IF NOT EXISTS apple_revocations(id VARCHAR(36) PRIMARY KEY,user_id INTEGER NOT NULL REFERENCES users(id),status VARCHAR(30) NOT NULL,encrypted_token TEXT NOT NULL,attempts INTEGER NOT NULL DEFAULT 0,lease_until BIGINT NOT NULL DEFAULT 0,last_error VARCHAR(100) NOT NULL DEFAULT '',created_at VARCHAR(40) NOT NULL,updated_at VARCHAR(40) NOT NULL);
CREATE INDEX IF NOT EXISTS apple_revocation_user ON apple_revocations(user_id);
INSERT OR IGNORE INTO schema_migrations(version) VALUES(17);
