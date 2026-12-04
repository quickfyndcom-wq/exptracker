import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const createSchema = z.object({
  code: z.string().min(2),
  name: z.string().min(2),
  description: z.string().optional(),
  priceMonthly: z.number().min(0),
  priceYearly: z.number().min(0),
  currency: z.string().default("AED"),
  maxUsers: z.number().int().min(1).default(1),
  maxDevices: z.number().int().min(1).default(2),
  trialDays: z.number().int().min(0).max(365).default(0),
  isTrial: z.boolean().default(false),
  features: z.array(z.string()).default([]),
});

export async function GET() {
  try {
    await requireAdmin();
    const plans = await prisma.plan.findMany({ orderBy: { priceMonthly: "asc" } });
    return jsonOk(plans);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list plans", 500);
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireAdmin();
    const body = createSchema.parse(await req.json());
    const plan = await prisma.plan.create({
      data: {
        code: body.code.toLowerCase(),
        name: body.name,
        description: body.description,
        priceMonthly: body.isTrial ? 0 : body.priceMonthly,
        priceYearly: body.isTrial ? 0 : body.priceYearly,
        currency: body.currency,
        maxUsers: body.maxUsers,
        maxDevices: body.maxDevices,
        trialDays: body.isTrial ? body.trialDays || 14 : body.trialDays,
        isTrial: body.isTrial,
        featuresJson: JSON.stringify(body.features),
      },
    });
    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "plan.create",
        entityType: "Plan",
        entityId: plan.id,
      },
    });
    return jsonOk(plan, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to create plan", 500);
  }
}
