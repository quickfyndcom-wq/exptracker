import { jsonError, jsonOk } from "@/lib/api";
import { getImageKitAuthParams, imageKitConfigured } from "@/lib/imagekit";

/** Auth params for uploading invoice/receipt photos to ImageKit. */
export async function GET() {
  try {
    if (!imageKitConfigured()) {
      return jsonError("ImageKit is not configured", 503);
    }
    return jsonOk(getImageKitAuthParams("fintrack/receipts"));
  } catch (e) {
    if (e instanceof Error && e.message === "IMAGEKIT_NOT_CONFIGURED") {
      return jsonError("ImageKit is not configured", 503);
    }
    return jsonError("Failed to create ImageKit auth", 500);
  }
}
