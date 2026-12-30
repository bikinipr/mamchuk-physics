import {sections,numbers as baseNumbers} from './sections.js';
import {h,mount} from '../app/js/ui.js?v=202611091430';
import {tasks} from './tasks.js';
const exams={oge:'ОГЭ',ege:'ЕГЭ'};
export function correct(value,key){
 const s=value.trim().replace(',','.');
 return /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/.test(s)&&Math.abs(Number(s)-key)<1e-9;
}
const memory=new Map();
import {CONFIG} from '../app/js/config.js?v=169';
let cache;
async function guest(fn,args){
 const res=await fetch(CONFIG.supabaseUrl+'/rest/v1/rpc/'+fn,{method:'POST',headers:{apikey:CONFIG.supabaseAnonKey,'Content-Type':'application/json'},body:JSON.stringify(args)});
 if(!res.ok)throw Error('Network');
 return res.json();
}
export async function physicsBank(view,[exam,id],ctx){
 const code=exam==='ege'?'ege':'oge';
 const hash=location.hash,numbers={...baseNumbers},all=[...tasks[code]];
 const student=ctx?.me.role==='student';
 const rpc=(fn,args={})=>ctx?ctx.api.rpc(fn,args):guest(fn,args);
 let offline=false;
 const key='mamchuck.166.'+(ctx?ctx.me.id+'.'+(ctx.studentId||ctx.me.role):'guest')+'.'+code;
 let state=memory.get(key)||{};
 try{state=JSON.parse(localStorage.getItem(key))||state}catch{}
 if(code==='oge'){
  try{
   if(!cache||cache.owner!==key||Date.now()-cache.time>30000){
    mount(view,h`<p role="status">Загружаем темы ОГЭ…</p>`);
    const rows=await rpc('physics_catalog');
    if(location.hash!==hash)return;
    cache={owner:key,time:Date.now(),rows};
   }
   for(const [k,topic,title,num,type,status] of cache.rows){
    numbers[k]=num;all.push([k,topic,title,'',type]);
    if(student)state[k]=status||'new';
   }
  }catch{offline=true;cache=null}
 }
 const url=(e,i)=>(ctx?'#/trainer/':'#')+e+(i?'/'+i:'');
 const active=all.find(t=>t[0]===id);
 const labels=sections[code];
 const num=active?numbers[id]:Number(id);
 const selected=Number.isInteger(num)&&num>0&&num<=labels.length?num:0;
 const pool=selected?all.filter(t=>numbers[t[0]]===selected):all;
 const solved=pool.filter(t=>state[t[0]]==='ok').length;
 const heading=selected?'№'+selected+' '+labels[selected-1]:'Все задания';
 const header=h`<div class="ex166">${Object.keys(exams).map(e=>h`<a href="${url(e)}" aria-current="${e===code?'page':'false'}">${exams[e]} · ${e==='oge'?'9':'10'} класс</a>`)}</div>`;
 const frame=body=>{
  mount(view,h`<div class="bank166">${header}<div class="layout168">
   <nav class="catalog168" aria-label="Номера заданий">
    <h2>Задания ${exams[code]} 2027</h2>
    <button class="toggle168" type="button" aria-controls="numbers168" aria-expanded="false">${selected?'Задание №'+selected:'Все задания'} · Выбрать номер</button>
    <div id="numbers168">
    ${['Все задания',...labels].map((label,i)=>{
      const count=i?all.filter(t=>numbers[t[0]]===i).length:all.length;
      return h`<a href="${url(code,i)}" aria-current="${selected===i?'page':'false'}"><span>${i?h`<b>№${i}</b> `:''}${label}</span><small aria-label="Задач: ${count}">${count}</small></a>`;
    })}
    </div>
   </nav>
   <div class="results168">${body}</div>
  </div></div>`);
  const btn=view.querySelector('.toggle168');
  const nav=view.querySelector('#numbers168');
  btn.onclick=()=>btn.setAttribute('aria-expanded',String(btn.getAttribute('aria-expanded')!=='true'));
  nav.onclick=()=>btn.setAttribute('aria-expanded','false');
  const current=nav.querySelector('a[aria-current="page"]');
  if(current&&nav.clientHeight)nav.scrollTop=Math.max(0,current.offsetTop-nav.clientHeight/3);
 };
 if(active?.length===5){
  const [k,topic,,,type]=active,full=type==='full';
  const rest=pool.slice(pool.indexOf(active)+1).concat(pool.slice(0,pool.indexOf(active)));
  const next=rest.find(t=>t[1]===topic&&['new','retry'].includes(state[t[0]]||'new'))||rest.find(t=>!['pending','ok'].includes(state[t[0]]));
  frame(h`<a class="back166" href="${url(code,selected)}">← Задание №${selected}</a>
   <article><small>ОГЭ · №${selected} · ${full?'Развёрнутый ответ':'Краткий ответ'}</small><h1>${topic}</h1>
   <p data-body style="white-space:pre-wrap;overflow-wrap:anywhere">Загрузка условия…</p>
   <form hidden><label>Ответ${full?h`<textarea required maxlength="5000" rows="6" style="width:100%;font:inherit;background:transparent;color:inherit;border:1px solid #498cc5;border-radius:12px;padding:12px"></textarea>`:h`<input required maxlength="250" autocomplete="off">`}</label><button>${full?(student?'Отправить преподавателю':'Сверить решение'):'Проверить'}</button></form>
   <p role="status" style="white-space:pre-wrap"></p><a class="next166" href="${url(code,next?.[0]||selected)}">${next?'Следующая задача':'К списку'} →</a></article>`);
  const body=view.querySelector('[data-body]'),form=view.querySelector('form'),out=view.querySelector('article [role=status]'),btn=form.querySelector('button');
  let item;
  try{item=await rpc('physics_item',{k});body.textContent=item.body}
  catch{body.textContent='Не удалось загрузить условие. Обнови страницу.';form.remove();return}
  form.hidden=false;
  if(state[k]==='pending'){out.textContent='На проверке у преподавателя';form.remove();return}
  form.onsubmit=async e=>{
   e.preventDefault();
   const response=form.querySelector('input,textarea').value.trim();
   if(!response||btn.disabled)return;
   btn.disabled=true;
   try{
    const r=student?await rpc('trainer_check',{p_task:item.id,p_answer:response,p_set:null,p_file:null}):await rpc('physics_check',{k,response});
    if(student)cache=null;
    if(r.pending||!full)state[k]=r.pending?'pending':r.correct?'ok':'retry';
    memory.set(key,state);try{localStorage.setItem(key,JSON.stringify(state))}catch{}
    out.textContent=r.pending?'Отправлено на проверку':[full?'Сравни своё решение с разбором':r.correct?'Верно!':'Проверь решение','Ответ · '+r.answer,r.solution].join('\n');
    if(r.pending)form.remove();
   }catch{out.textContent='Не удалось проверить ответ. Повтори попытку.'}
   finally{btn.disabled=false}
  };
  return;
 }
 if(active){
  const [uid,topic,title,body,unit,answer,hint,why]=active;
  const n=all.indexOf(active),next=all.slice(n+1).concat(all.slice(0,n)).find(t=>state[t[0]]!=='ok');
  frame(h`<a class="back166" href="${url(code,selected)}">← Задание №${selected}</a>
  <article><small>${topic} · №${selected}</small><h1>${title}</h1><p>${body}</p>
  <form><label>Ответ, ${unit}<input aria-label="Ответ, ${unit}" required inputmode="decimal" autocomplete="off" maxlength="24" placeholder="Введи число"></label><button>Проверить</button></form>
  <p role="status">${state[uid]==='ok'?'Уже решено верно':''}</p>
  <details><summary>Подсказка</summary><p>${hint}</p></details>
  <details class="solution166" ${state[uid]?'':'hidden'}><summary>Разбор решения</summary><p>${why}</p></details>
  <a class="next166" href="${next?url(code,next[0]):url(code)}">${next?'Следующая нерешённая задача':'К результатам'} →</a></article>`);
  const form=view.querySelector('form');
  form.onsubmit=async e=>{
   e.preventDefault();
   const value=form.querySelector('input').value;
   const msg=view.querySelector('[role=status]');
   if(!/^[+-]?(?:\d+(?:[.,]\d*)?|[.,]\d+)$/.test(value.trim())){msg.textContent='Введи только число без единиц измерения.';return}
   let ok=correct(value,answer);
   if(ctx?.me.role==='student'&&ctx.studentId){
     const button=form.querySelector('button');
     if(button.disabled)return;
     button.disabled=true;
     try{
       ok=await ctx.api.rpc('record_physics_answer',{sid:ctx.studentId,item:uid,answer:Number(value.trim().replace(',','.'))});
     }catch{
       msg.textContent='Не удалось сохранить ответ. Проверь подключение и повтори.';
       return;
     }finally{button.disabled=false}
   }
   if(ok||state[uid]!=='ok')state[uid]=ok?'ok':'retry';
   memory.set(key,state);
   try{localStorage.setItem(key,JSON.stringify(state))}catch{}
   msg.textContent=ok?'Верно! Можно перейти дальше.':'Пока неверно. Проверь единицы и попробуй ещё раз.';
   view.querySelector('.solution166').hidden=false;
  };
  return;
 }
 const intro=h`${offline?h`<p role="alert">Банк временно недоступен. Показаны стартовые задания.</p>`:''}<section class="summary166"><small>ФИЗИКА · ${exams[code]} 2027</small><h1>${heading}</h1>
 <div style="display:flex;flex-wrap:wrap;gap:12px;margin:12px 0">
 ${ctx?h`<a href="#/collections">Задачи по темам курса →</a>`:''}
 ${code==='oge'?h`<a href="${ctx?'#/trainer/practice':'../app/#/trainer/practice'}">Практика ОГЭ →</a>`:''}</div>
 ${pool.length?h`<p>Решено ${solved} из ${pool.length}</p><progress aria-label="Решено задач" value="${solved}" max="${pool.length}"></progress>`:''}</section>`;
 if(!pool.length){
   frame(h`${intro}<section class="empty168"><h2>Задач пока нет</h2><p>Выбери номер с ненулевым счётчиком или открой все задания.</p><a href="${url(code)}">Все задания ${exams[code]} →</a></section>`);
   return;
 }
 frame(h`${intro}
 <div class="tools166"><input type="search" aria-label="Поиск по теме или номеру" placeholder="Номер, тема или условие">
 <select aria-label="Статус задачи"><option value="">Все задачи</option><option value="new">Новые</option><option value="pending">На проверке</option><option value="retry">Работа над ошибками</option><option value="ok">Решённые</option></select></div>
 <div class="tools166"><select data-topic aria-label="Тема"><option value="">Все темы</option>${[...new Set(pool.map(t=>t[1]))].sort((a,b)=>a.localeCompare(b,'ru')).map(t=>h`<option>${t}</option>`)}</select><span data-total></span></div>
 <div class="list166"></div><p class="foot166">${student?"Ответы сохраняются в кабинете":"Результаты самопроверки хранятся в браузере"}</p>
 ${code==='oge'?h`<a class="back166" href="${ctx?'#/trainer/numbers':'https://mamchuck.ru/oge/fizika/'}">${ctx?'Подтемы ОГЭ':'Дополнительные задания ОГЭ'} →</a>`:''}`);
 const input=view.querySelector('input'),status=view.querySelector('select');
 const topic=view.querySelector('[data-topic]');
 let limit=24;
 function render(more=false){
  if(more!==true)limit=24;
  const norm=s=>s.toLowerCase().replaceAll('ё','е').trim();
  const q=norm(input.value);
  const number=q.match(/^№?\s*(\d+)$/);
  const list=pool.filter(t=>(!topic.value||topic.value===t[1])&&(!status.value||status.value===(state[t[0]]||'new'))&&(number?numbers[t[0]]===+number[1]:norm([labels[numbers[t[0]]-1],...t.slice(1,4)].join(' ')).includes(q)));
  view.querySelector('[data-total]').textContent='Найдено · '+list.length;
  mount(view.querySelector('.list166'),list.length?h`${list.slice(0,limit).map(t=>h`<a href="${url(code,t[0])}"><b>№${numbers[t[0]]}</b><div><small>${t[1]}</small><strong>${t[2]}</strong></div><span>${state[t[0]]==='ok'?'✓ Решено':state[t[0]]==='pending'?'На проверке':state[t[0]]==='retry'?'Повторить':'→'}</span></a>`)}`:h`<p>Задач с такими условиями нет. Измени поиск или фильтр.</p>`);
  if(list.length>limit){
   const b=document.createElement('button');b.textContent='Показать ещё · '+Math.min(24,list.length-limit);
   b.onclick=()=>{limit+=24;render(true)};view.querySelector('.list166').append(b);
  }
 }
 topic.onchange=render;
 input.oninput=render;status.onchange=render;render();
}
