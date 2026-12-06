// v41.24.8 — icone duotone dallo sprite in index.html (nessun CDN). Uso: PGICO.el('i-dado','ico-giochi') oppure PGICO.html(...)
(function(w){
const NS='http://www.w3.org/2000/svg';
function icoEl(id,cls){
  const s=document.createElementNS(NS,'svg');
  s.setAttribute('class',('ico'+(cls?' '+cls:'')).trim());
  s.setAttribute('aria-hidden','true');s.setAttribute('focusable','false');s.setAttribute('viewBox','0 0 24 24');
  const uf=document.createElementNS(NS,'use');uf.setAttribute('href','#'+id+'-f');uf.setAttribute('class','icf');
  const us=document.createElementNS(NS,'use');us.setAttribute('href','#'+id+'-s');us.setAttribute('class','ics');
  s.append(uf,us);return s;
}
function icoHTML(id,cls){return '<svg class="ico'+(cls?' '+cls:'')+'" viewBox="0 0 24 24" aria-hidden="true" focusable="false"><use href="#'+id+'-f" class="icf"/><use href="#'+id+'-s" class="ics"/></svg>'}
w.PGICO={el:icoEl,html:icoHTML};
})(window);
