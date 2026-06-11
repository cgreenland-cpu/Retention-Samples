// Supabase client + data-access helpers shared by the capture and review pages.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cfg = window.RETENTION_CONFIG || {};
if (!cfg.SUPABASE_URL || !cfg.SUPABASE_ANON_KEY || cfg.SUPABASE_URL.includes("YOUR-PROJECT")) {
  alert("Supabase is not configured. Copy config.example.js to config.js and fill in your project URL and anon key.");
}

export const supabase = createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY);

const BUCKET = "retention-images";

// ---- Auth --------------------------------------------------------------
export async function currentUser() {
  const { data } = await supabase.auth.getUser();
  return data?.user || null;
}

export async function requireAuth(redirectTo = "login.html") {
  const user = await currentUser();
  if (!user) {
    location.href = redirectTo + "?next=" + encodeURIComponent(location.pathname.split("/").pop());
    return null;
  }
  return user;
}

export async function signOutUser() {
  await supabase.auth.signOut();
  location.href = "login.html";
}

// A human-friendly label for the signed-in user (used for the "Initial" field).
export function userLabel(user) {
  if (!user) return "";
  return user.user_metadata?.initials || user.user_metadata?.full_name || user.email;
}

// ---- Samples -----------------------------------------------------------

// Find OPEN samples for a batch number (used by the "new vs existing" prompt).
export async function findOpenByBatch(batchNumber) {
  const { data, error } = await supabase
    .from("retention_samples")
    .select("*")
    .eq("batch_number", String(batchNumber).trim())
    .eq("status", "OPEN")
    .order("started_at", { ascending: true });
  if (error) throw error;
  return data || [];
}

export async function getSample(id) {
  const { data, error } = await supabase.from("retention_samples").select("*").eq("id", id).single();
  if (error) throw error;
  return data;
}

export async function listSamples(filters = {}) {
  let q = supabase.from("retention_samples").select("*").order("created_at", { ascending: false });
  if (filters.status)    q = q.eq("status", filters.status);
  if (filters.packType)  q = q.eq("pack_type", filters.packType);
  if (filters.condition) q = q.eq("storage_condition", filters.condition);
  const { data, error } = await q;
  if (error) throw error;
  let rows = data || [];
  if (filters.month) {
    rows = rows.filter((r) => (r.packing_date || "").slice(0, 7) === filters.month);
  }
  return rows;
}

export async function createStart(payload) {
  const { data, error } = await supabase.from("retention_samples").insert(payload).select().single();
  if (error) throw error;
  return data;
}

export async function updateSample(id, patch) {
  const { data, error } = await supabase.from("retention_samples").update(patch).eq("id", id).select().single();
  if (error) throw error;
  return data;
}

// ---- Images ------------------------------------------------------------
export async function uploadImage(sampleId, phase, file) {
  const path = `${sampleId}/${phase}-${Date.now()}.jpg`;
  const { error } = await supabase.storage.from(BUCKET).upload(path, file, {
    contentType: "image/jpeg",
    upsert: true,
  });
  if (error) throw error;
  return path;
}

export async function imageUrl(path) {
  if (!path) return null;
  const { data, error } = await supabase.storage.from(BUCKET).createSignedUrl(path, 60 * 60);
  if (error) return null;
  return data.signedUrl;
}

// Compress a camera photo to a JPEG blob (max 1600px long edge) before upload.
export async function compressImage(file, maxEdge = 1600, quality = 0.82) {
  const bitmap = await createImageBitmap(file);
  let { width, height } = bitmap;
  const scale = Math.min(1, maxEdge / Math.max(width, height));
  width = Math.round(width * scale);
  height = Math.round(height * scale);
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  canvas.getContext("2d").drawImage(bitmap, 0, 0, width, height);
  return new Promise((resolve) => canvas.toBlob(resolve, "image/jpeg", quality));
}
