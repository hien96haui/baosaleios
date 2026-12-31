(function(){
  if(location.hostname!=='dashboard.mayzing.com'||!/^\/dashboard\/orders\/?$/.test(location.pathname))return false;
  window.__mayzingPicked=null;
  if(window.__mayzingPicker)document.removeEventListener('click',window.__mayzingPicker,true);
  window.__mayzingPicker=function(ev){
    ev.preventDefault();ev.stopImmediatePropagation();
    let e=ev.target;
    const valid=s=>/^(?:\d+|\d{1,3}(?:[,. ]\d{3})+)$/.test((s||'').trim());
    if(!valid(e.innerText))return;
    const parts=[];
    for(let n=e;n && n!==document.body;n=n.parentElement){
      let part=n.tagName.toLowerCase();
      let pos=1;for(let s=n.previousElementSibling;s;s=s.previousElementSibling)if(s.tagName===n.tagName)pos++;
      parts.unshift(part+':nth-of-type('+pos+')');
    }
    window.__mayzingPicked='body > '+parts.join(' > ');
    e.style.outline='3px solid #11845b';
    document.removeEventListener('click',window.__mayzingPicker,true);
    window.__mayzingPicker=null;
  };
  document.addEventListener('click',window.__mayzingPicker,true);return true;
})()
