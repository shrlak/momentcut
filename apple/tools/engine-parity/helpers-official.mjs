// Helper cases of 공식 프레임 (frames/official-art.js): every motif, and every whole frame (background + decorations) in four layouts.
// The Swift calls are in Tools/engine-probe/HelpersOfficial.swift. The motifs are private in the web file, so the page loads a copy
// of it that also hands them out. Loading the engine module replaces window.MC, so the drawn stickers are put back if they are missing.
const load = `const O=window.__official||(()=>{if(!window.MC.ART)window.MC.ART=E.ART;const q=new XMLHttpRequest();q.open('GET','/app/src/engine/legacy/official-art.js',false);q.send();
(0,eval)(q.responseText.replace('\\nwindow.MCOFFICIAL = {','\\nwindow.__official = { star, sparkle, dot, heart, leafOval, flower, mugunghwa, carnation, moon, crescent, songpyeon, persimmon, maple, pumpkin, bat, ghost, shamrock, coin, egg, tulip, bunny, firework, tie, pinwheel, balloon, pine, berries, ornament, bow, nut, irisLeaves, swing, wheelCake, apple, wheat, jamo, lace, stripes, cloudKR, rule, freeSpots, feet, fill, '));return window.__official})();`;
// photos and footer of the layouts, the same numbers as in HelpersOfficial.swift
const layout = `const LAY=(type)=>{const [k,W,H,x,y,w,h,g,cols,rows]={strip:[1,600,1800,40,50,520,390,20,1,4],wide:[1.1,1820,505,40,40,420,315,20,4,1],
square:[1.7,1200,1200,50,50,538,403,24,2,2],grid6:[1.7,1200,1600,50,56,538,403,24,2,3]}[type],slots=[];
for(let i=0;i<cols*rows;i++)slots.push({x:x+(i%cols)*(w+g),y:y+Math.floor(i/cols)*(h+g),w,h});
const fy=y+rows*h+(rows-1)*g;return {type,k,W,H,slots,footer:{y:fy,h:H-fy},n:cols*rows,cols,rows}};`;
const motif = (name, calls, before = '') => ({ name: 'official-' + name, js: `(ctx,E)=>{${load}${before}${calls.map((c) => `O.${name}(ctx,${c});`).join('')}}` });
const frame = (bg, type) => ({ name: `official-frame-${bg}-${type}`, js: `(ctx,E)=>{${load}${layout}const L=LAY('${type}'),s=600/Math.max(L.W,L.H),bg='off_${bg}';ctx.scale(s,s);O.bgs().find((b)=>b.id===bg).draw(ctx,L);O.over(ctx,L,{bg})}` });
const BGS = 'kr_seollal kr_boreum kr_children kr_parents kr_teacher kr_dano kr_liberate kr_chuseok kr_hangeul kr_christmas us_newyear us_valentine us_stpatrick us_easter us_mothers us_fathers us_july4th us_halloween us_thanks us_christmas'.split(' ');
export default [
  motif('star', ["100,100,60,'#f00'", "300,120,80,'#0a0',7,0.6", "480,300,70,'rgba(0,0,255,.5)',4,0.3,0.7"]),
  motif('sparkle', ["150,150,90,'#fa0'", "400,380,33.3,'rgba(20,20,20,.6)'"]),
  motif('dot', ["150,150,90,'#fa0'", "400,380,3.3,'#123'"]),
  motif('heart', ["150,150,120,'#c43a5c'", "420,400,31.7,'rgba(196,58,92,.5)'"]),
  motif('leafOval', ["100,100,200,40,0.4,'#4e7a3a'", "300,400,120,8,-2.1,'#4e7a3a','rgba(255,255,255,.7)'", "60,500,300,60,0,'#5d8a52','#fff'"]),
  motif('flower', ["150,150,100,'#f7b6c6','#fff6d0'", "420,380,90,'#ffe08a','#a00',8,0.3,0.4"]),
  motif('mugunghwa', ["150,150,110", "430,400,70,0.8,'#fff'"]),
  motif('carnation', ["150,150,180", "430,350,120,'#e05a78','#f7a3b3',0.45"]),
  motif('moon', ["200,200,80", "450,450,40,'#fff6dc','rgba(200,120,40,.6)'"]),
  motif('crescent', ["200,200,120,'#a80'", "460,460,44,'#333'"]),
  motif('songpyeon', ["180,150,240,'#f3a8b9'", "430,430,90,'#9cc98a',-0.4"]),
  motif('persimmon', ["200,220,130", "470,480,32"]),
  motif('maple', ["200,200,300,0,'#c8452a'", "470,470,90,2.4,'#d6a92eb0'"]),
  motif('pumpkin', ["200,200,260", "430,440,180,'#e0782a',true", "120,480,90,'#f6a043',false"]),
  motif('bat', ["200,200,300", "450,440,120,'#0d0714',-0.3"]),
  motif('ghost', ["180,220,300", "450,440,120,0.4"]),
  motif('shamrock', ["180,220,300", "450,440,120,'rgba(47,138,74,.55)',2"]),
  motif('coin', ["180,220,120", "450,440,33"]),
  motif('egg', ["150,150,220,'#cfe6ff','#8fb6e8','#fff'", "430,160,200,'#ffd6e0','#f29ab0','#888',0.3,1", "300,440,230,'#e6dcff','#a58ad8','#fff',-0.2,2"]),
  motif('tulip', ["180,150,240,'#f29ab0'", "430,380,120,'#ffd166',0.5"]),
  motif('bunny', ["200,250,360", "470,480,120,'#cba'"]),
  motif('firework', ["200,200,150,'#a80'", "450,440,20,'#1f3c7a',12,11", "450,140,90,'#b22234',9,1234567"]),
  motif('tie', ["200,200,320", "450,440,150,'#a8323f','#e8c877',-0.25"]),
  motif('pinwheel', ["200,150,300,['#ff6b8b','#ffd166','#5cc8a8','#6f9bff']", "450,350,160,['#ff6b8b','#ffd166'],0.8"]),
  motif('balloon', ["200,150,300,'#ff8fab'", "450,350,40,'#ffd166'"]),
  motif('pine', ["40,100,400,0.35", "400,560,300,-1.7,'#4a8a60'"]),
  motif('berries', ["200,200,80", "450,450,12,'#2f5d43'"]),
  motif('ornament', ["200,300,110,'#2f5d43'", "450,450,13,'#c8202f','#fff'"]),
  motif('bow', ["200,200,340,'#c8202f'", "450,450,70,'#b99560'"]),
  motif('nut', ["150,150,250,0", "430,150,250,1,0.4", "300,430,250,2,-0.3"]),
  motif('irisLeaves', ["150,400,360", "420,560,200,'#2f6a43',-1"]),
  motif('swing', ["200,250,440", "470,450,130,'#2f6fd0'"]),
  motif('wheelCake', ["200,250,150", "470,470,22"]),
  motif('apple', ["200,250,340", "470,470,60"]),
  motif('wheat', ["200,550,500,0.2", "470,570,200,-0.35,'#9a4a2a'"]),
  motif('jamo', ["200,200,180.6,'ㅎ','#1f1c2b'", "430,430,64.5,'한글','#a3242f',-0.4,0.6"]),
  motif('lace', ["0,600,80,31,'#fff'", "30,511,300,12.5,'rgba(200,60,90,.9)'"], "ctx.fillStyle='#e8a0b0';ctx.fillRect(0,0,600,600);"),
  motif('stripes', ["0,0,600,100,'#b22234','#ffffff',7", "50,200,300,333,'#1f3c7a','#eee',2"]),
  motif('cloudKR', ["200,250,340,'#b08a3c'", "470,470,60,'rgba(176,138,60,.85)'"]),
  ...BGS.flatMap((bg) => ['strip', 'wide', 'square', 'grid6'].map((type) => frame(bg, type))),
];
