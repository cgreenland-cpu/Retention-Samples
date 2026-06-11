// Shared calculation + threshold logic for retention samples.
// Pack-type acceptance rules live here so they can be adjusted without a DB migration.
//
// 1 Kg : Acceptable >= 1000 g (all good) | Rejected < 1000 g
// 5 Pk : Acceptable >= 700 g  (all good) | Acceptable w/ conditions 650-700 g | Rejected < 650 g
// "Acceptable with conditions" also applies when weight passes but internal
// condition is not good — that is a human judgement, so we only *suggest*.

export const THRESHOLDS = {
  "1KG": { acceptableMin: 1000, conditionMin: 1000 }, // <1000 => rejected
  "5PK": { acceptableMin: 700,  conditionMin: 650 },  // 650-700 => with conditions, <650 => rejected
};

export const RESULTS = ["Acceptable", "Acceptable with conditions", "Rejected"];

export function weightLoss(start, end) {
  if (start == null || end == null) return null;
  return round1(start - end);
}

export function pressureLoss(start, end) {
  if (start == null || end == null) return null;
  return round1(start - end);
}

export function pctWeightLoss(start, end) {
  if (!start || end == null) return null;
  return (start - end) / start;
}

export function fmtPct(p) {
  return p == null ? "" : (p * 100).toFixed(1) + "%";
}

// Best Before = packing date + target life. End test date = Best Before + 1.
export function suggestedEndDate(packingDate, targetLifeDays) {
  if (!packingDate || targetLifeDays == null) return null;
  const d = new Date(packingDate + "T00:00:00");
  d.setDate(d.getDate() + Number(targetLifeDays) + 1);
  return d.toISOString().slice(0, 10);
}

// Suggest a result from the end weight only. The operator confirms/overrides
// based on internal condition (rots, bruising, etc.).
export function suggestResult(packType, endWeight) {
  if (endWeight == null) return null;
  const t = THRESHOLDS[packType];
  if (!t) return null;
  if (endWeight >= t.acceptableMin) return "Acceptable";
  if (endWeight >= t.conditionMin) return "Acceptable with conditions";
  return "Rejected";
}

export function round1(n) {
  return n == null ? null : Math.round(n * 10) / 10;
}
