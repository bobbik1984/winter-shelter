# Recreate the local, standalone siting sketch from the Godot grid probe.
# Run grid.gd.txt as tests/grid.gd inside a prepared Ridge game copy.
# Pass the resulting grid.json (one directory above game) and the output HTML path.
import json
import sys
from pathlib import Path

grid, output = map(Path, sys.argv[1:])
points = json.loads(grid.read_text(encoding="utf-8"))
assert len(points[1]) == 161 * 105
template = r'''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>隔脊 · 试着选一块雪</title>
<style>
*{box-sizing:border-box}body{color:#ebf4fa;background:#0e202c;font:15px/1.55 system-ui,"Microsoft YaHei",sans-serif;margin:0}main{max-width:1080px;margin:auto;padding:26px 20px}header,nav,.line{display:flex;gap:8px;align-items:center;flex-wrap:wrap}header,.line{justify-content:space-between}h1{font-size:27px;letter-spacing:1px;margin:0}small,footer,p{color:#adbfca;font-size:13px}small{letter-spacing:1px}nav{margin:14px 0}button{background:#223b4b;color:inherit;border:1px solid #3b5566;padding:9px 14px;border-radius:9px;cursor:pointer;font:inherit}button:hover{border-color:#fad598}button.active,button.primary{background:#f7c579;border-color:transparent;color:#12232f;font-weight:bold}section{display:grid;grid-template-columns:1.08fr 1fr;gap:18px}article{background:#162e3d;border:1px solid #38515e;border-radius:15px;padding:16px;min-width:0}canvas,svg{display:block;width:100%;border-radius:9px}canvas{cursor:crosshair;touch-action:none;margin:12px 0}b{color:#ffd18a}#reason{font-weight:600;font-size:17px;margin-top:14px}#why{min-height:40px;margin:6px 0 14px}#extra{display:flex;gap:14px;margin-top:10px}input{accent-color:#ffc373}#stats{font-size:16px;word-spacing:4px;margin:12px 0;color:#cce7f2}footer{margin-top:15px}button:disabled{opacity:.45;cursor:default}#result{color:#a6edcf}p{margin:8px 0}#scene{margin-left:auto}#scene button{font-size:14px;padding:7px 12px}@media(max-width:750px){main{padding:12px}section{grid-template-columns:1fr}#scene{margin:6px 0}article{padding:12px}h1{font-size:22px}button{padding:8px 11px}#stats{font-size:14px}#why{min-height:0}small{font-size:12px}}
</style>
<main><header><div><small>隔脊　/　交互草案　01</small><h1>在脚下选一块雪</h1></div><nav id="scene"><button>岩后</button><button>林边</button><button>深雪坡</button><button>林间</button></nav></header>
<section><article><div class="line"><strong>西风 →</strong><small>白点是你　·　虚线内均可拖动</small></div><canvas id="map" width="960" height="736" aria-label="拖动或点击雪地移动蓝图，箭头为入口"></canvas><div class="line"><small>蓝色越深越背风　·　圆圈半径 4 米</small><button id="home">回到脚下</button></div></article>
<article><strong>修建</strong><nav id="type"><button>雪沟</button><button>高床雪洞</button><button>单坡棚</button></nav>
<div class="line"><small id="dir"></small><button id="turn">转动入口 ↻</button></div><div id="stats"></div>
<svg id="cut" viewBox="0 0 430 194" aria-label="营地剖面示意"></svg><div id="extra"><label><input type="checkbox" id="fire" checked>门口有火</label><label><input type="checkbox" id="wall" checked>火后有反射墙</label></div>
<div id="reason"></div><p id="why"></p><div class="line"><button class="primary" id="accept">确认落点</button><span id="result"></span></div>
</article></section>
<footer>沿用《隔脊》开局地形，按 0.2 米间隔从 Godot 采样并插值。探雪数据在这里始终可见，方便对照。占地、净空和剖面为玩法草案，未模拟全部施工碰撞、寻路或耗材。此页仅供试摆，不影响存档。</footer></main>
<script>const [obj,data]=__DATA__;
const $=id=>document.getElementById(id), ctx=$("map").getContext("2d"), places=[[3.1,-3.85,0],[ -5,0,0],[6,-3,1],[-6.25,.8,2]], dirs=["东","南","西","北"]
let idx=0,k=0,q=0,x,z,cx,cz,bg
const at=(x,z)=>{
 let u=Math.max(0,Math.min(159.999,x*5+80)),v=Math.max(0,Math.min(103.999,z*5+56)),i=Math.floor(u)+Math.floor(v)*161
 u%=1;v%=1
 return data[i].map((a,j)=>((a*(1-u)+data[i+1][j]*u)*(1-v)+(data[i+161][j]*(1-u)+data[i+162][j]*u)*v)/(j==1?10:100))
}
function drawBase(){
 for(let j=0;j<736;j+=4)for(let i=0;i<960;i+=4){
 let [d,s,w,h]=at(cx+(i-480)/77,cz+(j-368)/77)
 let a=w*1.1+((h+6)*5%1<.07?.085:0)
 ctx.fillStyle=`rgb(${225-a*188},${239-a*106},${245-a*54})`
 ctx.fillRect(i,j,4,4)
 }
 ctx.save();ctx.translate(480,368);ctx.scale(77,77);ctx.translate(-cx,-cz)
 for(let [ox,oz,t,r] of obj){
 ctx.beginPath()
 if(t===0){
 for(let a=0;a<6.28;a+=.7854)ctx.lineTo(ox+Math.cos(a)*r*(.91+.09*Math.sin(a*3)),oz+Math.sin(a)*r*(.91+.09*Math.sin(a*3)))
 ctx.closePath();ctx.fillStyle="#607380";ctx.fill();ctx.fillStyle="#cfdee8";
 ctx.beginPath();ctx.ellipse(ox-.12,oz-.22,r*.76,r*.64,-.4,0,7);ctx.fill()
 }else{
 ctx.fillStyle=t===1?"#234d51":"#685850"
 for(let j=0;j<20;j++){let a=Math.PI*j/10,b=r*(j%2?.55:1.2);ctx.lineTo(ox+b*Math.cos(a),oz+b*Math.sin(a))}
 ctx.fill();ctx.beginPath();ctx.arc(ox-.06,oz-.07,.19,0,7);ctx.fillStyle="#dee9ed";ctx.fill()
 }
 }
 ctx.beginPath();ctx.arc(cx,cz,4,0,7);ctx.strokeStyle="#264757";ctx.lineWidth=.027;ctx.setLineDash([.12,.11]);ctx.stroke();ctx.restore()
 bg=ctx.getImageData(0,0,960,736)
}
function draw(){
 $("result").textContent=""
 const [d,s,w]=at(x,z),a=q*Math.PI/2,C=Math.cos(a),S=Math.sin(a),L=[1.28,1.36,1.25][k],B=[.66,1,.85][k]
 let block="",tree=false,min=d
 for(let [ox,oz,t,r] of obj){
 let u=(ox-x)*C+(oz-z)*S,v=(oz-z)*C-(ox-x)*S
 if(Math.hypot(Math.max(0,Math.abs(u)-L),Math.max(0,Math.abs(v)-B))<r)block=t?"床位压到树干":"与岩堆重叠"
 else if(u>L&&u<L+1.25&&Math.abs(v)<r+.34)block="入口被挡住"
 if(t===1&&Math.hypot(u,v)<3.1&&u<0)tree=true
 }
 for(let i of [-L,0,L])for(let j of [-B,0,B])min=Math.min(min,at(x+C*i-S*j,z+S*i+C*j)[0])
 if(!block&&k===1)block=d<2?"中心雪深不足 2 米":s<8?"坡度不足 8°":min<1.5?"边缘雪层太薄":""
 if(!block&&k===0&&min<.3)block="沟边积雪不足"
 if(!block&&k!==1&&s>28)block="坡太陡"
 ctx.putImageData(bg,0,0);ctx.save();ctx.translate(480,368);ctx.scale(77,77);ctx.translate(x-cx,z-cz);ctx.rotate(a)
 ctx.fillStyle=block?"#ae322f55":"#12706377";ctx.strokeStyle=block?"#ab382c":"#104e48";ctx.lineWidth=.055
 ctx.beginPath();ctx.roundRect(-L,-B,2*L,2*B,k===1?.91:.14);ctx.fill();ctx.stroke()
 ctx.beginPath();ctx.moveTo(L-.22,0);ctx.lineTo(L+.57,0);ctx.lineTo(L+.34,-.22);ctx.moveTo(L+.57,0);ctx.lineTo(L+.34,.22);ctx.stroke()
 ctx.beginPath();ctx.arc(0,0,.085,0,7);ctx.fillStyle="#ffbf5c";ctx.fill()
 ctx.restore();ctx.beginPath();ctx.arc(480,368,12,0,7);ctx.lineWidth=6;ctx.strokeStyle="#142f42";ctx.fillStyle="#fff";ctx.fill();ctx.stroke()
 $("stats").textContent=`雪深 ${d.toFixed(2)} 米　坡度 ${s.toFixed(1)}°　挡风 ${Math.round(w*100)}%`
 $("dir").textContent=`入口朝${dirs[q]}　·　距脚下 ${Math.hypot(x-cx,z-cz).toFixed(1)} 米`
 $("extra").style.display=k===2?"flex":"none"
 let deep=Math.min(1.12,Math.max(.08,min-.09)),rise=Math.max(0,1.04-deep),f=$("fire").checked,r=$("wall").checked
 $("reason").style.color=block?"#ffaf98":"#9de3c8"
 $("reason").textContent=block||[rise>0?"浅雪沟 · 需要垒墙":"深雪沟 · 借雪壁挡风","高床雪洞 · 从坡侧掏入",tree?"单坡棚 · 可借林木作支撑":"单坡棚 · 另需立柱"][k]
 $("why").textContent=block?(k===1&&d<2?"换成雪沟，或把落点移到更深的地方。":"试试转动入口，或向旁边挪半步。"):[`按占地内薄处试算，可下挖 ${deep.toFixed(2)} 米。`+(rise>0?`还需垒高 ${rise.toFixed(2)} 米。`:"屋面接近原雪面。"),"保留原坡面，入口低于睡台。剖面只展示高差，尚未验证洞顶厚度。",!f?"火已灭，反射墙不再提供额外回热。":r?"火位于开口与墙之间，床位可额外借热。":"床位只获得门火直热。"][k]+(q===2?" 入口迎风。":"")
 $("accept").disabled=!!block
 for(let [id,n] of [["scene",idx],["type",k]])Array.from($(id).children).forEach((el,i)=>el.classList.toggle("active",i===n))
 section(deep,rise,d,f,r,block)
}
function section(deep,rise,d,f,r,block){
 let y=72+deep*66,top=72-rise*66,base=72+d*66
 let snow="#d9e9f0",wood="#906647",night="#142e42",warm="#ffbd68"
 const path=(p,c)=>`<path d="${p}" fill="${c}"/>`,txt=(x,y,t,c=night)=>`<text x="${x}" y="${y}" fill="${c}" font-size="14">${t}</text>`
 const bed=y=>`<rect x="119" y="${y-10}" width="114" height="10" rx="4" fill="${wood}"/><rect x="124" y="${y-22}" width="100" height="12" rx="6" fill="${warm}"/>`
 let v=`<rect width="430" height="194" fill="#436579"/>`
 if(block)v+=txt(28,96,"当前落点不可用，移动后再查看剖面。","#fff")
 else if(k===0){
 v+=path(`M0 72 H44 L82 ${top} H295 L350 72 H430 V194 H0Z`,snow)
 v+=path(`M0 ${base} H430 V194 H0Z`,"#8b9293")
 v+=path(`M92 ${top} H285 V${Math.max(top+5,y-34)} L334 72 H371 L289 ${y} H92Z`,night)+bed(y)
 v+=path(`M75 ${top} l110 -14 114 14 v7 H75Z`,wood)
 v+=txt(21,24,"纵剖面  /  沟底与原雪面","#fff")+txt(312,57,"原雪面","#fff")
 v+=`<path d="M0 72 H430" stroke="#539ab8" stroke-width="2" stroke-dasharray="6 5"/>`
 v+=txt(12,106,deep.toFixed(2)+" m")
 }else if(k===1){
 v+=path("M0 44 Q145 6 252 58 T430 119 V194 H0Z",snow)+path("M77 128 Q65 42 152 53 Q230 53 245 103 L352 117 L369 146 H247 V158 H217 V128Z",night)+bed(128)
 v+=txt(16,28,"纵剖面  /  高床雪洞","#fff")+txt(119,149,"睡台")+txt(257,174,"低入口")
 }else{
 v+=path("M0 148 H430 V194 H0Z",snow)+path("M82 148 V111 L240 49 V148Z",night)+bed(148)+path("M70 108 L251 33 L257 47 L74 123Z M229 51 h8 V148 h-8Z",wood)
 if(r)v+=path("M347 148 v-64 h16 v64Z",wood)+txt(332,75,"反射墙","#fff")
 if(f)v+=path("M280 148 Q260 136 289 100 Q289 118 303 125 Q315 142 300 148Z",warm)
 if(r&&f)v+=`<path d="M310 120 Q350 106 320 99 T202 100 l11 -7 m-11 7 l12 5" stroke="#ffcf84" stroke-width="3" fill="none"/>`
 v+=txt(16,24,"纵剖面  /  火与开口","#fff")+txt(270,170,f?"门火":"火已灭")
 }
 $("cut").innerHTML=v
}
function reset(i){
 idx=i;[cx,cz,k]=places[i];x=cx;z=cz;q=k===2?0:1
 drawBase();draw()
}
Array.from($("scene").children).forEach((e,i)=>e.onclick=()=>reset(i))
Array.from($("type").children).forEach((e,i)=>e.onclick=()=>{k=i;draw()})
$("home").onclick=()=>{x=cx;z=cz;draw()}
$("turn").onclick=()=>{q=(q+1)%4;draw()}
$("fire").onchange=$("wall").onchange=draw
$("accept").onclick=()=>{$("result").textContent=`已选 (${x.toFixed(2)}, ${z.toFixed(2)}) · 朝${dirs[q]}`}
function move(e){
 let b=$("map").getBoundingClientRect(),u=((e.clientX-b.x)/b.width*960-480)/77,v=((e.clientY-b.y)/b.height*736-368)/77,l=Math.max(1,Math.hypot(u,v)/4)
 x=cx+u/l;z=cz+v/l;draw()
}
$("map").onpointerdown=e=>{$("map").setPointerCapture(e.pointerId);move(e)}
$("map").onpointermove=e=>{if($("map").hasPointerCapture(e.pointerId))move(e)}
reset(0)
</script></html>'''
output.write_bytes(template.replace("__DATA__", json.dumps(points, separators=(",", ":")).replace("<", r"\u003c")).encode("utf-8"))
