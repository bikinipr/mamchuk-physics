import {h,mount} from './ui.js?v=202611091430';

export async function media(view,params,ctx){
 const archive=location.hash.startsWith('#/archive');
 if(archive && ctx.me.role!=='tutor')return;
 const kind=archive?'exercise':'card';
 const entries=await ctx.api.select('physics_media',{cols:'id,topic',eq:{kind},order:'id'});
 const names=['Тепло · №14','Тепло · №4','Тепло · №5','Тепло · №8','Тепло · №16','Тепловые явления · часть 2','Кинематика · часть 2','Кинематика · №6','Кинематика · №12','Кинематика · №14','Кинематика · №7','Статика','Динамика','Импульс','Механика · №16','Механика · часть 2'];
 const groups=[...new Set(entries.map(r=>r.topic))].map((topic,i)=>({title:archive?names[i]:topic,rows:entries.filter(r=>r.topic===topic)}));
 const base=archive?'#/archive':'#/theory/gallery';
 const title=archive?'Задания на проверку':'Шпаргалки';
 const group=groups.find(g=>g.rows.some(r=>String(r.id)===params.at(-1)));
 if(!group){
  mount(view,h`<div class="tl"><div class="tl-nav"><a href="${archive?'#/trainer':'#/theory'}">← ${archive?'Банк задач':'Все темы'}</a></div>
  <h1>${title}</h1><p class="muted">${entries.length} ${archive?'изображений · Видны только преподавателю':'карточек'} · Темы — ${groups.length}</p>
  <div class="tl-grid">${groups.map(g=>h`<a class="card tl-tile" href="${base}/${g.rows[0].id}"><strong>${g.title}</strong><p>${g.rows.length} →</p></a>`)}</div></div>`);return;
 }
 const pos=group.rows.findIndex(r=>String(r.id)===params.at(-1));
 const item=group.rows[pos];
 mount(view,h`<div class="tl"><a href="${base}">← ${title}</a><h2>${group.title}</h2>
 <div class="tl-nav"><button class="btn btn-soft" data-prev ${pos?'':'disabled'}>← Назад</button>
 <select aria-label="Номер изображения">${group.rows.map((r,i)=>h`<option value="${r.id}" ${i===pos?'selected':''}>${i+1} из ${group.rows.length}</option>`)}</select>
 <button class="btn btn-primary" data-next ${pos+1===group.rows.length?'disabled':''}>Далее →</button></div>
 <div class="card" data-picture>Загрузка…</div></div>`);
 const go=id=>{location.hash=base+'/'+id};
 view.querySelector('select').onchange=e=>go(e.target.value);
 view.querySelector('[data-prev]').onclick=()=>go(group.rows[pos-1].id);
 view.querySelector('[data-next]').onclick=()=>go(group.rows[pos+1].id);
 const box=view.querySelector('[data-picture]');
 try{
  const [row]=await ctx.api.select('physics_media',{cols:'image',eq:{id:item.id,kind}});
  const pic=new Image();
  pic.alt=group.title+' · '+(pos+1);
  pic.style.cssText='display:block;width:100%;height:auto;max-height:72dvh;object-fit:contain;cursor:zoom-in';
  pic.onclick=()=>{pic.style.maxHeight=pic.style.maxHeight==='none'?'72dvh':'none'};
  pic.src='data:image/webp;base64,'+row.image;
  await pic.decode();box.replaceChildren(pic);
 }catch{box.textContent='Не удалось открыть изображение. Обновите страницу.'}
}

export async function collections(view,params,ctx){
 const [list,links]=await Promise.all([
  fetch('../study/index.json').then(r=>r.json()),ctx.api.select('mc11_links')
 ]);
 const topics=list.filter(t=>ctx.me.role==='tutor'||links.some(l=>l.slug===t.slug&&l.published));
 mount(view,h`<div class="tl"><a href="#/trainer">← Каталог по номерам</a>
 <h1>Задачи по темам</h1><p class="muted">Всего задач — ${topics.reduce((s,t)=>s+t.problems,0)}</p>
 ${!topics.length?h`<p>Попроси преподавателя открыть доступ к модулям курса.</p>`:''}
 <div class="tl-grid">${topics.map(t=>h`<a class="card tl-tile" href="#/theory/topic/${t.slug}/tasks"><small>${t.section} · ${t.problems}</small><strong>${t.title} →</strong></a>`)}</div></div>`);
}
