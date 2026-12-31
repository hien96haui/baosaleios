const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const code=fs.readFileSync('Sources/Resources/read_count.js','utf8');
function element(text,children=[]){ let e={innerText:text,textContent:text,childNodes:[],children,parentElement:null,getClientRects:()=>[1]};children.forEach(c=>c.parentElement=e);return e;}
function run(n,path='/dashboard/orders', selector='', hidden=false){
 const count=element(n);
 const label=element('ORDERS');
 const metric=element('ORDERS\n'+n,[label,count]);
 const units=element('UNITS SOLD\n865');
 const profit=element('PROFIT\n€10,647.31');
 const bar=element('UNITS SOLD\n865\nORDERS\n'+n+'\nPROFIT\n€10,647.31',[units,metric,profit]);
 const heading=element('Orders');
 const body=element('Orders\n'+bar.innerText,[heading,bar]);
 const all=[heading,bar,units,metric,label,count,profit];
 if(hidden)label.getClientRects=()=>[];
 return vm.runInNewContext(code,{window:{__mayzingSelector:selector},location:{protocol:'https:',hostname:'dashboard.mayzing.com',pathname:path},document:{querySelectorAll:()=>all,querySelector:()=>count},getComputedStyle:()=>({visibility:'visible'})});
}
assert.equal(run('708'),708);
assert.equal(run('709'),709);
assert.equal(run('1,234'),1234);
assert.equal(run('1.234'),1234);
assert.equal(run('—'),null);
assert.equal(run('708','/login'),null);
assert.equal(run('999','/dashboard/orders','body > div'),999);
assert.equal(run('708','/dashboard/orders','',true),null);
console.log('PASS: 8 parser fixtures');
