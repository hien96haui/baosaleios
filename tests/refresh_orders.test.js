const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const refresh=fs.readFileSync('Sources/Resources/refresh_orders.js','utf8');
const ready=fs.readFileSync('Sources/Resources/refresh_ready.js','utf8');
let clicks=0;
function el(text,attrs={},disabled=false){return {innerText:text,disabled,isConnected:true,getClientRects:()=>[1],getAttribute:k=>attrs[k]||null,click:()=>{clicks++}}}
function scenario(els,path='/dashboard/orders'){
 let now=10000;let context={window:{},location:{protocol:'https:',hostname:'dashboard.mayzing.com',pathname:path},document:{querySelectorAll:()=>els},getComputedStyle:()=>({visibility:'visible'}),Date:{now:()=>now}};
 return {run:()=>vm.runInNewContext(refresh, context),ready:()=>vm.runInNewContext(ready,context),tick:n=>now+=n};
}
let r=scenario([el("Export"),el("Refresh")]);
assert.equal(r.run(),"CLICKED");assert.equal(clicks,1);assert.equal(r.ready(),"WAIT");r.tick(5000);assert.equal(r.ready(),"READY");
assert.equal(scenario([el("Export")]).run(),"NOT_FOUND");
assert.equal(scenario([el("Refresh"),el("Refresh")]).run(),"AMBIGUOUS");
assert.equal(scenario([el("Refresh",{},true)]).run(),"BUSY");
assert.equal(scenario([el("Refresh")],"/login").run(),"WRONG_PAGE");
let busy=el("Refresh");r=scenario([busy]);assert.equal(r.run(),"CLICKED");busy.disabled=true;r.tick(5000);assert.equal(r.ready(),"WAIT");busy.disabled=false;assert.equal(r.ready(),"READY");
assert.equal(scenario([el("",{"aria-label":"Refresh orders"})]).run(),"CLICKED");
console.log("PASS: Refresh control detection and readiness");
