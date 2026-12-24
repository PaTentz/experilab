// Draws an enemy as a comic: its body's shapes (tools/bodies/<enemy>.js), flattened, get ink and paint like a comic artist would lay it down. Run by tools/comic/make.sh, in two halves:
//   node tools/comic/make.js shape <enemy> <folder>      its pieces, as plain numbers (then flatten.gd lays each flat)
//   node tools/comic/make.js ink <enemy> <folder>        draws on them, packs all of it on one sheet (then save.gd writes the meshes)
// The brush itself is brush.js. What an enemy's file says about its drawing (`comic`): docs/comic_enemies.md
const fs = require('fs'), path = require('path'), { fork } = require('child_process');
const { Piece, V, clamp, mix, step, noise, h3, rnd, start } = require('./brush.js');
const { png } = require('./sheet.js');
const HERE = path.join(__dirname, '../..'), [, , DO, WHO, DIR, ONE] = process.argv, REACH = 0.004;
const body = require('../bodies/' + WHO + '.js'), comic = body.comic, big = comic.big ?? 0.5, texel = comic.texel ?? 0.001 / big;
const TOOLS = { V, clamp, mix, step, noise, h3, rnd };

function shape() {
	const pieces = body.build(), out = { texel, pieces: {} }, mirrored = {}; let tris = 0;
	for (const [name, m] of Object.entries(pieces)) {
		if (m.mirrored) { mirrored[name] = m.mirrored; continue; }
		if (m.P.some(p => p.some(x => !isFinite(x)))) throw new Error(name + ': a point that is no number');
		out.pieces[name] = { p: m.P.flat().map(x => +x.toFixed(5)), n: m.N.flat().map(x => +x.toFixed(4)), c: m.C.flat().map(x => +x.toFixed(3)), i: m.idx }; tris += m.idx.length / 3;
		const lo = [0, 1, 2].map(k => Math.min(...m.P.map(p => p[k])).toFixed(2)), hi = [0, 1, 2].map(k => Math.max(...m.P.map(p => p[k])).toFixed(2)); console.log(name.padEnd(12), String(m.idx.length / 3).padStart(6), 'from', lo.join(' '), 'to', hi.join(' '));
	}
	console.log('triangles', tris);
	fs.writeFileSync(path.join(DIR, 'shape.json'), JSON.stringify(out)); fs.writeFileSync(path.join(DIR, 'mirrored.json'), JSON.stringify(mirrored));
}

// One piece: black where it's hollow, the strokes that run out of the black, creases, worn spots, and flat tones under it.
function draw(name) {
	start(name.replace(/_.$/, ''));
	const o = { ...comic.ink, ...comic.pieces?.[name] }, q = new Piece(name, { raw: DIR, big, fine: 0.030, all: true }), mat = i => Math.round(q.C[i * 4 + 3] * 10), per = i => ({ ...o, ...o.mats?.[mat(i)] });
	const S = q.field(i => { const n = q.nor(i), p = q.p(i), m = per(i); if (m.plain) return 0.9; return 1 - (m.shut ?? 0.75) * step(0.80, 0.15, q.C[i * 4 + 1]) - (m.folds ?? 2.1) * Math.max(q.fold[i], 0) - (m.forms ?? 2.0) * Math.max(q.form[i], 0) - (m.under ?? 0.12) * Math.max(-n[1], 0) - 1.2 * q.C[i * 4 + 2] - (m.dark ?? 0) - (m.more ? m.more(p.map(x => x / big), n) : 0); });
	const strokes = q.blacks(S, o.black ?? 0.52, o);
	if (o.hand) o.hand(q, S, TOOLS);
	for (const [at, how, long] of o.rings ?? []) q.rings(at * big, how, long, o.axis);
	q.nicks(o.nicks ?? 8, S, 0.85);
	// the sheet's three numbers
	const { w, h } = q, rgb = Buffer.alloc(w * h * 3), axis = o.axis ?? 1; let black = 0, all = 0;
	for (let i = 0; i < w * h; i++) {
		if (q.own[i] < 0) { rgb[i * 3 + 1] = 128; rgb[i * 3 + 2] = 128; continue; }
		const x = q.X[i * 3], y = q.X[i * 3 + 1], z = q.X[i * 3 + 2], m = per(q.I[q.own[i]]); all++; black += q.ink[i] > 0;
		rgb[i * 3] = clamp(Math.round((clamp((m.plain ? -1 : q.ink[i]) / REACH, -1, 1) * 0.5 + 0.5) * 255), 0, 255);
		const a0 = axis === 1 ? y : z, along = a0 + (noise(x * 14, y * 14, z * 14) - 0.5) * 0.03 + (axis === 1 ? x * 0.2 : y * 0.35) + (noise(a0 * 34, 3.3, 1.7) - 0.5) * 0.026, k = along / 0.0135, row = Math.floor(k), f = Math.abs(k - row - 0.5) * 2;
		rgb[i * 3 + 1] = clamp(Math.round((0.5 + (f - 0.5) * (0.35 + 0.65 * h3(row, 9, 1)) + (h3(row, 7, 3) - 0.5) * 0.45) * 255), 0, 255);
		const s = q.lay(S, 1, i)[0], ridge = -q.lay(q.fold, 1, i)[0] - 0.4 * q.lay(q.form, 1, i)[0];
		const tone = m.tone ? m.tone([x / big, y / big, z / big], V.norm(q.lay(q.N, 3, i)), s, TOOLS) : 0.5 + (s - 0.86) * 0.9 + (ridge - 0.12) * (m.ridge ?? 1.1) + (m.light ?? 0) + q.paint[i] + (noise(x * 11, y * 11, z * 11) - 0.5) * (m.blotch ?? 0.16);
		rgb[i * 3 + 2] = clamp(Math.round(tone * 255), 0, 255);
	}
	for (let pass = 0; pass < 3; pass++) {   // (what's round each part of the sheet, so no seam shows from far)
		const own = q.own.slice();
		for (let y = 1; y < h - 1; y++) for (let x = 1; x < w - 1; x++) { const i = y * w + x; if (own[i] >= 0) continue; for (const j of [i - 1, i + 1, i - w, i + w]) if (own[j] >= 0) { rgb.copy(rgb, i * 3, j * 3, j * 3 + 3); q.own[i] = own[j]; break; } }
	}
	fs.writeFileSync(path.join(DIR, name + '.rgb'), rgb);
	return `${name.padEnd(12)} ${w}x${h}, ${(100 * black / all).toFixed(0)}% black, ${strokes} strokes`;
}

