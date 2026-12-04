import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

/**
 * Exact-case privacy aliases (Vercel next.config redirects are case-insensitive
 * and would loop /Privacy ↔ /privacy).
 */
const PRIVACY_ALIASES = new Set([
  "/Privacy",
  "/PRIVACY",
  "/privacy-policy",
  "/Privacy-Policy",
  "/PRIVACY-POLICY",
]);

export function middleware(req: NextRequest) {
  const { pathname } = req.nextUrl;

  if (PRIVACY_ALIASES.has(pathname)) {
    const url = req.nextUrl.clone();
    url.pathname = "/privacy";
    // Rewrite (not redirect): Vercel treats some redirects as case-insensitive
    // and browsers/store scrapers need a real 200 at /Privacy.
    return NextResponse.rewrite(url);
  }

  if (!pathname.startsWith("/api/")) {
    return NextResponse.next();
  }

  const origin = req.headers.get("origin") ?? "*";
  if (req.method === "OPTIONS") {
    return new NextResponse(null, {
      status: 204,
      headers: corsHeaders(origin),
    });
  }

  const res = NextResponse.next();
  const headers = corsHeaders(origin);
  headers.forEach((value, key) => res.headers.set(key, value));
  return res;
}

function corsHeaders(origin: string) {
  return new Headers({
    "Access-Control-Allow-Origin": origin || "*",
    "Access-Control-Allow-Methods": "GET,POST,PATCH,PUT,DELETE,OPTIONS",
    "Access-Control-Allow-Headers":
      "Content-Type, Authorization, X-Requested-With",
    "Access-Control-Allow-Credentials": "true",
  });
}

export const config = {
  matcher: [
    "/api/:path*",
    "/Privacy",
    "/PRIVACY",
    "/privacy-policy",
    "/Privacy-Policy",
    "/PRIVACY-POLICY",
  ],
};
