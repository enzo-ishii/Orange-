import { Module } from '@nestjs/common';
import { AdminSubscriptionController, PaymentsController, SubscriptionController } from './payments.controller.js';
import { PaymentsService } from './payments.service.js';

@Module({
  controllers: [SubscriptionController, PaymentsController, AdminSubscriptionController],
  providers: [PaymentsService],
  exports: [PaymentsService],
})
export class PaymentsModule {}
