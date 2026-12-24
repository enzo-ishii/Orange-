import type { User } from '../generated/prisma/client.js';

/** Papel do banco → hierarquia. Quem tem rank maior pode tudo o que o menor pode. */
export const ROLE_RANK = { CUSTOMER: 0, STAFF: 1, MANAGER: 2, OWNER: 3 } as const;
export type DbRole = keyof typeof ROLE_RANK;

/** O objeto `user` do contrato (igual em toda resposta). */
export function userView(u: User) {
  return {
    id: u.id,
    name: u.name,
    phone: u.phone,
    email: u.email,
    role: u.role.toLowerCase(),
    avatar: u.avatar,
    birthDate: u.birthDate ? u.birthDate.toISOString().slice(0, 10) : null, // "AAAA-MM-DD"
    foundersNumber: u.foundersNumber,
    createdAt: u.createdAt,
  };
}
