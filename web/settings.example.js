/**
 * SECURITY WARNING:
 * This file is served publicly to every browser that loads Kikite Web.
 * - NEVER commit plaintext passwords, admin credentials, or production API keys
 *   in `settings.js` (or version control).
 * - Prefer interactive user sign-in (leave `username`, `password`, and `apiKey`
 *   unset/empty) for standard multi-user or public deployments.
 * - If auto-login is required (e.g. a kiosk or public demo), use a dedicated
 *   scoped read-only account and deploy exclusively over HTTPS.
 */
window.__KIKITE_SETTINGS__ = {
  // Lock Kikite Web to a single server URL (hides Server Name & URL fields on login).
  // Leave serverUrl empty ("") when served directly from Onzoku to use window.location.origin.
  serverLock: true,
  serverUrl: "",
  serverName: "Onzoku",

  // Optional auto-login credentials (leave empty for normal interactive user sign-in).
  // Do NOT put admin or personal plaintext passwords here; see security warning above.
  // username: "",
  // password: "",
  // apiKey: "",
};
