// Exercise a generated offline site or the deployed Pages URL with Edge or Chromium.
const {chromium}=require('playwright-core')
const axe=require('axe-core')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
const file=process.argv[2]
const url=file.startsWith('https://')?file:pathToFileURL(file).href
async function test(browser){
  const page=await browser.newPage()
  const errors=[]
  page.setDefaultTimeout(7500)
  page.on('pageerror',err=>errors.push(err.message))
  await page.goto(url)
  await page.waitForSelector('main h1')
  await page.addScriptTag({content:axe.source})
  async function check(name){
    for(const width of [1340,390,320]){
      await page.setViewportSize({width,height:900})
      assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),name+' overflow '+width)
      if(process.env.PREVIEW_DIR)await page.screenshot({path:process.env.PREVIEW_DIR+'/'+name+width+'.png'})
    }
    const issues=await page.evaluate(async ()=>(await axe.run()).violations.map(v=>[v.id,v.nodes.slice(0,3).map(n=>n.target)]))
    assert.deepEqual(issues,[])
  }
  await check('index')
  await page.keyboard.press('/')
  await page.keyboard.type('encryption')
  await page.getByRole('link',{name:'moi-crypto/unseal',exact:true}).click()
  await page.waitForSelector('article details[open]')
  assert.doesNotMatch(await page.locator('main').innerText(),/Archived for this SDK/)
  assert.match(await page.locator('article').innerText(),/empty bytevector/)
  assert.match(await page.locator('article').innerText(),/Authentication failed/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-crypto\/blob\/v0\.5\.0\/src\/moi-crypto.sls#L/)
  await check('unseal')
  await page.goto(url+'#moi-crypto@0.5.0/sha256-update!')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/state data offset count/)
  assert.match(await page.locator('article').innerText(),/zero-based slice/)
  await page.selectOption('select','moi-crypto@0.2.0')
  await page.waitForFunction(()=>document.querySelectorAll('article').length===6)
  assert.match(await page.locator('main').innerText(),/Archived for this SDK/)
  assert(!await page.locator('article').first().innerText().then(s=>s.includes('0.5.0')))
  await page.goto(url+'#moi/ui/button')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/Optional properties/)
  await page.click('#theme')
  await check('button')
  await page.goto(url+'#moi-forms%400.6.0/dirty%3F')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/original current/)
  await page.goto(url+'#moi-i18n%400.7.0/parse-number')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/exact integer or rational/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-i18n\/blob\/v0.7.0\/src\/moi-i18n.sls#L/)
  await page.goto(url+'#moi-network@0.1.0/udp/open!')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/udp\/open! port shared\?/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-network\/blob\/v0.1.0\/src\/moi-network\/udp.sls#L/)
  await check('udp')
  await page.goto(url+'#moi-network@0.2.0/multicast/listen')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/--features multicast/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-network\/blob\/v0\.2\.0\/src\/moi-network\/multicast.sls#L/)
  await check('multicast')
  for (const [pkg,version,route,description,path] of [
    ['moi-network','0.6.0','tls/profile',/endpoint-bound TLS profile/,'moi-network/tls.sls'],
    ['moi-network','0.6.0','tls/perform-with',/fresh handshake/,'moi-network/tls.sls'],
    ['moi-network','0.6.0','tls/peer-chain',/leaf-first/,'moi-network/tls.sls'],
    ['moi-network','0.5.0','tls/perform',/No plaintext fallback/,'moi-network/tls.sls'],
    ['moi-network','0.5.0','tls/alpn',/protocol string/,'moi-network/tls.sls'],
    ['moi-network','0.5.0','stream/perform',/explicitly at runtime/,'moi-network/stream.sls'],
    ['moi-network','0.4.0','tcp/resolve',/without opening a socket/,'moi-network/tcp.sls'],
    ['moi-network','0.4.0','tcp/perform',/connect-seconds family/,'moi-network/tcp.sls'],
    ['moi-network','0.3.0','tcp/perform',/connect-seconds/,'moi-network/tcp.sls'],
    ['moi-network','0.3.0','tcp/write-all!',/accepted locally/,'moi-network/tcp.sls'],
    ['moi-network','0.3.0','cost/perform',/unmetered/,'moi-network/cost.sls'],
    ['moi-settings','0.5.0','shared-preferences/read!',/selected preferences/,'moi-settings/shared-preferences.sls'],
    ['moi-settings','0.5.0','store/import-once!',/save lock/,'moi-settings/store.sls'],
    ['moi-gpu','0.1.0','capabilities',/depth sample counts/,'moi-gpu.sls'],
    ['moi-gpu','0.1.1','capabilities',/depth sample counts/,'moi-gpu.sls'],
    ['moi-gpu','0.2.0','batch/group!',/instance records/,'moi-gpu/batch.sls'],
    ['moi-gpu','0.3.0','dispatch!',/65,535 workgroups/,'moi-gpu.sls'],
    ['moi-gpu','0.4.0','dispatch-into!',/distinct :storage buffers/,'moi-gpu.sls'],
    ['moi-sound','0.5.0','bank',/borrowed clips/,'moi-sound.sls'],
    ['moi-sound','0.5.0','load-pcm',/packed PCM/,'moi-sound.sls'],
    ['moi-cafebazaar-billing','0.5.0','purchase-for',/order reference/,'moi-cafebazaar-billing.sls'],
    ['moi-myket-billing','0.6.0','purchase-for',/order reference/,'moi-myket-billing.sls'],
    ['moi-bluetooth','0.1.0','discovery/scan!',/cancel-service-command!/,'moi-bluetooth/discovery.sls'],
    ['moi-bluetooth','0.2.0','ble/subscribe!',/client configuration descriptor/,'moi-bluetooth/ble.sls'],
    ['moi-bluetooth','0.4.0','pair!',/user consent/,'moi-bluetooth.sls'],
    ['moi-bluetooth','0.4.0','capabilities',/paired-rfcomm/,'moi-bluetooth.sls'],
    ['moi-bluetooth','0.3.0','ble/connect!',/CoreBluetooth/,'moi-bluetooth/ble.sls'],
    ['moi-imaging','0.1.0','decode',/EXIF/,'moi-imaging.sls'],
    ['moi-imaging','0.2.0','blur',/alpha-weighted/,'moi-imaging.sls'],
    ['moi-imaging','0.2.0','composite',/negative offsets/,'moi-imaging.sls'],
    ['moi-imaging','0.3.0','decode-to-fit',/over-budget/,'moi-imaging.sls'],
    ['moi-imaging','0.3.0','copy-regions',/transparent pixels/,'moi-imaging.sls'],
    ['moi-barcode','0.1.0','read-frame',/stride/,'moi-barcode.sls']
  ]) {
    await page.goto(url+'#'+pkg+'@'+version+'/'+route)
    await page.waitForSelector('article details[open]')
    assert.match(await page.locator('article').innerText(),description)
    assert((await page.getByText('View source ↗').getAttribute('href'))
      .includes(pkg+'/blob/v'+version+'/src/'+path+'#L'))
  }
  await check('barcode frame')
  await page.goto(url+'#moi-charts@0.6.0/chart')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/key clauses \.\.\./)
  assert.match(await page.locator('article').innerText(),/chart-select/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-charts\/blob\/v0\.6\.0\/src\/moi-charts.sls#L/)
  await check('declarative chart')
  await page.goto(url+'#moi-charts@0.7.0/calendar-scale')
  await page.waitForSelector('article details[open]')
  assert.match(await page.locator('article').innerText(),/unit options \.\.\./)
  assert.match(await page.locator('article').innerText(),/UTC/)
  assert.match(await page.getByText('View source ↗').getAttribute('href'),/moi-charts\/blob\/v0\.7\.0\/src\/moi-charts.sls#L/)
  await check('calendar scale')
  for (const [version, route, sample, file] of [
    ['0.8.0','output/png',/frame rasterize/,'moi-charts/output.sls'],
    ['0.9.0','matrix-labels',/columns rows/,'moi-charts.sls'],
    ['1.0.0','scale/live-trace',/single-owner/,'moi-charts/scale.sls'],
    ['1.0.0','candlesticks',/open-close/,'moi-charts.sls'],
    ['1.1.0','hover-animation',/reduced motion/,'moi-charts.sls'],
    ['1.1.0','bar-indicator',/Hidden by default/,'moi-charts.sls'],
    ['1.2.0','line-style',/closing edge/,'moi-charts.sls']
  ]) {
    await page.goto(url+'#moi-charts@'+version+'/'+route)
    await page.waitForSelector('article details[open]')
    assert.match(await page.locator('article').innerText(),sample)
    assert.ok((await page.getByText('View source ↗').getAttribute('href'))
      .includes('moi-charts/blob/v'+version+'/src/'+file+'#L'))
    await check(version+' '+route)
  }
  assert.deepEqual(errors,[])
  console.log('PASS reference navigation, search, versions, narrow layouts and axe')
}
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME_PATH,headless:true})
  try{await test(browser)}finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
