// Live-reload ~/.config/zen/default/chrome/userChrome.css on mtime/size changes
// without restarting Zen Browser. Scoped strictly to navigator:browser chrome
// windows via windowUtils.addSheet/removeSheet (USER_SHEET origin).
import {
  setInterval,
  clearInterval,
} from "resource://gre/modules/Timer.sys.mjs";

const POLL_MS = 500;
const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(
  Ci.nsIStyleSheetService,
);
const cssPath = PathUtils.join(PathUtils.profileDir, "chrome", "userChrome.css");

let lastStamp = null;
let currentCss = null;
let currentUri = null;
let currentSheet = null;
let polling = false;
const appliedUris = new WeakMap();

function applyToWindow(win) {
  if (!currentSheet || win.closed) return;
  const prev = appliedUris.get(win);
  if (prev === currentUri) return;
  win.windowUtils.addSheet(currentSheet, win.windowUtils.USER_SHEET);
  if (prev) {
    win.windowUtils.removeSheet(prev, win.windowUtils.USER_SHEET);
  }
  appliedUris.set(win, currentUri);
}

function applyToAllWindows() {
  for (const win of Services.wm.getEnumerator("navigator:browser")) {
    applyToWindow(win);
  }
}

async function poll() {
  if (polling) return;
  polling = true;
  try {
    if (!(await IOUtils.exists(cssPath))) return;
    const stat = await IOUtils.stat(cssPath);
    const stamp = `${stat.lastModified}:${stat.size}`;
    if (stamp === lastStamp) return;

    const css = await IOUtils.readUTF8(cssPath);
    if (!css.trim()) return;

    lastStamp = stamp;
    if (css === currentCss) return;

    const uri = Services.io.newURI(
      `data:text/css;charset=utf-8,${encodeURIComponent(css)}`,
    );
    const sheet = await sss.preloadSheetAsync(uri, sss.USER_SHEET);

    currentCss = css;
    currentUri = uri;
    currentSheet = sheet;
    applyToAllWindows();
  } catch (ex) {
    Cu.reportError(ex);
  } finally {
    polling = false;
  }
}

const windowObserver = (win) => {
  applyToWindow(win);
};
Services.obs.addObserver(windowObserver, "browser-delayed-startup-finished");

const timerId = setInterval(() => {
  void poll();
}, POLL_MS);

const quitObserver = () => {
  clearInterval(timerId);
  Services.obs.removeObserver(windowObserver, "browser-delayed-startup-finished");
  Services.obs.removeObserver(quitObserver, "quit-application");
};
Services.obs.addObserver(quitObserver, "quit-application");

void poll();
