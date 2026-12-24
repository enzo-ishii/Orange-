import { IsIn, IsOptional, Matches } from 'class-validator';

const E164 = /^\+[1-9]\d{7,14}$/;

export class PhoneStartDto {
  @Matches(E164, { message: 'Use o formato +5561987654321.' })
  phone!: string;

  @IsOptional()
  @IsIn(['whatsapp', 'sms'])
  channel?: 'whatsapp' | 'sms';
}

export class PhoneVerifyDto {
  @Matches(E164, { message: 'Use o formato +5561987654321.' })
  phone!: string;

  @Matches(/^\d{6}$/, { message: 'O código tem 6 números.' })
  code!: string;
}
