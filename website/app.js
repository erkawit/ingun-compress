{
const $ = id => document.getElementById(id), R = window.RELEASE;
const icon = (k, c = "") => `<svg class="i ${c}" aria-hidden="true"><use href="#${k}"/></svg>`;
const size = b => b < 1000 ? b + " B" : b < 1e6 ? (b / 1000).toFixed(1) + " KB" : (b / 1e6).toFixed(2) + " MB";

/* ---- Zipper: the strip under the hero, closing once on load. p runs from 0 (open) to 1 (closed). ---- */
let p = 0;
const N = 34, W = 1000, STEP = W / N;
const zipper = () => {
  const x0 = 30 + p * (W - 60), gap = x => x <= x0 ? 0 : Math.min(26, (x - x0) * .16);
  let t = "";
  for (let i = 0; i < N; i++) {
    const x = i * STEP, up = i % 2, g = gap(x + STEP / 2);
    t += `<rect x="${x + 1}" y="${up ? 20 - g : 38 + g}" width="${STEP + 6}" height="22" rx="6"/>`;
  }
  let a = "M0 20", b = "M0 60";
  for (let x = 0; x <= W; x += 20) { a += `L${x} ${18 - gap(x)}`; b += `L${x} ${62 + gap(x)}` }
  $("zip").innerHTML = `<svg viewBox="0 -14 ${W} 122"><g fill="none" stroke="#020f3c" stroke-width="9" stroke-linecap="round"><path d="${a}"/><path d="${b}"/></g><g fill="#a4f7b4" stroke="#020f3c" stroke-width="5">${t}</g><g transform="translate(${x0} 0)" stroke="#020f3c" stroke-width="6" fill="#ffd100" stroke-linejoin="round"><rect x="-30" y="8" width="60" height="46" rx="13"/><path d="M-15 54h30l11 38a12 12 0 0 1-12 14h-28a12 12 0 0 1-12-14z"/><rect x="-9" y="36" width="18" height="30" rx="5"/><path d="M-7 78h14l3 12h-20z" fill="#020f3c" stroke="none"/></g></svg>`;
};
if (matchMedia("(prefers-reduced-motion:reduce)").matches) { p = .5; zipper() } else {
  const t0 = performance.now(), tick = t => { const k = Math.min(1, Math.max(0, (t - t0 - 300) / 1800)); p = .5 * k * k * (3 - 2 * k); zipper(); if (k < 1) requestAnimationFrame(tick) };
  zipper(); requestAnimationFrame(tick);
}

/* ---- Compression sample: images through canvas, anything else through gzip. ---- */
let file = null, bitmap = null, url = "", job = 0, result = null;
const MAX = 50e6;
const blobOf = (c, type, q) => new Promise(r => c.toBlob(r, type, q));
const sample = async () => {
  const c = document.createElement("canvas"); c.width = 1280; c.height = 720;
  const g = c.getContext("2d"), fill = (a, b, y0, y1) => { const s = g.createLinearGradient(0, y0, 0, y1); s.addColorStop(0, a); s.addColorStop(1, b); g.fillStyle = s };
  fill("#2a4fa3", "#ffd9a0", 0, 480); g.fillRect(0, 0, 1280, 720);
  g.fillStyle = "#fff3cf"; g.beginPath(); g.arc(900, 300, 62, 0, 7); g.fill();
  [["#7d9cc9", "#c9cfe0", 330, 70, .0045, 1], ["#3f78a0", "#86b4c4", 420, 80, .006, 3], ["#1c5f70", "#3f9a92", 520, 60, .0075, 5], ["#0c3a49", "#0f5a52", 610, 40, .010, 2]].forEach(([a, b, y, h, f, s]) => {
    fill(a, b, y - h, y + 160); g.beginPath(); g.moveTo(0, 720);
    for (let x = 0; x <= 1280; x += 4) g.lineTo(x, y + Math.sin(x * f + s) * h + Math.sin(x * f * 2.7 + s * 2) * h * .35 + Math.sin(x * f * 11) * 3);
    g.lineTo(1280, 720); g.fill();
  });
  const d = g.getImageData(0, 0, 1280, 720); let r = 7;
  for (let i = 0; i < d.data.length; i += 4) { r = (r * 16807) % 2147483647; const n = (r % 15) - 7; d.data[i] += n; d.data[i + 1] += n; d.data[i + 2] += n }
  g.putImageData(d, 0, 0); return blobOf(c, "image/png");
};
const showResult = () => {
  if (!result) return;
  const { a, b, error } = result;
  $("res").textContent = error === "big" ? L("ไฟล์ใหญ่เกินไปสำหรับตัวอย่างนี้ เลือกไฟล์ที่ไม่เกิน 50 MB", "That file is too large for this sample. Choose one up to 50 MB.")
    : error ? L("เบราว์เซอร์นี้อ่านไฟล์นี้ไม่ได้ ลองไฟล์อื่น", "This browser cannot read that file. Try another one.")
    : b < a * .97 ? L(`เล็กลง ${Math.min(99, Math.round((1 - b / a) * 100))}%`, `${Math.min(99, Math.round((1 - b / a) * 100))}% smaller`)
    : L("แทบไม่เล็กลง เพราะไฟล์นี้ถูกบีบมาแล้ว", "Hardly any smaller, because this file is already compressed");
  $("s0").textContent = error ? "" : size(a); $("s1").textContent = error ? "" : size(b);
  const m = Math.max(a, b) || 1; $("b0").style.width = error ? 0 : a / m * 100 + "%"; $("b1").style.width = error ? 0 : Math.max(.6, b / m * 100) + "%";
  $("after").alt = L("รูปหลังบีบอัด", "Picture after compression");
};
const squeeze = async () => {
  const me = ++job, src = file, bmp = bitmap; let out;
  try {
    if (bmp) {
      const c = document.createElement("canvas"), k = Math.min(1, 4096 / Math.max(bmp.width, bmp.height)); c.width = Math.round(bmp.width * k); c.height = Math.round(bmp.height * k);
      const g = c.getContext("2d"); g.fillStyle = "#fff"; g.fillRect(0, 0, c.width, c.height); g.drawImage(bmp, 0, 0, c.width, c.height);
      out = await blobOf(c, "image/jpeg", $("q").value / 100);
    } else out = await new Response(src.stream().pipeThrough(new CompressionStream("gzip"))).blob();
    if (me !== job) return;
    if (bmp) { URL.revokeObjectURL(url); url = URL.createObjectURL(out); $("after").src = url }
    result = { a: src.size, b: out.size };
  } catch { if (me !== job) return; result = { a: 0, b: 0, error: "read" } }
  showResult();
};
let loads = 0;
const load = async f => {
  const me = ++loads; job++;
  if (f.size > MAX) { result = { a: 0, b: 0, error: "big" }; $("pic").hidden = $("qbox").hidden = true; return showResult() }
  let bmp = null; if (/^image\/(?!svg)/.test(f.type)) try { bmp = await createImageBitmap(f) } catch {}
  if (me !== loads) return;
  file = f; bitmap = bmp; $("pic").hidden = $("qbox").hidden = !bmp; squeeze();
};
$("q").oninput = () => { $("qv").textContent = $("q").value; if (bitmap) squeeze() };
$("own").onchange = e => { const f = e.target.files[0]; if (f) load(f) };
sample().then(b => { if (!loads) load(b) });

/* ---- Key sample: ECDH with a one-time sender key, then AES-GCM. ---- */
const S = globalThis.crypto?.subtle, EC = { name: "ECDH", namedCurve: "P-256" }, SAMPLE = { th: "เจอกันเสาร์นี้ เลขห้อง 412", en: "See you Saturday, room 412" };
let may, stranger, sealed = null, answer = null;
const pair = () => S.generateKey(EC, false, ["deriveKey"]);
const shared = (priv, pub) => S.deriveKey({ name: "ECDH", public: pub }, priv, { name: "AES-GCM", length: 256 }, false, ["encrypt", "decrypt"]);
const say = () => $("out").textContent = !S ? L("เบราว์เซอร์นี้ไม่รองรับตัวอย่างนี้", "This browser does not support this sample") : !answer ? "" : answer.ok ? L("เปิดได้: ", "Opened: ") + answer.text : L("เปิดไม่ได้ กุญแจดอกนี้ไม่ตรงกับไฟล์", "Cannot open. This key does not match the file");
const seal = async () => {
  const text = $("msg").value, eph = await pair(), iv = crypto.getRandomValues(new Uint8Array(12));
  const data = new Uint8Array(await S.encrypt({ name: "AES-GCM", iv }, await shared(eph.privateKey, may.publicKey), new TextEncoder().encode(text)));
  sealed = { pub: eph.publicKey, iv, data }; answer = null; say();
  const hex = [...data].map(b => b.toString(16).padStart(2, "0")).join(""); $("cipher").textContent = hex.length > 144 ? hex.slice(0, 144) + "…" : hex;
};
const open = async who => {
  if (!sealed) return;
  try { answer = { ok: true, text: new TextDecoder().decode(await S.decrypt({ name: "AES-GCM", iv: sealed.iv }, await shared(who.privateKey, sealed.pub), sealed.data)) } } catch { answer = { ok: false } }
  say();
};
const keys = async () => {
  if (!S) return ["seal", "may", "other"].forEach(i => $(i).disabled = true);
  [may, stranger] = await Promise.all([pair(), pair()]); await seal();
  $("seal").onclick = seal; $("may").onclick = () => open(may); $("other").onclick = () => open(stranger);
};

/* ---- Facts from release.js ---- */
const live = k => R.published && R[k].url;
const dl = (k, name) => live(k) ? `<a class="btn" href="${R[k].url}">${icon("down")}${L("ดาวน์โหลดสำหรับ ", "Download for ") + name}</a>` : `<span class="wait">${icon("clock")}${L("กำลังเตรียมดาวน์โหลด", "Download coming soon")}</span>`;
// Under the main button: the portable version, and a pointer to the first-open steps (the installers are not signed yet).
const extra = k => !live(k) ? "" : k === "linux" ? R.linux.files.map(([n, l]) => `<p class="also">${n}: ${l.map(([x, u]) => `<a href="${u}">${x}</a>`).join(" · ")}</p>`).join("") + `<p class="also">${L("ไม่แน่ใจว่าเลือกแบบไหน", "Not sure which one?")} <a href="#first-open">${L("ดูวิธีเลือกและเปิด", "How to choose and open it")}</a></p>` : (R[k].portable ? `<p class="also"><a href="${R[k].portable}">${L("รุ่นพกพา ไม่ต้องติดตั้ง", "Portable, no installation")}</a> ${R[k].portableSize}</p>` : "") + (k === "android" ? `<p class="also">${L("เคยติดตั้งก่อน 27 ธ.ค. 2026 ต้องสำรองกุญแจและถอนก่อน", "Installed before 27 Dec 2026? Back up your key and remove it first.")} <a href="manual.html#install">${L("ดูวิธีทำ", "See how")}</a></p>` : `<p class="also">${L("เปิดครั้งแรกเครื่องจะเตือน", "You will see a warning the first time.")} <a href="#first-open">${L("ดูวิธีเปิด", "How to open it")}</a></p>`);
const list = (id, a) => $(id).innerHTML = a.map(x => `<li>${x}</li>`).join("");
const OS = [["windows", "Windows"], ["mac", "Mac"], ["linux", "Linux"], ["android", "Android"]];
let first = true;
window.onLang = () => {
  showResult(); say();
  if (first || Object.values(SAMPLE).includes($("msg").value)) $("msg").value = L(SAMPLE.th, SAMPLE.en);
  if (first) { first = false; keys() } else if (may) seal();
  list("fc", R.formats.create); list("fo", R.formats.open); list("fi", R.formats.images);
  $("dev").hidden = R.published;
  const up = OS.filter(o => live(o[0]));
  $("herodl").innerHTML = up.length ? up.map(([k, n]) => k === "linux" ? `<a class="btn" href="#download">${icon("down")}${L("ดาวน์โหลดสำหรับ ", "Download for ") + n}</a>` : dl(k, n)).join("") : `<a class="btn" href="#try">${L("ลองบีบรูปในหน้านี้", "Try shrinking a picture")}</a><a class="wait" href="#keys" style="text-decoration:none">${L("ดูการล็อกด้วยกุญแจ", "See how key locking works")}</a>`;
  $("get").innerHTML = OS.map(([k, n]) => `<div><h3>${n}</h3><p>${R[k].requires}<br>${L("รุ่น ", "Version ") + R.version}, ${R[k].size}</p>${dl(k, n)}${extra(k)}</div>`).join("") + `<div><h3>iPhone, iPad</h3><p>${L("กำลังเตรียม จะตามมาหลังรุ่นแรก", "Being prepared, to follow the first release")}</p><span class="wait">${icon("clock")}${L("รออัปเดต", "Coming later")}</span></div>`;
  $("sums").hidden = !(R.published && R.sums);
  $("sums").innerHTML = `<a href="${R.sums}">${L("ค่า SHA-256 สำหรับตรวจไฟล์", "SHA-256 values to check your download")}</a>`;
};
}
