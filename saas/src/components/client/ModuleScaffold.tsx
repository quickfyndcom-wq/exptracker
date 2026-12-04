"use client";

export function ModuleScaffold({
  title,
  subtitle,
  children,
  action,
}: {
  title: string;
  subtitle?: string;
  children: React.ReactNode;
  action?: React.ReactNode;
}) {
  return (
    <div className="module-page">
      <header className="module-header">
        <div>
          <h1 className="module-title">{title}</h1>
          {subtitle ? <p className="module-subtitle">{subtitle}</p> : null}
        </div>
        {action}
      </header>
      {children}
    </div>
  );
}

export function money(minor: number, currency = "AED") {
  return new Intl.NumberFormat("en-AE", {
    style: "currency",
    currency,
  }).format(minor / 100);
}

export function FormCard({
  title,
  children,
  onSubmit,
  saving,
  submitLabel = "Save",
}: {
  title: string;
  children: React.ReactNode;
  onSubmit: (e: React.FormEvent) => void;
  saving?: boolean;
  submitLabel?: string;
}) {
  return (
    <form onSubmit={onSubmit} className="work-panel">
      <h2 className="work-panel-title">{title}</h2>
      <div className="work-panel-fields">{children}</div>
      <button type="submit" className="btn btn-primary" disabled={saving}>
        {saving ? "Saving…" : submitLabel}
      </button>
    </form>
  );
}

export function Field({
  label,
  children,
}: {
  label: string;
  children: React.ReactNode;
}) {
  return (
    <label className="field-block">
      <span className="field-label">{label}</span>
      {children}
    </label>
  );
}
