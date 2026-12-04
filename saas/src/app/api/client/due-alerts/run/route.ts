import { requireClient } from "@/lib/auth";
import { jsonOk } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { processDueAlerts } from "@/lib/due-alerts";

/** Manually refresh overdue + send any pending app/email alerts for this org. */
export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const result = await processDueAlerts({
      organizationId: session.organizationId,
    });
    return jsonOk({ ok: true, ...result });
  } catch (e) {
    return clientCatch(e, "Failed to run due alerts");
  }
}
