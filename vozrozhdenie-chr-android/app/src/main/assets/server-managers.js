(()=>{'use strict';
const screen=document.getElementById('earn');if(!screen)return;
const panel=document.createElement('section');panel.className='server-managers';
panel.innerHTML='<h3>👷 Онлайн-менеджеры</h3><p class="manager-status" role="status">Для найма менеджеров войди в онлайн-аккаунт.</p><div class="manager-stats"></div><div class="manager-controls"><button type="button" class="manager-hire">Нанять менеджера</button><button type="button" class="manager-claim">Забрать доход</button><button type="button" class="manager-refresh">Обновить</button></div><small>Пассивный доход начисляется сервером, максимум за 24 часа. Для найма нужны онлайн-монеты: каждое подтверждённое нажатие даёт 20. Обычный баланс не расходуется.</small>';
screen.append(panel);
const status=panel.querySelector('.manager-status'),stats=panel.querySelector('.manager-stats'),hire=panel.querySelector('.manager-hire'),claim=panel.querySelector('.manager-claim'),refresh=panel.querySelector('.manager-refresh');
let busy=false;let lastActionMessage='';
function auth(){let session;try{session=JSON.parse(localStorage.getItem('vozrozhdenie_social_session_v1')||'null')}catch(_){}const cfg=window.GAME_CONFIG||{};return session?.access_token&&cfg.url&&cfg.key?{session,cfg}:null}
async function rpc(name){if(window.gameEnsureSession)await window.gameEnsureSession();const a=auth();if(!a)throw Error('Нужен вход в онлайн-аккаунт');const response=await fetch(a.cfg.url.replace(/\/$/,'')+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:a.cfg.key,Authorization:'Bearer '+a.session.access_token,'Content-Type':'application/json'},body:'{}'});if(!response.ok){let msg='HTTP '+response.status;try{const error=await response.json();msg=error.message||msg}catch(_){}throw Error(msg)}return response.json()}
function number(v){return Number(v||0).toLocaleString('ru-RU')}
async function load(){if(busy||document.hidden)return;if(!auth()){status.textContent='Войди в онлайн-аккаунт в разделе «Сообщество»';stats.replaceChildren();hire.disabled=true;claim.disabled=true;return}
busy=true;refresh.disabled=true;
try{const rows=await rpc('game_my_managers'),data=rows[0];if(!data)throw Error('Нет данных менеджеров');
status.textContent=(lastActionMessage?lastActionMessage+' · ':'')+'Менеджеров: '+data.manager_count+' из 10';
stats.textContent='Доход: '+number(data.hourly_coins)+' монет/час · Накоплено: '+number(data.can_claim_coins)+' · Серверный кошелёк: '+number(data.wallet_coins);
hire.textContent=data.manager_count>=10?'Все менеджеры наняты':data.next_cost===0?'Получить первого менеджера бесплатно':'Нанять за '+number(data.next_cost)+' монет';
if(data.manager_count<10&&Number(data.wallet_coins)<Number(data.next_cost))hire.textContent+=' · не хватает '+number(data.next_cost-data.wallet_coins);
 hire.disabled=data.manager_count>=10||!navigator.onLine||Number(data.wallet_coins)<Number(data.next_cost);claim.disabled=Number(data.can_claim_coins)<1||!navigator.onLine;
}catch(e){status.textContent='Не удалось загрузить менеджеров: '+e.message;hire.disabled=true;claim.disabled=true}
finally{busy=false;refresh.disabled=false}}
async function act(name){if(busy)return;busy=true;hire.disabled=true;claim.disabled=true;refresh.disabled=true;
try{const result=await rpc(name);lastActionMessage=name==='game_claim_manager_income'?'Получено серверных монет: '+number(result):'Менеджер нанят. Всего: '+number(result)}
catch(e){lastActionMessage='Ошибка: '+e.message;status.textContent=lastActionMessage}
finally{busy=false;refresh.disabled=false;await load()}}
hire.addEventListener('click',()=>act('game_hire_manager'));claim.addEventListener('click',()=>act('game_claim_manager_income'));refresh.addEventListener('click',load);
document.querySelector('[data-go="earn"]')?.addEventListener('click',()=>setTimeout(load,0));window.addEventListener('online',load);window.addEventListener('game:server-wallet-updated',load);let tapCount=0;window.addEventListener('game:online-tap',()=>{if(++tapCount%10===0&&!screen.hidden)load()});
window.addEventListener('game:auth-changed',load);setInterval(()=>{if(!screen.hidden)load()},10000);if(!screen.hidden)load();
})();