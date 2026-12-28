import { chromium } from '@playwright/test';
import fs from 'node:fs';
const root = 'http://127.0.0.1:5386';
const id = fs.readFileSync(process.env.RUNNER_TEMP+'/account','utf8').trim();
const base = root+'/app/accounts/'+id+'/contact-center';
const browser = await chromium.launch({channel:'chrome',headless:true});
try {
 const p=await browser.newPage({locale:'pt-BR',viewport:{width:1440,height:960},serviceWorkers:'block'});
 await p.route('**/*',r=>new URL(r.request().url()).origin===root ? r.continue():r.abort());
 p.on('pageerror',e=>console.log('JS',e.name, e.message.slice(0,90).replace(/[^a-zA-Z .]/g,'_')));
 p.on('response',r=>{if(r.status()>=400)console.log('HTTP',r.status(),new URL(r.url()).pathname.slice(0,110))});
 p.setDefaultTimeout(13000);
 await p.goto(root+'/app/login');
 await p.locator('input[name=email_address],input[autocomplete=username]').first().fill('operacao@example.test');
 await p.locator('input[type=password]').fill(process.env.LAB_PASSWORD);
 const auth=p.waitForResponse(r=>r.url().includes('sign_in') && r.request().method()==='POST');
 await p.locator('button[type=submit]').first().click();
 if(!(await auth).ok())throw Error('auth');
 await p.waitForURL(/\/accounts\//);
 console.log('LOGIN_OK');
 const shots=process.env.RUNNER_TEMP+'/evidence/';
 const save = async name => {await p.waitForTimeout(1300);await p.screenshot({path:shots+name+'.png'})};
 const failures=[];
 for (const [path,name,selector] of [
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
   await save(name); console.log('SCREEN_OK',name);
   if(name==='ramais'){
     await p.locator('[data-trunks]').click();
     await p.locator('[data-brd-trunks] article').first().waitFor();
     await save('troncos');
     await p.locator('[data-brd-trunks] input').fill('1101');
     if(await p.locator('[data-brd-trunks] article').count()!==1) throw Error('trunk filter');
   }
   if(name==='ura'){
     await p.locator('[data-brd-publication] [data-publish-open]').click();
     await p.locator('[data-publish-unit]').selectOption({index:1});
     await p.locator('[data-source]').selectOption({index:1});
     const map=p.locator('[data-brd-menu-map]');
     await map.getByText('Menu principal').first().waitFor();
     await map.scrollIntoViewIfNeeded();
     await save('fluxograma');
     await map.locator('[data-map-focus="1"]').click();
     if(!await p.locator('[data-ivr-key]').nth(1).evaluate(e=>e===document.activeElement))throw Error('focus');
   }
   if(name==='pabx'){
     await p.locator('[data-resource="ivr"]').click();
     await p.locator('[data-sync-unit]').selectOption({index:1});
     const simulator=p.locator('[data-brd-simulation]');
     await simulator.locator('select').selectOption({index:1});
     await simulator.locator('[data-sim-key="2"]').click();
     await simulator.locator('ol').getByText(/1102/).waitFor();
     await simulator.scrollIntoViewIfNeeded();await save('simulador');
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
     console.log('SCREEN_ERROR',name,e.message.split('\n')[0].slice(0,120),new URL(p.url()).pathname, (await p.locator('body').innerText()).slice(-400).replace(/\s+/g,' '));
     failures.push(name);
   } finally {await p.setViewportSize({width:1440,height:960})}
 }
 if(failures.length)throw Error(failures.join(','));
}finally{await browser.close()}