async function ink() {
	const flat = JSON.parse(fs.readFileSync(path.join(DIR, 'flat.json'))), names = Object.keys(flat), t = Date.now(), jobs = names.slice().sort((a, b) => flat[b].w * flat[b].h - flat[a].w * flat[a].h);
	await Promise.all([0, 1, 2].map(async () => { while (jobs.length) { const n = jobs.shift(); await new Promise((ok, no) => fork(__filename, ['one', WHO, DIR, n]).on('exit', c => c ? no(new Error(n + ' was not drawn')) : ok())); } }));
	// all of them on one sheet, the tallest first, in rows
	const list = names.map(n => ({ n, ...flat[n] })).sort((a, b) => b.h - a.h), area = list.reduce((s, r) => s + (r.w + 4) * (r.h + 4), 0); let W = 512; while (W < Math.max(...list.map(r => r.w + 4)) || W * W < area * 0.9) W *= 2;
	let x = 0, y = 0, row = 0; for (const r of list) { if (x + r.w + 4 > W) { x = 0; y += row; row = 0; } r.x = x + 2; r.y = y + 2; x += r.w + 4; row = Math.max(row, r.h + 4); } const H = Math.ceil((y + row) / 4) * 4, sheet = Buffer.alloc(W * H * 3); for (let i = 0; i < W * H; i++) { sheet[i * 3 + 1] = 128; sheet[i * 3 + 2] = 128; }
	const where = {}; for (const r of list) { const b = fs.readFileSync(path.join(DIR, r.n + '.rgb')); for (let j = 0; j < r.h; j++) b.copy(sheet, ((r.y + j) * W + r.x) * 3, j * r.w * 3, (j + 1) * r.w * 3); where[r.n] = [r.x / W, r.y / H, r.w / W, r.h / H]; }
	const file = path.join(HERE, 'assets/textures/comic', WHO + '.png'); png(file, W, H, sheet);
	if (!fs.existsSync(file + '.import')) fs.writeFileSync(file + '.import', '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/textures/comic/' + WHO + '.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\ndetect_3d/compress_to=0\n');
	fs.writeFileSync(path.join(DIR, 'where.json'), JSON.stringify(where));
	// its colours: written once, then they're yours to change in Godot (`paints` as a last word writes them again)
	const mat = path.join(HERE, 'assets/materials/comic', WHO + '.tres'); if (!fs.existsSync(mat) || ONE === 'paints') {
		const c = (k, d) => Array.from({ length: 8 }, (_, i) => { const v = parseInt((comic.paints[i]?.[k] ?? d), 16); return [v >> 16, v >> 8 & 255, v & 255].map(b => (b / 255).toFixed(4)).join(', ') + ', 1'; }).join(', ');
		fs.writeFileSync(mat, `[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://assets/shaders/comic/${comic.shader ?? 'drawn_body'}.gdshader" id="1"]\n[ext_resource type="Texture2D" path="res://assets/textures/comic/${WHO}.png" id="2"]\n\n[resource]\nrender_priority = 0\nshader = ExtResource("1")\nshader_parameter/sheet = ExtResource("2")\nshader_parameter/low = PackedColorArray(${c(0, '000000')})\nshader_parameter/base = PackedColorArray(${c(1, '000000')})\nshader_parameter/high = PackedColorArray(${c(2, '000000')})\nshader_parameter/glow = PackedFloat32Array(${Array.from({ length: 8 }, (_, i) => comic.paints[i]?.[3] ?? 0).join(', ')})\n`); }
	console.log(`sheet ${W}x${H}, ${(fs.statSync(file).size / 1e6).toFixed(1)} MB, ${((Date.now() - t) / 1000).toFixed(0)} s`);
}
if (DO === 'shape') shape(); else if (DO === 'one') console.log(draw(ONE)); else ink().catch(e => { console.error(e.message); process.exit(1); });
