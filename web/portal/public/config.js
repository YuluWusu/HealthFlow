// Single centralized configuration for the HealthFlow Public Web Portal.
// Update apkDownloadUrl ONLY with a verified GitHub Release asset or official HTTPS URL.
// Update portalUrl ONLY after GitHub Pages deployment is verified live.
window.HEALTHFLOW_PORTAL_CONFIG = Object.freeze({
  appName: "HealthFlow",
  appVersion: "3.0.0+12",
  eventLabel: "SSIIC 2026 Final",
  repositoryUrl: "https://github.com/YuluWusu/HealthFlow",
  apkDownloadUrl: null,
  apkSha256: null,
  ipaDownloadUrl: null,
  ipaSha256: null,
  portalUrl: null,
  downloadPageUrl: null,
  qrImagePath: null,
});
