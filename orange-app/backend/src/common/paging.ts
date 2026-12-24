export const PAGE_SIZE = 20;

/** `?page=` → skip/take do Prisma (página começa em 1). */
export function paging(page?: string) {
  const p = Math.max(1, Number.parseInt(page ?? '1', 10) || 1);
  return { page: p, pageSize: PAGE_SIZE, skip: (p - 1) * PAGE_SIZE, take: PAGE_SIZE };
}
