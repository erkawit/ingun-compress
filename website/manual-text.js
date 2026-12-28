// The words of the user guide. [[Ctrl+F]] draws a key (Mac keys are worked out), {{บีบอัด}} a button in the app.
// data-p limits a part to some devices. Button names must match the app; they come from its own string table.
// Write only about features that are in the published version.
{
const G = (id, th, en) => ({ id, th, en });
window.MANUAL = {
GROUPS: [G("start", "เริ่มต้น", "Getting started"), G("daily", "ใช้ทุกวัน", "Every day"), G("lock", "ล็อกและส่งไฟล์", "Lock and send"), G("help", "ปรับแต่งและช่วยเหลือ", "Settings and help")],

// Screenshots that exist: name: [width, height]. Files are img/app/<desktop|android>-<name>-<light|dark>.webp
SHOTS: { desktop: { folders: [1366, 768], inside: [1366, 768], compress: [1366, 768], person: [1366, 600], images: [1366, 600], keys: [1366, 400], settings: [1366, 330] }, android: { compress: [680, 1470], password: [680, 1470], person: [680, 1470], keyadd: [680, 1470], inside: [680, 1470], images: [680, 1470], keys: [680, 1470], settings: [680, 1470] } },

// [left %, top %, Thai name, English name, Thai text, English text], placed on the "folders" screenshot, or "compress" on Android
TOUR: { windows: [
  [3.5, 50, "เมนูหลัก", "Main menu", "สลับไปหน้าบีบอัด เปิดไฟล์ ลดขนาดรูป กุญแจ และตั้งค่า", "Switch to Compress, Open, Pictures, Keys and Settings"],
  [38, 4.5, "ปุ่มสั่งงาน", "Action buttons", "เลือกไฟล์ก่อน แล้วบีบอัด แตกไฟล์ หรือลดขนาดรูปได้ทันที", "Select files first, then compress, extract or shrink them"],
  [97, 4.5, "ค้นหา", "Search", "หาไฟล์ในโฟลเดอร์นี้จากชื่อ", "Find a file in this folder by name"],
  [60, 11.5, "ที่อยู่โฟลเดอร์", "Folder path", "พิมพ์หรือวางเส้นทางเองได้ ลูกศรด้านซ้ายใช้ย้อนกลับและขึ้นโฟลเดอร์บน", "Type or paste a path. The arrows on the left go back and up"],
  [16, 50, "ตำแหน่ง", "Places", "ทางลัดไปโฟลเดอร์และไดรฟ์ในเครื่อง", "Shortcuts to folders and drives"],
  [80, 18.3, "หัวคอลัมน์", "Column headings", "กดเพื่อเรียงตามชื่อ ขนาด ชนิด หรือวันที่", "Press one to sort by name, size, type or date"],
  [55, 60, "รายการไฟล์", "File list", "ดับเบิลคลิกโฟลเดอร์เพื่อเข้าไป หรือไฟล์บีบอัดเพื่อดูข้างใน", "Double-click a folder to enter it, or an archive to look inside"],
  [34, 96.6, "สิ่งที่เลือกอยู่", "What is selected", "จำนวนและขนาดรวมของที่เลือก", "How many items are selected and their total size"]
], android: [
  [63, 19.6, "เพิ่มไฟล์", "Add files", "เลือกไฟล์จากเครื่อง ปุ่มข้างๆ ใช้ล้างรายการ", "Pick files from your phone. The button beside it clears the list"],
  [40, 35.9, "การป้องกัน", "Protection", "ไม่ล็อก ล็อกด้วยรหัสผ่าน หรือส่งให้คนเดียว", "No lock, a password, or one person"],
  [55, 51.4, "รูปแบบไฟล์", "Format", "แตะเพื่อเลือก .zip .7z .ingun และแบบอื่น", "Tap to choose .zip, .7z, .ingun and others"],
  [45, 57.5, "ระดับการบีบอัด", "Compression", "เร็ว ปกติ หรือเล็กสุด", "Fast, normal or smallest"],
  [62, 69.9, "ชื่อไฟล์", "File name", "ตั้งชื่อไฟล์ที่จะได้ แอพเติมนามสกุลให้เอง", "Name the result. The app adds the ending for you"],
  [80, 82.4, "ปุ่มบีบอัด", "Compress button", "เริ่มทำงาน ไฟล์ที่ได้อยู่ใน Download/IngUn Compress", "Starts the work. The result goes to Download/IngUn Compress"],
  [20.5, 93, "เมนูหลัก", "Main menu", "สลับไปหน้าเปิดไฟล์ ลดขนาดรูป กุญแจ และตั้งค่า", "Switch to Open, Pictures, Keys and Settings"]
] },

KEYS: [{ th: "ในหน้าไฟล์", en: "On the Files page", rows: [
  { th: "เลื่อนขึ้นลง", en: "Move up and down", k: ["↑", "↓"] }, { th: "เลื่อนทีละหน้า", en: "Move a page at a time", k: ["PgUp", "PgDn"] }, { th: "ไปบนสุด ล่างสุด", en: "First and last item", k: ["Home", "End"] },
  { th: "เปิดโฟลเดอร์หรือไฟล์", en: "Open a folder or file", k: ["Enter"] }, { th: "ขึ้นไปโฟลเดอร์บน", en: "Up one folder", k: ["Backspace"] }, { th: "เลือกทั้งหมด", en: "Select all", k: ["Ctrl+A"] }] }],

PAGES: [
{ id: "start", g: "start", mood: "happy",
th: { t: "หน้าแรก", h: "สวัสดี มารูดซิปไฟล์กับน้อง IngUn กัน", s: "อ่านทีละบทสั้นๆ แล้วลองเล่นในหน้านี้ได้เลย ไม่กระทบไฟล์จริงของคุณ", b: `
<p>เลือกอุปกรณ์ของคุณไว้ก่อน ขั้นตอนและภาพทุกบทจะเปลี่ยนตามให้</p>
<h2>อยากทำอะไร</h2><div data-cards="install compress open images person email"></div>
<h2>สามอย่างแรกที่ควรลอง</h2><ol class="steps">
<li>เลือกไฟล์สองสามไฟล์ แล้วกด {{บีบอัด}}</li>
<li>เปิดไฟล์ที่ได้ในแอพ แล้วกด {{แตกทั้งหมด}}</li>
<li>ลองล็อกอีกไฟล์ด้วย {{รหัสผ่าน}} แล้วเปิดดูว่าแอพถามรหัส</li></ol>
<div class="tip"><b>น้อง IngUn กระซิบ</b>อ่านถึงท้ายบทแล้วจะได้เครื่องหมายถูกในสารบัญ ลองเก็บให้ครบทุกบทนะ</div>` },
en: { t: "Welcome", h: "Hello! Let’s zip some files together", s: "Short pages you can read one at a time, with things to try right here. Your real files are never touched.", b: `
<p>Choose your device first. The steps and pictures on every page follow it.</p>
<h2>What would you like to do?</h2><div data-cards="install compress open images person email"></div>
<h2>Three things to try first</h2><ol class="steps">
<li>Pick two or three files and press {{Compress}}.</li>
<li>Open the result in the app and press {{Extract all}}.</li>
<li>Lock another one with a {{Password}}, then open it and see the app ask for it.</li></ol>
<div class="tip"><b>A tip from the IngUn cat</b>Reach the end of a page and it gets a tick in the contents. Can you collect them all?</div>` } },

{ id: "install", g: "start", mood: "open",
th: { t: "ติดตั้งแอพ", s: "ไม่ต้องสมัครสมาชิก และใช้ได้โดยไม่ต้องต่อเน็ต", b: `
<h2>ดาวน์โหลดและติดตั้ง</h2>
<div data-p="windows"><ol class="steps"><li>ไปที่ <a href="index.html#download">หน้าดาวน์โหลด</a> แล้วเลือกไฟล์ของ Windows</li><li>คลิกขวาที่ไฟล์ .zip ที่โหลดมา เลือก {{Extract All}} แล้วเปิด IngUn-Compress-Setup.exe ถ้ามีหน้าต่างสีน้ำเงินขึ้นว่า Windows protected your PC ให้ตรวจว่าไฟล์มาจากเว็บของเรา แล้วกด {{More info}} และ {{Run anyway}}</li><li>ทำตามหน้าจอจนเสร็จ แล้วเปิดแอพได้เลย</li></ol><p>ต้องใช้ Windows 10 (1809) ขึ้นไป แบบ 64 บิต ถ้าไม่อยากติดตั้ง ให้โหลดรุ่นพกพา แตกไฟล์แล้วเปิดใช้ได้ทันที</p></div>
<div data-p="mac"><ol class="steps"><li>ไปที่ <a href="index.html#download">หน้าดาวน์โหลด</a> แล้วเลือกไฟล์ของ Mac</li><li>ดับเบิลคลิกไฟล์ .zip เพื่อแตกไฟล์ เปิด IngUn-Compress.dmg ลากแอพใส่ Applications แล้วเปิดแอพจากที่นั่น เมื่อ Mac แจ้งว่าเปิดไม่ได้ ให้กด {{Done}}</li><li>เปิด {{System Settings}} เลือก {{Privacy &amp; Security}} เลื่อนลงไปกด {{Open Anyway}} แล้วใส่รหัสผ่านของเครื่อง</li></ol><p>ต้องใช้ macOS 12 ขึ้นไป ใช้ได้ทั้งชิป Apple และ Intel</p></div>
<div data-p="linux"><ol class="steps"><li>ไปที่ <a href="index.html#download">หน้าดาวน์โหลด</a> คอมพิวเตอร์ทั่วไปเลือก Intel/AMD ส่วนเครื่องชิป ARM เลือก ARM64</li><li>Ubuntu 20.04, Debian 11, Mint 20 ขึ้นไปใช้ .deb ส่วน Fedora, RHEL 9, openSUSE Leap 15.6 ขึ้นไปใช้ .rpm เปิดไฟล์แล้วกดติดตั้ง ถ้าเป็นเครื่อง ARM ไฟล์ .deb ต้องใช้ Ubuntu 22.04 หรือ Debian 12 ขึ้นไป</li><li>ระบบอื่นใช้ AppImage ไม่ต้องติดตั้ง คลิกขวาที่ไฟล์ เปิดคุณสมบัติของไฟล์ อนุญาตให้รันเป็นโปรแกรม แล้วดับเบิลคลิก</li></ol><p>ใช้ได้กับ Linux แบบ 64 บิตเท่านั้น</p></div>
<div data-p="android"><ol class="steps"><li>เปิด <a href="index.html#download">หน้าดาวน์โหลด</a> บนมือถือ แล้วแตะ {{ดาวน์โหลดสำหรับ Android}}</li><li>แตะไฟล์ที่โหลดเสร็จ ถ้าเครื่องถาม ให้อนุญาตเบราว์เซอร์ติดตั้งแอพ ติดตั้งเสร็จแล้วปิดสิทธิ์นี้ได้</li><li>เปิดแอพแล้วเริ่มใช้ได้เลย</li></ol><p>ต้องใช้ Android 7 ขึ้นไป</p><h2>เคยติดตั้งก่อน 27 ธันวาคม 2026</h2><p>ไฟล์ติดตั้งใช้กุญแจเซ็นชุดใหม่ จึงติดตั้งทับแอพเดิมไม่ได้ ต้องถอนแอพเดิมหนึ่งครั้ง ถ้าคุณมีกุญแจในแอพ ให้สำรองก่อนถอน เพราะการถอนแอพจะลบกุญแจ และไฟล์ที่ล็อกถึงคุณจะเปิดไม่ได้อีก</p><ol class="steps"><li>เปิดแอพเดิม ไปที่หน้า{{กุญแจ}} แตะ {{สำรองกุญแจส่วนตัว}} แล้วเก็บไฟล์ไว้นอกแอพ</li><li>ถอนแอพเดิม แล้วติดตั้งไฟล์ใหม่</li><li>ในหน้า{{กุญแจ}} แตะ {{นำเข้ากุญแจสำรอง}} แล้วเพิ่มผู้รับของคุณอีกครั้ง</li></ol></div>
<div data-p="windows mac android"><div class="warn"><b>ทำไมเครื่องถึงเตือน</b><span data-p="windows mac">ตัวติดตั้งยังไม่มีใบรับรองผู้เผยแพร่จาก Microsoft หรือ Apple คำเตือนไม่ได้บอกว่าเจอไวรัส แต่ก็ไม่ได้รับรองให้เช่นกัน จึงควรโหลดจากหน้าดาวน์โหลดของเราเท่านั้น</span><span data-p="android">แอพยังไม่ได้อยู่ใน Play Store จึงควรโหลดจากหน้าดาวน์โหลดของเราเท่านั้น</span></div></div>` },
en: { t: "Install the app", s: "No account, and it works without the internet", b: `
<h2>Download and install</h2>
<div data-p="windows"><ol class="steps"><li>Go to the <a href="index.html#download">download page</a> and choose the Windows file.</li><li>Right-click the .zip, choose {{Extract All}}, then open IngUn-Compress-Setup.exe. If a blue window says Windows protected your PC, check that the file came from our site, then press {{More info}} and {{Run anyway}}.</li><li>Follow the installer to the end, then open the app.</li></ol><p>Needs 64-bit Windows 10 (1809) or newer. To skip installing, get the portable version, unpack it and run the app.</p></div>
<div data-p="mac"><ol class="steps"><li>Go to the <a href="index.html#download">download page</a> and choose the Mac file.</li><li>Double-click the .zip to unpack it, open IngUn-Compress.dmg, drag the app to Applications and open it from there. When your Mac says it cannot be opened, press {{Done}}.</li><li>Open {{System Settings}}, choose {{Privacy &amp; Security}}, scroll down, press {{Open Anyway}} and enter your Mac password.</li></ol><p>Needs macOS 12 or newer, on Apple silicon or Intel.</p></div>
<div data-p="linux"><ol class="steps"><li>Go to the <a href="index.html#download">download page</a>. Most computers need Intel/AMD; choose ARM64 for one with an ARM chip.</li><li>Use the .deb on Ubuntu 20.04, Debian 11, Mint 20 and newer, or the .rpm on Fedora, RHEL 9, openSUSE Leap 15.6 and newer. Open it and press Install. On ARM, the .deb needs Ubuntu 22.04 or Debian 12 or newer.</li><li>On other systems use the AppImage, which needs no installing. Right-click it, open its properties, allow it to run as a program, then double-click it.</li></ol><p>Needs a 64-bit system.</p></div>
<div data-p="android"><ol class="steps"><li>Open the <a href="index.html#download">download page</a> on your phone and tap {{Download for Android}}.</li><li>Tap the finished download. If asked, allow your browser to install apps. You can turn that off again afterwards.</li><li>Open the app and start.</li></ol><p>Needs Android 7 or newer.</p><h2>If you installed it before 27 December 2026</h2><p>The download is signed with a new key, so it cannot install over the old app. Remove the old app once. If you have a key in the app, back it up first: removing the app deletes the key, and files locked to you can then never be opened.</p><ol class="steps"><li>In the old app, open {{Keys}}, tap {{Back up private key}} and keep the file outside the app.</li><li>Remove the old app, then install the new download.</li><li>On {{Keys}}, tap {{Restore a backup}}, then add your people again.</li></ol></div>
<div data-p="windows mac android"><div class="warn"><b>Why does my device warn me?</b><span data-p="windows mac">The installer has no publisher certificate from Microsoft or Apple yet. The warning does not mean a virus was found, but nobody has vouched for the file either, so only download it from our page.</span><span data-p="android">The app is not in the Play Store yet, so only download it from our page.</span></div></div>` } },

{ id: "screen", g: "start", mood: "look",
th: { t: "ทัวร์หน้าจอ", s: "รู้จักแต่ละหน้าในหนึ่งนาที", b: `
<h2>เมนูหลัก</h2><p>เมนูอยู่<span data-p="windows mac linux">ทางซ้าย</span><span data-p="android">ด้านล่าง</span>ของจอ</p><ul>
<li>{{ไฟล์}} ดูโฟลเดอร์ในเครื่อง เลือกไฟล์จากตรงนี้ได้เลย</li><li>{{บีบอัด}} รวมไฟล์ ย่อขนาด และล็อก</li><li>{{เปิดไฟล์}} ดูข้างในไฟล์บีบอัดแล้วแตกออกมา</li><li>{{ลดขนาดรูป}} ทำให้รูปเล็กลงทีละหลายรูป</li><li>{{กุญแจ}} กุญแจของคุณและรายชื่อผู้รับ</li><li>{{ตั้งค่า}} อัปเดต แอพหลักสำหรับเปิดไฟล์บีบอัด ภาษา และหน้าตาของแอพ</li></ul>
<h2>อะไรอยู่ตรงไหน</h2><div data-demo="tour"></div>` },
en: { t: "Tour of the screen", s: "What each page is for, in a minute", b: `
<h2>The main menu</h2><p>The menu is <span data-p="windows mac linux">on the left</span><span data-p="android">at the bottom</span> of the screen.</p><ul>
<li>{{Files}} shows the folders on your device. You can pick files right there.</li><li>{{Compress}} bundles files, makes them smaller and locks them.</li><li>{{Open}} looks inside an archive and extracts it.</li><li>{{Pictures}} makes many pictures smaller at once.</li><li>{{Keys}} holds your key and your list of people.</li><li>{{Settings}} has updates, the main app for archives, the language and the look of the app.</li></ul>
<h2>What is where</h2><div data-demo="tour"></div>` } },

{ id: "folders", g: "daily", mood: "open",
th: { t: "เปิดดูโฟลเดอร์", s: "หาไฟล์ในเครื่อง แล้วสั่งบีบอัดหรือแตกไฟล์จากตรงนั้น", b: `
<div data-p="android"><h2>ดูไฟล์บน Android</h2><p>เปิดแอพครั้งแรก แตะ {{อนุญาต}} แล้วให้สิทธิ์เข้าถึงไฟล์ทั้งหมด จากนั้นรายการไฟล์จะขึ้นทุกครั้งที่เปิดแอพ แตะเพื่อเปิด แตะค้างเพื่อเลือก ถ้าไม่อยากให้สิทธิ์นี้ แตะ {{เลือกไฟล์เอง}} แล้วเลือกจากตัวเลือกไฟล์ของเครื่อง</p></div>
<div data-p="windows mac linux"><h2>ไปมาระหว่างโฟลเดอร์</h2><p>เปิดแอพแล้วจะเจอหน้า {{ไฟล์}} ก่อน แสดงโฟลเดอร์ในเครื่องของคุณ</p><ul><li>ดับเบิลคลิกโฟลเดอร์เพื่อเข้าไป ดับเบิลคลิกไฟล์บีบอัดเพื่อดูข้างใน ส่วนไฟล์อื่นจะเปิดด้วยโปรแกรมของมันเอง</li><li>เลือกโฟลเดอร์หรือไดรฟ์จากแถบ {{ตำแหน่ง}} ทางซ้าย หรือพิมพ์เส้นทางในช่องด้านบน</li><li>กดหัวคอลัมน์เพื่อเรียงตามชื่อ ขนาด ชนิด หรือวันที่</li><li>พิมพ์ในช่อง {{ค้นหาในโฟลเดอร์นี้}} เพื่อหาไฟล์จากชื่อ</li></ul>
<figure class="pic" data-shot="folders" data-alt="หน้าไฟล์ เลือกโฟลเดอร์ภาพถ่ายไว้หนึ่งรายการ"></figure>
<h2>เลือกไฟล์แล้วสั่งงาน</h2><ol class="steps"><li>คลิกเพื่อเลือก กด <kbd><span data-p="windows linux">Ctrl</span><span data-p="mac">⌘</span></kbd> ค้างไว้เพื่อเลือกเพิ่มทีละรายการ หรือ <kbd>Shift</kbd> เพื่อเลือกเป็นช่วง</li><li>กด {{บีบอัด}} {{แตกไฟล์}} หรือ {{ลดขนาดรูป}} ด้านบน หรือคลิกขวาเพื่อเปิดเมนู</li></ol>
<h2>ปุ่มลัด</h2><div data-keys></div></div>
<div data-p="windows"><h2>สั่งจากคลิกขวาใน Windows</h2><p>ไม่ต้องเปิดแอพก่อนก็ได้ คลิกขวาที่ไฟล์ใน File Explorer แล้วเลือก {{บีบอัดด้วย IngUn Compress}} หรือ {{แตกไฟล์ด้วย IngUn Compress}} ถ้าเป็นไฟล์บีบอัด</p><ul><li>บน Windows 11 ให้กด {{Show more options}} ก่อน</li><li>ถ้าเลือกหลายไฟล์ ให้ใช้ {{Send to}} แล้วเลือก {{IngUn Compress}}</li></ul></div>` },
en: { t: "Browse your folders", s: "Find files on your device, then compress or extract them there", b: `
<div data-p="android"><h2>Your files on Android</h2><p>The first time, tap {{Allow}} and give access to all files. From then on the app opens with your files. Tap one to open it, or press and hold to select. If you would rather not, tap {{Pick files instead}} and use your device’s own file picker.</p></div>
<div data-p="windows mac linux"><h2>Moving between folders</h2><p>The app starts on {{Files}}, which shows the folders on your computer.</p><ul><li>Double-click a folder to enter it, or an archive to look inside. Other files open in their own program.</li><li>Choose a folder or drive from {{Places}} on the left, or type a path in the box at the top.</li><li>Press a column heading to sort by name, size, type or date.</li><li>Type in {{Search this folder}} to find a file by name.</li></ul>
<figure class="pic" data-shot="folders" data-alt="The Files page, in Thai, with one folder selected"></figure>
<h2>Pick files, then act</h2><ol class="steps"><li>Click to select. Hold <kbd><span data-p="windows linux">Ctrl</span><span data-p="mac">⌘</span></kbd> to add one at a time, or <kbd>Shift</kbd> to take a range.</li><li>Press {{Compress}}, {{Extract}} or {{Pictures}} at the top, or right-click for a menu.</li></ol>
<h2>Shortcuts</h2><div data-keys></div></div>
<div data-p="windows"><h2>Right-click in Windows</h2><p>You do not need to open the app first. Right-click a file in File Explorer and choose the IngUn Compress item to compress it, or to extract it if it is an archive.</p><ul><li>On Windows 11, press {{Show more options}} first.</li><li>For several files, use {{Send to}} and choose {{IngUn Compress}}.</li></ul></div>` } },

{ id: "compress", g: "daily", mood: "happy",
th: { t: "บีบอัดไฟล์", s: "รวมหลายไฟล์เป็นไฟล์เดียวที่เล็กลง ไฟล์เดิมไม่ถูกแก้ไข", b: `
<h2>ทำทีละขั้น</h2><ol class="steps"><li>เปิดหน้า {{บีบอัด}} แล้วกด {{เพิ่มไฟล์}}<span data-p="windows mac linux"> หรือ {{เพิ่มโฟลเดอร์}} จะลากมาวางก็ได้</span></li><li>ที่ {{การป้องกัน}} เลือก {{ไม่ล็อก}} {{รหัสผ่าน}} หรือ {{ส่งให้คนเดียว}}</li><li>เลือก {{รูปแบบไฟล์}} และ {{ระดับการบีบอัด}}</li><li>ตั้ง {{ชื่อไฟล์}}<span data-p="windows mac linux"> ปกติจะบันทึกไว้ข้างไฟล์เดิม กด {{เลือกโฟลเดอร์}} ถ้าอยากเก็บที่อื่น</span></li><li>กด {{บีบอัด}} หรือ {{บีบอัดและล็อก}}</li></ol>
<p data-p="android">ไฟล์ที่ได้อยู่ใน Download/IngUn Compress แตะ {{ส่งต่อ}} เพื่อส่งไปแอพอื่นได้ทันที</p>
<figure class="pic" data-shot="compress" data-alt="หน้าบีบอัดไฟล์ พร้อมตัวเลือกการป้องกัน"></figure>
<h2>เลือกรูปแบบไหนดี</h2><div class="wide"><table><tr><th>รูปแบบ</th><th>เหมาะกับ</th></tr><tr><td>.zip</td><td>ส่งให้ใครก็ได้ เปิดได้แทบทุกเครื่อง</td></tr><tr><td>.7z</td><td>อยากได้ไฟล์เล็กกว่า ZIP</td></tr><tr><td>.ingun</td><td>ไฟล์ที่ต้องล็อก และอีกฝ่ายมีแอพนี้</td></tr><tr><td>.tar.gz .tar.xz .tar.zst</td><td>งานบน Linux และ Mac</td></tr></table></div>
<div data-demo="choose"></div>
<h2>ทำไมบางไฟล์แทบไม่เล็กลง</h2><p>JPG, MP4, MP3 และ PDF ส่วนใหญ่ถูกบีบมาแล้ว บีบซ้ำจึงลดได้น้อย ถ้าเป็นรูป ให้ใช้<a href="#images">หน้าลดขนาดรูป</a>แทน</p>` },
en: { t: "Compress files", s: "Bundle many files into one smaller file. Your originals stay as they are", b: `
<h2>Step by step</h2><ol class="steps"><li>Open {{Compress}} and press {{Add files}}<span data-p="windows mac linux"> or {{Add folder}}. You can also drop them in</span>.</li><li>Under {{Protection}}, choose {{None}}, {{Password}} or {{One person}}.</li><li>Choose the {{Format}} and {{Compression}}.</li><li>Type a {{File name}}.<span data-p="windows mac linux"> The result is saved next to the original unless you press {{Choose a folder}}.</span></li><li>Press {{Compress}} or {{Compress and lock}}.</li></ol>
<p data-p="android">The result is in Download/IngUn Compress. Tap {{Share}} to send it straight to another app.</p>
<figure class="pic" data-shot="compress" data-alt="The Compress page, in Thai, with the protection choices"></figure>
<h2>Which format?</h2><div class="wide"><table><tr><th>Format</th><th>Good for</th></tr><tr><td>.zip</td><td>Anyone. Opens almost anywhere</td></tr><tr><td>.7z</td><td>Smaller files than ZIP</td></tr><tr><td>.ingun</td><td>Locked files, when the other side has this app</td></tr><tr><td>.tar.gz .tar.xz .tar.zst</td><td>Work on Linux and Mac</td></tr></table></div>
<div data-demo="choose"></div>
<h2>Why some files hardly shrink</h2><p>JPG, MP4, MP3 and most PDF files are already compressed, so packing them again saves little. For photos, use <a href="#images">Pictures</a> instead.</p>` } },

{ id: "open", g: "daily", mood: "look",
th: { t: "เปิดและแตกไฟล์", s: "ดูข้างในก่อน แล้วแตกทั้งหมดหรือเฉพาะที่ต้องการ", b: `
<h2>ทำทีละขั้น</h2><ol class="steps"><li>เปิดหน้า {{เปิดไฟล์}} แล้วกด {{เลือกไฟล์}}<span data-p="windows mac linux"> หรือลากไฟล์มาวาง</span></li><li>ถ้าไฟล์ล็อกอยู่ ใส่รหัสผ่านหรือปลดล็อกกุญแจของคุณ</li><li>ถ้าอยากเก็บที่อื่น กด {{เลือกโฟลเดอร์}} ใต้ {{บันทึกที่}} ถ้าไม่เลือก ไฟล์จะอยู่<span data-p="windows mac linux">ข้างไฟล์บีบอัด</span><span data-p="android">ใน Download/IngUn Compress</span></li><li>กด {{แตกทั้งหมด}} หรือติ๊กเฉพาะที่ต้องการแล้วกด {{แตกที่เลือก}}</li></ol>
<p data-p="windows mac android">ถ้าในเครื่องมี <a href="https://ingun-explorer.vercel.app/" target="_blank" rel="noopener">IngUn Explorer</a> กด {{เปิดใน IngUn Explorer}} เพื่อดูไฟล์ที่ได้ต่อได้ทันที<span data-p="android"> ปุ่มนี้ไม่ขึ้นถ้าเลือกโฟลเดอร์เองโดยไม่ได้ให้สิทธิ์เข้าถึงไฟล์ทั้งหมด</span></p>
<figure class="pic" data-shot="inside" data-alt="ดูรายชื่อไฟล์ข้างในก่อนแตกออกมา"></figure>
<h2>เปิดอะไรได้บ้าง</h2><p>ZIP, 7Z, RAR, TAR, GZ, BZ2, XZ, ZST และ .ingun ส่วน RAR เปิดได้อย่างเดียว สร้างไม่ได้</p>
<h2>ไฟล์ที่แบ่งเป็นหลายส่วน</h2><p>วางทุกส่วนไว้ในโฟลเดอร์เดียวกันก่อน แล้วเปิดส่วนแรก</p>
<div class="warn"><b>ก่อนเปิดไฟล์จากคนแปลกหน้า</b>แอพแตกไฟล์ให้ แต่ไม่ได้ตรวจไวรัส ถ้าไม่ได้รอไฟล์นี้อยู่ ถามผู้ส่งก่อนเปิด</div>` },
en: { t: "Open and extract", s: "Look inside first, then take everything or just what you need", b: `
<h2>Step by step</h2><ol class="steps"><li>Go to {{Open}} and press {{Choose a file}}<span data-p="windows mac linux">, or drop one in</span>.</li><li>If it is locked, type the password or unlock your key.</li><li>To keep the files somewhere else, press {{Choose a folder}} under {{Save to}}. Otherwise they go <span data-p="windows mac linux">beside the archive</span><span data-p="android">to Download/IngUn Compress</span>.</li><li>Press {{Extract all}}, or tick the ones you want and press {{Extract selected}}.</li></ol>
<p data-p="windows mac android">If you have <a href="https://ingun-explorer.vercel.app/" target="_blank" rel="noopener">IngUn Explorer</a>, press {{Open in IngUn Explorer}} to see the result there.<span data-p="android"> The button is missing if you chose a folder yourself without allowing access to all files.</span></p>
<figure class="pic" data-shot="inside" data-alt="See the files inside before you extract them, shown in Thai"></figure>
<h2>What it can open</h2><p>ZIP, 7Z, RAR, TAR, GZ, BZ2, XZ, ZST and .ingun. RAR files can be opened but not created.</p>
<h2>Archives in several parts</h2><p>Put every part in the same folder first, then open the first one.</p>
<div class="warn"><b>Before you open a stranger’s file</b>The app extracts files but does not scan for viruses. If you were not expecting it, ask the sender first.</div>` } },

{ id: "images", g: "daily", mood: "wink",
th: { t: "ลดขนาดรูป", s: "ย่อทีละหลายรูป ให้ส่งและเก็บได้ง่ายขึ้น", b: `
<h2>ทำทีละขั้น</h2><ol class="steps"><li>เปิดหน้า {{ลดขนาดรูป}} แล้วกด {{เพิ่มรูป}}</li><li>ที่ {{บันทึกเป็น}} เลือกแบบเดิม JPG, PNG หรือ WebP</li><li>ปรับ {{คุณภาพ}} และ {{ด้านยาวสุด}} ถ้าต้องการให้เล็กลงอีก</li><li>กด {{ลดขนาด}}</li></ol>
<figure class="pic" data-shot="images" data-alt="หน้าลดขนาดรูป พร้อมตัวเลือกก่อนบันทึก"></figure>
<h2>เลือกชนิดไฟล์</h2><p>รูปถ่ายใช้ WebP หรือ JPG จะเล็กลงมาก ส่วน PNG เก็บภาพครบทุกจุด จึงเหมาะกับโลโก้หรือภาพหน้าจอ ภาพเคลื่อนไหวจะถูกข้ามไว้ และ HEIC กับ AVIF ยังย่อไม่ได้</p>
<h2>ข้อมูลกล้องและพิกัด</h2><p>ปกติแอพจะลบข้อมูลที่บอกว่ารูปถ่ายที่ไหนออกให้ ถ้าอยากเก็บไว้ ให้เปิด {{เก็บข้อมูลกล้องและพิกัด}}</p>` },
en: { t: "Shrink pictures", s: "Make many pictures smaller at once, so they are easier to send and keep", b: `
<h2>Step by step</h2><ol class="steps"><li>Open {{Pictures}} and press {{Add pictures}}.</li><li>Under {{Save as}}, keep the same type or choose JPG, PNG or WebP.</li><li>Change {{Quality}} and {{Longest side}} to go smaller still.</li><li>Press {{Make smaller}}.</li></ol>
<figure class="pic" data-shot="images" data-alt="The Pictures page, in Thai, with the choices before saving"></figure>
<h2>Choosing a type</h2><p>Photos shrink most as WebP or JPG. PNG keeps every pixel, which suits logos and screenshots. Animated pictures are left alone, and HEIC and AVIF cannot be shrunk yet.</p>
<h2>Camera details and location</h2><p>The app normally removes details that tell where a photo was taken. To keep them, turn on {{Keep camera details and location}}.</p>` } },

{ id: "password", g: "lock", mood: "wow",
th: { t: "ล็อกด้วยรหัสผ่าน", s: "ใครรู้รหัสก็เปิดได้ จึงต้องตั้งรหัสให้ดี", b: `
<h2>ทำทีละขั้น</h2><ol class="steps"><li>ในหน้า {{บีบอัด}} เลือก {{รหัสผ่าน}} ที่ {{การป้องกัน}}</li><li>พิมพ์รหัสสองครั้ง หรือกด {{สุ่มรหัสผ่าน}} แอพจะคัดลอกรหัสไว้ให้</li><li>เก็บรหัสไว้ในที่ปลอดภัย แล้วกด {{บีบอัดและล็อก}}</li></ol>
<figure class="pic" data-shot="password" data-alt="เลือกรหัสผ่าน แล้วพิมพ์สองครั้งหรือกดสุ่ม"></figure>
<div data-demo="password"></div>
<h2>แต่ละรูปแบบซ่อนอะไร</h2><div class="wide"><table><tr><th>รูปแบบ</th><th>รายชื่อไฟล์ข้างใน</th></tr><tr><td>.ingun</td><td>ซ่อน</td></tr><tr><td>.7z</td><td>ซ่อน</td></tr><tr><td>.zip</td><td>ยังมองเห็น</td></tr></table></div><p>ZIP ที่ล็อกไว้ใช้ AES-256 ผู้รับเปิดด้วย 7-Zip หรือ WinRAR ได้</p>
<div class="warn"><b>ลืมแล้วกู้ไม่ได้</b>ไม่มีใครเปิดไฟล์ให้ได้ รวมถึงเราด้วย และอย่าส่งรหัสในอีเมลฉบับเดียวกับไฟล์</div>` },
en: { t: "Lock with a password", s: "Anyone who knows it can open the file, so choose it well", b: `
<h2>Step by step</h2><ol class="steps"><li>On {{Compress}}, choose {{Password}} under {{Protection}}.</li><li>Type it twice, or press {{Generate one}}. The app copies the new password for you.</li><li>Keep it somewhere safe, then press {{Compress and lock}}.</li></ol>
<figure class="pic" data-shot="password" data-alt="Choose Password, then type it twice or generate one, shown in Thai"></figure>
<div data-demo="password"></div>
<h2>What each format hides</h2><div class="wide"><table><tr><th>Format</th><th>The list of files inside</th></tr><tr><td>.ingun</td><td>Hidden</td></tr><tr><td>.7z</td><td>Hidden</td></tr><tr><td>.zip</td><td>Still visible</td></tr></table></div><p>A locked ZIP uses AES-256. The other person can open it with 7-Zip or WinRAR.</p>
<div class="warn"><b>A forgotten password is gone</b>Nobody can open the file for you, and that includes us. Never send the password in the same email as the file.</div>` } },

{ id: "keys", g: "lock", mood: "open",
th: { t: "สร้างและแลกกุญแจ", s: "ทำครั้งเดียว แล้วส่งไฟล์ลับหากันได้โดยไม่ต้องบอกรหัส", b: `
<h2>กุญแจสองดอกต่างกันอย่างไร</h2><p><b>กุญแจสาธารณะ</b> แจกได้ คนอื่นใช้ล็อกไฟล์ถึงคุณ ส่วน <b>กุญแจส่วนตัว</b> ใช้เปิดไฟล์ เก็บไว้กับตัวและห้ามส่งให้ใคร</p>
<h2>สร้างกุญแจของคุณ</h2><ol class="steps"><li>เปิดหน้า {{กุญแจ}} แล้วกด {{สร้างกุญแจ}}</li><li>ใส่ {{ชื่อของคุณ}} พิมพ์ {{รหัสผ่านของกุญแจ}} สองครั้ง แล้วกด {{สร้าง}}</li><li>กด {{สำรองกุญแจส่วนตัว}} แล้ว {{บันทึกไฟล์สำรอง}} เก็บไว้ในที่ปลอดภัย เช่น แฟลชไดรฟ์</li></ol>
<figure class="pic" data-shot="keys" data-alt="หน้ากุญแจและผู้รับ มีรหัสตรวจสอบของกุญแจ"></figure>
<h2>แลกกุญแจกับอีกคน</h2><ol class="steps"><li><span data-p="windows mac linux">กด {{บันทึกกุญแจสาธารณะ}} แล้วส่งไฟล์ .ingunpub</span><span data-p="android">แตะ {{ส่งกุญแจสาธารณะ}} แล้วเลือกแอพที่จะส่ง</span> หรือกด {{คัดลอกเป็นข้อความ}} แล้ววางในแชต</li><li>เมื่อได้กุญแจของเขา กด {{เพิ่มจากไฟล์}} หรือ {{เพิ่มจากข้อความ}}</li><li>โทรหากัน แล้วอ่าน {{รหัสตรวจสอบ}} ถ้าตรงกันค่อยกด {{เพิ่ม}}</li></ol>
<figure class="pic" data-shot="keyadd" data-alt="ก่อนกดเพิ่ม ให้เทียบรหัสตรวจสอบกับเจ้าของกุญแจ"></figure>
<div data-demo="code"></div>
<h2>ย้ายเครื่องหรือลงแอพใหม่</h2><p>กด {{นำเข้ากุญแจสำรอง}} เลือกไฟล์ที่เคยสำรองไว้ ใส่รหัสผ่านของกุญแจตอนที่สำรอง แล้วกด {{ปลดล็อก}} ปุ่มนี้มีเฉพาะตอนที่เครื่องยังไม่มีกุญแจ จึงควรนำเข้าก่อนสร้างกุญแจใหม่</p>
<div class="warn"><b>ไม่มีไฟล์สำรอง ก็ไม่มีทางกู้</b>ถ้าเครื่องหายหรือลบแอพ ไฟล์ที่ล็อกถึงคุณจะเปิดไม่ได้อีก สำรองกุญแจวันนี้เลย</div>` },
en: { t: "Make and swap keys", s: "Do it once, then send private files without passing on passwords", b: `
<h2>Two keys, two jobs</h2><p>Give your <b>public key</b> to others. They use it to lock files for you. Your <b>private key</b> opens them. Keep it to yourself and never send it to anyone.</p>
<h2>Create your key</h2><ol class="steps"><li>Open {{Keys}} and press {{Create a key}}.</li><li>Enter {{Your name}}, type a {{Key password}} twice and press {{Create}}.</li><li>Press {{Back up private key}}, then {{Save the backup}}, and keep it somewhere safe, such as a USB stick.</li></ol>
<figure class="pic" data-shot="keys" data-alt="The Keys page, in Thai, with the check code"></figure>
<h2>Swap keys with someone</h2><ol class="steps"><li><span data-p="windows mac linux">Press {{Save my public key}} and send the .ingunpub file</span><span data-p="android">Tap {{Send my public key}} and choose an app</span>, or press {{Copy as text}} and paste it in a chat.</li><li>When you get theirs, press {{Add from file}} or {{Add from text}}.</li><li>Call each other and read out the {{Check code}}. Press {{Add}} only if it matches.</li></ol>
<figure class="pic" data-shot="keyadd" data-alt="Compare the check code with the owner before you press Add, shown in Thai"></figure>
<div data-demo="code"></div>
<h2>New device or reinstalled app</h2><p>Press {{Restore a backup}} choose the file you saved, type the password the key had at that time and press {{Unlock}}. The button is there only while the device has no key, so restore before you create a new one.</p>
<div class="warn"><b>No backup, no way back</b>If the device is lost or the app removed, files locked for you can never be opened again. Make a backup today.</div>` } },

{ id: "person", g: "lock", mood: "happy",
th: { t: "ส่งให้คนเดียว", s: "ล็อกให้เปิดได้แค่คุณกับผู้รับ", b: `
<p>ก่อนเริ่ม ทั้งสองคนต้อง<a href="#keys">สร้างและแลกกุญแจ</a>กันแล้ว</p>
<h2>ล็อกไฟล์</h2><ol class="steps"><li>ในหน้า {{บีบอัด}} เพิ่มไฟล์ แล้วเลือก {{ส่งให้คนเดียว}}</li><li>เลือก {{ผู้รับ}}</li><li>ตั้งชื่อที่ไม่บอกเนื้อหา เพราะคนอื่นเห็นชื่อไฟล์นี้ในอีเมล</li><li>กด {{บีบอัดและล็อก}} จะได้ไฟล์ .ingun</li></ol>
<figure class="pic" data-shot="person" data-alt="เลือกส่งให้คนเดียว แล้วเลือกผู้รับ"></figure>
<h2>เปิดไฟล์ที่ล็อกถึงคุณ</h2><ol class="steps"><li>เปิดไฟล์ .ingun ในแอพ แล้วปลดล็อกกุญแจของคุณ</li><li>แตกไฟล์ แล้วดูว่าแอพบอกว่าผู้ส่งคือใคร</li></ol>
<ul><li><b>ยืนยันด้วยกุญแจแล้ว</b> มาจากคนในรายชื่อของคุณจริง</li><li><b>ไม่รู้จักผู้ส่งรายนี้</b> ไฟล์ไม่ถูกแก้ไข แต่ให้โทรเทียบรหัสตรวจสอบก่อนเชื่อถือ</li><li><b>ยืนยันผู้ส่งไม่ได้</b> ไฟล์อาจถูกปลอม แอพจะไม่แตกไฟล์ให้</li></ul>
<div class="tip"><b>ผู้ส่งก็เปิดได้</b>ไฟล์แต่ละไฟล์เปิดได้สองคน คือผู้รับกับคุณที่เป็นผู้ส่ง</div>` },
en: { t: "Lock for one person", s: "Only you and the recipient can open it", b: `
<p>First, both of you need to have <a href="#keys">made and swapped keys</a>.</p>
<h2>Lock a file</h2><ol class="steps"><li>On {{Compress}}, add files and choose {{One person}}.</li><li>Choose the {{Recipient}}.</li><li>Pick a file name that gives nothing away, because it is visible in the email.</li><li>Press {{Compress and lock}}. You get an .ingun file.</li></ol>
<figure class="pic" data-shot="person" data-alt="Choose one person, then the recipient, shown in Thai"></figure>
<h2>Open a file locked for you</h2><ol class="steps"><li>Open the .ingun file in the app and unlock your key.</li><li>Extract it, and look at who the app says sent it.</li></ol>
<ul><li><b>Confirmed by their key</b> means it really came from that person in your list.</li><li><b>Unknown sender</b> means the file is unchanged, but call and compare the check code before you trust it.</li><li><b>The sender could not be confirmed</b> means the file may be forged. The app extracts nothing.</li></ul>
<div class="tip"><b>The sender can open it too</b>Each file opens for two people: the recipient, and you as the sender.</div>` } },

{ id: "email", g: "lock", mood: "wink",
th: { t: "ส่งทางอีเมล", s: "แนบไฟล์ได้อย่างสบายใจ ถ้าล็อกก่อนส่ง", b: `
<h2>ขั้นตอน</h2><ol class="steps"><li>ล็อกไฟล์แบบ<a href="#person">ส่งให้คนเดียว</a> หรือใช้<a href="#password">รหัสผ่าน</a></li><li>ตรวจขนาด ถ้าเกิน 18 MB อีเมลหลายเจ้าอาจไม่รับ</li><li>แนบไฟล์ส่งตามปกติ ใช้หัวเรื่องที่ไม่บอกเนื้อหา</li><li>ถ้าล็อกด้วยรหัสผ่าน ให้บอกรหัสทางโทรศัพท์หรือแชต</li></ol>
<div data-demo="mail"></div>
<h2>คนอื่นยังเห็นอะไร</h2><p>ผู้ส่ง ผู้รับ หัวเรื่อง ข้อความในอีเมล ชื่อไฟล์แนบ และขนาดโดยประมาณ การล็อกไฟล์ซ่อนสิ่งเหล่านี้ไม่ได้</p>
<h2>อีเมลไม่ยอมให้แนบ</h2><p>บางเจ้าบล็อกไฟล์ที่ล็อกไว้เพราะตรวจไวรัสไม่ได้ ให้ฝากไฟล์ .ingun ไว้ในพื้นที่เก็บไฟล์ออนไลน์ แล้วส่งลิงก์แทน ไฟล์ยังล็อกอยู่เหมือนเดิม</p>` },
en: { t: "Send by email", s: "Attach files with peace of mind, if you lock them first", b: `
<h2>Steps</h2><ol class="steps"><li>Lock the file <a href="#person">for one person</a>, or with a <a href="#password">password</a>.</li><li>Check the size. Over 18 MB, many email services refuse it.</li><li>Attach and send as usual, with a subject that gives nothing away.</li><li>If you used a password, pass it on by phone or chat.</li></ol>
<div data-demo="mail"></div>
<h2>What others can still see</h2><p>The sender, recipient, subject, message text, attachment name and approximate size. Locking the file cannot hide these.</p>
<h2>If your email refuses the file</h2><p>Some services block locked files because they cannot scan them for viruses. Put the .ingun file in online storage and send the link instead. It stays locked just the same.</p>` } },

{ id: "settings", g: "help", mood: "open",
th: { t: "ตั้งค่าและอัปเดต", s: "รุ่นใหม่ แอพหลัก ภาษา และหน้าตาของแอพ", b: `
<h2>อัปเดตแอพ</h2><p>แอพตรวจหารุ่นใหม่วันละครั้งเมื่อเปิด ถ้ามี จะเห็นแถบด้านบน กด {{อัปเดต}} ได้เลย หรือกด {{ตรวจหารุ่นใหม่}} ในหน้า {{ตั้งค่า}} ถ้าไม่อยากให้ตรวจเอง ให้ปิด {{ตรวจหารุ่นใหม่อัตโนมัติ}}</p><p data-p="windows">แอพจะปิดแล้วเปิดรุ่นใหม่ให้เอง ส่วนรุ่นพกพาต้องโหลดใหม่จากเว็บ</p><p data-p="mac">แอพจะปิดแล้วเปิดรุ่นใหม่ให้เอง ถ้า Mac ไม่ให้แก้แอพ จะเปิดตัวติดตั้งขึ้นมา ให้ลากแอพใส่ Applications เหมือนครั้งแรก</p><p data-p="linux">AppImage จะปิดแล้วเปิดรุ่นใหม่ให้เอง ส่วน .deb และ .rpm ต้องโหลดใหม่จากเว็บ</p><p data-p="android">Android อาจให้ยืนยันการติดตั้ง ติดตั้งเสร็จแล้วให้เปิดแอพอีกครั้ง</p><p data-p="windows mac android">รุ่น 1.1.0 ยังอัปเดตเองไม่ได้ ให้โหลดรุ่นใหม่จาก<a href="index.html#download">หน้าดาวน์โหลด</a>มาติดตั้งทับหนึ่งครั้ง</p>
<h2>ตั้งเป็นแอพหลักสำหรับเปิดไฟล์บีบอัด</h2><p data-p="windows">ในหน้า {{ตั้งค่า}} กด {{ตั้งเป็นแอพหลัก}} Windows จะเปิดหน้าตั้งค่าของระบบ ให้เลือก IngUn Compress แล้วเปลี่ยนนามสกุลที่ต้องการ เช่น .zip หรือ .rar รุ่นพกพาไม่มีส่วนนี้</p><p data-p="mac">ในหน้า {{ตั้งค่า}} กด {{ตั้งเป็นแอพหลัก}} macOS รุ่นใหม่อาจให้ยืนยันทีละนามสกุล</p><p data-p="linux">ในหน้า {{ตั้งค่า}} กด {{ตั้งเป็นแอพหลัก}} เปลี่ยนให้ทันทีเฉพาะบัญชีของคุณ</p><p data-p="android">ในหน้า {{ตั้งค่า}} แตะ {{ตั้งเป็นแอพหลัก}} ข้างนามสกุลที่ต้องการ เลือก IngUn Compress แล้วแตะ {{ทุกครั้ง}} ถ้ามีแอพอื่นเป็นแอพหลักอยู่ ให้แตะ {{ล้างค่าแอพเดิม}} แล้วล้างค่าเริ่มต้นของแอพนั้นก่อน</p>
<h2>เปลี่ยนภาษา</h2><p>เปิด {{ตั้งค่า}} แล้วเลือก {{ภาษา}} ไทยหรืออังกฤษ</p>
<h2>โทนมืดและสว่าง</h2><p>ที่ {{หน้าตา}} เลือก {{ตามระบบ}} {{สว่าง}} หรือ {{มืด}}</p>
<h2>ข้อมูลของคุณ</h2><p>แอพทำงานในเครื่องทั้งหมด ไม่ส่งไฟล์ รหัสผ่าน หรือกุญแจออกไปไหน ใช้อินเทอร์เน็ตเฉพาะตอนตรวจและโหลดรุ่นใหม่ กุญแจที่ปลดล็อกไว้จะล็อกเองเมื่อไม่ใช้ 15 นาที</p>` },
en: { t: "Settings and updates", s: "New versions, the main app for archives, language and look", b: `
<h2>Update the app</h2><p>The app looks for a new version once a day when it opens. If there is one, a bar at the top says so: press {{Update}}. You can also press {{Check for updates}} in {{Settings}}, or turn off {{Look for new versions automatically}}.</p><p data-p="windows">The app closes and opens again in the new version. The portable version has to be downloaded again from this site.</p><p data-p="mac">The app closes and opens again in the new version. If your Mac does not allow that, the installer opens: drag the app to Applications as you did the first time.</p><p data-p="linux">The AppImage closes and opens again in the new version. The .deb and .rpm have to be downloaded again from this site.</p><p data-p="android">Android may ask you to confirm. Open the app again afterwards.</p><p data-p="windows mac android">Version 1.1.0 cannot update itself. Get the new one from the <a href="index.html#download">download page</a> and install it over the old one, once.</p>
<h2>Make it the main app for archives</h2><p data-p="windows">In {{Settings}}, press {{Make this the main app}}. Windows opens its own settings: choose IngUn Compress there and change the types you want, such as .zip or .rar. The portable version does not have this.</p><p data-p="mac">In {{Settings}}, press {{Make this the main app}}. Newer versions of macOS may ask you to confirm each type.</p><p data-p="linux">In {{Settings}}, press {{Make this the main app}}. It changes at once, for your account only.</p><p data-p="android">In {{Settings}}, tap {{Make this the main app}} beside a type, choose IngUn Compress, then tap {{Always}}. If another app is the main one, tap {{Clear the other app}} and clear its defaults first.</p>
<h2>Change the language</h2><p>Open {{Settings}} and choose Thai or English under {{Language}}.</p>
<h2>Dark and light</h2><p>Under {{Appearance}}, choose {{System}}, {{Light}} or {{Dark}}.</p>
<h2>Your data</h2><p>Everything happens on your device. No file, password or key is sent anywhere. The internet is used only to look for and download new versions. An unlocked key locks itself after 15 minutes without use.</p>` } },

{ id: "help", g: "help", mood: "look",
th: { t: "แก้ปัญหา", s: "เจอข้อความนี้ ทำอย่างไรต่อ", b: `
<h2>เปิดไฟล์ไม่ได้</h2>
<details><summary>รหัสผ่านไม่ถูกต้อง</summary><div><p>ตรวจภาษาแป้นพิมพ์และตัวพิมพ์ใหญ่ กดแสดงรหัสเพื่อดูที่พิมพ์ไป ถ้ายังไม่ได้ ให้ถามผู้ส่งอีกครั้ง</p></div></details>
<details><summary>ไฟล์นี้ไม่ได้ล็อกถึงกุญแจของคุณ</summary><div><p>ผู้ส่งอาจเลือกผู้รับผิดคน หรือใช้กุญแจเก่าของคุณ ส่งกุญแจสาธารณะอันปัจจุบันให้เขาแล้วขอไฟล์ใหม่ ถ้าเพิ่งเปลี่ยนเครื่อง ให้นำเข้ากุญแจสำรองก่อน</p></div></details>
<details><summary>ยืนยันผู้ส่งไม่ได้</summary><div><p>ไฟล์อาจถูกแก้ไขหรือปลอม อย่าใช้ไฟล์นั้น โทรถามผู้ส่งแล้วขอส่งใหม่</p></div></details>
<details><summary>ไฟล์เสียหายหรือมาไม่ครบ</summary><div><p>ดาวน์โหลดใหม่อีกครั้ง ถ้ายังเป็นอยู่ ให้ผู้ส่งบีบอัดแล้วส่งมาใหม่</p></div></details>
<details><summary>ขาดไฟล์ส่วนอื่นของชุดนี้</summary><div><p>วางไฟล์ทุกส่วนไว้ในโฟลเดอร์เดียวกัน แล้วเปิดส่วนแรกอีกครั้ง</p></div></details>
<h2>บันทึกไฟล์ไม่ได้</h2>
<details><summary>ไม่มีสิทธิ์ใช้ไฟล์หรือโฟลเดอร์นี้</summary><div><p>เลือกที่บันทึกอื่น เช่น โฟลเดอร์ดาวน์โหลดหรือเอกสาร</p></div></details>
<details><summary>พื้นที่ในเครื่องไม่พอ</summary><div><p>ลบไฟล์ที่ไม่ใช้ หรือบันทึกลงไดรฟ์อื่น แล้วลองใหม่</p></div></details>
<h2>เรื่องกุญแจ</h2>
<details><summary>ลืมรหัสผ่านของกุญแจ</summary><div><p>กู้ไม่ได้ ถ้ายังมีไฟล์สำรองที่ใช้รหัสเก่าซึ่งจำได้ ให้นำเข้าไฟล์นั้นบนเครื่องที่ยังไม่มีกุญแจ ถ้าไม่มี ต้องสร้างกุญแจใหม่ และไฟล์ที่ล็อกถึงกุญแจเก่าจะเปิดไม่ได้</p></div></details>
<details><summary>คิดว่ากุญแจส่วนตัวหลุด</summary><div><p>สร้างกุญแจใหม่ แล้วบอกทุกคนให้เลิกใช้กุญแจเก่า ไฟล์ที่ส่งด้วยกุญแจเก่าไปแล้วยังมีความเสี่ยงอยู่</p></div></details>` },
en: { t: "Fix a problem", s: "What to do when you see one of these", b: `
<h2>A file will not open</h2>
<details><summary>Wrong password</summary><div><p>Check the keyboard language and capital letters, and show the password to see what you typed. If it still fails, ask the sender again.</p></div></details>
<details><summary>This file was locked for someone else’s key</summary><div><p>The sender may have picked the wrong person or used an old key of yours. Send them your current public key and ask for a new file. If you just changed devices, restore your key backup first.</p></div></details>
<details><summary>The sender could not be confirmed</summary><div><p>The file may be changed or forged. Do not use it. Call the sender and ask them to send it again.</p></div></details>
<details><summary>The file is damaged or incomplete</summary><div><p>Download it again. If that does not help, ask the sender to make a new one.</p></div></details>
<details><summary>Other parts of this set are missing</summary><div><p>Put every part in the same folder, then open the first one again.</p></div></details>
<h2>A file will not save</h2>
<details><summary>No access to this file or folder</summary><div><p>Save somewhere else, such as Downloads or Documents.</p></div></details>
<details><summary>Not enough space</summary><div><p>Delete files you do not need or save to another drive, then try again.</p></div></details>
<h2>Keys</h2>
<details><summary>I forgot my key password</summary><div><p>It cannot be recovered. If you have a backup made with an older password you remember, restore it on a device that has no key yet. Otherwise you need a new key, and files locked for the old one stay locked.</p></div></details>
<details><summary>I think my private key got out</summary><div><p>Create a new key and tell everyone to stop using the old one. Files already sent with the old key are still at risk.</p></div></details>` } }
]
};
window.MANUAL.TOUR.mac = window.MANUAL.TOUR.linux = window.MANUAL.TOUR.windows;
}
