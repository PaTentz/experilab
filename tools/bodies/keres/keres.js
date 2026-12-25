// Keres's body, drawn as a comic. Run by keres.sh, in two halves:
//   node tools/bodies/keres/keres.js shape <folder>     sculpts her pieces, as plain numbers (then tools/comic/flatten.gd lays each flat)
//   node tools/bodies/keres/keres.js ink <folder> [try]  draws on them, packs it all on one sheet (then save_keres.gd writes the meshes). try: the sheet goes in that folder too, not in the game
// Her parts: trunk.js, head.js, arms.js, legs.js, hands.js, each made of what kit.js has. The brush is the comic's own: tools/comic/brush.js.
// Bones and their lengths are the hunter's (scripts/player/body/whole_body.gd): each limb is made at its own joint (0, 0, 0) and hangs down its -Y, its front is -Z (an arm's
// front: its elbow's side); her trunk and head stand where they are in her. Her right side is made here; a piece NAME_r is mirrored for the left, with the same drawing.
const fs = require('fs'), path = require('path'), { fork } = require('child_process');
const { Piece, V, clamp, mix, step, noise, h3, start } = require('../../comic/brush.js'), { png } = require('./sheet.js'), K = require('../player/kit.js');
const HERE = path.join(__dirname, '../../..'), [, , DO, DIR, ONE] = process.argv, TEXEL = 0.00115, REACH = 0.004;
const BONES = ['pelvis', 'waist', 'chest', 'head', 'upper_r', 'fore_r', 'upper_l', 'fore_l', 'thigh_r', 'shin_r', 'foot_r', 'shaft_r', 'thigh_l', 'shin_l', 'foot_l', 'shaft_l'];
const FILES = (process.env.KERES_ONLY || 'trunk,head,arms,legs,hands').split(',');   // (KERES_ONLY=legs: only that file's pieces are looked at, the others stay as the folder has them)

// ---- all her pieces: { name: [part, ...] }
function build() { const o = {}; for (const f of FILES) Object.assign(o, require('./' + f + '.js').build()); return o; }
function joined(parts) {   // one mesh out of a piece's parts; who: which part each point is of
	const m = { P: [], N: [], C: [], idx: [], who: [], w: [] };
	K.shade(parts.map(q => { q.m.C = q.m.P.map(() => [0, 1, 0, 0]); return q.m; }));
	parts.forEach((q, k) => {
		const at = m.P.length, moves = typeof q.moves === 'function' ? q.moves : () => q.moves ?? ['', '', 0];
		q.m.P.forEach((p, i) => { if (![...p, ...q.m.N[i]].every(Number.isFinite)) throw new Error('a point that is no number, in part ' + k); m.P.push(p); m.N.push(q.m.N[i]); m.C.push(q.m.C[i][1]); m.who.push(k); const [a, b, w] = moves(p); m.w.push([a, b, clamp(typeof w === 'function' ? w(p) : w ?? 0, 0, 1)]); });
		for (const i of q.m.idx) m.idx.push(i + at);
	});
	return m;
}
// A folder that is used again keeps the pieces whose files didn't change (made.json: what each was made from).
const hash = text => require('crypto').createHash('md5').update(text).digest('hex'), read = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '', kept = n => JSON.parse(read(path.join(DIR, n)) || '{}');
function shape() {
	const out = { texel: TEXEL, pieces: {} }, made = {}, was = kept('made.json'), all = {}; let tris = 0;
	const common = ['kit.js', 'form.js', 'keres.js'].map(f => read(path.join(__dirname, f))).join() + read(path.join(__dirname, '../../comic/brush.js'));
	if (process.env.KERES_ONLY) Object.assign(made, was);
	for (const f of FILES) { const key = hash(common + read(path.join(__dirname, f + '.js'))); for (const [n, p] of Object.entries(require('./' + f + '.js').build())) { made[n] = key; if (was[n] !== key || !fs.existsSync(path.join(DIR, n + '.rgba'))) all[n] = p; } }
	for (const [name, parts] of Object.entries(all)) {
		const m = joined(parts); tris += m.idx.length / 3 * (name.endsWith('_r') ? 2 : 1);   // (a point's colour is its number: the flattener cuts and mixes the points up. A little over it: a colour is cut down to a whole step, 1 / 255 would come back as 0)
		out.pieces[name] = { p: m.P.flat().map(x => +x.toFixed(5)), n: m.N.flat().map(x => +x.toFixed(4)), c: m.P.flatMap((_, i) => [(i & 255) + .3, (i >> 8 & 255) + .3, (i >> 16) + .3, 255].map(x => +(x / 255).toFixed(6))), i: m.idx };
		console.log(name.padEnd(12), String(m.idx.length / 3).padStart(6), 'triangles,', parts.length, 'parts');
	}
	console.log('triangles', tris, '(what changed)');
	fs.writeFileSync(path.join(DIR, 'shape.json'), JSON.stringify(out)); fs.writeFileSync(path.join(DIR, 'new.json'), JSON.stringify(made));
}

