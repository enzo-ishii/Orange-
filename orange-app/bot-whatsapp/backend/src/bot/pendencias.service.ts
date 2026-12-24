import { Injectable } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { IaPendencias } from './ia.js';
import { textos } from './textos.js';

/** Pendências da equipe, anotadas pelo WhatsApp. Ficam no banco (Notion só se o Enzo pedir). */
@Injectable()
export class PendenciasService {
  private readonly ia = new IaPendencias();

  constructor(private readonly prisma: PrismaService) {}

  async anotar(texto: string, por: string) {
    const t = await this.prisma.teamTask.create({ data: { text: texto.slice(0, 500), createdBy: por } });
    return textos.anotado(t.id, t.text);
  }

  async anotarComIa(mensagem: string, por: string) {
    if (!this.ia.ligada) return textos.nadaParaAnotar;
    const itens = await this.ia.extrair(mensagem);
    if (!itens.length) return textos.nadaParaAnotar;
    const criados = [];
    for (const text of itens) criados.push(await this.prisma.teamTask.create({ data: { text, createdBy: por } }));
    return textos.anotadosIa(criados.map((c) => ({ n: c.id, t: c.text })));
  }

  abertas() {
    return this.prisma.teamTask.findMany({ where: { doneAt: null }, orderBy: { id: 'asc' }, take: 50 });
  }

  async listar() {
    return textos.lista(await this.abertas());
  }

  async fechar(numero: number, por: string) {
    const r = await this.prisma.teamTask.updateMany({ where: { id: numero, doneAt: null }, data: { doneAt: new Date(), doneBy: por } });
    return r.count ? textos.fechado(numero) : textos.naoAchei(numero);
  }
}
