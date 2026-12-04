import type { Prisma, PrismaClient } from "@prisma/client";

type Db = PrismaClient | Prisma.TransactionClient;

const DEFAULT_CATEGORIES = [
  { name: "Food", kind: "expense", colorHex: "#F07167" },
  { name: "Transport", kind: "expense", colorHex: "#4C8BF5" },
  { name: "Rent", kind: "expense", colorHex: "#9B7EDE" },
  { name: "Shopping", kind: "expense", colorHex: "#F4B860" },
  { name: "Bills", kind: "expense", colorHex: "#64748B" },
  { name: "Salary", kind: "income", colorHex: "#0F9F86" },
  { name: "Freelance", kind: "income", colorHex: "#1DB489" },
  { name: "Other income", kind: "income", colorHex: "#0EA5E9" },
] as const;

/** Seed starter categories for a new org (no fake balances/transactions). */
export async function ensureDefaultCategories(
  db: Db,
  organizationId: string,
) {
  for (const cat of DEFAULT_CATEGORIES) {
    const exists = await db.category.findFirst({
      where: {
        organizationId,
        name: cat.name,
        kind: cat.kind,
      },
    });
    if (!exists) {
      await db.category.create({
        data: {
          organizationId,
          name: cat.name,
          kind: cat.kind,
          colorHex: cat.colorHex,
          isSystem: true,
        },
      });
    }
  }
}
