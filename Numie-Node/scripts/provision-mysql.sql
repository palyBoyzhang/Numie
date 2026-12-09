-- DBA template. Review host restrictions and replace both passwords before executing.
-- No script in this project automatically executes this provisioning file.
CREATE DATABASE numie_prod CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'numie_app'@'REPLACE_WITH_APP_HOST' IDENTIFIED BY 'REPLACE_WITH_APP_SECRET' REQUIRE SSL;
GRANT SELECT, INSERT, UPDATE, DELETE ON numie_prod.* TO 'numie_app'@'REPLACE_WITH_APP_HOST';
CREATE USER 'numie_migrate'@'REPLACE_WITH_DEPLOY_HOST' IDENTIFIED BY 'REPLACE_WITH_MIGRATION_SECRET' REQUIRE SSL;
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES ON numie_prod.* TO 'numie_migrate'@'REPLACE_WITH_DEPLOY_HOST';
