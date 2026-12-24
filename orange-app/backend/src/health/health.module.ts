import { Controller, Get, Module } from '@nestjs/common';
import { fail } from '../common/errors.js';
import { PrismaService } from '../database/prisma.service.js';

/** Usado pelo deploy da VPS: 200 só se a API e o banco respondem. Sem login. */
@Controller('health')
export class HealthController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async health() {
    try {
      await this.prisma.$queryRaw`SELECT 1`;
    } catch {
      fail(503, 'unavailable', 'Banco de dados fora do ar.');
    }
    return { status: 'ok' };
  }
}

@Module({ controllers: [HealthController] })
export class HealthModule {}
