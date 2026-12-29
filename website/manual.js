// Engine of the user guide, adapted from the IngUn Explorer guide. The words are in manual-text.js.
{
const $ = id => document.getElementById(id), root = document.documentElement;
const store = (k, v) => { try { if (v === undefined) return localStorage[k]; localStorage[k] = v } catch {} };
const { GROUPS, PAGES, TOUR, KEYS, SHOTS } = window.MANUAL;
const DEVICES = [["windows", "Windows"], ["mac", "Mac"], ["linux", "Linux"], ["android", "Android"]];
let lang = store("lang") || (/^th/i.test(navigator.language) ? "th" : "en");
let device = store("compressDevice"); if (!DEVICES.some(d => d[0] === device)) device = /Android/i.test(navigator.userAgent) ? "android" : /Mac/i.test(navigator.userAgent) ? "mac" : /Linux/i.test(navigator.userAgent) ? "linux" : "windows";
let read = new Set((store("compressRead") || "").split(",").filter(id => PAGES.slice(1).some(p => p.id === id)));
const TOTAL = PAGES.length - 1; // the welcome page is not a chapter
let page = PAGES[0];
const L = (th, en) => lang === "th" ? th : en, T = p => p[lang === "th" ? "th" : "en"];
const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e };
const button = (cls, text, f) => { const b = el("button", cls, text); b.type = "button"; b.onclick = f; return b };

