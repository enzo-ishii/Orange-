-- 2026-12-23: integração app + site. Uma conta, várias formas de entrar (telefone, e-mail, Google).
-- Só identidade verificada entra ou junta contas sozinha.

ALTER TABLE `users`
  ADD COLUMN `phoneVerifiedAt` DATETIME(3) NULL,
  ADD COLUMN `emailVerifiedAt` DATETIME(3) NULL,
  ADD COLUMN `legacyId` INTEGER NULL,
  ADD UNIQUE INDEX `users_legacyId_key`(`legacyId`);

-- Todo telefone que existe hoje veio do login por código (app), então já é verificado.
UPDATE `users` SET `phoneVerifiedAt` = `createdAt` WHERE `phone` IS NOT NULL;
-- E-mail igual ao que o Google/Apple confirmou também é verificado.
UPDATE `users` u JOIN `oauth_accounts` o ON o.`userId` = u.`id` AND o.`providerEmail` = u.`email`
  SET u.`emailVerifiedAt` = o.`createdAt` WHERE u.`emailVerifiedAt` IS NULL;

CREATE TABLE `email_otp_codes` (
    `id` VARCHAR(191) NOT NULL,
    `email` VARCHAR(254) NOT NULL,
    `codeHash` CHAR(64) NOT NULL,
    `attempts` INTEGER NOT NULL DEFAULT 0,
    `ip` VARCHAR(45) NULL,
    `expiresAt` DATETIME(3) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    INDEX `email_otp_codes_email_createdAt_idx`(`email`, `createdAt`),
    INDEX `email_otp_codes_ip_createdAt_idx`(`ip`, `createdAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `handoff_codes` (
    `id` VARCHAR(191) NOT NULL,
    `codeHash` CHAR(64) NOT NULL,
    `userId` VARCHAR(191) NOT NULL,
    `expiresAt` DATETIME(3) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    UNIQUE INDEX `handoff_codes_codeHash_key`(`codeHash`),
    INDEX `handoff_codes_userId_idx`(`userId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `handoff_codes` ADD CONSTRAINT `handoff_codes_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE `account_merges` (
    `id` VARCHAR(191) NOT NULL,
    `keptUserId` VARCHAR(191) NOT NULL,
    `goneUserId` VARCHAR(191) NOT NULL,
    `snapshot` JSON NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    INDEX `account_merges_keptUserId_idx`(`keptUserId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
