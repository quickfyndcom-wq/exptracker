import type { Metadata } from "next";
import { PrivacyPolicyPage } from "@/components/marketing/PrivacyPolicyPage";

export const metadata: Metadata = {
  title: "Privacy Policy · FinTrack",
  description:
    "How FinTrack collects, uses, and protects your account and finance data.",
};

export default function PrivacyPage() {
  return <PrivacyPolicyPage />;
}