// ---- one piece: ink where it is hollow and along its seams, flat paint, pale lines along the edges of her armour
const LIGHT = V.norm([-.25, .86, -.45]);   // (where the painted light falls from: over her, a little in front, a little from her left)
function draw(name) {
	start(name); const parts = build()[name], m = joined(parts), file = path.join(DIR, name + '.bin'), b = fs.readFileSync(file), n = b.readUInt32LE(0), at = 16 + n * 24, from = new Int32Array(n), w = Buffer.alloc(n * 12);
	for (let i = 0; i < n; i++) {   // which of her points this was; then its colour says what the brush needs: part, how much light, -, what it's made of
		const c = [0, 1, 2].map(k => Math.round(b.readFloatLE(at + i * 16 + k * 4) * 255)), j = from[i] = c[0] + c[1] * 256 + c[2] * 65536, [x, y, s] = m.w[j];
		[m.who[j], m.C[j], 0, parts[m.who[j]].mat / 10].forEach((v, k) => b.writeFloatLE(v, at + i * 16 + k * 4));
		w.writeInt32LE(x ? BONES.findIndex(z => z === x || z === x + 'r') : 0, i * 12); w.writeInt32LE(y ? BONES.findIndex(z => z === y || z === y + 'r') : 0, i * 12 + 4); w.writeFloatLE(s, i * 12 + 8);
	}
	fs.writeFileSync(file, b); fs.writeFileSync(path.join(DIR, name + '.bones'), w);
	const q = new Piece(name, { raw: DIR, fine: .030, all: true }), who = i => parts[Math.round(q.C[i * 4])];
	const S = q.field(i => { const p = who(i), hard = p.mat !== 0; return 1 - (p.shut ?? (hard ? .55 : .8)) * step(.62, .10, q.C[i * 4 + 1]) - (p.folds ?? (hard ? .5 : 1.5)) * Math.max(q.fold[i], 0) - (p.forms ?? (hard ? .4 : 1.3)) * Math.max(q.form[i], 0) - .10 * Math.max(-q.nor(i)[1], 0); });
	q.blacks(S, .50, { long: .016, apart: .0065 });
	const { w: W, h: H } = q, edge = new Float32Array(W * H).fill(-1);
	parts.forEach((p, k) => { for (const l of p.lines ?? []) { const c = l.pts.length; if (c < 2 || l.w <= 0) continue; const ks = Math.floor(h3(k, c, 3) * 100); q.stroke(l.pts, l.pts.map((_, i) => l.w * Math.pow(Math.sin(Math.PI * clamp(i / (c - 1), .03, .97)), .7) * (.75 + .5 * noise(i * .55, ks, 1.5))), false, { to: edge }); } });
	const rgba = Buffer.alloc(W * H * 4); let black = 0, all = 0; const byte = x => clamp(Math.round(x * 255), 0, 255);
	for (let i = 0; i < W * H; i++) {
		if (q.own[i] < 0) { rgba[i * 4 + 1] = rgba[i * 4 + 2] = 128; continue; }
		const p = [q.X[i * 3], q.X[i * 3 + 1], q.X[i * 3 + 2]], o = who(q.I[q.own[i]]), N = V.norm(q.lay(q.N, 3, i)), s = q.lay(S, 1, i)[0], [x, y, z] = p; all++;
		let ink = o.mat === 5 || o.mat === 3 ? -1 : q.ink[i], pale = -1;
		const wob = noise(x * 70, y * 70, z * 70) - .5;   // (a hand draws no even line)
		if (o.pale) { pale = o.pale(p); ink = Math.max(ink, .0012 + .0009 * wob - Math.abs(pale - .0006)); }
		if (o.ink) ink = Math.max(ink, o.ink(p) + .0006 * wob);
		// its paint: planes that look up are light, those that look down dark; soft shapes get it in big calm fields; the black ones catch a thin bright streak
		const l = V.dot(N, LIGHT) + (noise(x * 13, y * 13, z * 13) - .5) * .18, hard = o.mat !== 0 && o.mat !== 6;
		let tone = o.mat === 0 && pale < 0 ? (l > .52 && l < .66 && noise(x * 9, y * 5, z * 9) > .42 ? .9 : .5 + (l + .1) * .22 - (s < .75 ? .25 : 0)) : hard ? .5 + (l - .36) * .30 : .5 + (l + .18) * .40 - Math.max(.84 - s, 0) * 1.4;
		if (hard) tone = clamp(tone, .30, .63);
		if (o.tone) tone = o.tone(p, N, tone);
		if (edge[i] > -REACH && edge[i] > ink) { tone = Math.max(tone, .66 + edge[i] / REACH * .5); if (edge[i] > 0) ink = Math.min(ink, -edge[i]); }
		black += ink > 0;
		const slant = y + (noise(x * 14, y * 14, z * 14) - .5) * .05 + x * .35, k = slant / .0085 + noise(x * 40, y * 40, z * 40), row = Math.floor(k), f = Math.abs(k - row - .5) * 2;
		rgba[i * 4] = byte(clamp(ink / REACH, -1, 1) * .5 + .5); rgba[i * 4 + 1] = byte(.5 + (f - .5) * .6 * h3(row, 9, 1) + (h3(row, 7, 3) - .5) * .8 + (noise(x * 24, y * 24, z * 24) - .5) * .5); rgba[i * 4 + 2] = byte(tone); rgba[i * 4 + 3] = byte(clamp(pale / REACH, -1, 1) * .5 + .5);
	}
	for (let pass = 0; pass < 4; pass++) { const own = q.own.slice(); for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) { const i = y * W + x; if (own[i] >= 0) continue; for (const j of [i - 1, i + 1, i - W, i + W]) if (own[j] >= 0) { rgba.copy(rgba, i * 4, j * 4, j * 4 + 4); q.own[i] = own[j]; break; } } }
	fs.writeFileSync(path.join(DIR, name + '.rgba'), rgba);
	return `${name.padEnd(12)} ${W}x${H}, ${(100 * black / all).toFixed(0)}% black`;
}
async function ink() {
	const fresh = kept('flat.json'), made = kept('new.json'), flat = { ...kept('all_flat.json'), ...fresh }, t = Date.now(); for (const n of Object.keys(flat)) if (!made[n]) delete flat[n];
	const names = Object.keys(flat), jobs = Object.keys(fresh).sort((a, b) => flat[b].w * flat[b].h - flat[a].w * flat[a].h);
	await Promise.all([0, 1, 2, 3].map(async () => { while (jobs.length) { const n = jobs.shift(); await new Promise((ok, no) => fork(__filename, ['one', DIR, n]).on('exit', c => c ? no(new Error(n + ' was not drawn')) : ok())); } }));
	const list = names.map(n => ({ n, ...flat[n] })).sort((a, b) => b.h - a.h), area = list.reduce((s, r) => s + (r.w + 4) * (r.h + 4), 0); let W = 512; while (W < Math.max(...list.map(r => r.w + 4)) || W * W < area * .9) W *= 2;
	let x = 0, y = 0, row = 0; for (const r of list) { if (x + r.w + 4 > W) { x = 0; y += row; row = 0; } r.x = x + 2; r.y = y + 2; x += r.w + 4; row = Math.max(row, r.h + 4); }
	const H = Math.ceil((y + row) / 4) * 4, sheet = Buffer.alloc(W * H * 4); for (let i = 0; i < W * H; i++) sheet[i * 4 + 1] = sheet[i * 4 + 2] = 128;
	const where = {}; for (const r of list) { const b = fs.readFileSync(path.join(DIR, r.n + '.rgba')); for (let j = 0; j < r.h; j++) b.copy(sheet, ((r.y + j) * W + r.x) * 4, j * r.w * 4, (j + 1) * r.w * 4); where[r.n] = [r.x / W, r.y / H, r.w / W, r.h / H]; }
	fs.writeFileSync(path.join(DIR, 'all_flat.json'), JSON.stringify(flat)); fs.writeFileSync(path.join(DIR, 'made.json'), JSON.stringify(made));
	const file = ONE ? path.join(DIR, 'body.png') : path.join(HERE, 'assets/textures/keres/body.png'); fs.mkdirSync(path.dirname(file), { recursive: true }); png(file, W, H, sheet);
	if (!ONE && !fs.existsSync(file + '.import')) fs.writeFileSync(file + '.import', '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/textures/keres/body.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n');
	fs.writeFileSync(path.join(DIR, 'where.json'), JSON.stringify(where));
	console.log(`sheet ${W}x${H}, ${(fs.statSync(file).size / 1e6).toFixed(1)} MB, ${((Date.now() - t) / 1000).toFixed(0)} s`);
}
if (DO === 'shape') shape(); else if (DO === 'one') console.log(draw(ONE)); else ink().catch(e => { console.error(e.message); process.exit(1); });
