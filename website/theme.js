// Runs before the page is drawn, so a saved theme does not flash.
try { const t = localStorage.theme; if (t) document.documentElement.dataset.theme = t } catch {}
