import { clearSessionCookie, readSession } from "@/lib/auth";
import { jsonOk } from "@/lib/api";
import { prisma } from "@/lib/prisma";

export async function POST() {
  const session = await readSession();
  if (session) {
    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "admin.logout",
      },
    });
  }
  await clearSessionCookie();
  return jsonOk({ ok: true });
}
