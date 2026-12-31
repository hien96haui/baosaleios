(function(){
  if(location.protocol !== 'https:' || location.hostname !== 'dashboard.mayzing.com' ||
     !/^\/dashboard\/orders\/?$/.test(location.pathname)) return null;
  const norm = s => (s||'').replace(/\s+/g,' ').trim();
  const visible = e => e && e.getClientRects().length && getComputedStyle(e).visibility !== 'hidden';
  const integer = s => {
    s=norm(s);
    if(!/^(?:\d+|\d{1,3}(?:[,. ]\d{3})+)$/.test(s)) return null;
    const n=Number(s.replace(/[,. ]/g,''));
    return Number.isSafeInteger(n) && n>=0 && n<=1000000000?n:null;
  };
  if(window.__mayzingSelector) {
    try { const e=document.querySelector(window.__mayzingSelector); return visible(e)?integer(e.innerText):null; } catch(e){return null;}
  }
  const candidates = [];
  for (const e of document.querySelectorAll('body *')) {
    // Filter by direct text before asking Chromium for layout/innerText.
    // Do not calculate innerText for every row or all descendants of the table.
    const direct=e.children.length
      ? Array.from(e.childNodes||[]).filter(n=>n.nodeType===3).map(n=>n.nodeValue).join(' ')
      : e.textContent;
    if(norm(direct).toUpperCase()!=='ORDERS' || !visible(e)) continue;
    let p=e.parentElement;
    for(let i=0;p && i<5;i++,p=p.parentElement) {
      const t=norm(p.innerText);
      const match=t.match(/^ORDERS\s*([\d,. ]+)$/i);
      if(!match) continue;
      const n=integer(match[1]);
      if(n===null) continue;
      let context=p.parentElement;
      for(let j=0;context && j<5;j++,context=context.parentElement){
        const ct=norm(context.innerText).toUpperCase();
        if(ct.includes('UNITS SOLD') && ct.includes('PROFIT')){
          candidates.push(n); break;
        }
      }
      break;
    }
  }
  const unique=[...new Set(candidates)];
  return unique.length===1?unique[0]:null;
})()
