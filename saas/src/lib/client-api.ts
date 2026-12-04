import { jsonError } from "@/lib/api";

export function clientCatch(e: unknown, fallback: string) {
  if (e instanceof Error && e.message === "UNAUTHORIZED") {
    return jsonError("Unauthorized", 401);
  }
  if (e instanceof Error && e.message === "ORG_SUSPENDED") {
    return jsonError("Organization access is suspended", 403);
  }
  if (e instanceof Error && e.message === "TRIAL_EXPIRED") {
    return jsonError(
      "Your free trial has ended. Pay on Billing to continue.",
      402,
    );
  }
  if (e && typeof e === "object" && "issues" in e) {
    const issue = (e as { issues?: { message?: string }[] }).issues?.[0];
    return jsonError(issue?.message ?? "Invalid", 400);
  }
  return jsonError(fallback, 500);
}
