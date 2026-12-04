import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";
import { getImageKitAuthParams, imageKitConfigured } from "@/lib/imagekit";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    if (!imageKitConfigured()) {
      return jsonError("ImageKit is not configured", 503);
    }
    const folder = `fintrack/receipts/${session.organizationId}`;
    return jsonOk(getImageKitAuthParams(folder));
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof Error && e.message === "IMAGEKIT_NOT_CONFIGURED") {
      return jsonError("ImageKit is not configured", 503);
    }
    return jsonError("Failed to create ImageKit auth", 500);
  }
}
