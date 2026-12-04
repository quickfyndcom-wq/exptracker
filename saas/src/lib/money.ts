export function formatMoney(amountMinor: number, currency = "AED") {
  const value = amountMinor / 100;
  try {
    return new Intl.NumberFormat("en-AE", {
      style: "currency",
      currency,
      maximumFractionDigits: 2,
    }).format(value);
  } catch {
    return `${currency} ${value.toFixed(2)}`;
  }
}

export function toMinor(amount: number) {
  return Math.round(amount * 100);
}
