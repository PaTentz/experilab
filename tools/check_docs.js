// Do the guides still tell the truth? Every file, folder, class, setting and test they name has to be there.
//   node tools/check_docs.js            from the project's folder; says page:line and what isn't there. Nothing = all good.
//
// What it reads: README.md, CLAUDE.md, docs/ and every README.md of ours.
//   a path               scripts/game/run.gd, resources/modes/, run.gd: the file or folder is there
//   a link               [text](page.md#a-heading): the page, and the heading
//   `Class.member`       the class has it (its own, or from the class it extends)
//   `some_setting`       the word is somewhere in the project's scripts, scenes or files
//   Lab > Tab > Title    LabLayout has that tab and that title
//   --only=kit,rip       the tests know those names
//   a page in docs/      docs/README.md lists it
// In the scripts it checks the comments that send you to a page: docs/x.md, and docs/x.md, "A heading".
// docs/design (the owner's words) and docs/history (old pages) name things that are gone: there only links are checked, and paths in design.

const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..");
const TOP = ["addons", "assets", "dialogue", "docs", "lab", "legacy", "prototypes", "resources", "scenes", "scripts", "tests", "tools"];
const NOT_OURS = new Set([".git", ".godot", ".claude", "node_modules", "addons", "legacy", "prototypes", "runs"]);
const FILE = "gd|tscn|tres|res|md|js|sh|ps1|json|jsonl|gdshader|gdshaderinc|cfg|bat|dialogue|dll|godot";
// Written as Class.member, but Godot's own.
const GODOT_HAS = new Set(["new", "name", "position", "rotation", "global_position", "queue_free", "get_node", "emit", "connect", "tres", "tscn", "gd"]);

const problems = [];
const read = (p) => fs.readFileSync(path.join(ROOT, p), "utf8");
const say = (page, line, what) => problems.push(`${page}:${line}  ${what}`);

function walk(dir, out = []) {
	for (const e of fs.readdirSync(path.join(ROOT, dir), { withFileTypes: true })) {
		const p = dir === "" ? e.name : dir + "/" + e.name;
		if (e.isDirectory()) {
			if (!NOT_OURS.has(e.name) || p === "addons") walk(p, out);
		} else if (!p.startsWith("addons/") || p.startsWith("addons/build_stamp/")) out.push(p);
	}
	return out;
}

const files = walk("").concat(walk("addons/build_stamp"));
const byName = new Map();   // file name -> its paths
for (const f of files) {
	const n = path.posix.basename(f);
	if (!byName.has(n)) byName.set(n, []);
	byName.get(n).push(f);
}
const scripts = files.filter((f) => f.endsWith(".gd"));

// ---------------------------------------------------------------- what the project has

const words = new Set();
for (const f of files) {
	if (/\.(gd|tscn|tres|gdshader|gdshaderinc|js|sh|ps1|godot|dialogue|cfg)$/.test(f) && f !== "tools/check_docs.js" && fs.statSync(path.join(ROOT, f)).size < 3e6)
		for (const w of read(f).match(/[A-Za-z_][A-Za-z0-9_]*/g) || []) words.add(w);
	for (const w of f.split(/[/.]/)) words.add(w);
}

const classes = new Map();   // class name -> {members, base}
for (const f of scripts) {
	const text = read(f);
	const name = (text.match(/^class_name (\w+)/m) || [])[1];
	const members = new Set();
	for (const m of text.matchAll(/^\s*(?:@\S+(?:\([^)]*\))?\s+)*(?:static )?(?:func|var|const|signal|class|enum) (\w+)/gm)) members.add(m[1]);
	for (const m of text.matchAll(/^enum\s*\w*\s*\{([^}]*)\}/gm)) for (const v of m[1].match(/\b[A-Z][A-Z0-9_]*\b/g) || []) members.add(v);
	const base = (text.match(/^extends (\w+)/m) || [])[1];
	if (name) classes.set(name, { members, base });
}
for (const m of read("project.godot").matchAll(/^(\w+)="\*?res:\/\/(scripts\/autoload\/\w+\.gd)"/gm)) {
	const text = read(m[2]);
	const members = new Set();
	for (const d of text.matchAll(/^\s*(?:@\S+(?:\([^)]*\))?\s+)*(?:static )?(?:func|var|const|signal|class|enum) (\w+)/gm)) members.add(d[1]);
	for (const d of text.matchAll(/^enum\s*\w*\s*\{([^}]*)\}/gm)) for (const v of d[1].match(/\b[A-Z][A-Z0-9_]*\b/g) || []) members.add(v);
	classes.set(m[1], { members, base: "Node" });
}

