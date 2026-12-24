-- 2026-12-23: toque da máquina idempotente (reenvio não credita/debita de novo).
ALTER TABLE `wallet_ledger` ADD COLUMN `requestId` VARCHAR(110) NULL, ADD UNIQUE INDEX `wallet_ledger_requestId_key`(`requestId`);
