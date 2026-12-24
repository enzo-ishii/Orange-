import { Controller, Get, Module } from '@nestjs/common';
import { HOME } from './home.content.js';

/** Textos da tela inicial do app. Trocar aqui (ou, depois, no painel) sem publicar app novo. */
@Controller('content')
export class ContentController {
  @Get('home')
  home() {
    return HOME;
  }
}

@Module({ controllers: [ContentController] })
export class ContentModule {}
