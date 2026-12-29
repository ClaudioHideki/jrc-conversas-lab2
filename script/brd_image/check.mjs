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
 if(!(await auth).ok())throw Error('auth');
 await p.waitForURL(/\/accounts\//);
 console.log('LOGIN_OK',email);
 return p;
};
try {
 const p=await session('operacao');
 const save = name => state(p,name);
 let cards=[];
 const reviews=[];
 const reads=[], manual_refresh=[], hub=[], samples={};
 let catalog_writes=0,approved=false,offset=0;
 const catalogRequest=r=>{
   const path=new URL(r.url()).pathname;
   return r.method()==='GET' && path.includes('/pabx_catalog/') && (path.endsWith('/pabx_catalog/queues')||path.endsWith('/review'));
 };
 p.on('request',r=>{
   const path=new URL(r.url()).pathname;
   if(path.includes('/pabx_publications/')&&r.method()!=='GET')failures.push('unexpected publication');
   if(path.includes('/pabx_catalog/')&&r.method()!=='GET'){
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
       data.items.length!==(resource==='extensions'?40:1))throw Error('bad catalog '+resource+' '+data.state);
   if(queue)await box.locator('[data-remote-id="7"]').waitFor();
   else {
     if(!data.unit_id||String(data.unit_id)!==new URL(result.url()).searchParams.get('unit_id'))throw Error('wrong unit');
     await box.getByText(data.items[0].name,{exact:true}).first().waitFor({state:'attached'});
   }
   return data;
 };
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
   if(resource==='numbers'){
     await box.locator('[data-select-page]').check();
     await box.locator('[data-sync]').click();
     await box.locator('[data-confirm]').waitFor();
     const done=p.waitForResponse(r=>new URL(r.url()).pathname.endsWith('/pabx_catalog/numbers/sync'));
     if(catalog_writes)throw Error('premature sync');
     approved=true;
     await box.locator('[data-confirm]').click();
     const saved=await (await done).json();
     approved=false;
     if(saved.state!=='saved'||saved.provider_applied!==false||saved.count!==1||saved.unit_id!==data.unit_id)throw Error('local sync');
     await p.locator('[data-number-desk] [data-resource-row]').nth(1).waitFor();
   }else{
     await box.getByRole('button',{name:'Fechar consulta'}).click();
   }
   reviews.push(resource);
 };

 for (const [path,name,selector] of [
   ['operacao','operacao','[data-cockpit-observed-metrics]'],
   ['control-desk','painel','[data-card="agents"]'],
   ['control-desk/queues','filas','[data-queue-desk]'],
   ['control-desk/agents','agentes','[data-agent-unit]'],
   ['control-desk/extensions','ramais','[data-extension-desk]'],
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
      await p.locator('[data-number-edit]').first().click();
      await p.locator('[data-number-description]').waitFor();
      await save('editar-numero');
    }
    if(new URL(p.url()).pathname!==new URL(base+'/control-desk/'+card).pathname)throw Error('route');
    console.log('CARD_OK',card);
   }catch(e){console.log('CARD_ERROR',card,new URL(p.url()).pathname,e.name,e.message.split('\n')[0].slice(0,110));failures.push(card)}
 }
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
 for(const item of http)console.log('HTTP',item);
 console.log('UI_ASSETS',[...files]);
 for(const item of http)if(/^(5\d\d|429) |^4\d\d \/vite\//.test(item))failures.push(item);
 if(js.length)failures.push('javascript');
 if(![...files].some(name=>name.startsWith('ControlDeskPage-') && name.endsWith('.js')))failures.push('ControlDeskPage asset');
 if(cards.length!==16 || new Set(cards).size!==16)failures.push('cards');
 if(reviews.length!==6||manual_refresh.length!==6||reads.length!==14||offset!==14||catalog_writes!==1||hub.length!==2)failures.push('catalog coverage');
 if(failures.length)throw Error(failures.join(','));
 fs.writeFileSync(shots+'results.json',JSON.stringify({reviews,samples,hub,manual_refresh,catalog_writes,screens,modules,cards:cards.length,sections:cards,locale:'pt-BR',authenticated:true,
   assets:[...files],javascript_errors:js.length,observed_http:[...http],exports:['CSV','XLSX']}));
}finally{await browser.close()}
