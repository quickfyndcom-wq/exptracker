import { PrismaClient } from "@prisma/client";
import bcrypt from "bcryptjs";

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

  await prisma.plan.upsert({
    where: { code: "trial" },
    update: {
      isTrial: true,
      trialDays: 3,
      priceMonthly: 0,
      priceYearly: 0,
      priceTwoYear: 0,
      description: "3-day free trial — then AED 29/month",
      isActive: true,
    },
    create: {
      code: "trial",
      name: "Trial",
      description: "3-day free trial — then AED 29/month",
      priceMonthly: 0,
      priceYearly: 0,
      priceTwoYear: 0,
      currency: "AED",
      maxUsers: 1,
      maxDevices: 2,
      trialDays: 3,
      isTrial: true,
      featuresJson: JSON.stringify([
        "expense",
        "income",
        "wallets",
        "reports",
        "trial",
      ]),
    },
  });

  await prisma.plan.upsert({
    where: { code: "starter" },
    update: {
      priceMonthly: 29,
      priceYearly: 313.2,
      priceTwoYear: 522,
      currency: "AED",
      description:
        "AED 29/mo · yearly AED 313.20 (10% off) · 2 years AED 522 (25% off)",
      isActive: true,
      isTrial: false,
    },
    create: {
      code: "starter",
      name: "Starter",
      description:
        "AED 29/mo · yearly AED 313.20 (10% off) · 2 years AED 522 (25% off)",
      priceMonthly: 29,
      priceYearly: 313.2,
      priceTwoYear: 522,
      currency: "AED",
      maxUsers: 1,
      maxDevices: 2,
      trialDays: 0,
      isTrial: false,
      featuresJson: JSON.stringify(["expense", "income", "wallets", "reports"]),
    },
  });

  await prisma.plan.upsert({
    where: { code: "business" },
    update: {
      priceMonthly: 99,
      priceYearly: 990,
      priceTwoYear: 1485,
      currency: "AED",
      isActive: true,
      isTrial: false,
    },
    create: {
      code: "business",
      name: "Business",
      description: "Multi-user team access for client firms",
      priceMonthly: 99,
      priceYearly: 990,
      priceTwoYear: 1485,
      currency: "AED",
      maxUsers: 25,
      maxDevices: 50,
      trialDays: 0,
      isTrial: false,
      featuresJson: JSON.stringify([
        "expense",
        "income",
        "wallets",
        "reports",
        "multi-user",
        "priority-support",
      ]),
    },
  });

  // Remove old demo sample org and all related data (cascade)
  const demo = await prisma.organization.findUnique({
    where: { slug: "demo-client" },
  });
  if (demo) {
    await prisma.organization.delete({ where: { id: demo.id } });
    console.log("Removed demo-client organization and sample data");
  }

  console.log(`Seeded admin only: ${adminEmail}`);
  console.log("Plans ready: trial · starter · business");
  console.log("No demo clients or fake transactions — use trial signup or create clients in admin.");
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
