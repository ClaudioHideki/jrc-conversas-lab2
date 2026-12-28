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
 p.setDefaultTimeout(25000);
 await p.goto(root+'/app/login');
 await p.locator('input[name=email_address],input[autocomplete=username]').first().fill('operacao@example.test');
 await p.locator('input[type=password]').fill(process.env.LAB_PASSWORD);
 const auth=p.waitForResponse(r=>r.url().includes('sign_in') && r.request().method()==='POST');
 await p.locator('button[type=submit]').first().click();
 if(!(await auth).ok())throw Error('auth');
 await p.waitForURL(/\/accounts\//);
 console.log('LOGIN_OK');
 const shots=process.env.RUNNER_TEMP+'/evidence/';
 const save = async name => {await p.waitForTimeout(750);await p.screenshot({path:shots+name+'.png'})};
 for (const [path,name,selector] of [
   ['control-desk','painel','[data-card="agents"]'],
   ['control-desk/queues','filas','[data-queue-desk]'],
   ['control-desk/agents','agentes','[data-agent-unit]'],
   ['control-desk/extensions','ramais','text=Novo ramal'],
   ['control-desk/ivr','ura','[data-control-desk] h1'],
   ['control-desk/audio','audios','[data-control-desk] h1'],
   ['control-desk/pabx','pabx','text=Sincronizar cadastros'],
   ['pabx','monitor','text=Cadastrados']
 ]){
   await p.goto(base+'/'+path);
   await p.locator(selector).first().waitFor();
   if(name==='painel' && await p.locator('[data-card]').count()!==16)throw Error('cards');
   await save(name); console.log('SCREEN_OK',name);
   if(name==='monitor'){
    await p.locator('input[type=search]').first().fill('411102');
    await p.getByText('Ramal 1102',{exact:false}).first().waitFor();
    await p.setViewportSize({width:390,height:844});await save('monitor-mobile');
   }
 }
}finally{await browser.close()}
