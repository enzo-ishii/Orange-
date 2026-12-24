import { Body, Controller, Get, Headers, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query, Req } from '@nestjs/common';
import type { Request } from 'express';
import { Auth, CurrentUser } from '../common/auth.js';
import { AdminPauseDto, ChangePlanDto, CheckoutDto, CreateSubscriptionDto, PauseDto } from './payments.dto.js';
import { PaymentsService } from './payments.service.js';

type Me = { id: string; email?: string | null };

@Controller('subscription')
@Auth()
export class SubscriptionController {
  constructor(private readonly payments: PaymentsService) {}

  @Get() get(@CurrentUser() me: Me) { return this.payments.get(me); }

  @Post() create(@CurrentUser() me: Me, @Body() b: CreateSubscriptionDto) {
    return this.payments.create(me, b.planId, b.paymentMethod, b.cardToken);
  }

  @Post('pause') @HttpCode(200) pause(@CurrentUser() me: Me, @Body() b: PauseDto) { return this.payments.pause(me, b.months); }
  @Post('skip') @HttpCode(200) skip(@CurrentUser() me: Me) { return this.payments.skip(me); }
  @Post('resume') @HttpCode(200) resume(@CurrentUser() me: Me) { return this.payments.resume(me); }
  @Post('cancel') @HttpCode(200) cancel(@CurrentUser() me: Me) { return this.payments.cancel(me); }
  @Post('change') @HttpCode(200) change(@CurrentUser() me: Me, @Body() b: ChangePlanDto) { return this.payments.change(me, b.planId); }
}

@Controller('payments')
export class PaymentsController {
  constructor(private readonly payments: PaymentsService) {}

  @Post('checkout') @Auth()
  checkout(@CurrentUser() me: Me, @Body() b: CheckoutDto) { return this.payments.checkout(me, b.planId); }

  @Get(':id') @Auth()
  status(@CurrentUser() me: Me, @Param('id', ParseUUIDPipe) id: string) { return this.payments.paymentStatus(me, id); }

  // Webhook do Mercado Pago (sem login; protegido pela assinatura x-signature).
  @Post('webhooks/mercadopago') @HttpCode(200)
  async webhook(
    @Req() req: Request,
    @Query() q: Record<string, string>,
    @Headers('x-signature') signature?: string,
    @Headers('x-request-id') requestId?: string,
  ) {
    const body = (req.body ?? {}) as { type?: string; data?: { id?: string | number } };
    const dataId = q['data.id'] ?? (body.data?.id != null ? String(body.data.id) : undefined);
    await this.payments.handleWebhook({ type: q.type ?? body.type, dataId, signature, requestId });
    return { ok: true };
  }
}

@Controller('admin/customers')
@Auth('MANAGER')
export class AdminSubscriptionController {
  constructor(private readonly payments: PaymentsService) {}

  @Patch(':id')
  setPaused(@Param('id', ParseUUIDPipe) id: string, @Body() b: AdminPauseDto) { return this.payments.adminSetPaused(id, b.subscriptionPaused); }
}
