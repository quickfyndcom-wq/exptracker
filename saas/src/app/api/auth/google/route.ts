import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import {
  loginOrRegisterWithGoogle,
  verifyGoogleIdToken,
} from "@/lib/google-auth";

const schema = z.object({
  idToken: z.string().min(20),
});

export async function POST(req: Request) {
  try {
    const body = schema.parse(await req.json());
    const identity = await verifyGoogleIdToken(body.idToken);
    const result = await loginOrRegisterWithGoogle(identity);
    return jsonOk(
      {
        kind: "client",
        token: result.token,
        created: result.created,
        licenseKey: result.licenseKey,
        trialEndsAt: result.trialEndsAt,
        ...result.user,
        redirectTo: "/app",
      },
      { status: result.created ? 201 : 200 },
    );
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error) {
      if (e.message === "ORG_SUSPENDED") {
        return jsonError("Organization access is suspended", 403);
      }
      if (e.message === "EMAIL_NOT_VERIFIED") {
        return jsonError("Verify your Google email, then try again", 403);
      }
      if (e.message === "EMAIL_REQUIRED") {
        return jsonError("Google account has no email", 400);
      }
      console.error("auth/google", e);
      return jsonError("Google sign-in failed. Check token / Firebase setup.", 401);
    }
    return jsonError("Google sign-in failed", 500);
  }
}
