import { redirect } from "next/navigation";
import { readClientSession } from "@/lib/auth";
import { ClientOnlyShell } from "@/components/ClientOnlyShell";

export default async function ClientDashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const session = await readClientSession();
  if (!session) redirect("/app/login?next=/app");

  return (
    <ClientOnlyShell userName={session.name} orgName={session.organizationName}>
      {children}
    </ClientOnlyShell>
  );
}
