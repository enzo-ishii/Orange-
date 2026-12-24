import { Body, Controller, Delete, Get, HttpCode, Module, Param, Patch, Post } from '@nestjs/common';
import { IsBoolean, IsEnum, IsInt, IsOptional, IsString, Max, MaxLength, Min, MinLength } from 'class-validator';
import { PlanInterval, type Plan } from '../generated/prisma/client.js';
import { Auth } from '../common/auth.js';
import { PrismaService } from '../database/prisma.service.js';

/** Campos opcionais comuns a criar e editar. */
class PlanFieldsDto {
  @IsOptional() @IsString() @MaxLength(160) subtitle?: string;
  /** null = "Em breve" */
  @IsOptional() @IsInt() @Min(0) @Max(100_000_000) priceInCents?: number | null;
  @IsOptional() @IsInt() @Min(0) @Max(100) bottles?: number;
  @IsOptional() @IsInt() @Min(0) @Max(100) cashbackPercent?: number;
  @IsOptional() @IsBoolean() highlight?: boolean;
  @IsOptional() @IsInt() sortOrder?: number;
  @IsOptional() @IsBoolean() active?: boolean;
}
class CreatePlanDto extends PlanFieldsDto {
  @IsString() @MinLength(2) @MaxLength(120) name!: string;
  @IsEnum(PlanInterval) interval!: PlanInterval;
}
class UpdatePlanDto extends PlanFieldsDto {
  @IsOptional() @IsString() @MinLength(2) @MaxLength(120) name?: string;
  @IsOptional() @IsEnum(PlanInterval) interval?: PlanInterval;
}

/** Formato do contrato (o app não tem preço fixo: tudo sai daqui). */
export function planView(p: Plan) {
  return {
    id: p.id, name: p.name, subtitle: p.subtitle, bottles: p.bottles, frequency: p.interval.toLowerCase(),
    priceCents: p.priceInCents, cashbackPercent: p.cashbackPercent, highlight: p.highlight, available: p.active,
  };
}

@Controller('plans')
export class PlansController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async list() {
    const plans = await this.prisma.plan.findMany({ where: { active: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }] });
    return { plans: plans.map(planView) };
  }
}

@Controller('admin/plans')
@Auth('MANAGER')
export class AdminPlansController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async list() {
    const plans = await this.prisma.plan.findMany({ orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }] });
    return { plans: plans.map(planView) };
  }

  @Post()
  async create(@Body() body: CreatePlanDto) {
    return { plan: planView(await this.prisma.plan.create({ data: { ...body, name: body.name.trim() } })) };
  }

  @Patch(':id')
  async update(@Param('id') id: string, @Body() body: UpdatePlanDto) {
    return { plan: planView(await this.prisma.plan.update({ where: { id }, data: body })) };
  }

  /** Plano com assinatura não se apaga: desative (`active: false`). */
  @Delete(':id')
  @HttpCode(204)
  async remove(@Param('id') id: string) {
    await this.prisma.plan.delete({ where: { id } });
  }
}

@Module({ controllers: [PlansController, AdminPlansController] })
export class PlansModule {}
