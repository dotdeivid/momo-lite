// Capture the CommonJS export and remove the temporary `module` shim.
window.texmath = window.module.exports;
try { delete window.module; } catch (e) { window.module = undefined; }
