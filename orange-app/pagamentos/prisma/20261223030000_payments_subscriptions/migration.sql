-- Pagamentos e assinatura recorrente (Mercado Pago em teste; Pix Automático depois)
CREATE TABLE `subscriptions` (
  `id` VARCHAR(191) NOT NULL,
  `userId` VARCHAR(191) NOT NULL,
  `planId` VARCHAR(191) NOT NULL,
  `status` ENUM('PENDING','ACTIVE','PAUSED','CANCELLED') NOT NULL DEFAULT 'PENDING',
  `paymentMethod` ENUM('CARD','PIX_AUTO','APPLE_PAY','CHECKOUT') NOT NULL,
  `provider` VARCHAR(24) NOT NULL,
  `providerRef` VARCHAR(64) NULL,
  `amountCents` INTEGER NOT NULL,
  `nextChargeAt` DATETIME(3) NULL,
  `pausedUntil` DATETIME(3) NULL,
  `cancelledAt` DATETIME(3) NULL,
  `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `updatedAt` DATETIME(3) NOT NULL,
  UNIQUE INDEX `subscriptions_providerRef_key`(`providerRef`),
  INDEX `subscriptions_userId_status_idx`(`userId`, `status`),
  INDEX `subscriptions_status_pausedUntil_idx`(`status`, `pausedUntil`),
  PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `payments` (
  `id` VARCHAR(191) NOT NULL,
  `userId` VARCHAR(191) NOT NULL,
  `planId` VARCHAR(191) NULL,
  `subscriptionId` VARCHAR(191) NULL,
  `provider` VARCHAR(24) NOT NULL,
  `providerRef` VARCHAR(64) NULL,
  `method` ENUM('CARD','PIX_AUTO','APPLE_PAY','CHECKOUT') NOT NULL,
  `status` ENUM('PENDING','APPROVED','REJECTED','REFUNDED','CANCELLED') NOT NULL DEFAULT 'PENDING',
  `amountCents` INTEGER NOT NULL,
  `paidAt` DATETIME(3) NULL,
  `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `updatedAt` DATETIME(3) NOT NULL,
  UNIQUE INDEX `payments_providerRef_key`(`providerRef`),
  INDEX `payments_userId_idx`(`userId`),
  PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `payment_events` (
  `id` VARCHAR(191) NOT NULL,
  `provider` VARCHAR(24) NOT NULL,
  `eventKey` VARCHAR(191) NOT NULL,
  `topic` VARCHAR(64) NOT NULL,
  `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE INDEX `payment_events_provider_eventKey_key`(`provider`, `eventKey`),
  PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `subscriptions` ADD CONSTRAINT `subscriptions_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE `subscriptions` ADD CONSTRAINT `subscriptions_planId_fkey` FOREIGN KEY (`planId`) REFERENCES `plans`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE `payments` ADD CONSTRAINT `payments_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE `payments` ADD CONSTRAINT `payments_planId_fkey` FOREIGN KEY (`planId`) REFERENCES `plans`(`id`) ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE `payments` ADD CONSTRAINT `payments_subscriptionId_fkey` FOREIGN KEY (`subscriptionId`) REFERENCES `subscriptions`(`id`) ON DELETE SET NULL ON UPDATE CASCADE;
