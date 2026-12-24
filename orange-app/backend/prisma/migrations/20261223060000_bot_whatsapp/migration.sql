-- 2026-12-23: bot de WhatsApp (contatos/consentimento, login ao contrário, mensagens vistas, pendências da equipe).

-- CreateTable
CREATE TABLE `wa_contacts` (
    `phone` VARCHAR(20) NOT NULL,
    `name` VARCHAR(120) NULL,
    `userId` VARCHAR(36) NULL,
    `optInMarketing` BOOLEAN NOT NULL DEFAULT false,
    `optInAt` DATETIME(3) NULL,
    `optOutAt` DATETIME(3) NULL,
    `lastInboundAt` DATETIME(3) NULL,
    `lastMarketingAt` DATETIME(3) NULL,
    `lastHelpAt` DATETIME(3) NULL,
    `welcomedAt` DATETIME(3) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    INDEX `wa_contacts_optInMarketing_lastMarketingAt_idx`(`optInMarketing`, `lastMarketingAt`),
    PRIMARY KEY (`phone`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `wa_logins` (
    `id` VARCHAR(191) NOT NULL,
    `codeHash` CHAR(64) NOT NULL,
    `pollKeyHash` CHAR(64) NOT NULL,
    `phone` VARCHAR(20) NULL,
    `ip` VARCHAR(45) NULL,
    `confirmedAt` DATETIME(3) NULL,
    `expiresAt` DATETIME(3) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    UNIQUE INDEX `wa_logins_codeHash_key`(`codeHash`),
    INDEX `wa_logins_ip_createdAt_idx`(`ip`, `createdAt`),
    INDEX `wa_logins_expiresAt_idx`(`expiresAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `wa_seen_messages` (
    `id` VARCHAR(128) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `team_tasks` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `text` VARCHAR(500) NOT NULL,
    `createdBy` VARCHAR(20) NOT NULL,
    `doneAt` DATETIME(3) NULL,
    `doneBy` VARCHAR(20) NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `team_tasks_doneAt_idx`(`doneAt`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

