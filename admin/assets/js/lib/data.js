/* مساعدات قراءة ردود jsonb */
export function asArray(payload, preferred = []) {
  if (!payload) return [];
  if (Array.isArray(payload)) return payload;
  for (const k of preferred) {
    if (Array.isArray(payload[k])) return payload[k];
  }
  if (Array.isArray(payload.data)) return payload.data;
  if (Array.isArray(payload.items)) return payload.items;
  if (Array.isArray(payload.rows)) return payload.rows;
  for (const v of Object.values(payload)) if (Array.isArray(v)) return v;
  return [];
}

export function deepFind(obj, keys, dflt = null) {
  if (!obj || typeof obj !== "object") return dflt;
  for (const k of keys) {
    if (obj[k] !== undefined && obj[k] !== null) return obj[k];
  }
  for (const v of Object.values(obj)) {
    if (v && typeof v === "object" && !Array.isArray(v)) {
      const found = deepFind(v, keys, undefined);
      if (found !== undefined) return found;
    }
  }
  return dflt;
}

export function numOr(v, d = 0) {
  const n = Number(v);
  return isFinite(n) ? n : d;
}

export function groupBy(arr, fn) {
  const m = new Map();
  for (const x of arr) {
    const k = fn(x);
    m.set(k, [...(m.get(k) || []), x]);
  }
  return m;
}
