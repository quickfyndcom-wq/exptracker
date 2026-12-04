import { readSession } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";

export async function GET() {
  const session = await readSession();
  if (!session) return jsonError("Unauthorized", 401);
  return jsonOk(session);
}
