import { createHmac, randomUUID } from "crypto";

export type ImageKitAuthParams = {
  token: string;
  expire: number;
  signature: string;
  publicKey: string;
  urlEndpoint: string;
  folder: string;
};

export function imageKitConfigured() {
  return Boolean(
    process.env.IMAGEKIT_PRIVATE_KEY?.trim() &&
      process.env.IMAGEKIT_PUBLIC_KEY?.trim() &&
      (process.env.NEXT_PUBLIC_IMAGEKIT_URL_ENDPOINT?.trim() ||
        process.env.IMAGEKIT_URL_ENDPOINT?.trim()),
  );
}

/** Short-lived auth params for client-side ImageKit uploads. */
export function getImageKitAuthParams(
  folder = "fintrack/receipts",
): ImageKitAuthParams {
  const privateKey = process.env.IMAGEKIT_PRIVATE_KEY?.trim();
  const publicKey = process.env.IMAGEKIT_PUBLIC_KEY?.trim();
  const urlEndpoint =
    process.env.NEXT_PUBLIC_IMAGEKIT_URL_ENDPOINT?.trim() ||
    process.env.IMAGEKIT_URL_ENDPOINT?.trim();

  if (!privateKey || !publicKey || !urlEndpoint) {
    throw new Error("IMAGEKIT_NOT_CONFIGURED");
  }

  const token = randomUUID();
  const expire = Math.floor(Date.now() / 1000) + 60 * 30;
  const signature = createHmac("sha1", privateKey)
    .update(token + String(expire))
    .digest("hex");

  return {
    token,
    expire,
    signature,
    publicKey,
    urlEndpoint,
    folder,
  };
}
