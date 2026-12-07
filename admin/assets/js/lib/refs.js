/* مراجع مشتركة: الأقسام والخدمات والأماكن — تُحمَّل مرة وتُخزَّن */
import { RPCS, TABLES } from "../config.js";
import { rpc, select } from "./api.js";
import { asArray } from "./data.js";
import { softData, recordSoftFailure } from "./soft.js";

const cache = {
  catalog: null,
  places: null,
  services: new Map(),
  categories: new Map(),
  villages: new Map(),
  areas: new Map(),
  governorates: new Map(),
};

export async function loadCatalog(force = false) {
  if (cache.catalog && !force) return cache.catalog;
  let payload = null;
  try {
    payload = await rpc(RPCS.catalog, {});
  } catch (e) {
    recordSoftFailure(e);
    payload = null;
  }
  if (!payload) {
    const [cats, svcs] = await Promise.all([
      softData(select(TABLES.categories, { columns: "*", limit: 300 }), { rows: [] }),
      softData(select(TABLES.services, { columns: "*", limit: 2000 }), { rows: [] }),
    ]);
    payload = cats.rows.map((c) => ({ ...c, services: svcs.rows.filter((s) => s.category_id === c.id) }));
  }
  const list = asArray(payload, ["categories", "catalog"]);
  cache.catalog = list;
  for (const c of list) {
    cache.categories.set(c.id, c.name_ar || c.name || c.slug);
    for (const s of asArray(c.services, ["services"])) {
      cache.services.set(s.id, { name: s.name_ar || s.name || s.slug, category: c.name_ar || c.name, categoryId: c.id });
    }
  }
  return list;
}

export async function loadPlaces(force = false) {
  if (cache.places && !force) return cache.places;
  let payload = null;
  try {
    payload = await rpc(RPCS.places, {});
  } catch (e) {
    recordSoftFailure(e);
    payload = null;
  }
  if (!payload) {
    const [govs, areas, villages] = await Promise.all([
      softData(select(TABLES.governorates, { columns: "*", limit: 100 }), { rows: [] }),
      softData(select(TABLES.areas, { columns: "*", limit: 500 }), { rows: [] }),
      softData(select(TABLES.villages, { columns: "*", limit: 2000 }), { rows: [] }),
    ]);
    payload = { governorates: govs.rows, areas: areas.rows, villages: villages.rows };
  }
  cache.places = payload;
  for (const g of asArray(payload.governorates, ["governorates"])) cache.governorates.set(g.id, g.name_ar || g.name);
  for (const a of asArray(payload.areas, ["areas"])) cache.areas.set(a.id, a.name_ar || a.name);
  for (const v of asArray(payload.villages, ["villages"])) cache.villages.set(v.id, v.name_ar || v.name);
  return payload;
}

export function serviceName(id) {
  return cache.services.get(id)?.name || "—";
}
export function categoryName(id) {
  return cache.categories.get(id) || "—";
}
export function villageName(id) {
  return cache.villages.get(id) || "—";
}
export function areaName(id) {
  return cache.areas.get(id) || "—";
}
export function governorateName(id) {
  return cache.governorates.get(id) || "—";
}

export function allServices() {
  return Array.from(cache.services.entries()).map(([id, v]) => ({ id, ...v }));
}
export function allVillages() {
  return Array.from(cache.villages.entries()).map(([id, name]) => ({ id, name }));
}
export function allAreas() {
  return Array.from(cache.areas.entries()).map(([id, name]) => ({ id, name }));
}
