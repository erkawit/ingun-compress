// Language and theme, shared by every page. A page can set window.onLang to redraw its own text.
{
  const root = document.documentElement, $ = id => document.getElementById(id);
  const store = (k, v) => { try { if (v === undefined) return localStorage[k]; localStorage[k] = v } catch {} };
  const nodes = [...document.querySelectorAll("[data-i]")], TH = {};
  nodes.forEach(n => TH[n.dataset.i] = n.textContent);
  let lang = store("lang") || (/^th/i.test(navigator.language) ? "th" : "en");
  window.L = (th, en) => lang === "th" ? th : en;
  const dark = () => root.dataset.theme ? root.dataset.theme === "dark" : matchMedia("(prefers-color-scheme:dark)").matches;
  const label = () => {
    $("theme").setAttribute("aria-label", L("โทนสี", "Colour theme"));
    document.querySelectorAll("#theme button").forEach(b => { const d = b.dataset.t === "dark"; b.setAttribute("aria-pressed", d === dark()); b.title = d ? L("โทนมืด", "Dark") : L("โทนสว่าง", "Light"); b.setAttribute("aria-label", b.title) });
  };
  const render = () => {
    root.lang = lang; nodes.forEach(n => n.textContent = L(TH, EN)[n.dataset.i] ?? TH[n.dataset.i]);
    $("lang").textContent = L("English", "ไทย"); $("lang").lang = L("en", "th"); label(); window.onLang?.();
  };
  $("lang").onclick = () => { lang = L("en", "th"); store("lang", lang); render() };
  $("theme").onclick = e => { const b = e.target.closest("button"); if (b) { root.dataset.theme = b.dataset.t; store("theme", b.dataset.t); label() } };
  matchMedia("(prefers-color-scheme:dark)").addEventListener("change", label);
  new MutationObserver(label).observe(root, { attributeFilter: ["data-theme"] });
  addEventListener("DOMContentLoaded", render);
}
