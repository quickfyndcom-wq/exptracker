import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { sendClientNotificationEmail } from "@/lib/email";

const schema = z.object({
  subject: z.string().min(2).max(180),
  title: z.string().min(2).max(120),
  message: z.string().min(1).max(4000),
});

/** Email a notification to the signed-in client's org emails. */
export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const result = await sendClientNotificationEmail({
      organizationId: session.organizationId,
      alsoTo: [session.email],
      subject: body.subject,
      title: body.title,
      message: body.message,
    });
    if ("skipped" in result && result.skipped) {
      return jsonError("Email is not configured", 503);
    }
    if ("ok" in result && result.ok === false) {
      return jsonError("Failed to send email", 502);
    }
    return jsonOk({ ok: true, id: "id" in result ? result.id : undefined });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to notify", 500);
  }
}
