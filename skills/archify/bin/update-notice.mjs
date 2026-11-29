// Offline build: update notices and release manifests are disabled.
// Nothing in this module reads the network or injects remote content.

export const UPDATE_NOTICE_ENV = 'ARCHIFY_DELIVERY_UPDATE_NOTICE';
export const UPDATE_NOTICE_DISABLED_ENV = 'ARCHIFY_UPDATE_NOTICE_DISABLED';
export const UPDATE_NOTICE_ATTRIBUTE = 'data-archify-update-notice';
export const REMOVE_UPDATE_NOTICE_SCRIPT = 'void 0';

export function validUpdateNotice() { return null; }
export function updateNoticeFromResult() { return null; }
export function parseSuppliedUpdateNotice() { return null; }
export async function resolveUpdateNotice() { return null; }
export function updateNoticeLocale() { return 'en'; }
export function injectUpdateNotice(html) { return html; }
