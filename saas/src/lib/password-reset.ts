import { SignJWT, jwtVerify } from "jose";

function secretKey() {
  const secret = process.env.AUTH_SECRET;
  if (!secret || secret.length < 16) {
    throw new Error("AUTH_SECRET must be set (16+ chars)");
  }
  return new TextEncoder().encode(secret);
}

export async function createPasswordResetToken(email: string) {
  return new SignJWT({
    purpose: "password_reset",
    email: email.toLowerCase().trim(),
  })
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime("1h")
    .sign(secretKey());
}

export async function verifyPasswordResetToken(token: string) {
  const { payload } = await jwtVerify(token, secretKey());
  if (payload.purpose !== "password_reset" || typeof payload.email !== "string") {
    throw new Error("INVALID_TOKEN");
  }
  return payload.email.toLowerCase().trim();
}
