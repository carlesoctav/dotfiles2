// skip 1st line — Mozilla AutoConfig always ignores line 1
// 1. Preserve custom Zen URL bar shortcuts (previously in zen.cfg):
//    Ctrl+J -> '@' Search Engine picker
//    Ctrl+2 -> '@' | Ctrl+5 -> '%' | Ctrl+6 -> '^' | Ctrl+8 -> '*'
try {
  const URLBAR_SHORTCUTS = {
    2: "@",
    5: "% ",
    6: "^ ",
    8: "* ",
  };

  Services.obs.addObserver((win) => {
    const cmd = win.document.getElementById("Tools:Search");
    if (cmd) {
      cmd.addEventListener("command", (e) => {
        e.stopImmediatePropagation();
        e.stopPropagation();
        e.preventDefault();
        win.gURLBar.search("@");
      });
    }

    win.addEventListener(
      "keydown",
      (e) => {
        if (!e.ctrlKey || e.shiftKey || e.altKey || e.metaKey) return;
        const token = URLBAR_SHORTCUTS[e.key];
        if (!token) return;
        e.stopImmediatePropagation();
        e.stopPropagation();
        e.preventDefault();
        win.gURLBar.search(token, { searchModeEntry: "shortcut" });
      },
      true,
    );
  }, "browser-delayed-startup-finished");
} catch (ex) {
  Cu.reportError(ex);
}

// 2. fx-autoconfig bootstrap: register profile chrome/utils/chrome.manifest and load boot.sys.mjs
try {
  const cmanifest = Cc["@mozilla.org/file/directory_service;1"]
    .getService(Ci.nsIProperties)
    .get("UChrm", Ci.nsIFile);
  cmanifest.append("utils");
  cmanifest.append("chrome.manifest");

  if (cmanifest.exists()) {
    Components.manager
      .QueryInterface(Ci.nsIComponentRegistrar)
      .autoRegister(cmanifest);
    ChromeUtils.importESModule("chrome://userchromejs/content/boot.sys.mjs");
  }
} catch (ex) {
  Cu.reportError(ex);
}
