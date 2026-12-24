import { IsBoolean, IsIn, IsInt, IsOptional, IsString, IsUUID, Length, Max, Min } from 'class-validator';

export const PAYMENT_METHODS = ['pix_auto', 'card', 'apple_pay'] as const;
export type PaymentMethodInput = (typeof PAYMENT_METHODS)[number];

export class CreateSubscriptionDto {
  @IsUUID() planId!: string;
  @IsIn(PAYMENT_METHODS) paymentMethod!: PaymentMethodInput;
  // Token do cartão gerado no aparelho (Card Form / SDK do MP). Sem ele, o cliente conclui no checkoutUrl.
  @IsOptional() @IsString() @Length(8, 128) cardToken?: string;
}

export class PauseDto {
  @IsInt() @Min(1) @Max(3) months!: number;
}

export class ChangePlanDto {
  @IsUUID() planId!: string;
}

export class CheckoutDto {
  @IsUUID() planId!: string;
}

export class AdminPauseDto {
  @IsBoolean() subscriptionPaused!: boolean;
}
