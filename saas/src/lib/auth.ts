import { SignJWT, jwtVerify } from "jose";
import { cookies } from "next/headers";
import bcrypt from "bcryptjs";
import { prisma } from "./prisma";

const ADMIN_COOKIE = "fintrack_admin_session";
const CLIENT_COOKIE = "fintrack_client_session";

function secretKey() {
  const secret = process.env.AUTH_SECRET;
  if (!secret || secret.length < 16) {
    throw new Error("AUTH_SECRET must be set (16+ chars)");
  }
  return new TextEncoder().encode(secret);
}

export type AdminSession = {
  kind: "admin";
  sub: string;
  email: string;
  name: string;
  role: "SUPER_ADMIN";
};

export type ClientSession = {
  kind: "client";
  sub: string;
  email: string;
  name: string;
  role: string;
  organizationId: string;
  organizationName: string;
};

export type SessionPayload = AdminSession | ClientSession;

export async function hashPassword(password: string) {
  return bcrypt.hash(password, 10);
}

export async function verifyPassword(password: string, hash: string) {
  return bcrypt.compare(password, hash);
}

export async function createSessionToken(payload: SessionPayload) {
  return new SignJWT(payload as unknown as Record<string, unknown>)
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime("7d")
    .sign(secretKey());
}

export async function verifySessionToken(
  token: string,
): Promise<SessionPayload | null> {
  try {
    const { payload } = await jwtVerify(token, secretKey());
    return payload as unknown as SessionPayload;
  } catch {
    return null;
  }
}

async function readCookieSession(
  cookieName: string,
): Promise<SessionPayload | null> {
  const jar = await cookies();
  const token = jar.get(cookieName)?.value;
  if (!token) return null;
  return verifySessionToken(token);
}

export async function readAdminSession(): Promise<AdminSession | null> {
  const session = await readCookieSession(ADMIN_COOKIE);
  if (!session || session.kind !== "admin") return null;
  return session;
}

export async function readClientSession(): Promise<ClientSession | null> {
  const session = await readCookieSession(CLIENT_COOKIE);
  if (!session || session.kind !== "client") return null;
  return session;
}

/** Cookie or Authorization: Bearer <jwt> for mobile clients. */
export async function readClientSessionFromRequest(
  req?: Request,
): Promise<ClientSession | null> {
  if (req) {
    const header = req.headers.get("authorization") ?? "";
    const match = header.match(/^Bearer\s+(.+)$/i);
    if (match?.[1]) {
      const session = await verifySessionToken(match[1].trim());
      if (session?.kind === "client") return session;
    }
  }
  return readClientSession();
}

/** @deprecated use readAdminSession / readClientSession */
export async function readSession(): Promise<AdminSession | null> {
  return readAdminSession();
}

export async function setAdminSessionCookie(token: string) {
  const jar = await cookies();
  jar.set(ADMIN_COOKIE, token, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: 60 * 60 * 24 * 7,
  });
}

export async function setClientSessionCookie(token: string) {
  const jar = await cookies();
  jar.set(CLIENT_COOKIE, token, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: 60 * 60 * 24 * 7,
  });
}

export async function clearAdminSessionCookie() {
  const jar = await cookies();
  jar.delete(ADMIN_COOKIE);
}

export async function clearClientSessionCookie() {
  const jar = await cookies();
  jar.delete(CLIENT_COOKIE);
}

export async function clearSessionCookie() {
  await clearAdminSessionCookie();
}

export async function requireAdmin() {
  const session = await readAdminSession();
  if (!session || session.role !== "SUPER_ADMIN") {
    throw new Error("UNAUTHORIZED");
  }
  return session;
}

export async function requireClient(
  req?: Request,
  opts?: {
    /** Billing / account / entitlement routes stay open after trial ends. */
    allowExpiredTrial?: boolean;
  },
) {
  const session = await readClientSessionFromRequest(req);
  if (!session) throw new Error("UNAUTHORIZED");

  const org = await prisma.organization.findUnique({
    where: { id: session.organizationId },
  });
  if (!org || org.status === "SUSPENDED" || org.status === "CANCELLED") {
    throw new Error("ORG_SUSPENDED");
  }

  if (!opts?.allowExpiredTrial) {
    const { getOrgEntitlement } = await import("@/lib/entitlement");
    const entitlement = await getOrgEntitlement(session.organizationId);
    if (!entitlement.accessAllowed && entitlement.mustPay) {
      throw new Error("TRIAL_EXPIRED");
    }
    if (!entitlement.accessAllowed) {
      throw new Error("ORG_SUSPENDED");
    }
  }

  return session;
}

export async function loginAdmin(email: string, password: string) {
  const user = await prisma.adminUser.findUnique({ where: { email } });
  if (!user) return null;
  const ok = await verifyPassword(password, user.passwordHash);
  if (!ok) return null;
  const token = await createSessionToken({
    kind: "admin",
    sub: user.id,
    email: user.email,
    name: user.name,
    role: "SUPER_ADMIN",
  });
  await setAdminSessionCookie(token);
  return user;
}

export async function loginClient(emailOrUsername: string, password: string) {
  const raw = emailOrUsername.trim().toLowerCase();
  if (!raw) return null;

  let user = await prisma.appUser.findFirst({
    where: { email: raw, isActive: true },
    include: { organization: true },
  });

  // Username login: match local-part of email, or display name.
  if (!user && !raw.includes("@")) {
    user = await prisma.appUser.findFirst({
      where: {
        isActive: true,
        OR: [
          { email: { startsWith: `${raw}@` } },
          { name: { equals: emailOrUsername.trim(), mode: "insensitive" } },
        ],
      },
      include: { organization: true },
    });
  }

  if (!user || !user.passwordHash) return null;
  const ok = await verifyPassword(password, user.passwordHash);
  if (!ok) return null;
  if (
    user.organization.status === "SUSPENDED" ||
    user.organization.status === "CANCELLED"
  ) {
    throw new Error("ORG_SUSPENDED");
  }

  await prisma.appUser.update({
    where: { id: user.id },
    data: { lastLoginAt: new Date() },
  });

  const token = await createSessionToken({
    kind: "client",
    sub: user.id,
    email: user.email,
    name: user.name,
    role: user.role,
    organizationId: user.organizationId,
    organizationName: user.organization.name,
  });
  await setClientSessionCookie(token);
  return { user, token };
}

export function generateTempPassword() {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
  let out = "";
  for (let i = 0; i < 10; i++) {
    out += alphabet[Math.floor(Math.random() * alphabet.length)];
  }
  return out;
}

export { ADMIN_COOKIE, CLIENT_COOKIE, ADMIN_COOKIE as COOKIE };
