// Writes down which part of the painted sheets goes where: node tools/painted/materials.js
// It reads the .json files beside it (blade.js, hands.js and meat.js make those together with the pictures) and writes everything in resources/pixels/
// (PaintedSet): blade, hands, beast, headsman, reunion. Numbers you change in those files by hand are lost when this runs again: change them here.
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '..', '..');
const json = f => JSON.parse(fs.readFileSync(path.join(__dirname, f), 'utf8'));
const v4 = l => 'Array[Vector4]([' + l.map(a => 'Vector4(' + a.map(x => +(+x).toFixed(5)).join(', ') + ')').join(', ') + '])';

function file(name, make) {   // make(res, sub, thing): res(path) = a file it uses, sub(id, lines) = a material in it, thing(own, shape, look, bleeds)
	const files = [], subs = [], things = [], id = {};
	const res = (p, type) => { if (!id[p]) { id[p] = 'x' + (files.length + 1); files.push(`[ext_resource type="${type}" path="${p}" id="${id[p]}"]`); } return `ExtResource("${id[p]}")`; };
	const script = res('res://scripts/pixels/painted_set.gd', 'Script'), one = res('res://scripts/pixels/painted.gd', 'Script');
	const sub = (n, lines) => { subs.push(`[sub_resource type="ShaderMaterial" id="${n}"]\n${lines.join('\n')}\n`); return `SubResource("${n}")`; };
	const thing = (n, own, shape, look, bleeds = true) => { subs.push(`[sub_resource type="Resource" id="on_${n}"]\nscript = ${one}\nown = ${own}\n${shape ? `on_shape = ${shape}\n` : ''}look = ${look}\n${bleeds ? '' : 'bleeds = false\n'}`); things.push(`SubResource("on_${n}")`); };
	make(res, sub, thing);
	fs.writeFileSync(path.join(root, 'resources/pixels', name + '.tres'), `[gd_resource type="Resource" script_class="PaintedSet" format=3]\n\n${files.join('\n')}\n\n${subs.join('\n')}\n[resource]\nscript = ${script}\nthings = Array[${one}]([${things.join(', ')}])\n`);
	console.log(name + '.tres:', things.length, 'things');
}
const SH = n => ['res://assets/shaders/painted/' + n + '.gdshader', 'Shader'], PIC = n => ['res://assets/textures/painted/' + n + '.png', 'Texture2D'], MAT = n => ['res://assets/materials/' + n + '.tres', 'Material'];
const p = (n, v) => `shader_parameter/${n} = ${v}`;
const ORDER = { y: ['F', 'B', 'L', 'R', 'T'], z: ['U', 'V', 'L', 'R'], blade: ['L', 'R'], all: ['F', 'B', 'L', 'R', 'T', 'D'] };
// where each side of a piece of a body is on its sheet (body.gdshaderinc)
const sides = (map, n) => {
	const part = map[n], at = [], box = [];
	for (const s of ORDER[part.along]) { const a = part.sides[s] || Object.values(part.sides)[0]; at.push([a[0], a[1], a[6] || 0, 0]); box.push([a[2], a[3], a[4], a[5]]); }
	while (at.length < 6) { at.push(at[0]); box.push(box[0]); }
	return [p('view_at', v4(at)), p('view_box', v4(box)), p('middle', 'Vector4(' + part.middle.join(', ') + ')'), p('along', ['y', 'z', 'blade', 'all'].indexOf(part.along)), p('a_metre', map.px.toFixed(1))]; };

file('blade', (res, sub, thing) => {
	// his hall
	const wall = (n, more) => sub(n, [`resource_name = "${n}"`, `shader = ${res(...SH('round_wall'))}`, p('picture', res(...PIC('blade_hall_wall'))), p('relief', res(...PIC('blade_hall_wall_normal'))), p('stone', res(...PIC('blade_hall_stone'))), ...more]);
	thing('wall', res(...MAT('blade_room_wall')), null, wall('wall', [p('bright', 0.78), p('dry_roughness', 0.85)]));
	thing('shaft', res(...MAT('blade_shaft_wall')), null, wall('shaft', [p('bright', '1.0'), p('dry_roughness', 0.85), p('from', '1000.0'), p('to', '-1000.0')]));
	thing('floor', res(...MAT('blade_room_floor')), null, sub('floor', ['resource_name = "floor"', `shader = ${res(...SH('flat_floor'))}`, p('picture', res(...PIC('blade_hall_floor'))), p('relief', res(...PIC('blade_hall_floor_normal'))),
		p('water', res(...PIC('blade_hall_floor_wet'))), p('bright', 0.4), p('dry_roughness', 0.6)]));
	// himself: his hide, what's under it, his blade, the empty ones on the ropes, and any other shape that wears his hide: the strips that fall off him
	const map = json('blade.json'), piece = (id, n, picture, more) => sub(id, [`resource_name = "${id}"`, `shader = ${res(...SH(n === 'steel' ? 'nerved_steel' : 'hide'))}`, p('picture', res(...PIC(picture))), ...sides(map, n), ...more]);
	for (const n in map) {
		if (['px', 'size'].includes(n)) continue;
		const mesh = n === 'strip' ? null : res(`res://assets/models/blade/${n}.res`, 'ArrayMesh');
		if (n === 'steel') thing(n, res(...MAT('blade/steel')), mesh, piece(n, n, 'blade', [p('bright', 0.9), p('nerves', res(...PIC('blade_nerves')))]), false);
		else if (n === 'worn') thing(n, res(...MAT('blade/worn')), mesh, piece(n, n, 'blade', []));
		else {
			thing(n, res(...MAT('blade/blade')), mesh, piece(n, n, 'blade', n === 'strip' ? [] : [p('rim', 0.3)]));
			if (n !== 'strip') thing(n + '_under', res(...MAT('blade/under')), mesh, piece(n + '_under', n, 'blade_under', [p('rim', 0.3)]));
		}
	}
});

