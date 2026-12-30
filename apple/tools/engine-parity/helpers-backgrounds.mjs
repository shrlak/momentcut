// Every background four times: a square, a whole strip and a wide picture (made smaller to fit the test canvas), and the lower end of the
// strip in full size. "image" is drawn with a photo, "image-empty" without. The Swift side is Tools/engine-probe/HelpersBackgrounds.swift.
const IDS = `snownight treegreen candy cream ginger knit tartan gold aurora starry polka whitesnow pine pastel
hanji saekdong hanbokred dancheong moonnight plum geumbak kitesky jogakbo munsal minhwa
v_blush v_wine v_choco v_letter v_gingham v_night v_petals v_lace v_candy v_cherry
g_navy g_chalk g_paper g_confetti g_notebook g_maroon g_sky g_kraft g_plaid g_bloom
b_pink b_confetti b_night b_stripe b_dots b_frosting b_sprinkle b_mint b_galaxy b_rainbow
mcb_ivory mcb_ink mcb_claret mcb_sage mcb_sky mcb_white mcb_black mcb_blush mcb_butter custom image`.split(/\s+/);
const VIEWS = { square: [600, 600, 1, 0], strip: [600, 1800, 1 / 3, 0], end: [600, 1800, 1, -1200], wide: [1333, 777, 0.45, 0] };
const draw = (id, [W, H, scale, y], photo) => `(ctx,E)=>{const b=E.BGS.find(b=>b.id==='${id}');ctx.translate(0,${y});ctx.scale(${scale},${scale});
  b.draw(ctx,{W:${W},H:${H}},E.mulberry32(${id.length * 991 + W}),{bgColor:'#2a4d7a'},${photo ? 'window.__photos[0]' : 'null'})}`;
export default [
  ...IDS.flatMap((id) => Object.entries(VIEWS).map(([view, v]) => ({ name: `bg-${id}-${view}`, js: draw(id, v, id === 'image') }))),
  { name: 'bg-image-empty', js: draw('image', VIEWS.square, false) },
];
