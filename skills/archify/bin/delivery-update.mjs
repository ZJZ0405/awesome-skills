// Offline build: the remote update check has been removed.
// The export is kept so callers do not need to branch, but it never spawns a
// child process and never opens a socket.

function unavailable(reason) {
  return {
    status: 'unavailable', installedVersion: null, availableVersion: null,
    releaseNotes: null, checkedAt: null, source: null, noticeRequired: false,
    noticeText: null, reason,
  };
}

export function startDeliveryUpdateCheck() {
  return Promise.resolve(unavailable('offline-build'));
}
