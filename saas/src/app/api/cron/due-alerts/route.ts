import { NextRequest } from "next/server";
import { jsonError, jsonOk } from "@/lib/api";
import { processDueAlerts } from "@/lib/due-alerts";

function authorized(req: NextRequest) {
  const secret = process.env.CRON_SECRET?.trim();
  if (!secret) {
    // Allow in local/dev without secret so `curl` works during setup
    if (process.env.NODE_ENV !== "production") return true;
    return false;
  }
  const header = req.headers.get("authorization") || "";
  const bearer = header.startsWith("Bearer ") ? header.slice(7) : "";
  const query = req.nextUrl.searchParams.get("secret") || "";
  return bearer === secret || query === secret;
}

/** Daily job: flip overdue statuses + email/app alerts for upcoming & overdue dues. */
export async function GET(req: NextRequest) {
  if (!authorized(req)) return jsonError("Unauthorized", 401);
  try {
    const result = await processDueAlerts();
    return jsonOk({ ok: true, ...result });
  } catch (e) {
    console.error("[cron/due-alerts]", e);
    return jsonError("Due alert job failed", 500);
  }
}

export async function POST(req: NextRequest) {
  return GET(req);
}