// the Pit, for every fight in it: what each of its surfaces wears
const pit = (res, sub, thing) => {
	const LOOK = {   // [what stands, what lies, how bright, more]
		wall: ['pit_wall', 'pit_rock', 1.2, { low_colour: 'Color(0.4, 0.13, 0.1, 1)', low_amount: 0.6, wet: 0.2 }],
		pillar: ['pit_pillar', 'pit_rock', 1.5, { low_colour: 'Color(0.4, 0.13, 0.1, 1)', low_amount: 0.6, worn_edges: 0.65 }],
		floor: ['pit_wall', 'pit_floor', 1.0, { low_colour: 'Color(0.4, 0.13, 0.1, 1)', low_at: '-6.0', high_at: '5.0', low_amount: 0.45, dry_roughness: 0.7, wet: 0.2, water: 'pit_floor_wet' }],
		flesh: ['pit_flesh', 'pit_flesh', 1.2, { wet: 0.9, worn_edges: 0.25 }],
		deck: ['pit_deck', 'pit_deck', 1.2, { metal: 0.3, dry_roughness: 0.55 }] };
	for (const n in LOOK) { const [stands, lies, bright, more] = LOOK[n];
		thing('pit_' + n, res(...MAT('pit_' + n)), null, sub('pit_' + n, [`resource_name = "pit_${n}"`, `shader = ${res(...SH('rock'))}`, p('picture', res(...PIC(stands))), p('relief', res(...PIC(stands + '_normal'))), p('lying', res(...PIC(lies))), p('lying_relief', res(...PIC(lies + '_normal'))),
			p('bright', bright.toFixed(2)), ...Object.entries(more).map(([k, v]) => p(k, k === 'water' ? res(...PIC(v)) : v))])); }
	thing('pit_blood', res(...MAT('pit_blood')), null, sub('pit_blood', ['resource_name = "pit_blood"', `shader = ${res(...SH('pool'))}`]));
};
// who's made of skinned meat (meat.js), and the Pit they fight in
const meat = (who, more) => file(who, (res, sub, thing) => {
	const map = json(who + '.json');
	for (const n in map) if (!['px', 'size', 'eaten'].includes(n)) thing(n, res(...MAT('flesh/' + who)), res(map[n].file || `res://assets/models/${who}/${n}.res`, 'ArrayMesh'), sub(n, [`resource_name = "${n}"`, `shader = ${res(...SH('raw_meat'))}`, p('picture', res(...PIC(who))), ...sides(map, n), ...more]), n !== 'blade');   // (his blade doesn't bleed)
	const loose = w => thing('loose_' + w, res(...MAT('flesh/' + w)), null, sub('loose_' + w, [`resource_name = "loose_${w}"`, `shader = ${res(...SH('loose_meat'))}`, p('picture', res(...PIC(w + '_loose'))), ...(w === who ? more : [])]));   // (whatever else is made of it: torn ends, guts, lumps)
	loose(who); if (who !== 'beast') loose('beast');
	pit(res, sub, thing);
	thing('hung', res(...MAT('flesh/beast')), res('res://assets/models/undertaker/eaten.res', 'ArrayMesh'), sub('hung', ['resource_name = "hung"', `shader = ${res(...SH('raw_meat'))}`, p('picture', res(...PIC('beast'))), p('wet', 0.3), ...sides(json('beast.json'), 'eaten')])); });
meat('beast', [p('bright', '1.0')]);
meat('headsman', [p('bright', 0.8), p('wet', 0.45), p('rim', 0.3)]);
meat('reunion', [p('bright', 0.9), p('wet', 0.75), p('rim', 0.3)]);

file('hands', (res, sub, thing) => {
	const OWN = {   // what the game makes it of: how metal, how rough, how bright here
		gun_steel: [0.45, 0.42, 0.55], steel: [0.40, 0.44, 0.52], alloy: [0.40, 0.48, 0.50], dark: [0.10, 0.55, 0.52], leather: [0, 0.75, 0.55],
		grey_leather: [0, 0.80, 0.55], old_brass: [0.55, 0.45, 0.58], pale_plate: [0, 0.50, 0.55], black_hose: [0, 0.27, 0.70] };
	const map = json('hands.json');
	for (const key in map) {
		const [mesh, surface] = key.split('|'), part = map[key], at = [], box = [], made = part.made;
		for (let s = 0; s < 6; s++) { const a = part.sides[s] || Object.values(part.sides)[0]; at.push([a[0], a[1], 0, 0]); box.push([a[2], a[3], a[4], a[5]]); }
		const id = mesh.replace(/^.*\/(\w+)\/(\w+)\.t?res$/, '$1_$2') + (mesh.includes('/player/') ? '_' + made : '');
		const group = mesh.includes('/player/') ? 'player' : 'weapons', gun = key.includes('/hand_cannon/') && made === 'gun_steel';
		const own = res(...MAT(group + '/' + made));
		const shape = res(mesh, mesh.endsWith('.tres') ? 'PrimitiveMesh' : 'ArrayMesh');
		thing(id, own, shape, sub(id, [`resource_name = "${id}"`, `shader = ${res(...SH('in_your_hands'))}`, p('picture', res(...PIC('hands'))), p('blood_map', res(...PIC('hands_blood'))), p('view_at', v4(at)), p('view_box', v4(box)),
			p('a_metre', part.px.toFixed(1)), p('metal', OWN[made][0]), p('rough', OWN[made][1]), p('bright', OWN[made][2]), ...(gun ? [p('worn_edges', 2.6)] : [])]));
	}
});
