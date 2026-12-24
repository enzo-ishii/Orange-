import { Body, Controller, Delete, Get, HttpCode, Module, Patch, Post, Put } from '@nestjs/common';
import { IsBoolean, IsISO8601, IsOptional, IsString, Matches, MaxLength, MinLength } from 'class-validator';
import { fail } from '../common/errors.js';
import type { User } from '../generated/prisma/client.js';
import { Auth, CurrentUser, SessionService } from '../common/auth.js';
import { userView } from '../common/user-view.js';
import { PrismaService } from '../database/prisma.service.js';

class UpdateMeDto {
  @IsOptional() @IsString() @MinLength(1) @MaxLength(120)
  name?: string;

  @IsOptional() @Matches(/^(gomo|laranja|https:\/\/\S{1,240})$/, { message: 'Use gomo, laranja ou uma URL https.' })
  avatar?: string;

  @IsOptional() @IsISO8601({ strict: true }) @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'Use AAAA-MM-DD.' })
  birthDate?: string;
}

/** Idade mínima do cadastro, igual à do app (AppConfig.minimumAge). */
export const MINIMUM_AGE = 16;

function ageOn(birth: Date, today = new Date()) {
  let age = today.getUTCFullYear() - birth.getUTCFullYear();
  const m = today.getUTCMonth() - birth.getUTCMonth();
  if (m < 0 || (m === 0 && today.getUTCDate() < birth.getUTCDate())) age -= 1;
  return age;
}

class ConsentsDto {
  @IsString() @MaxLength(20)
  version!: string;

  @IsBoolean()
  terms!: boolean;

  @IsBoolean()
  marketing!: boolean;
}

/** Conta do usuário logado: perfil, consentimentos e direitos da LGPD (art. 18). */
@Controller('me')
@Auth()
export class AccountController {
  constructor(private readonly prisma: PrismaService, private readonly sessions: SessionService) {}

  @Get()
  me(@CurrentUser() user: User) {
    return { user: userView(user) };
  }

  @Patch()
  async update(@CurrentUser() user: User, @Body() body: UpdateMeDto) {
    const birthDate = body.birthDate ? new Date(`${body.birthDate}T00:00:00Z`) : undefined;
    if (birthDate) {
      const age = ageOn(birthDate);
      if (age < 0 || age > 120) fail(422, 'validation', 'Data de nascimento inválida.');
      if (age < MINIMUM_AGE) fail(422, 'underage', `A Orange é para maiores de ${MINIMUM_AGE} anos.`);
    }
    const updated = await this.prisma.user.update({
      where: { id: user.id },
      data: {
        ...(body.name ? { name: body.name.trim() } : {}),
        ...(body.avatar ? { avatar: body.avatar } : {}),
        ...(birthDate ? { birthDate } : {}),
      },
    });
    return { user: userView(updated) };
  }

  /** Guarda o histórico como prova do consentimento (LGPD art. 8º §2º). */
  @Put('consents')
  @HttpCode(204)
  async consents(@CurrentUser() user: User, @Body() body: ConsentsDto) {
    await this.prisma.consent.create({ data: { userId: user.id, termsVersion: body.version, marketing: body.marketing } });
  }

  @Post('export')
  @HttpCode(200)
  async export(@CurrentUser() user: User) {
    const data = await this.prisma.user.findUnique({
      where: { id: user.id },
      select: {
        id: true, name: true, phone: true, email: true, avatar: true, birthDate: true, foundersNumber: true, createdAt: true,
        phoneVerifiedAt: true, emailVerifiedAt: true,
        ledger: true, consents: true, subscriptions: true, payments: true, tickets: { include: { messages: true } },
      },
    });
    return { generatedAt: new Date(), data };
  }

  /** Exclusão pelo app (LGPD art. 18 VI e App Store 5.1.1(v)). Cascata apaga sessões, saldo e chamados. */
  @Delete()
  @HttpCode(204)
  async remove(@CurrentUser() user: User) {
    await this.sessions.revokeAll(user.id);
    await this.prisma.user.delete({ where: { id: user.id } });
  }
}

@Module({ controllers: [AccountController] })
export class AccountModule {}