function hasMember(cls, member) {
	for (let c = classes.get(cls); c; c = classes.get(c.base)) if (c.members.has(member)) return true;
	return GODOT_HAS.has(member);
}

// The Lab's tabs and what stands in each (scripts/lab/lab_layout.gd, and the sections nobody placed: they sit in the tab they ask for).
const tabs = new Map();
{
	const layout = read("scripts/lab/lab_layout.gd").split("## Settings that sit apart")[0];
	let tab = null;
	for (const line of layout.split(/\r?\n/)) {
		const t = line.match(/^\t\["([^"]+)", \[$/);
		const c = line.match(/^\t\t\["([^"]+)", \[/);
		if (t) tabs.set((tab = t[1]), []);
		else if (c && tab) tabs.get(tab).push(c[1]);
	}
}
const sections = new Set();
for (const f of scripts) for (const m of read(f).matchAll(/lab_section\w*\b[^"\n]*"([^"\n]+)"/g)) sections.add(m[1]);
for (const f of files) if (f.startsWith("resources/enemies/")) for (const m of read(f).matchAll(/^title = "([^"]+)"/gm)) sections.add(m[1]);

const testWords = files.filter((f) => f.startsWith("tests/") && f.endsWith(".gd")).map(read).join("\n");

const pages = files.filter((f) => f === "README.md" || f === "CLAUDE.md" || (f.startsWith("docs/") && f.endsWith(".md")) || f.endsWith("/README.md"));
const headings = new Map(pages.map((p) => [p, [...read(p).matchAll(/^#+ (.+?)\s*$/gm)].map((m) => m[1])]));
const slug = (h) => h.toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, "").trim().replace(/\s/g, "-");

// ---------------------------------------------------------------- the questions

// Is there a file or folder like `p`, seen from `page`?
function there(p, page) {
	p = p.replace(/^res:\/\//, "").replace(/\/$/, "");
	if (fs.existsSync(path.join(ROOT, p)) || fs.existsSync(path.join(ROOT, path.dirname(page), p))) return true;
	if (TOP.includes(p.split("/")[0]) && p.includes("/")) return words.has(path.posix.basename(p).split(".")[0]) && p.startsWith("lab/");   // (lab/active.json: only on the PC that made it)
	const base = path.posix.basename(p);
	if ((byName.get(base) || []).some((f) => f === p || f.endsWith("/" + p))) return true;
	return /\.(json|jsonl|cfg)$/.test(p) && words.has(base.split(".")[0]);   // (a file the game writes)
}

function checkHeading(page, line, target, heading) {
	const hs = headings.get(target);
	if (hs && !hs.some((h) => h.replace(/`/g, "").toLowerCase().startsWith(heading.toLowerCase()))) say(page, line, `${target} has no heading "${heading}"`);
}

function checkPage(page) {
	const old = page.startsWith("docs/history/");
	const talk = page.startsWith("docs/design/");
	let fenced = false;
	read(page).split(/\r?\n/).forEach((text, i) => {
		const at = i + 1;
		if (/^\s*```/.test(text)) return void (fenced = !fenced);
		for (const m of text.matchAll(/\]\(([^)\s]+)\)/g)) {
			const [to, anchor] = m[1].split("#");
			if (/^https?:/.test(to)) continue;
			const target = to === "" ? page : path.posix.normalize(path.posix.join(path.posix.dirname(page), to));
			if (!fs.existsSync(path.join(ROOT, target))) say(page, at, `the link goes nowhere: ${m[1]}`);
			else if (anchor && headings.has(target) && !headings.get(target).some((h) => slug(h) === anchor)) say(page, at, `${target} has no heading for #${anchor}`);
		}
		if (old) return;
		const plain = text.replace(/\]\([^)]*\)/g, "]").replace(/https?:\S+/g, "");
		for (const m of plain.matchAll(new RegExp(`(?<![\\w/.*%<>:-])(?:res://)?[\\w.-]+(?:/[\\w.-]+)*\\.(?:${FILE})(?![\\w/*])`, "g"))) {
			const p = m[0];
			if (p === "Node.js" || /NAME|user:/.test(p) || /^\.?\w*$/.test(p) || (talk && !p.includes("/"))) continue;
			if (!there(p, page)) say(page, at, `no such file: ${p}`);
		}
		for (const m of plain.matchAll(/(?<![\w/.:])((?:res:\/\/)?(\w+)\/(?:[\w.-]+\/)*)(?![\w*<%{.])/g))
			if (TOP.includes(m[2]) && !/NAME/.test(m[1]) && !there(m[1], page)) say(page, at, `no such folder: ${m[1]}`);
		if (talk) return;
		for (const m of plain.matchAll(/docs\/(\w+\.md),? "([^"]+)"/g)) checkHeading(page, at, "docs/" + m[1], m[2]);
		if (fenced) return;
		for (const m of plain.matchAll(/--only=([\w,]+)/g)) for (const s of m[1].split(",")) if (!testWords.includes(`"${s}"`)) say(page, at, `no test section "${s}"`);
		for (const m of plain.matchAll(/(?:\bLab|\bF1)`?\)?:? ?>? ?([A-Z][\w& ]+?) > ([A-Z][^>|;`]*)/g)) {
			if (!tabs.has(m[1])) say(page, at, `the Lab has no tab "${m[1]}"`);
			else if (![...tabs.get(m[1]), ...sections].some((c) => m[2].toLowerCase().startsWith(c.toLowerCase()))) say(page, at, `the Lab's ${m[1]} tab has no "${m[2].trim()}"`);
		}
		for (const m of plain.matchAll(/\b([A-Z]\w+)\.([A-Za-z_]\w*)\b/g))
			if (classes.has(m[1]) && !hasMember(m[1], m[2])) say(page, at, `${m[1]} has no ${m[2]}`);
		for (const m of plain.matchAll(/`([^`]+)`/g)) {
			const code = m[1];
			if (/^(bash|node|godot|git|uv|\.|--|F1|res:|user:)/i.test(code) || /[/<>]/.test(code)) continue;
			for (const w of code.replace(/"[^"]*"/g, "").match(/[A-Za-z_][A-Za-z0-9_]*/g) || [])
				if ((/_|[a-z][A-Z]/.test(w) || w === code) && !/NAME/.test(w) && !w.endsWith("_") && w.length > 2 && !words.has(w)) say(page, at, `nothing is called ${w}`);
		}
	});
}

function checkComments(script) {
	read(script).split(/\r?\n/).forEach((text, i) => {
		for (const m of text.matchAll(/docs\/[\w/.-]+\.md(?:,? "([^"\\]+)")?/g)) {
			const page = m[0].match(/docs\/[\w/.-]+\.md/)[0];
			if (!headings.has(page)) say(script, i + 1, `no such page: ${page}`);
			else if (m[1]) checkHeading(script, i + 1, page, m[1]);
		}
	});
}

pages.forEach(checkPage);
files.filter((f) => /\.(gd|tscn|tres|gdshader|gdshaderinc|sh|js)$/.test(f) && f !== "tools/check_docs.js" && !f.startsWith("docs/")).forEach(checkComments);
const index = read("docs/README.md");
for (const p of pages) if (p.startsWith("docs/") && p !== "docs/README.md" && !p.startsWith("docs/design/ultrakill/") && !index.includes(p.slice(5))) say("docs/README.md", 1, `doesn't list ${p}`);

for (const p of problems) console.log(p);
console.log(problems.length === 0 ? `The guides are right: ${pages.length} pages.` : `${problems.length} things in the guides aren't true any more.`);
process.exit(problems.length === 0 ? 0 : 1);
