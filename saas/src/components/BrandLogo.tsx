import Image from "next/image";

type BrandLogoProps = {
  /** Full wordmark (icon + FinTrack) or icon-only mark */
  variant?: "full" | "mark";
  /** White wordmark for dark backgrounds (sidebars, hero panels) */
  onDark?: boolean;
  className?: string;
  priority?: boolean;
};

export function BrandLogo({
  variant = "full",
  onDark = false,
  className = "",
  priority = false,
}: BrandLogoProps) {
  if (variant === "mark") {
    return (
      <Image
        src={onDark ? "/brand/fintrack-mark-dark.png" : "/brand/fintrack-mark.png"}
        alt="FinTrack"
        width={36}
        height={36}
        className={`brand-logo-mark ${onDark ? "brand-logo-on-dark" : ""} ${className}`.trim()}
        priority={priority}
      />
    );
  }

  return (
    <Image
      src={onDark ? "/brand/fintrack-logo-dark.png" : "/brand/fintrack-logo.png"}
      alt="FinTrack"
      width={160}
      height={53}
      className={`brand-logo-full ${onDark ? "brand-logo-on-dark" : ""} ${className}`.trim()}
      priority={priority}
    />
  );
}
