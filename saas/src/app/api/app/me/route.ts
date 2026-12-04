import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    return jsonOk({
      id: session.sub,
      email: session.email,
      name: session.name,
      role: session.role,
      organizationId: session.organizationId,
      organizationName: session.organizationName,
      kind: "client",
    });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof Error && e.message === "ORG_SUSPENDED") {
      return jsonError("Organization access is suspended", 403);
    }
    return jsonError("Failed", 500);
  }
}
