-- Stage 6 compatibility migration.
-- The current schema.sql already creates this table; this migration is for
-- databases initialized from an older schema that did not contain it.
USE raye_db;

CREATE TABLE IF NOT EXISTS subscriptions (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id CHAR(36) NOT NULL,
    plan_code ENUM('MONTHLY','THREE_MONTHS','YEARLY') NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    starts_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP NOT NULL,
    transaction_id BIGINT NULL,
    status ENUM('ACTIVE','EXPIRED','CANCELLED') NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT fk_subscription_transaction FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE SET NULL,
    INDEX idx_subscriptions_user (user_id, status, expires_at)
) ENGINE=InnoDB;
