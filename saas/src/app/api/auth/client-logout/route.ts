import { clearClientSessionCookie } from "@/lib/auth";
import { jsonOk } from "@/lib/api";

export async function POST() {
  await clearClientSessionCookie();
  return jsonOk({ ok: true });
}
