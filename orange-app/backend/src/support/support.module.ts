import { Body, Controller, Get, Module, Param, Post, Query, UseGuards } from '@nestjs/common';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { IsIn, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
import type { TicketStatus, User } from '../generated/prisma/client.js';
import { Auth, CurrentUser } from '../common/auth.js';
import { messagesView, SupportService, ticketView } from './support.service.js';

const CATEGORIES = ['pedido', 'pagamento', 'conta', 'produto', 'outro'];
const STATUSES = ['open', 'in_progress', 'resolved', 'closed'];

class CreateTicketDto {
  @IsString() @MinLength(3) @MaxLength(160) subject!: string;
  @IsOptional() @IsIn(CATEGORIES) category?: string;
  @IsString() @MinLength(2) @MaxLength(4000) message!: string;
}
class MessageDto {
  @IsString() @MinLength(1) @MaxLength(4000) content!: string;
}
class ReplyDto extends MessageDto {
  @IsOptional() @IsIn(STATUSES) status?: string;
}

@Controller('support/tickets')
@Auth()
export class SupportController {
  constructor(private readonly support: SupportService) {}

  @Get()
  async list(@CurrentUser() user: User) {
    return { tickets: (await this.support.list({ userId: user.id })).map((t) => ticketView(t)) };
  }

  @Post()
  @UseGuards(ThrottlerGuard)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  async create(@CurrentUser() user: User, @Body() body: CreateTicketDto) {
    return { ticket: ticketView(await this.support.create(user, body.subject, body.category ?? 'outro', body.message)) };
  }

  @Get(':id')
  async get(@CurrentUser() user: User, @Param('id') id: string) {
    const t = await this.support.find(id, user.id);
    return { ticket: ticketView(t), messages: messagesView(t) };
  }

  @Post(':id/messages')
  @UseGuards(ThrottlerGuard)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  async message(@CurrentUser() user: User, @Param('id') id: string, @Body() body: MessageDto) {
    return { message: await this.support.addMessage(id, user, body.content) };
  }
}

@Controller('admin/support/tickets')
@Auth('STAFF')
export class AdminSupportController {
  constructor(private readonly support: SupportService) {}

  @Get()
  async list(@Query('status') status?: string) {
    const where = status && STATUSES.includes(status) ? { status: status.toUpperCase() as TicketStatus } : {};
    return { tickets: (await this.support.list(where)).map((t) => ticketView(t, true)) };
  }

  @Get(':id')
  async get(@Param('id') id: string) {
    const t = await this.support.find(id);
    return { ticket: ticketView(t, true), messages: messagesView(t) };
  }

  @Post(':id/reply')
  async reply(@CurrentUser() user: User, @Param('id') id: string, @Body() body: ReplyDto) {
    return { message: await this.support.addMessage(id, user, body.content, body.status?.toUpperCase() as TicketStatus | undefined) };
  }
}

@Module({ controllers: [SupportController, AdminSupportController], providers: [SupportService], exports: [SupportService] })
export class SupportModule {}