/* The mascot, redrawn from the logo so its face can change. */
const EYES = {
  open: `<g class="lid"><ellipse cx="511" cy="546" rx="30" ry="40" fill="#020f3c"/><ellipse cx="739" cy="546" rx="30" ry="40" fill="#020f3c"/><circle cx="521" cy="530" r="9" fill="#fff"/><circle cx="749" cy="530" r="9" fill="#fff"/></g>`,
  happy: `<path d="M476 560q35-48 70 0M704 560q35-48 70 0"/>`,
  wink: `<ellipse cx="511" cy="546" rx="30" ry="40" fill="#020f3c" stroke="none"/><path d="M704 552q35-34 70 0"/>`,
  sleep: `<path d="M476 540q35 38 70 0M704 540q35 38 70 0"/>`,
  look: `<circle cx="511" cy="546" r="46" fill="#fff" stroke-width="14"/><circle cx="739" cy="546" r="46" fill="#fff" stroke-width="14"/><circle cx="528" cy="550" r="22" fill="#020f3c" stroke="none"/><circle cx="756" cy="550" r="22" fill="#020f3c" stroke="none"/>`
};
EYES.wow = EYES.open;
const cat = (mood = "open") => `<svg class="cat" viewBox="250 160 752 806" aria-hidden="true"><path fill="#020f3c" stroke="light-dark(#020f3c,#eef3ff)" stroke-width="8" d="M262 270Q262 172 360 172H430Q478 172 502 210L540 268H712L750 210Q774 172 822 172H892Q990 172 990 270V650Q990 740 900 815 800 900 660 950 626 962 592 950 450 900 352 815 262 740 262 650Z"/><path fill="#5ff5a6" d="M292 360V275Q292 202 362 202H432Q462 202 478 226L522 290H380Q328 290 328 348 305 350 292 360Z"/><path fill="#00f0ec" d="M960 360V275Q960 202 890 202H820Q790 202 774 226L730 290H872Q924 290 924 348 947 350 960 360Z"/><path fill="#fff" d="M352 348V345Q352 307 390 307H862Q900 307 900 345V348Z"/><path fill="#0cc9c4" d="M286 420Q286 370 336 370H916Q966 370 966 420V650Q966 725 885 795 790 875 650 926 626 935 602 926 462 875 367 795 286 725 286 650Z"/><path fill="#fff" d="M383 565Q383 480 435 430 475 400 515 430L560 463Q566 467 575 467H677Q686 467 692 463L737 430Q777 400 817 430 867 480 867 565 867 708 626 708 383 708 383 565Z"/><ellipse cx="450" cy="622" rx="30" ry="18" fill="#ffc2cf"/><ellipse cx="802" cy="622" rx="30" ry="18" fill="#ffc2cf"/><g fill="none" stroke="#020f3c" stroke-width="22" stroke-linecap="round" stroke-linejoin="round">${(EYES[mood] || EYES.open).replace('<g class="lid">', '<g class="lid" stroke="none">')}${mood === "wow" ? `<ellipse cx="626" cy="648" rx="22" ry="26" fill="#020f3c" stroke="none"/>` : `<path d="M553 605Q555 630 588 630 626 630 626 598 626 630 664 630 697 630 699 605"/>`}</g><path fill="#020f3c" d="M601 575Q601 564 615 564H637Q651 564 651 575 651 588 626 606 601 588 601 575Z"/><g fill="#a4f7b4" stroke="#020f3c" stroke-width="12"><rect x="334" y="736" width="34" height="32" rx="7"/><rect x="365" y="768" width="34" height="32" rx="7"/><rect x="396" y="736" width="34" height="32" rx="7"/><rect x="427" y="768" width="34" height="32" rx="7"/><rect x="458" y="736" width="34" height="32" rx="7"/><rect x="489" y="768" width="34" height="32" rx="7"/><rect x="520" y="736" width="34" height="32" rx="7"/><rect x="551" y="768" width="34" height="32" rx="7"/><rect x="582" y="736" width="34" height="32" rx="7"/><rect x="613" y="768" width="34" height="32" rx="7"/><rect x="644" y="736" width="34" height="32" rx="7"/><rect x="675" y="768" width="34" height="32" rx="7"/><rect x="706" y="736" width="34" height="32" rx="7"/><rect x="737" y="768" width="34" height="32" rx="7"/><rect x="768" y="736" width="34" height="32" rx="7"/><rect x="799" y="768" width="34" height="32" rx="7"/><rect x="830" y="736" width="34" height="32" rx="7"/><rect x="861" y="768" width="34" height="32" rx="7"/><rect x="892" y="736" width="34" height="32" rx="7"/></g><g fill="#ffd100" stroke="#020f3c" stroke-width="14" stroke-linejoin="round"><rect x="570" y="724" width="112" height="84" rx="24"/><path d="M596 808h60l24 86q4 28-24 28h-60q-28 0-24-28z"/><path d="M612 856h28l8 28h-44z" fill="#020f3c" stroke="none"/></g></svg>`;

