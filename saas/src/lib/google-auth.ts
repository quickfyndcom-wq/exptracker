import { createRemoteJWKSet, jwtVerify } from "jose";
import { randomBytes } from "crypto";
import {
  createSessionToken,
  setClientSessionCookie,
} from "@/lib/auth";
import { ensureDefaultCategories } from "@/lib/org-defaults";
import { prisma } from "@/lib/prisma";
import { slugify } from "@/lib/api";
import { sendWelcomeTrialEmail } from "@/lib/email";

import { TRIAL_DAYS } from "@/lib/plans";

const firebaseJwks = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);

const googleJwks = createRemoteJWKSet(
  new URL("https://www.googleapis.com/oauth2/v3/certs"),
);

export type GoogleIdentity = {
  uid: string;
  email: string;
  name: string;
  emailVerified: boolean;
  provider: "firebase" | "google";
};

function googleClientIds() {
  const fromEnv = (process.env.GOOGLE_OAUTH_CLIENT_IDS || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  const web =
    process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID?.trim() ||
    process.env.GOOGLE_CLIENT_ID?.trim();
  if (web) fromEnv.push(web);
  // Known Android/web OAuth client from this Firebase project
  fromEnv.push(
    "647562526203-k4gt79h5vppttqrrvrmjk4pk1vuiaunm.apps.googleusercontent.com",
  );
  return [...new Set(fromEnv)];
}

/** Verify Firebase Auth ID token or Google Sign-In ID token. */
export async function verifyGoogleIdToken(
  idToken: string,
): Promise<GoogleIdentity> {
  const projectId = process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID?.trim();

  if (projectId) {
    try {
      const { payload } = await jwtVerify(idToken, firebaseJwks, {
        issuer: `https://securetoken.google.com/${projectId}`,
        audience: projectId,
      });
      const email = String(payload.email || "")
        .trim()
        .toLowerCase();
      if (!email) throw new Error("EMAIL_REQUIRED");
      return {
        uid: String(payload.sub),
        email,
        name: String(payload.name || email.split("@")[0]),
        emailVerified: Boolean(payload.email_verified),
        provider: "firebase",
      };
    } catch {
      // Fall through to Google OAuth token verification.
    }
  }

  const audiences = googleClientIds();
  const { payload } = await jwtVerify(idToken, googleJwks, {
    issuer: ["https://accounts.google.com", "accounts.google.com"],
    audience: audiences.length === 1 ? audiences[0] : audiences,
  });
  const email = String(payload.email || "")
    .trim()
    .toLowerCase();
  if (!email) throw new Error("EMAIL_REQUIRED");
  return {
    uid: String(payload.sub),
    email,
    name: String(payload.name || email.split("@")[0]),
    emailVerified: Boolean(payload.email_verified),
    provider: "google",
  };
}

function licenseKey() {
  const raw = randomBytes(8).toString("hex").toUpperCase();
  return `FT-${raw.slice(0, 4)}-${raw.slice(4, 8)}-${raw.slice(8, 12)}-${raw.slice(12)}`;
}

/**
 * Sign in existing client, or create a trial org for first-time Google users.
 */
export async function loginOrRegisterWithGoogle(identity: GoogleIdentity) {
  if (!identity.emailVerified) {
    throw new Error("EMAIL_NOT_VERIFIED");
  }

  let user = await prisma.appUser.findFirst({
    where: { email: identity.email, isActive: true },
    include: { organization: true },
  });

  let created = false;
  let newLicenseKey: string | null = null;
  let trialEndsAt: Date | null = null;

  if (!user) {
    created = true;
    const orgName = `${identity.name.split(" ")[0] || "My"} FinTrack`;
    let slug = slugify(orgName);
    const exists = await prisma.organization.findUnique({ where: { slug } });
    if (exists) slug = `${slug}-${randomBytes(2).toString("hex")}`;

    trialEndsAt = new Date(Date.now() + TRIAL_DAYS * 24 * 60 * 60 * 1000);
    const trialPlan = await prisma.plan.findFirst({
      where: { OR: [{ code: "trial" }, { isTrial: true }], isActive: true },
    });

    const result = await prisma.$transaction(async (db) => {
      const org = await db.organization.create({
        data: {
          name: orgName,
          slug,
          contactEmail: identity.email,
          country: "AE",
          status: "TRIAL",
        },
      });
      await ensureDefaultCategories(db, org.id);

      const appUser = await db.appUser.create({
        data: {
          organizationId: org.id,
          email: identity.email,
          name: identity.name,
          role: "CLIENT_ADMIN",
          passwordHash: null,
          isActive: true,
          lastLoginAt: new Date(),
        },
      });

      if (trialPlan) {
        await db.subscription.create({
          data: {
            organizationId: org.id,
            planId: trialPlan.id,
            status: "TRIALING",
            billingCycle: "monthly",
            trialEndsAt,
            endsAt: trialEndsAt,
          },
        });
      }

      const license = await db.license.create({
        data: {
          key: licenseKey(),
          organizationId: org.id,
          userId: appUser.id,
          status: "ACTIVE",
          expiresAt: trialEndsAt,
        },
      });

      await db.auditLog.create({
        data: {
          actorEmail: identity.email,
          action: "client.google_signup",
          entityType: "Organization",
          entityId: org.id,
          metaJson: JSON.stringify({
            provider: identity.provider,
            uid: identity.uid,
          }),
        },
      });

      return { org, appUser, license };
    });

    newLicenseKey = result.license.key;
    user = await prisma.appUser.findUniqueOrThrow({
      where: { id: result.appUser.id },
      include: { organization: true },
    });

    void sendWelcomeTrialEmail({
      to: identity.email,
      name: identity.name,
      organizationName: result.org.name,
      licenseKey: result.license.key,
      trialEndsAt: trialEndsAt!,
      trialDays: TRIAL_DAYS,
    });
  } else {
    if (
      user.organization.status === "SUSPENDED" ||
      user.organization.status === "CANCELLED"
    ) {
      throw new Error("ORG_SUSPENDED");
    }
    await prisma.appUser.update({
      where: { id: user.id },
      data: {
        lastLoginAt: new Date(),
        name: user.name?.trim() ? user.name : identity.name,
      },
    });
    await prisma.auditLog.create({
      data: {
        actorEmail: user.email,
        action: "client.google_login",
        entityType: "AppUser",
        entityId: user.id,
        metaJson: JSON.stringify({ provider: identity.provider }),
      },
    });
  }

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

  return {
    token,
    created,
    licenseKey: newLicenseKey,
    trialEndsAt: trialEndsAt?.toISOString() ?? null,
    user: {
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
      organizationId: user.organizationId,
      organizationName: user.organization.name,
    },
  };
}
