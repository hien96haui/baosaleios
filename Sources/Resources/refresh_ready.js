(function(){
  if(location.protocol!=='https:' || location.hostname!=='dashboard.mayzing.com' ||
     !/^\/dashboard\/orders\/?$/.test(location.pathname)) return 'WRONG_PAGE';
  const state=window.__mayzingRefreshState;
  if(!state)return 'NO_STATE';
  const b=state.button;
  if(Date.now()-state.started<4500)return 'WAIT';
  if(b && b.isConnected && (b.disabled || b.getAttribute('aria-disabled')==='true' ||
       b.getAttribute('aria-busy')==='true'))return 'WAIT';
  return 'READY';
})()
