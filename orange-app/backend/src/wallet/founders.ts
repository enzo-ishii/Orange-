import type { Prisma } from '../generated/prisma/client.js';
import { FOUNDERS_LIMIT } from './wallet.module.js';

/**
 * Dá o próximo número da Founders Edition (1..1000) no primeiro pagamento aprovado.
 * Chamar dentro de uma transação. Devolve o número, ou null se acabaram as vagas.
 */
export async function claimFounders(tx: Prisma.TransactionClient, userId: string) {
  const user = await tx.user.findUniqueOrThrow({ where: { id: userId } });
  if (user.foundersNumber) return user.foundersNumber;
  const last = await tx.user.aggregate({ _max: { foundersNumber: true } });
  const next = (last._max.foundersNumber ?? 0) + 1;
  if (next > FOUNDERS_LIMIT) return null;
  await tx.user.update({ where: { id: userId }, data: { foundersNumber: next } }); // único: corrida vira P2002
  return next;
}
