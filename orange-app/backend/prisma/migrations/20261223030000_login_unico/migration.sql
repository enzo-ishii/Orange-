-- 2026-12-23: um login só para app (iOS/Android), site e painel.
-- Papéis OWNER/MANAGER/STAFF/CUSTOMER (ADMIN vira OWNER), clientes do app passam para `users`.

ALTER TABLE `users` MODIFY `role` ENUM('ADMIN', 'OWNER', 'MANAGER', 'STAFF', 'CUSTOMER') NOT NULL DEFAULT 'CUSTOMER';
UPDATE `users` SET `role` = 'OWNER' WHERE `role` = 'ADMIN';
ALTER TABLE `users`
  MODIFY `role` ENUM('OWNER', 'MANAGER', 'STAFF', 'CUSTOMER') NOT NULL DEFAULT 'CUSTOMER',
  MODIFY `email` VARCHAR(254) NULL,
  MODIFY `passwordHash` VARCHAR(191) NULL,
  ADD COLUMN `phone` VARCHAR(20) NULL,
  ADD COLUMN `avatar` VARCHAR(255) NULL,
  ADD COLUMN `foundersNumber` INTEGER NULL,
  ADD COLUMN `cardNfcId` CHAR(32) NULL,
  ADD COLUMN `passSerial` CHAR(32) NULL,
  ADD UNIQUE INDEX `users_phone_key`(`phone`),
  ADD UNIQUE INDEX `users_foundersNumber_key`(`foundersNumber`),
  ADD UNIQUE INDEX `users_cardNfcId_key`(`cardNfcId`),
  ADD UNIQUE INDEX `users_passSerial_key`(`passSerial`);

-- Clientes do app (mesmo id) viram usuários.
INSERT INTO `users` (`id`, `phone`, `name`, `foundersNumber`, `cardNfcId`, `passSerial`, `role`, `mfaEnabled`, `createdAt`, `updatedAt`)
SELECT `id`, `phone`, `name`, `foundersNumber`, `cardNfcId`, `passSerial`, 'CUSTOMER', false, `createdAt`, `updatedAt` FROM `mobile_customers`;

ALTER TABLE `wallet_ledger` DROP FOREIGN KEY `wallet_ledger_customerId_fkey`;
ALTER TABLE `wallet_ledger` DROP INDEX `wallet_ledger_customerId_createdAt_idx`;
ALTER TABLE `wallet_ledger` CHANGE `customerId` `userId` VARCHAR(191) NOT NULL;
CREATE INDEX `wallet_ledger_userId_createdAt_idx` ON `wallet_ledger`(`userId`, `createdAt`);
ALTER TABLE `wallet_ledger` ADD CONSTRAINT `wallet_ledger_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE `mobile_consents` DROP FOREIGN KEY `mobile_consents_customerId_fkey`;
ALTER TABLE `mobile_consents` DROP INDEX `mobile_consents_customerId_createdAt_idx`;
RENAME TABLE `mobile_consents` TO `consents`;
ALTER TABLE `consents` CHANGE `customerId` `userId` VARCHAR(191) NOT NULL;
CREATE INDEX `consents_userId_createdAt_idx` ON `consents`(`userId`, `createdAt`);
ALTER TABLE `consents` ADD CONSTRAINT `consents_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

DROP TABLE `mobile_sessions`;
DROP TABLE `sms_challenges`;
DROP TABLE `mobile_customers`;

CREATE TABLE `phone_otp_codes` (
    `id` VARCHAR(191) NOT NULL,
    `phone` VARCHAR(20) NOT NULL,
    `channel` VARCHAR(10) NOT NULL,
    `codeHash` CHAR(64) NOT NULL,
    `attempts` INTEGER NOT NULL DEFAULT 0,
    `ip` VARCHAR(45) NULL,
    `expiresAt` DATETIME(3) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    INDEX `phone_otp_codes_phone_createdAt_idx`(`phone`, `createdAt`),
    INDEX `phone_otp_codes_ip_createdAt_idx`(`ip`, `createdAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `plans`
  MODIFY `priceInCents` INTEGER NULL,
  ADD COLUMN `subtitle` VARCHAR(160) NULL,
  ADD COLUMN `bottles` INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN `cashbackPercent` INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN `highlight` BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN `sortOrder` INTEGER NOT NULL DEFAULT 0;

ALTER TABLE `support_tickets` ADD COLUMN `category` VARCHAR(20) NOT NULL DEFAULT 'outro';
