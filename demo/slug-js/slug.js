export function slugify(text) {
  text = String(text).trim().toLowerCase();
  text = text.replace(/[^a-z0-9]+/g, "-");
  return text.replace(/^-+|-+$/g, "");
}
