import { chromium } from '@playwright/test';
import fs from 'node:fs';
const root = process.env.LAB_URL;
if(!/^http:\/\/[0-9.]+:3000$/.test(root)) throw Error('local bridge required');
const id = fs.readFileSync(process.env.RUNNER_TEMP+'/fixtures/account','utf8').trim();
const main = root+'/app/accounts/'+id+'/';
const base = main+'contact-center';
const browser = await chromium.launch({channel:'chrome',headless:true});
const js=[], http=new Set(), files=new Set(), screens=[], modules=[], failures=[];
const shots=process.env.RUNNER_TEMP+'/evidence/';
const state=async (p,name)=>{
 await p.waitForTimeout(1050);
 if(new URL(p.url()).origin!==root || !p.url().startsWith(main))throw Error('outside account');
 await p.screenshot({path:shots+name+'.png'}); screens.push(name);
};
const session=async (email)=>{
 const p=await browser.newPage({locale:'pt-BR',viewport:{width:1440,height:960},serviceWorkers:'block'});
 await p.route('**/*',r=>new URL(r.request().url()).origin===root ? r.continue():r.abort());
 await p.routeWebSocket('**/*',ws=>{
   const url=new URL(ws.url());
   if(url.host===new URL(root).host && url.protocol==='ws:')ws.connectToServer();
   else ws.close();
 });
 p.on('pageerror',e=>{js.push(e.name);console.log('JS',e.name, e.message.slice(0,82).replace(/[^a-zA-Z .]/g,'_'))});
 p.on('response',r=>{
  const u=new URL(r.url());
  if(u.origin!==root)return;
  if(r.status()>=400)http.add(r.status()+' '+u.pathname.slice(0,118)+' '+email);
  if(r.ok() && /\/(ControlDeskPage|dashboard)-[\w-]+\.(css|js)$/.test(u.pathname))files.add(u.pathname.split('/').pop());
 });
 p.setDefaultTimeout(16000);
 await p.goto(root+'/app/login');
 await p.locator('input[name=email_address],input[autocomplete=username]').first().fill(email+'@example.test');
 await p.locator('input[type=password]').fill(process.env.LAB_PASSWORD);
 const auth=p.waitForResponse(r=>r.url().includes('sign_in') && r.request().method()==='POST');
 await p.locator('button[type=submit]').first().click();
 const result=await auth; if(!result.ok())throw Error('auth HTTP '+result.status()+' fixture '+email);
 await p.waitForURL(/\/accounts\//);
 console.log('LOGIN_OK',email);
 return p;
};
try {
 if(process.env.JRC_PERSONAL_QA==='1'){
   const result=JSON.parse(fs.readFileSync(shots+'results.json','utf8'));
   if(result.screens.length!==65)throw Error('missing legacy QA');
   const totals={logins:0,reads:0,exits:0,pending:0};
   const handles=new Set();
   for(const user of ['operacao','laboperator','delegada','quarto','pendente']){
     const page=await session(user);
     const wait=(path,method)=>page.waitForResponse(r=>new URL(r.url()).pathname.endsWith(path)&&r.request().method()===method);
     const calls=[];
     page.on('request',r=>{
       const path=new URL(r.url()).pathname;
       if(r.method()!=='GET' && /brd_operations|pabx_publications|pabx_catalog/.test(path))calls.push(r.method()+' '+path.split('/').pop());
     });
     const next=wait('/jrc_contact_center/administration','GET');
     await page.goto(base+'/control-desk');
     const perm=await (await next).json();
     const card=page.locator('[data-card="operator"]');
     await page.locator('[data-card="numbers"]').waitFor();
     if(user==='pendente'){
       if(perm.operator?.units?.length||await card.count()||calls.length)throw Error('unconfirmed person admitted');
       totals.pending++;
       await page.close();
       continue;
     }
     if(perm.operator?.units?.length!==1 || perm.operator.units[0].individual!==true)throw Error('personal permissions mismatch');
     await card.click();
     const desk=page.locator('[data-operator-desk]');
     const login=desk.locator('[data-operator-login]');
     await login.waitFor();
     if(user==='operacao')await state(page,'individual-login');
     await login.locator('input[name=password]').fill(process.env.LAB_OPERATOR_PASSWORD);
     await login.locator('input[name=two_factor_code]').fill('001234');
     const accepted=wait('/brd_operations/session','POST');
     await login.locator('button[type=submit]').click();
     const auth=await accepted;
     if(!auth.ok())throw Error('synthetic session HTTP '+auth.status());
     const info=await auth.json();
     const leaked=data=>/lab-personal-|two_factor_code|password|operator_identities/.test(JSON.stringify(data));
     if(!/^[a-f0-9]{64}$/.test(info.operator_session)||handles.has(info.operator_session)||info.expires_in!==300||leaked(info))throw Error('session contract');
     totals.logins++; handles.add(info.operator_session);
     const action=desk.locator('[data-operator-action="A054"]');
     await action.waitFor();
     if(await desk.locator('[data-operator-action]').count()!==1 || await login.count())throw Error('menu scope');
     if(user==='operacao')await state(page,'individual-menu');
     await action.click();
     for(let i=0;i<2;i++){
       const observed=wait('/brd_operations','POST');
       await desk.locator('form button[type=submit]').click();
       const response=await observed;
       const body=response.request().postDataJSON();
       if(!response.ok())throw Error('synthetic A054 HTTP '+response.status());
       const out=await response.json();
       if(body.operation!=='A054'||body.operator_session!==info.operator_session||leaked(body)||leaked(out)||out.state!=='observed')throw Error('A054 isolation');
       totals.reads++;
       await page.waitForTimeout(200);
     }
     const exit=wait('/brd_operations/session','DELETE');
     await desk.locator('[data-disconnect]').click();
     const logout=await exit;
     if(logout.status()!==204 || logout.request().postDataJSON().operator_session!==info.operator_session)throw Error('logout');
     await login.waitFor();
     if(calls.join(',')!=='POST session,POST brd_operations,POST brd_operations,DELETE session')throw Error('unexpected requests');
     totals.exits++;
     console.log('INDIVIDUAL_USER_OK',user);
     await page.close();
   }
   if(js.length||[...http].some(x=>/^(5\d\d|429) |^4\d\d \/vite\/|brd_operations/.test(x)))throw Error('individual browser error');
   result.individual=totals; result.screens.push(...screens);
   fs.writeFileSync(shots+'results.json',JSON.stringify(result));
   console.log('INDIVIDUAL_OK',JSON.stringify(totals));
 }else{
 const p=await session('operacao');
 const save = name => state(p,name);
 let cards=[];
 const reviews=[];
 const reads=[], manual_refresh=[], hub=[], samples={};
 let catalog_writes=0,approved=false,offset=0,batchApproved=false,batchWrites=0;
 const catalogRequest=r=>{
   const path=new URL(r.url()).pathname;
   return r.method()==='GET' && path.includes('/pabx_catalog/') && (path.endsWith('/pabx_catalog/queues')||path.endsWith('/review'));
 };
 p.on('request',r=>{
   const path=new URL(r.url()).pathname;
   if(path.includes('/pabx_publications/')&&r.method()!=='GET')failures.push('unexpected publication');
   if(path.includes('/pabx_catalog/')&&r.method()!=='GET'){
     if(batchApproved&&r.method()==='POST'&&path.endsWith('/pabx_catalog/queues')){
       batchWrites++;
       return;
     }
     catalog_writes++;
     if(!approved||r.method()!=='POST'||!path.endsWith('/pabx_catalog/numbers/sync'))failures.push('unexpected sync');
   }
   if(catalogRequest(r))reads.push(r);
 });
 const checkRead=async (resource,box)=>{
   const queue=resource==='queues';
   const tail='/pabx_catalog/'+resource+(queue?'':'/review');
   const banner=box.locator('[data-pabx-connected]');
   await banner.waitFor();
   if(!/PABX conectado.*\d\d:\d\d/.test(await banner.innerText()))throw Error('missing timestamp '+resource);
   if(reads.length!==offset+1 || !new URL(reads[offset].url()).pathname.endsWith(tail))throw Error('unexpected read '+resource+' '+offset+' '+reads.length);
   const result=await reads[offset++].response();
   const data=await result.json();
   if(!result.ok()||data.state!=='ok'||String(data.account_id)!==id||!Number.isFinite(Date.parse(data.observed_at))||
       data.items.length!==(resource==='extensions'?40:queue?10:1))throw Error('bad catalog '+resource+' '+data.state);
   if(queue)await box.locator('[data-remote-id="7"]').waitFor();
   else {
     if(!data.unit_id||String(data.unit_id)!==new URL(result.url()).searchParams.get('unit_id'))throw Error('wrong unit');
     await box.getByText(data.items[0].name,{exact:true}).first().waitFor({state:'attached'});
   }
   if(queue){
     const row=data.items.find(it=>String(it.id)==='8');
     if(row?.name!=='Suporte sintético'||row.number!=='6002'||row.technical_name!=='412'||JSON.stringify(data).includes('0800 000 0000'))throw Error('queue projection');
     const text=await box.locator('[data-remote-id="8"]').innerText();
     if(!text.includes('6002')||!text.includes(row.name))throw Error('queue display');
   }
   if(['hours','ivr','numbers'].includes(resource)){
     const a=data.directories?.times, b=data.directories?.custom_groups;
     if(a?.state!=='ok'||a.items.length!==2||!a.items.some(x=>String(x.id)==='4'&&x.name==='Horário de verão'&&!x.configured))throw Error('route times '+resource);
     if(resource==='ivr'?b!==undefined:b?.state!=='ok'||b.items.length!==2||!b.items.some(x=>String(x.id)==='5'&&x.name==='Distribuição regional'&&!x.configured))throw Error('custom groups '+resource);
   }
       if(resource==='numbers'){
      const item=data.items[0];
      const did=box.locator('[data-did]');
      if(new URL(result.url()).searchParams.get('display_did')!=='1'||!result.headers()['cache-control']?.includes('no-store'))throw Error('DID display scope/cache');
      if(item.name!=='559999999991'||item.via!=='T'||item.route_name||!item.unconfirmed)throw Error('DID number or unverified schedule');
      if(['did','route_code','route_ref','forward_alias','secret','password'].some(key=>key in item))throw Error('DID projection');
      const identity=(await did.locator('strong + span').innerText()).trim();
      const expectedId=await did.getAttribute('data-remote-id')===null?'ID no PABX #2':'#2';
      if((await did.locator('strong').innerText()).trim()!==item.name || identity!==expectedId)throw Error('DID identity');
      if((await did.locator('[data-did-route]').innerText()).trim()!=='Horário de atendimento')throw Error('DID readable destination');
      console.log('DID_READ_OK full number, T localized, no guessed schedule, cache protected');
    }
   return data;
 };
 const direct=['queues','extensions','numbers','ivr'];
 const unified=[];
 const dialog=p.locator('dialog[open]');
 async function closeForm(){
   await p.keyboard.press('Escape');
   await dialog.waitFor({state:'detached'});
 }
 async function checkDialog(name,selector='form'){
   await dialog.locator(selector).first().waitFor();
   if(await dialog.count()!==1 || (await dialog.innerText()).includes('JRC_CONTACT_CENTER.'))throw Error('dialog locale or count '+name);
   await save(name);
   await closeForm();
 }
 async function checkUnified(resource,box,data){
   if(await p.locator('[data-sync-resource]').count()!==1 || await p.locator('[data-extension-desk],[data-queue-desk],[data-resource-row]').count()||
      await p.getByRole('button',{name:'Mais operações do PABX',exact:true}).count())throw Error('duplicate UI '+resource);
   const rows=box.locator('[data-remote-id]');
   if(await rows.count()!==data.items.length || (await box.innerText()).includes('JRC_CONTACT_CENTER.'))throw Error('unified rows '+resource);
   if(resource==='queues'){
     await box.locator('[data-remote-id="8"] [data-link-edit]').click();
     await box.locator('[data-target]').selectOption('new');
     await save('vincular-fila');
     await box.locator('[data-remote-id] form button[type="button"]').click();
     await box.locator('[data-remote-id="7"] [data-remote-edit]').click();
     await checkDialog('editar-fila');
     await p.locator('[data-create-remote]').click();
     await checkDialog('nova-fila','[data-register-queue]');
   }
   if(resource==='extensions'){
     const search=box.locator('[data-search-page]');
     await search.fill('1139');
     if(await rows.count()!==1 || !(await rows.first().innerText()).includes('1139'))throw Error('extension search');
     await search.fill('');
     await box.locator('[data-remote-id="1"] [data-remote-edit]').click();
     await checkDialog('editar-ramal','[data-name]');
     await p.locator('[data-create-remote]').click();
     await checkDialog('novo-ramal','[data-name]');
   }
   if(resource==='ivr'){
     if(data.items[0].status!=='changed' || !data.items[0].revision)throw Error('unreviewed IVR drift expected');
     await box.locator('[data-remote-edit]').click();
     await checkDialog('confirmar-ura','[data-confirm-edit]');
     await p.locator('[data-publish-open]').click();
     // Closing a NEW panel refreshes its catalog even when no changes were saved.
     const next=p.waitForResponse(r=>catalogRequest(r.request()));
     await checkDialog('nova-ura','[data-add-key]');
     await next;
     const reread=await checkRead('ivr',box);
     if(reread.unit_id!==data.unit_id || reread.items[0].id!==data.items[0].id ||
        reread.items[0].status!==data.items[0].status || reread.items[0].name!==data.items[0].name) throw Error('IVR cancel changed catalog');
     console.log('IVR_CANCEL_REFRESH_OK');
   }
   if(resource==='numbers'){
     await box.locator('[data-remote-edit]').click();
     await checkDialog('confirmar-numero','[data-confirm-edit]');
     await p.getByText('Adicionar número ao JRC',{exact:true}).first().click();
     const added=await checkRead('numbers',dialog);
     if(added.items[0].status!=='new') throw Error('expected new DID');
     await save('adicionar-numero');
     const next=p.waitForResponse(r=>catalogRequest(r.request()));
     await closeForm();
     await next;
     await checkRead('numbers',box);
   }
   if(catalog_writes||batchWrites)throw Error('unexpected write in editor '+resource);
   unified.push(resource);
   console.log('UNIFIED_OK',resource,data.items.length);
 }
 const sync=async(resource)=>{
   const box=p.locator('[data-sync-resource="'+resource+'"]');
   await box.waitFor();
   if(await box.locator('[data-resource]').count())throw Error('unrelated resource selector');
   const first=await checkRead(resource,box);
   samples[resource]={count:first.items.length,observed_at:first.observed_at};
   console.log('AUTO_READ_OK',resource,first.items.length);
   await box.locator('[data-pabx-connected]').scrollIntoViewIfNeeded();
   await save('sync-'+resource);
   const response=p.waitForResponse(r=>catalogRequest(r.request()));
   await box.locator(resource==='queues'?'[data-consult]':'[data-review]').click();
   await response;
   const data=await checkRead(resource,box);
   if(data.unit_id!==first.unit_id||data.items[0].id!==first.items[0].id)throw Error('refresh mismatch');
   manual_refresh.push(resource);
   if(direct.includes(resource))await checkUnified(resource,box,data);
   if(resource==='hours'){
     const times=box.locator('[data-directory="times"] li'),groups=box.locator('[data-directory="custom_groups"] li');
     const search=box.locator('[data-route-filter]');
     await search.scrollIntoViewIfNeeded();
     if(await times.count()!==2 || await groups.count()!==2)throw Error('route directories');
     await save('horarios-grupos');
     await search.fill('verao');
     await times.filter({hasText:'Horário de verão'}).waitFor();
     if(await times.count()!==1||await groups.count()!==0)throw Error('route filter');
     await search.fill('');
     console.log('DIRECTORIES_OK times 2 groups 2 independent of shifts');
   }
   if(resource==='numbers'){
     await box.locator('[data-select-page]').check();
     await box.locator('[data-sync]').click();
     await box.locator('[data-confirm]').waitFor();
     const done=p.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/pabx_catalog/numbers/sync'));
     if(catalog_writes)throw Error('premature sync');
     approved=true;
     await box.locator('[data-confirm]').click();
     const written=await done;
      const sent=written.request().postDataJSON();
      if(sent.items.length!==1||Object.keys(sent.items[0]).sort().join(',')!=='id,revision'||JSON.stringify(sent).includes(data.items[0].name))throw Error('unexpected DID sync fields');
      const saved=await written.json();
     approved=false;
     if(saved.state!=='saved'||saved.provider_applied!==false||saved.count!==1||saved.unit_id!==data.unit_id)throw Error('local sync');
     const reviewed=await checkRead('numbers',box);
     if(reviewed.items[0].status!=='same'||reviewed.items[0].id!==data.items[0].id) throw Error('DID not updated');
     await box.locator('[data-remote-edit]').click();
     await checkDialog('editar-numero-pabx','[data-number-description]');
     await p.locator('[data-show-local]').click();
     await p.locator('[data-number-desk] [data-resource-row]').nth(1).waitFor();
   }else if(direct.includes(resource)){
     await p.locator('[data-show-local]').click();
     if(resource==='queues')await p.locator('[data-queue-desk]').waitFor();
     if(resource==='extensions')await p.locator('[data-extension-desk]').waitFor();
     if(resource==='ivr')await p.locator('[data-ivr-desk] [data-resource-row]').first().waitFor();
     await box.waitFor({state:'hidden'});
   }else{
     await box.getByRole('button',{name:'Fechar consulta'}).click();
   }
   reviews.push(resource);
 };

 for (const [path,name,selector] of [
   ['operacao','operacao','[data-cockpit-observed-metrics]'],
   ['control-desk','painel','[data-card="agents"]'],
   ['control-desk/queues','filas','[data-line-desk]'],
   ['control-desk/agents','agentes','[data-agent-unit]'],
   ['control-desk/extensions','ramais','[data-line-desk]'],
   ['control-desk/ivr','ura','[data-administration-section]'],
   ['control-desk/audio','audios','[data-administration-section]'],
   ['control-desk/pabx','pabx','text=Sincronizar cadastros'],
   ['pabx','monitor','text=Cadastrados']
 ]){
   try {
   await p.goto(base+'/'+path);
   await p.locator(selector).first().waitFor();
   if(name==='painel' && await p.locator('[data-card]').count()!==16)throw Error('cards');
   if(name==='painel'){
     const enabled=await p.locator('[data-card-sync]').evaluateAll(nodes=>nodes.map(x=>x.closest('[data-card]').dataset.card).sort());
     if(enabled.join(',')!=='audio,extensions,hours,ivr,numbers,queues')throw Error('card sync availability');
     cards=await p.locator('a[data-card]').evaluateAll(items=>items.map(item=>item.dataset.card));
     if(await p.locator('[data-card="operator"]').count())throw Error('operator card shown to ordinary member');
   if(cards.length!==16 || !(await p.locator('[data-control-desk]').innerText()).includes('Configurações do Call Center'))throw Error('pt-BR navigation');
   }
   await save(name); console.log('SCREEN_OK',name);
   if(name==='audios')await sync('audio');
   if(name==='filas') await sync('queues');
   if(name==='ramais'){
     await sync('extensions');
     await p.locator('[data-trunks]').click();
     await p.locator('[data-brd-trunks] article').first().waitFor();
     await save('troncos');
     await p.locator('[data-brd-trunks] input').fill('1101');
     if(await p.locator('[data-brd-trunks] article').count()!==1) throw Error('trunk filter');
   }
   if(name==='ura'){
     await sync('ivr');
     await p.locator('[data-brd-publication] [data-publish-open]').waitFor();
     await p.locator('[data-resource-row]').filter({hasText:'Menu principal'}).locator('[data-ivr-edit]').click();
     const map=p.locator('[data-brd-menu-map]');
     await map.getByText('Menu principal').first().waitFor();
     await map.scrollIntoViewIfNeeded();
     await save('fluxograma');
     await map.locator('[data-map-focus="1"]').click();
     if(!await p.locator('[data-ivr-key]').nth(1).evaluate(e=>e===document.activeElement))throw Error('focus');
   }
   if(name==='pabx'){
     const panel=p.locator('[data-pabx-catalog]');
     await checkRead('queues',panel);
     hub.push('queues');
     await p.locator('[data-resource="ivr"]').click();
     const automatic=await checkRead('ivr',panel);
     hub.push('ivr');
     if(await p.locator('[data-sync-unit]').inputValue()!==String(automatic.unit_id))throw Error('hub unit');
     await panel.locator('[data-local-list]').click();
     const simulator=p.locator('[data-brd-simulation]');
     await simulator.locator('select').selectOption({index:1});
     await simulator.locator('[data-sim-key="2"]').click();
     await simulator.locator('ol').getByText(/1102/).waitFor();
     await simulator.scrollIntoViewIfNeeded();await save('simulador');
     const toggle=p.getByRole('button',{name:'Mais operações do PABX',exact:true});
     await toggle.click();
     const suite=toggle.locator('..'), combos=suite.locator('select');
     await combos.nth(0).selectOption({label:'Central de Teste'});
     await combos.nth(1).selectOption({label:'Lista de bloqueio'});
     await combos.nth(2).selectOption('C013');
     async function inspectOperation(code, status){
       const done=p.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/brd_operations')&&r.request().method()==='POST');
       await suite.locator('button[type=submit]').click();
       const res=await done;
       if(!res.ok()||res.request().postDataJSON().operation!==code)throw Error('Operation failed '+code+' '+res.status());
       const body=await res.text();
       if(/test-discard-this|test-redact-this|11999991111/.test(body)||JSON.parse(body).state!==status)throw Error('Sanitization or state '+code);
     }
     await inspectOperation('C013','observed');
     await suite.getByText('•••• 1111',{exact:true}).first().waitFor();
     await suite.scrollIntoViewIfNeeded();await save('brd-consulta');
     await combos.nth(1).selectOption({label:'Ramais'});
     await combos.nth(2).selectOption('C084');
     for(const key of ['S','webrtc','3'])await suite.locator('form select').filter({has:p.locator('option[value="'+key+'"]')}).selectOption(key);
     await inspectOperation('C084','review');
     const confirm=suite.getByRole('button',{name:'Confirmar envio à central',exact:true});
     await confirm.waitFor();
     await confirm.scrollIntoViewIfNeeded();await save('brd-revisao');
     await toggle.click();
     console.log('SYNTHETIC BRD C013 masked; C084 reviewed without transmission');
   }
   if(name==='monitor'){
     await p.getByRole('button',{name:'Filas',exact:true}).click();
     await p.locator('[data-queue-search]').fill('6001');
     await p.locator('details summary').filter({hasText:'6001'}).first().click();
     await save('participantes');
     const reply=p.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/call_history'));
     await p.getByRole('button',{name:'Histórico CDR',exact:true}).click();
     const response=await reply;
     if(!response.ok() || (await response.json()).calls?.length!==1)throw Error('history');
     const report=p.locator('details:has(.jrc-history-field)').first();
     await report.locator('summary').click();
     await report.getByRole('button',{name:'CSV',exact:true}).waitFor();
     await report.scrollIntoViewIfNeeded();
     await save('relatorio');
     for(const fmt of ['CSV','XLSX']){
       const file=p.waitForEvent('download');
       await report.getByRole('button',{name:fmt,exact:true}).click();
       const download=await file;
       if(download.suggestedFilename()!=='chamadas.'+fmt.toLowerCase() || await download.failure())throw Error('export '+fmt);
       await download.delete();
       console.log('EXPORT_OK',fmt);
     }
     await p.getByRole('button',{name:'Visão geral',exact:true}).click();
    await p.locator('section table').first().waitFor(); await p.getByPlaceholder('Buscar pessoa ou ramal').fill('411102');
    await p.locator('tbody tr').filter({hasText:'1102'}).first().waitFor();
    await p.setViewportSize({width:390,height:844});await save('monitor-mobile');
   }
   }catch(e){
     console.log('SCREEN_ERROR',name,e.message.split('\n')[0].slice(0,120),new URL(p.url()).pathname, e.name);
     failures.push(name);
   } finally {await p.setViewportSize({width:1440,height:960})}
 }

 for(const card of cards.filter(c=>!['agents','ivr','pabx','extensions','audio','queues'].includes(c))){
   try{
    await p.goto(base+'/control-desk/'+card);
    await p.locator('[data-administration-section]').first().waitFor();
    await save(card);
    if(card==='hours')await sync('hours');
    if(card==='numbers'){
      await sync('numbers');
      const savedRow=p.locator('[data-number-desk] [data-resource-row]').filter({hasText:'559999999991'});
      await savedRow.waitFor();
      if(!(await savedRow.innerText()).includes('Horário de atendimento'))throw Error('saved DID label');
      await savedRow.locator('[data-number-edit]').click();
      await p.locator('[data-number-description]').waitFor();
      const fields=await p.locator('[data-number-desk] dialog input').evaluateAll(xs=>xs.map(x=>x.value));
      if(!fields.some(v=>v.startsWith('559999999991'))||!fields.includes('Horário de atendimento')||fields.includes('T'))throw Error('DID editor display');
      if(await p.locator('[data-destination]').inputValue())throw Error('DID schedule inferred');
      console.log('DID_EDITOR_OK saved number, route type, no assigned target');
      await save('editar-numero');
    }
    if(new URL(p.url()).pathname!==new URL(base+'/control-desk/'+card).pathname)throw Error('route');
    console.log('CARD_OK',card);
   }catch(e){console.log('CARD_ERROR',card,new URL(p.url()).pathname,e.name,e.message.split('\n')[0].slice(0,110));failures.push(card)}
 }
 if(reads.length!==18||offset!==18||catalog_writes!==1||batchWrites)throw Error('pre-batch read and write coverage');
 await p.goto(base+'/control-desk/queues');
 const queueBox=p.locator('[data-sync-resource="queues"]');
 const prior=await checkRead('queues',queueBox);
 const preserved=prior.items.find(row=>row.id==='7').local, existing=prior.available.find(row=>row.name==='Suporte sintético');
 if(!preserved||!existing||prior.items.filter(x=>x.local).length!==1)throw Error('queue setup');
 await queueBox.locator('[data-batch-open]').click();
 const form=queueBox.locator('[data-queue-batch]');
 await form.locator('[data-batch-unit]').selectOption(String(existing.unit_id));
 await form.locator('[data-batch-all]').check();
 if(await form.locator('[data-batch-target]').count()!==9||await form.locator('[data-batch-target="8"]').inputValue()!==String(existing.id))throw Error('queue selection');
 const apply=form.locator('button[type=submit]');
 await apply.click();
 await form.locator('[data-batch-all]').waitFor({state:'detached'});
 await apply.scrollIntoViewIfNeeded();
 await save('filas-revisao');
 if(batchWrites||catalog_writes!==1)throw Error('write before confirmation');
 const queueEnd='/pabx_catalog/queues';
 const posted=p.waitForResponse(r=>r.request().method()==='POST'&&new URL(r.url()).pathname.endsWith(queueEnd));
 const reload=p.waitForResponse(r=>r.request().method()==='GET'&&new URL(r.url()).pathname.endsWith(queueEnd));
 batchApproved=true;
 await apply.click();
 const receipt=await posted;
 batchApproved=false;
 const payload=receipt.request().postDataJSON();
 const savedBatch=await receipt.json();
 if(!receipt.ok()||savedBatch.state!=='saved'||savedBatch.provider_applied!==false||savedBatch.count!==9||savedBatch.unit_id!==preserved.unit_id||String(savedBatch.account_id)!==id)throw Error('batch local receipt '+receipt.status());
 if(payload.items.length!==9||payload.items.filter(item=>item.mode==='create').length!==8||!payload.items.some(x=>x.mode==='link'&&x.queue_id===existing.id&&x.remote_id==='8'))throw Error('mixed batch payload');
 const refreshed=await (await reload).json();
 if(refreshed.state!=='ok'||String(refreshed.account_id)!==id||!Number.isFinite(Date.parse(refreshed.observed_at)))throw Error('queue refresh scope');
 if(refreshed.items.length!==10||refreshed.items.some(x=>!x.local||x.local.unit_id!==existing.unit_id))throw Error('batch missing');
 if(refreshed.items.find(x=>x.id==='7').local.id!==preserved.id||refreshed.items.find(x=>x.id==='8').local.id!==existing.id||
    refreshed.items.filter(x=>Number(x.id)>8).some(x=>x.local.status!=='inactive'||x.name!==x.local.name))throw Error('queue integrity');
 // The unit cell includes a hidden mobile label. Compare rendered desktop text and verify all rows.
 await queueBox.locator('[data-remote-id="8"] .i-lucide-check').first().waitFor({state:'attached'});
 for(const item of refreshed.items){
   const row=queueBox.locator('[data-remote-id="'+item.id+'"]');
   const combined=row.getByText(item.local.name+' · '+item.local.unit,{exact:true});
   if(await combined.count()){
     await combined.waitFor({state:'visible'});
     if(item.local.unit!=='Central de Teste'||(await combined.innerText()).trim()!==item.local.name+' · Central de Teste'||await row.locator('[data-link]').count())throw Error('linked queue name/unit '+item.id);
     continue;
   }
   const local=row.locator(':scope > div:first-child > div').nth(1);
   const unit=row.locator(':scope > div:first-child > div').nth(2);
   await unit.waitFor({state:'visible'});
   if(item.local.unit!=='Central de Teste'||(await unit.innerText()).trim()!=='Central de Teste'||(await local.innerText()).trim()!==item.local.name||await row.locator('[data-link]').count())throw Error('rendered queue mismatch '+item.id);
 }
 console.log('RENDERED_QUEUE_CELLS_OK',refreshed.items.length);
 await queueBox.locator('[data-remote-id="8"]').scrollIntoViewIfNeeded();
 await save('filas-vinculadas');
 if(batchWrites!==1||await queueBox.locator('[data-batch-open]').count())throw Error('batch duplicated');
 const batch={preserved:1,linked:1,created_inactive:8,provider_applied:savedBatch.provider_applied,writes:batchWrites};
 console.log('BATCH_LOCAL_OK',JSON.stringify(batch));
 await p.close();
 const admin=await session('admin');
 for(const path of ['dashboard','contacts','crm/dashboard','jrc-campanhas','customers/active-contacts','relationship','projetos','service-desk','nico-helpdesk','whatsapp-connections','flows','reports/overview','approvals/inbox']){
   try{
    const seen=new Set();
    const track=r=>{const u=new URL(r.url());if(u.origin===root && u.pathname.startsWith('/api/v1/accounts/'+id+'/') && r.ok() && ['xhr','fetch'].includes(r.request().resourceType()))seen.add(u.pathname)};
    admin.on('response',track);
    try{
      const resp=await admin.goto(main+path);
      if(!resp.ok())throw Error('navigation');
      await admin.waitForFunction(()=>document.body.innerText.length>130);
      await admin.waitForTimeout(2100);
      const dst=new URL(admin.url()).pathname;
      const expected=new URL(main+(path==='dashboard'?'inbox-view':path)).pathname;
      if(path==='dashboard'){
        if(dst!==expected)throw Error('inbox_view');
        const workspace=admin.getByTestId('hoya-inbox-workspace');
        await workspace.waitFor();
        await workspace.locator('header[aria-label="Ações do atendimento"]').waitFor();
        await workspace.getByTestId('inbox-list').waitFor();
        await workspace.getByTestId('interaction-workspace').waitFor();
        if(![...seen].some(u=>u.endsWith('/inboxes')))throw Error('missing inbox response');
      }
      if(path==='service-desk' && ![...seen].some(u=>u.endsWith('/jrc_service_desk/ui_context')))throw Error('missing unit context');
      if(dst!==expected && !dst.startsWith(expected+'/'))throw Error('redirect');
      if(!seen.size)throw Error('no API responses');
      const content=await admin.locator('body').innerText();
      if(/página não encontrada|page not found|não tem permissão para acessar esta página/i.test(content))throw Error('not available');
      if(path==='whatsapp-connections'){
        await admin.locator('[data-testid=refresh-connections]').first().waitFor();
        await admin.locator('[data-testid=no-connections],[data-testid=connections-list]').first().waitFor();
        if(![...seen].some(u=>u.endsWith('/inboxes')))throw Error('broker inbox list');
      }
      if(path==='nico-helpdesk' && ![...seen].some(url=>url.includes('/jrc_nico/helpdesk')))throw Error('NICO context');
      await state(admin,'modulo-'+path.replaceAll('/','-'));
      console.log('MODULE_SMOKE_OK',path,seen.size);modules.push(path);
    }finally{admin.off('response',track)}
   }catch(e){console.log('MODULE_ERROR',path,new URL(admin.url()).pathname,e.message.split('\n')[0].slice(0,95));failures.push(path)}
 }
 const op=await session('laboperator');
 const commandAttempts=[];
 op.on('request',r=>{
   const path=new URL(r.url()).pathname;
   if(/brd_operations|pabx_publications|pabx_catalog/.test(path)&&r.method()!=='GET')commandAttempts.push(r.method());
 });
 await op.goto(base+'/control-desk');
 const card=op.locator('[data-card="operator"]');
 await card.waitFor();
 if(!(await card.innerText()).includes('JRC Operadora'))throw Error('operator label');
 await card.click();
 const desk=op.locator('[data-operator-desk]');
 await desk.waitFor();
 const actions=desk.locator('[data-operator-actions]');
 await actions.waitFor();
 const codes=await actions.locator('[data-operator-action]').evaluateAll(ns=>ns.map(n=>n.dataset.operatorAction).sort());
 if(codes.join(',')!=='A054,A055,A112')throw Error('scoped menu mismatch '+codes.join(','));
 await state(op,'operadora');
 const search=actions.locator('input[type=search]');
 await search.fill('A112');
 await actions.locator('[data-operator-action="A054"]').waitFor({state:'hidden'});
 if(!(await actions.locator('[data-operator-action="A112"]').innerText()).includes('Listar troncos'))throw Error('trunk catalog');
 await search.fill('');
 await actions.locator('[data-operator-action="A054"]').waitFor();
 await actions.locator('[data-create-did]').click();
 await desk.locator('h2').filter({hasText:'Criar novo DID'}).waitFor();
 await state(op,'operadora-did');
 if(commandAttempts.length)throw Error('unexpected operator request');
 console.log('OPERATOR_OK restricted access, A054 A055 A112, trunk filter, DID form, no commands');

 const delegated=await session('delegada');
 const delegatedCommands=[];
 delegated.on('request',r=>{
   const path=new URL(r.url()).pathname;
   if(/brd_operations|pabx_publications|pabx_catalog/.test(path)&&r.method()!=='GET')delegatedCommands.push(r.method());
 });
 const delegAdmin=delegated.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/jrc_contact_center/administration')&&r.request().method()==='GET');
 await delegated.goto(base+'/control-desk');
 const permissions=await (await delegAdmin).json();
 if(permissions.native_links?.pabx_settings!==false||permissions.operator?.units?.length!==1)throw Error('delegation or native access mismatch');
 if(/operator_delegations|service@example[.]test|JRC_BRD_OPERATOR_PASSWORD/.test(JSON.stringify(permissions)))throw Error('server-only configuration disclosed');
 const delCard=delegated.locator('[data-card="operator"]');
 await delCard.waitFor();
 if(!(await delCard.innerText()).includes('JRC Operadora'))throw Error('delegated card missing');
 await state(delegated,'delegada-cartao');
 const delegMenu=delegated.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/brd_operations')&&new URL(r.url()).searchParams.has('unit_id')&&r.request().method()==='GET');
 await delCard.click();
 const menu=await (await delegMenu).json();
 const delDesk=delegated.locator('[data-operator-desk]');
 const delActions=delDesk.locator('[data-operator-actions]');
 await delActions.waitFor();
 const delegatedCodes=await delActions.locator('[data-operator-action]').evaluateAll(ns=>ns.map(n=>n.dataset.operatorAction).sort());
 const serverCodes=menu.actions.filter(o=>o.operator).map(o=>o.id).sort();
 if(delegatedCodes.join(',')!=='A054,A055'||serverCodes.join(',')!==delegatedCodes.join(','))throw Error('delegated operator actions differ');
 await state(delegated,'delegada-operadora');
 await delActions.locator('[data-create-did]').click();
 await delDesk.locator('h2').filter({hasText:'Criar novo DID'}).waitFor();
 await state(delegated,'delegada-did');
 if(delegatedCommands.length)throw Error('unexpected delegated write');
 const delegatedUser={id:4,superadmin:false,native_settings:permissions.native_links.pabx_settings,codes:delegatedCodes,commands:delegatedCommands.length};
 console.log('DELEGATION_OK User #4 A054 A055 only, no A112, no native settings, no commands');
 for(const item of http)console.log('HTTP',item);
 console.log('UI_ASSETS',[...files]);
 for(const item of http)if(/^(5\d\d|429) |^4\d\d \/vite\//.test(item))failures.push(item);
 if(js.length)failures.push('javascript');
 if(![...files].some(name=>name.startsWith('ControlDeskPage-') && name.endsWith('.js')))failures.push('ControlDeskPage asset');
 if(cards.length!==16 || new Set(cards).size!==16)failures.push('cards');
 if(reviews.length!==6||manual_refresh.length!==6||reads.length!==20||offset!==19||catalog_writes!==1||hub.length!==2||batchWrites!==1)failures.push('catalog coverage');
 if(failures.length)throw Error(failures.join(','));
 fs.writeFileSync(shots+'results.json',JSON.stringify({delegatedUser,unified,batch,reviews,samples,hub,manual_refresh,catalog_writes,screens,modules,cards:cards.length,sections:cards,locale:'pt-BR',authenticated:true,
   assets:[...files],javascript_errors:js.length,observed_http:[...http],exports:['CSV','XLSX']}));
}
}finally{await browser.close()}
