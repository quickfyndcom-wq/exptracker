import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";
import { prisma } from "@/lib/prisma";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const categories = await prisma.category.findMany({
      where: { organizationId: session.organizationId },
      orderBy: [{ kind: "asc" }, { name: "asc" }],
    });
    return jsonOk(categories);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list categories", 500);
  }
}
