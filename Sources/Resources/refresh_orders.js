(function(){
  if(location.protocol!=='https:' || location.hostname!=='dashboard.mayzing.com' ||
     !/^\/dashboard\/orders\/?$/.test(location.pathname)) return 'WRONG_PAGE';
  const norm=s=>(s||'').replace(/\s+/g,' ').trim().toLowerCase();
  const isRefresh=s=>['refresh','refresh orders','refresh data'].includes(norm(s));
  const candidates=Array.from(document.querySelectorAll('button,[role="button"],a')).filter(e=>{
    if(!e.getClientRects().length || getComputedStyle(e).visibility==='hidden') return false;
    return [e.getAttribute('aria-label'),e.getAttribute('title'),e.innerText].some(isRefresh);
  });
  // Never guess which control to click when there is more than one matching button.
  if(candidates.length!==1) return candidates.length?'AMBIGUOUS':'NOT_FOUND';
  const button=candidates[0];
  if(button.disabled || button.getAttribute('aria-disabled')==='true' || button.getAttribute('aria-busy')==='true')return 'BUSY';
  window.__mayzingRefreshState={started:Date.now(),button:button};
  try{button.click();return 'CLICKED';}catch(e){window.__mayzingRefreshState=null;return 'ERROR';}
})()
