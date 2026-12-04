import { redirect } from "next/navigation";
import { readSession } from "@/lib/auth";
import { ClientOnlyAdminShell } from "@/components/ClientOnlyAdminShell";

export default async function AdminLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const session = await readSession();
  if (!session || session.role !== "SUPER_ADMIN") {
    redirect("/login");
  }

  return (
    <ClientOnlyAdminShell adminName={session.name}>{children}</ClientOnlyAdminShell>
  );
}