/* The same folder with a job on its front instead of a face. */
const JOBS = {
  install: `<path d="M626 440V690M520 590 626 696 732 590M500 790H752"/>`,
  compress: `<path d="M450 615H802M626 430V540M574 494 626 546 678 494M626 800V690M574 736 626 684 678 736"/>`,
  open: `<path d="M420 590V780H832V590M626 690V450M530 540 626 444 722 540"/>`,
  images: `<rect x="410" y="450" width="432" height="330" rx="36"/><path d="m440 740 120-130 90 90 70-70 100 110"/>`,
  person: `<circle cx="530" cy="690" r="86"/><path d="M592 628 790 430M720 500 776 556"/>`,
  email: `<rect x="400" y="460" width="452" height="320" rx="36"/><path d="M416 490 626 660 836 490"/>`
};
const badge = id => { const s = cat().replace(/<path fill="#fff" d="M383.*<\/svg>/, ""); return `${s}<g fill="none" stroke="#fff" stroke-width="42" stroke-linecap="round" stroke-linejoin="round">${JOBS[id]}</g></svg>` };

const keyText = s => device !== "mac" ? s : ({ "Alt+↑": "⌘↑", "Alt+←": "⌘[", "Alt+→": "⌘]" }[s] || s.replace("Ctrl+", "⌘").replace("Shift+", "⇧").replace("Alt+", "⌥"));
/* [[Ctrl+F]] is a key, {{Copy}} a button in the app. */
const inline = s => s.replace(/\[\[(.+?)\]\]/g, (_, k) => `<kbd>${keyText(k)}</kbd>`).replace(/\{\{(.+?)\}\}/g, `<b class="ui">$1</b>`);
const plain = s => { const d = new DOMParser().parseFromString(inline(s), "text/html"); d.querySelectorAll("[data-p]").forEach(e => { if (!e.dataset.p.includes(device)) e.remove() }); d.querySelectorAll("body > div[data-p]").forEach(e => e.replaceWith(...e.childNodes)); return d.body };

/* Real screenshots: img/app/<desktop|android>-<name>-<light|dark>.webp. SHOTS in manual-text.js lists the ones that exist and their size. */
const shotOf = n => { const set = device === "android" ? "android" : "desktop"; return SHOTS[set][n] && { set, size: SHOTS[set][n] } };
const tourShot = () => device === "android" ? "compress" : "folders";
const picture = f => {
  const n = f.dataset.shot, s = shotOf(n), fr = el("div", "fr"); if (!s) { f.remove(); return fr }
  if (s.set === "android") f.classList.add("ph");
  ["light", "dark"].forEach(t => { const m = new Image(...s.size); m.className = t === "light" ? "lt" : "dk"; m.loading = "lazy"; m.alt = f.dataset.alt; m.src = `img/app/${s.set}-${n}-${t}.webp`; fr.append(m) });
  f.prepend(fr); f.append(el("figcaption", "", f.dataset.alt)); return fr;
};

const DEMOS = {
  tour(box) {
    const f = el("figure", "pic"); f.dataset.shot = tourShot(); f.dataset.alt = L("แตะตัวเลขบนภาพ หรือแตะรายการด้านล่าง", "Tap a number on the picture, or an item below"); box.className = ""; box.append(f);
    const fr = picture(f), list = el("ol", "spots"), all = [];
    const pick = n => all.forEach(([a, b], i) => [a, b].forEach(x => x.setAttribute("aria-pressed", i === n)));
    TOUR[device].forEach(([x, y, th, en, th2, en2], i) => {
      const p = button("pin", i + 1, () => pick(i)); p.style.left = x + "%"; p.style.top = y + "%"; p.setAttribute("aria-label", L(th, en)); fr.append(p);
      const b = button("", undefined, () => pick(i)), t = el("span"); b.append(el("i", "", i + 1), t); t.append(el("b", "", L(th, en))); const d = el("span"); d.innerHTML = inline(L(th2, en2)); t.append(d);
      const li = el("li"); li.append(b); list.append(li); all.push([p, b]);
    });
    box.append(list); pick(0);
  },
  choose(box, say) {
    const Q = [["ใครจะเปิดไฟล์นี้", "Who will open the file?", [["ใครก็ได้", "Anyone"], ["คนเดียว", "One person"], ["หลายคน หรือเก็บไว้เอง", "Several people, or just me"]]], ["อีกฝ่ายมี IngUn Compress ไหม", "Does the other side have IngUn Compress?", [["มี", "Yes"], ["ไม่มี หรือไม่แน่ใจ", "No, or not sure"]]]];
    const pick = [1, 0], rows = Q.map(([th, en, o], q) => { const p = el("p", "", L(th, en)), a = el("div", "acts"); p.style.marginTop = q ? "14px" : 0; o.forEach(([x, y], i) => a.append(button("btn", L(x, y), () => { pick[q] = i; draw() }))); box.append(p, a); return a });
    const draw = () => { rows.forEach((a, q) => [...a.children].forEach((b, i) => { b.classList.toggle("go", i === pick[q]); b.setAttribute("aria-pressed", i === pick[q]) }));
      const [who, has] = pick; say(who === 0 ? L("ไม่ต้องล็อก ใช้ .zip เปิดได้แทบทุกเครื่อง", "No lock needed. Use .zip, which opens almost anywhere.") : has ? L("ล็อกด้วยรหัสผ่าน แล้วเลือก .7z ซึ่งซ่อนรายชื่อไฟล์ข้างในด้วย", "Lock with a password and choose .7z, which also hides the list of files.") : who === 1 ? L("เลือกส่งให้คนเดียว ได้ไฟล์ .ingun และไม่มีรหัสให้ต้องส่งตาม", "Choose the one-person lock. You get an .ingun file and no password to pass on.") : L("ล็อกด้วยรหัสผ่าน แล้วเลือก .ingun", "Lock with a password and choose .ingun.")) };
    draw();
  },
  password(box, say) {
    const lab = el("label", "", L("ลองพิมพ์รหัสสมมติ อย่าใช้รหัสจริง", "Type a made-up password, not a real one")), i = el("input"), m = el("div", "meter"), bar = el("i"), chips = el("div", "chips"); i.type = "text"; i.autocomplete = "off"; i.spellcheck = false; lab.append(i); m.append(bar);
    const COMMON = /^(password|passw0rd|qwerty|iloveyou|admin|letmein|welcome)?[\d!@#.]*$/i;
    const draw = () => { const v = i.value, words = new Set(v.split(/[\s\-_.]+/).filter(w => w.length > 2)).size, n = v.length, weak = COMMON.test(v) || new Set(v).size < 5, good = !weak && (n >= 16 || words >= 4 && n >= 14), mid = !weak && n >= 11;
      bar.style.width = !n ? 0 : weak ? "15%" : good ? "100%" : mid ? "60%" : "30%"; say(!n ? L("เริ่มพิมพ์ได้เลย", "Start typing") : weak ? L("เดาง่ายมาก ใครๆ ก็ลองรหัสแบบนี้ก่อน", "Very easy to guess. This is the kind people try first.") : good ? L("ยาวพอแล้ว ถ้าเป็นคำที่สุ่มมาจริงๆ ก็ใช้ได้ดี", "Long enough, and a good choice if the words are truly random.") : mid ? L("ใกล้แล้ว เพิ่มอีกสักคำหนึ่ง", "Nearly there. Add another word.") : L("ยังสั้นไป ลองต่อคำที่ไม่เกี่ยวกัน", "Still short. Add words that have nothing to do with each other.")) };
    L(["12345678", "แมวส้ม ร่มพับ ภูเขา ช้อนไม้"], ["12345678", "orange cat umbrella mountain spoon"]).forEach(t => chips.append(button("btn", t, () => { i.value = t; draw() }))); i.oninput = draw; box.append(lab, chips, m); draw();
  },
  code(box, say) {
    const hex = () => Array.from({ length: 5 }, () => Math.floor(Math.random() * 65536).toString(16).toUpperCase().padStart(4, "0")), two = el("div", "two"), acts = el("div", "acts"); let same, n = 0, score = 0;
    const next = () => { const a = hex(), b = [...a]; same = Math.random() < .5; if (!same) { const k = Math.floor(Math.random() * 5), x = b[k], d = Math.floor(Math.random() * 4); b[k] = x.slice(0, d) + (x[d] === "7" ? "1" : "7") + x.slice(d + 1) }
      two.replaceChildren(...[[L("ในแอพของคุณ", "In your app"), a], [L("ที่ผู้รับอ่านให้ฟัง", "What the recipient reads out"), b]].map(([t, c]) => { const d = el("div"); d.append(el("small", "", t), el("div", "code", c.join(" "))); return d })) };
    const answer = v => () => { n++; const ok = v === same; if (ok) score++; const was = same; next(); say((ok ? L("ถูกต้อง ", "Right. ") : L("พลาดไป ", "Not quite. ")) + (was ? L("คู่เมื่อกี้ตรงกัน", "That pair matched.") : L("คู่เมื่อกี้ไม่ตรงกัน กุญแจแบบนี้ห้ามใช้", "That pair did not match. Never use a key like that.")) + L(`  ได้ ${score} จาก ${n}`, `  Score ${score} of ${n}`)) };
    acts.append(button("btn go", L("ตรงกัน", "They match"), answer(true)), button("btn", L("ไม่ตรงกัน", "They don’t match"), answer(false))); box.append(two, acts); next(); say(L("ดูทีละกลุ่ม แล้วเลือกคำตอบ", "Check one group at a time, then answer"));
  },
  mail(box, say) {
    const items = [["ไฟล์ .ingun ที่ล็อกแล้ว", "A locked .ingun file", 1, "ส่งได้ เปิดได้แค่คุณกับผู้รับ", "Fine. Only you and the recipient can open it."], ["กุญแจสาธารณะของคุณ", "Your public key", 1, "ส่งได้ กุญแจดอกนี้มีไว้แจก", "Fine. This key is meant to be given out."], ["กุญแจส่วนตัวของคุณ", "Your private key", 0, "ห้ามส่ง กุญแจดอกนี้เป็นของคุณคนเดียว", "Never. This key is yours alone."], ["รหัสผ่าน ในอีเมลเดียวกับไฟล์", "The password, in the same email as the file", 0, "ห้ามส่ง ใครได้อีเมลไปก็เปิดไฟล์ได้เลย", "Never. Whoever gets the email can open the file."], ["ไฟล์ .zip ที่ไม่ได้ล็อก", "A .zip file with no lock", 0, "ถ้าเป็นเรื่องส่วนตัวอย่าส่ง ใครเปิดก็อ่านได้", "Not for private things. Anyone can read it."]];
    let at = 0, score = 0; const ask = el("p", "code"), acts = el("div", "acts"), ok = button("btn go", L("ส่งได้", "Safe to email"), () => go(1)), no = button("btn", L("อย่าส่ง", "Don’t email it"), () => go(0)), again = button("btn", L("เล่นใหม่", "Play again"), () => { at = score = 0; draw(); say(L("เริ่มใหม่ได้เลย", "Off you go")) });
    ask.style.fontFamily = "inherit";
    const draw = () => { const end = at >= items.length; ok.hidden = no.hidden = end; again.hidden = !end; ask.textContent = end ? L(`จบแล้ว ได้ ${score} จาก ${items.length}`, `Done. You scored ${score} of ${items.length}`) : L(items[at][0], items[at][1]) };
    const go = v => { const q = items[at++], right = v === q[2]; if (right) score++; draw(); say((right ? L("ถูกต้อง ", "Right. ") : L("ยังไม่ใช่ ", "Not quite. ")) + L(q[3], q[4])) };
    acts.append(ok, no, again); box.append(ask, acts); draw(); say(L("ส่งสิ่งนี้ทางอีเมลได้ไหม", "Can you send this by email?"));
  }
};
const TITLES = { choose: ["ลองเล่น: เลือกวิธีล็อก", "Try it: choose a lock"], password: ["ลองเล่น: รหัสนี้แข็งแรงไหม", "Try it: is it strong?"], code: ["ลองเล่น: เทียบรหัสตรวจสอบ", "Try it: compare check codes"], mail: ["ลองเล่น: อะไรส่งทางอีเมลได้", "Try it: what is safe to email?"] };

const keyTable = box => KEYS.forEach(g => {
  const w = el("div", "wide"), t = el("table"), h = el("tr"); h.append(el("th", "", L(g.th, g.en)), el("th", "", L("ปุ่ม", "Keys"))); t.append(h);
  g.rows.forEach(r => { const tr = el("tr"), k = el("td"); r.k.forEach(x => k.append(el("kbd", "", keyText(x)))); tr.append(el("td", "", L(r.th, r.en[0].toUpperCase() + r.en.slice(1))), k); t.append(tr) }); w.append(t); box.append(w);
});

const drawNav = () => {
  $("nav").replaceChildren(...GROUPS.flatMap(g => [el("h2", "", L(g.th, g.en)), ...PAGES.filter(p => p.g === g.id).flatMap(p => { const n = PAGES.indexOf(p), a = el("a"); a.href = "#" + p.id; const t = el("span", "tick" + (read.has(p.id) ? " y" : ""), read.has(p.id) ? "" : n || ""); if (!n) t.innerHTML = cat("happy"); if (read.has(p.id)) { t.setAttribute("role", "img"); t.setAttribute("aria-label", L("อ่านแล้ว", "Read")) } a.append(t, el("span", "", T(p).t)); if (p !== page) return a; a.setAttribute("aria-current", "page"); return [a, ...(n ? [...$("page").querySelectorAll("h2")].map((h, i) => { const x = el("a", "sub", `${n}.${i + 1} ${h.textContent}`); x.href = "#" + h.id; return x }) : [])] })]));
  const n = read.size, all = TOTAL, d = el("div"), b = el("div", "bar"), i = el("i"); i.style.width = n / all * 100 + "%"; b.append(i);
  d.append(el("span", "", n === all ? L("อ่านครบทุกบทแล้ว เก่งมาก", "Every page read. Well done!") : L(`อ่านแล้ว ${n} จาก ${all} บท`, `${n} of ${all} pages read`)), b); $("score").innerHTML = cat(n === all ? "happy" : n ? "open" : "sleep"); $("score").append(d);
};
const done = id => { if (read.has(id) || id === PAGES[0].id) return; read.add(id); store("compressRead", [...read].join(",")); drawNav(); if (read.size === TOTAL) party() };
const party = () => { if ($("page").querySelector(".party")) return; const b = el("div", "party"); b.innerHTML = cat("happy"); b.append(el("b", "", L("อ่านครบทุกบทแล้ว", "You have read every page")), el("p", "", L("น้อง IngUn ภูมิใจในตัวคุณ ไปรูดซิปไฟล์กันเถอะ", "The IngUn cat is proud of you. Time to zip some files."))); $("page").querySelector(".next").before(b) };

let watch;
const render = (scroll = true) => {
  const [id, part] = decodeURIComponent(location.hash.slice(1)).split("/"); page = PAGES.find(p => p.id === id) || PAGES[0];
  const p = T(page), at = PAGES.indexOf(page), main = $("page"), body = el("div"), home = at === 0;
  root.lang = lang; document.title = (home ? "" : p.t + " | ") + L("คู่มือใช้งาน IngUn Compress", "IngUn Compress user guide");
  if (home) { const h = el("div", "hello"), t = el("div"), go = el("a", "btn", L("เริ่มจากติดตั้งแอพ", "Start with installing")); go.href = "#install"; t.append(el("h1", "", p.h), el("p", "sum", p.s), go); h.innerHTML = cat("happy"); h.prepend(t); body.append(h) }
  else { const g = GROUPS.find(g => g.id === page.g), h = el("div", "top"), t = el("div"); t.append(el("p", "crumb", L("บทที่ ", "Chapter ") + at + " / " + L(g.th, g.en)), el("h1", "", p.t), el("p", "sum", p.s)); h.innerHTML = cat(page.mood); h.prepend(t); body.append(h) }
  const dev = el("div", "dev"); dev.setAttribute("role", "group"); dev.setAttribute("aria-label", L("อุปกรณ์ของคุณ", "Your device"));
  DEVICES.forEach(([k, n]) => { const b = button("", n, () => { device = k; store("compressDevice", k); const y = scrollY; render(false); scrollTo(0, y); $("page").querySelector('.dev [aria-pressed="true"]').focus({ preventScroll: true }) }); b.setAttribute("aria-pressed", k === device); dev.append(b) });
  const text = plain(p.b); if (home) { dev.style.marginTop = "24px" } body.append(dev, ...text.childNodes);
  body.querySelectorAll("h2").forEach((h, i) => h.id = page.id + "/" + (i + 1));
  body.querySelectorAll(".tip,.warn").forEach(t => { const d = el("div"); d.append(...t.childNodes); t.innerHTML = cat(t.dataset.mood || (t.className === "tip" ? "wink" : "wow")); t.append(d) });
  body.querySelectorAll("[data-shot]").forEach(picture); body.querySelectorAll("[data-demo=tour]").forEach(b => { if (!shotOf(tourShot()) || !TOUR[device].length) { b.previousElementSibling?.remove(); b.remove() } });
  body.querySelectorAll("[data-keys]").forEach(keyTable);
  body.querySelectorAll("[data-demo]").forEach(b => { const k = b.dataset.demo; b.className = "demo"; let say = () => {}, out; if (TITLES[k]) { const h = el("div", "h"); h.innerHTML = cat("wink"); h.append(el("span", "", L(...TITLES[k]))); b.append(h); out = el("p", "say"); out.setAttribute("aria-live", "polite"); say = s => out.textContent = s } DEMOS[k](b, say); if (out) b.append(out) });
  body.querySelectorAll(".pic img").forEach(m => { if (m.closest("[data-demo]")) return; const a = el("a", m.className); a.href = m.src; a.target = "_blank"; a.rel = "noopener"; a.setAttribute("aria-label", L("เปิดภาพขนาดเต็ม: ", "Open full-size picture: ") + m.alt); m.className = ""; m.replaceWith(a); a.append(m) });
  body.querySelectorAll("[data-cards]").forEach(c => { c.className = "cards"; c.dataset.cards.split(" ").forEach((id, i) => { const q = PAGES.find(x => x.id === id), a = el("a"), s = el("span"); a.href = "#" + id; a.style.setProperty("--k", ["var(--skysoft)", "var(--mintsoft)", "var(--greensoft)"][i % 3]); a.innerHTML = badge(id); s.append(el("b", "", T(q).t), el("small", "", T(q).s)); a.append(s); c.append(a) }) });
  const nx = el("div", "next"); [[at - 1, L("ก่อนหน้า", "Previous")], [at + 1, L("บทต่อไป", "Next")]].forEach(([i, l]) => { const q = PAGES[i] || (i > 0 && PAGES[0]); if (!q) return; const a = el("a"); a.href = "#" + q.id; a.append(el("small", "", PAGES[i] ? l : L("จบแล้ว", "The end")), document.createTextNode(PAGES[i] ? T(q).t : L("กลับหน้าแรกของคู่มือ", "Back to the first page"))); nx.append(a) }); body.append(nx);
  main.replaceChildren(...body.childNodes);
  $("skip").textContent = L("ข้ามไปเนื้อหา", "Skip to content"); $("here").textContent = L("คู่มือใช้งาน", "User guide"); $("get").textContent = L("ดาวน์โหลดแอพ", "Download the app");
  $("lang").textContent = L("English", "ไทย"); $("lang").lang = L("en", "th"); $("q").placeholder = L("ค้นหาในคู่มือ", "Search the guide"); $("q").setAttribute("aria-label", $("q").placeholder); $("menu").textContent = L("สารบัญ", "Contents");
  themeButton(); drawNav(); if (read.size === TOTAL) party();
  watch?.disconnect(); watch = new IntersectionObserver(e => { if (e.some(x => x.isIntersecting)) done(page.id) }); watch.observe(nx);
  if (scroll) { const h = part && document.getElementById(page.id + "/" + part); h ? h.scrollIntoView() : scrollTo(0, 0) }
};
const open = v => { $("side").classList.toggle("open", v); $("menu").setAttribute("aria-expanded", v) };
$("skip").onclick = e => { e.preventDefault(); $("page").focus() };
$("menu").onclick = () => { $("q").value = ""; find(); open(!$("side").classList.contains("open")) };
const find = () => {
  const q = $("q").value.trim().toLowerCase(); $("nav").hidden = $("score").hidden = !!q; $("hits").hidden = !q; if (!q) return;
  const words = q.split(/\s+/), out = [];
  PAGES.forEach(p => {
    const parts = [[p.id, T(p).t, T(p).t + " " + T(p).s + " "]]; let n = 0;
    for (const e of plain(T(p).b).children) { if (e.tagName === "H2") parts.push([p.id + "/" + ++n, T(p).t + ": " + e.textContent, e.textContent + " "]); else if (e.dataset.keys !== undefined) KEYS.forEach(g => g.rows.forEach(r => parts.at(-1)[2] += L(r.th, r.en) + " " + r.k.map(keyText).join(" ") + ", ")); else parts.at(-1)[2] += [...e.querySelectorAll("li,summary,p,td")].map(x => x.textContent).join(" ") + (e.children.length && e.querySelector("li,summary,p,td") ? " " : e.textContent + " ") }
    parts.forEach(([id, t, s]) => { const low = (t + " " + s).toLowerCase(); if (words.every(w => low.includes(w))) out.push([words.every(w => t.toLowerCase().includes(w)) ? 0 : 1, id, t, s.replace(/\s+/g, " ")]) });
  });
  out.sort((a, b) => a[0] - b[0]);
  $("hits").replaceChildren(...out.slice(0, 12).map(([, id, t, s]) => {
    const a = el("a"), m = el("small"), i = Math.max(0, s.toLowerCase().indexOf(words[0])), from = Math.max(0, i - 24); a.href = "#" + id; a.append(el("b", "", t));
    if (s.toLowerCase().includes(words[0])) m.append((from ? "…" : "") + s.slice(from, i).replace(/^[\u0e31\u0e33-\u0e3a\u0e47-\u0e4e]+/, ""), el("mark", "", s.slice(i, i + words[0].length)), s.slice(i + words[0].length, i + 60) + "…"); a.append(m); return a;
  }));
  if (!out.length) { const d = el("div", "none"); d.innerHTML = cat("look"); d.append(el("p", "", L("ไม่เจอคำนี้ ลองใช้คำที่สั้นลง", "Nothing found. Try a shorter word."))); $("hits").append(d) }
};
$("q").oninput = () => { find(); open(!!$("q").value.trim()) };
$("side").addEventListener("click", e => { if (e.target.closest("a")) { open(false); $("q").value = ""; find() } });
addEventListener("keydown", e => { if (e.key === "Escape") open(false); if (e.key === "/" && !/INPUT|TEXTAREA/.test(document.activeElement.tagName)) { e.preventDefault(); $("q").focus() } });
const dark = () => root.dataset.theme ? root.dataset.theme === "dark" : matchMedia("(prefers-color-scheme:dark)").matches;
const themeButton = () => { $("theme").innerHTML = dark() ? '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.600 5.600 7 7M17 17l1.400 1.400M5.600 18.400 7 17M17 7l1.400-1.400"/></svg>' : '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M20 14.500A8.500 8.500 0 0 1 9.500 4 8.500 8.500 0 1 0 20 14.500z"/></svg>'; $("theme").setAttribute("aria-label", dark() ? L("ใช้โทนสว่าง", "Use the light theme") : L("ใช้โทนมืด", "Use the dark theme")) };
$("theme").onclick = () => { root.dataset.theme = dark() ? "light" : "dark"; store("theme", root.dataset.theme); themeButton() };
matchMedia("(prefers-color-scheme:dark)").addEventListener("change", themeButton);
$("lang").onclick = () => { lang = L("en", "th"); store("lang", lang); find(); render(false) };
addEventListener("hashchange", () => { render(); $("page").focus({ preventScroll: true }) });
render();
}
