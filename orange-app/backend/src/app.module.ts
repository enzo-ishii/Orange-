import { Module } from '@nestjs/common';
import { ThrottlerModule } from '@nestjs/throttler';
import { AccountModule } from './account/account.module.js';
import { AdminModule } from './admin/admin.module.js';
import { AuthModule } from './auth/auth.module.js';
import { HealthModule } from './health/health.module.js';
import { CommonModule } from './common/auth.js';
import { ContentModule } from './content/content.module.js';
import { PrismaModule } from './database/prisma.module.js';
import { PaymentsModule } from './payments/payments.module.js';
import { PlansModule } from './plans/plans.module.js';
import { SupportModule } from './support/support.module.js';
import { WalletModule } from './wallet/wallet.module.js';
import { BotModule } from './bot/bot.module.js';

/** Um módulo por área do contrato (docs/API-CONTRATO.md). */
@Module({
  imports: [
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 30 }]),
    PrismaModule,
    CommonModule,
    HealthModule,
    AuthModule,
    AccountModule,
    WalletModule,
    PlansModule,
    PaymentsModule,
    ContentModule,
    SupportModule,
    AdminModule,
    BotModule,
  ],
})
export class AppModule {}
