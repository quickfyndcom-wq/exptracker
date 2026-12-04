import { PrismaClient } from "@prisma/client";
const p = new PrismaClient();
await p.plan.updateMany({
  where: { code: "trial" },
  data: {
    trialDays: 3,
    isTrial: true,
    description: "3-day free trial — then AED 29/month",
  },
});
await p.plan.updateMany({
  where: { code: "starter" },
  data: {
    priceMonthly: 29,
    priceYearly: 290,
    currency: "AED",
    description: "AED 29/month after trial",
  },
});
console.log(
  await p.plan.findMany({
    select: { code: true, trialDays: true, priceMonthly: true, currency: true },
  }),
);
await p.$disconnect();
