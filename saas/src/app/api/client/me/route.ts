import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import { getOrgEntitlement } from "@/lib/entitlement";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req, { allowExpiredTrial: true });
    const user = await prisma.appUser.findUnique({
      where: { id: session.sub },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        mustResetPassword: true,
        organizationId: true,
        organization: { select: { name: true } },
      },
    });
    if (!user) return jsonError("Not found", 404);
    const entitlement = await getOrgEntitlement(session.organizationId);
    return jsonOk({
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
      mustResetPassword: user.mustResetPassword,
      organizationId: user.organizationId,
      organizationName: user.organization.name,
      entitlement,
    });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to load profile", 500);
  }
}
