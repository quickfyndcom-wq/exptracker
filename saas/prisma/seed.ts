import { PrismaClient } from "@prisma/client";
import bcrypt from "bcryptjs";
import { PLAN_DEFS } from "../src/lib/plans";

const prisma = new PrismaClient();

async function main() {
  const adminEmail =
    process.env.SEED_ADMIN_EMAIL?.trim() || "admin@fintrack.app";
  const adminPassword =
    process.env.SEED_ADMIN_PASSWORD?.trim() || "admin123";
  const passwordHash = await bcrypt.hash(adminPassword, 10);

  await prisma.adminUser.upsert({
    where: { email: adminEmail },
    update: { passwordHash, name: "Super Admin", role: "SUPER_ADMIN" },
    create: {
      email: adminEmail,
      name: "Super Admin",
      passwordHash,
      role: "SUPER_ADMIN",
    },
  });

  for (const plan of PLAN_DEFS) {
    await prisma.plan.upsert({
      where: { code: plan.code },
      update: {
        name: plan.name,
        description: plan.description,
        priceMonthly: plan.priceMonthly,
        priceYearly: plan.priceYearly,
        priceTwoYear: plan.priceTwoYear,
        currency: plan.currency,
        maxUsers: plan.maxUsers,
        maxDevices: plan.maxDevices,
        trialDays: plan.trialDays,
        isTrial: plan.isTrial,
        featuresJson: plan.featuresJson,
        isActive: true,
      },
      create: {
        code: plan.code,
        name: plan.name,
        description: plan.description,
        priceMonthly: plan.priceMonthly,
        priceYearly: plan.priceYearly,
        priceTwoYear: plan.priceTwoYear,
        currency: plan.currency,
        maxUsers: plan.maxUsers,
        maxDevices: plan.maxDevices,
        trialDays: plan.trialDays,
        isTrial: plan.isTrial,
        featuresJson: plan.featuresJson,
        isActive: true,
      },
    });
  }

  const demo = await prisma.organization.findUnique({
    where: { slug: "demo-client" },
  });
  if (demo) {
    await prisma.organization.delete({ where: { id: demo.id } });
    console.log("Removed demo-client organization and sample data");
  }

  console.log(`Seeded admin: ${adminEmail}`);
  console.log(
    "Plans: free (limited) · trial (7 days full) · starter · pro · business",
  );
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
