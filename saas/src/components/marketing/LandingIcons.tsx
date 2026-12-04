/** Simple SVG icons for the marketing landing (no emoji). */

import type { ReactNode } from "react";

type IconProps = {
  className?: string;
  size?: number;
};

function Svg({
  className,
  size = 24,
  children,
}: IconProps & { children: ReactNode }) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      aria-hidden
      style={{ width: size, height: size, flexShrink: 0 }}
    >
      {children}
    </svg>
  );
}

export function IconWallet({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="2" y="6" width="20" height="14" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path d="M2 10h20" stroke="currentColor" strokeWidth="1.8" />
      <circle cx="17" cy="14" r="1.4" fill="currentColor" />
    </Svg>
  );
}

export function IconIncome({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path d="M12 3v12" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <path
        d="M7 10l5-5 5 5"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path d="M5 19h14" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconBudget({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <circle cx="12" cy="12" r="9" stroke="currentColor" strokeWidth="1.8" />
      <path d="M12 12l6-3" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <path d="M12 12V5" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconDebt({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="3" y="6" width="18" height="12" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path d="M3 10h18" stroke="currentColor" strokeWidth="1.8" />
      <path d="M7 15h4" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconRemit({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path d="M4 12h12" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <path
        d="M12 7l5 5-5 5"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <circle cx="19" cy="12" r="2" fill="currentColor" />
    </Svg>
  );
}

export function IconCalendar({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="3" y="5" width="18" height="16" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path d="M3 10h18" stroke="currentColor" strokeWidth="1.8" />
      <path d="M8 3v4M16 3v4" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconDevices({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="2" y="5" width="14" height="11" rx="1.5" stroke="currentColor" strokeWidth="1.8" />
      <path d="M6 19h6" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <rect x="15" y="9" width="7" height="11" rx="1.5" stroke="currentColor" strokeWidth="1.8" />
    </Svg>
  );
}

export function IconLock({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="5" y="10" width="14" height="11" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path
        d="M8 10V7a4 4 0 018 0v3"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
      />
    </Svg>
  );
}

export function IconSavings({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M12 3c-3.5 2.2-6 5.6-6 9.2A6 6 0 0012 21a6 6 0 006-8.8C18 8.6 15.5 5.2 12 3z"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      <path d="M12 10v5M10 13h4" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconBills({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M7 3h10v18l-2.2-1.4L12 21l-2.8-1.4L7 21V3z"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      <path d="M10 8h4M10 12h4M10 16h2" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconReports({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path d="M4 19V5" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <path d="M4 19h16" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <path d="M8 15v-4M12 15V8M16 15v-6" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconTransfer({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M4 8h12M12 4l4 4-4 4"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M20 16H8M12 12l-4 4 4 4"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </Svg>
  );
}

export function IconPlanner({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <rect x="3" y="4" width="18" height="16" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path d="M8 9h8M8 13h5" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </Svg>
  );
}

export function IconCheck({ className, size = 18 }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <circle cx="12" cy="12" r="9" stroke="currentColor" strokeWidth="1.8" />
      <path
        d="M8 12.5l2.5 2.5L16 9"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </Svg>
  );
}

export function IconAndroid({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M7.5 9.5 5 5.5M16.5 9.5 19 5.5"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
      />
      <rect x="6" y="9" width="12" height="9" rx="2" stroke="currentColor" strokeWidth="1.8" />
      <path d="M9 18.5v2M15 18.5v2" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
      <circle cx="10" cy="12.5" r="0.9" fill="currentColor" />
      <circle cx="14" cy="12.5" r="0.9" fill="currentColor" />
    </Svg>
  );
}

export function IconApple({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M16.5 12.2c0-2.2 1.8-3.2 1.9-3.3-1-1.5-2.7-1.7-3.3-1.7-1.4-.1-2.7.8-3.4.8-.7 0-1.8-.8-3-.8-1.5 0-2.9.9-3.7 2.3-1.6 2.7-.4 6.8 1.1 9 .8 1.1 1.7 2.3 2.9 2.2 1.2-.1 1.6-.7 3-.7s1.8.7 3 .7 2-.1 2.9-2.2c.6-.9 1.1-1.8 1.4-2.8-3.3-1.2-3.8-5.7-1.8-7.5Z"
        stroke="currentColor"
        strokeWidth="1.4"
        strokeLinejoin="round"
      />
      <path
        d="M14.6 5.4c.6-.8 1.1-1.8.9-2.9-1 .1-2.1.7-2.7 1.5-.6.7-1.1 1.8-.9 2.8 1-.1 2-.6 2.7-1.4Z"
        stroke="currentColor"
        strokeWidth="1.4"
        strokeLinejoin="round"
      />
    </Svg>
  );
}

export function IconDownload({ className, size }: IconProps) {
  return (
    <Svg className={className} size={size}>
      <path
        d="M12 4v10M8 10l4 4 4-4"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M5 18h14"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinecap="round"
      />
    </Svg>
  );
}
