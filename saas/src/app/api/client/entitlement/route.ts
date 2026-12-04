import { requireClient } from "@/lib/auth";
import { jsonOk } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { getOrgEntitlement } from "@/lib/entitlement";

/** Trial / subscription status for countdown + paywall (allowed after trial ends). */
export async function GET(req: Request) {
  try {
    const session = await requireClient(req, { allowExpiredTrial: true });
    const entitlement = await getOrgEntitlement(session.organizationId);
    return jsonOk(entitlement);
  } catch (e) {
    return clientCatch(e, "Failed to load entitlement");
  }
}
