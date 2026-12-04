import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { listOpenDues, processDueAlerts } from "@/lib/due-alerts";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const url = new URL(req.url);
    const refresh = url.searchParams.get("refresh") === "1";

    if (refresh) {
      await processDueAlerts({ organizationId: session.organizationId });
    }

    const [notifications, dues] = await Promise.all([
      prisma.appNotification.findMany({
        where: { organizationId: session.organizationId },
        orderBy: { createdAt: "desc" },
        take: 40,
      }),
      listOpenDues(session.organizationId),
    ]);

    const unread = notifications.filter((n) => !n.readAt).length;
    return jsonOk({ notifications, unread, dues });
  } catch (e) {
    return clientCatch(e, "Failed to list notifications");
  }
}

const patchSchema = z.object({
  ids: z.array(z.string()).min(1).max(100),
  read: z.boolean().default(true),
});

export async function PATCH(req: Request) {
  try {
    const session = await requireClient(req);
    const body = patchSchema.parse(await req.json());
    await prisma.appNotification.updateMany({
      where: {
        organizationId: session.organizationId,
        id: { in: body.ids },
      },
      data: { readAt: body.read ? new Date() : null },
    });
    return jsonOk({ ok: true });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to update notifications");
  }
}
