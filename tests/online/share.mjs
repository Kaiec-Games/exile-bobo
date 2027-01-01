// Copying and sharing the code inside a frame that, as on itch.io, may share but not use the clipboard directly.
// Serve the page of run.sh (with tests/broker.gd on port 8494) and, under another host name, a page that holds it with "?host" in
// <iframe style="border:0;width:1280px;height:640px" allow="autoplay; fullscreen *; gamepad; web-share"> and <textarea id=t>, then:
// SHOTS=/abs node .../browser.mjs <that page> --script tests/online/share.mjs
export default async function run(page) {
  const shots = process.env.SHOTS, f = () => page.frames()[1], r = {}
  for (let i = 0; i < 60 && !r.code; i++) {
    await page.waitForTimeout(500)
    r.code = await f().evaluate(() => (window.LOG || []).find(l => / code /.test(l))?.split(' code ')[1]).catch(() => 0)
  }
  await page.waitForTimeout(800)
  await f().evaluate(() => { window.S = []; navigator.share = d => { S.push([d.text, navigator.userActivation.isActive]); return window.DENY ? Promise.reject(new DOMException('', 'NotAllowedError')) : Promise.resolve() } })
  const click = async x => { await page.mouse.move(x, 487); await page.waitForTimeout(150); await page.mouse.down(); await page.waitForTimeout(100); await page.mouse.up(); await page.waitForTimeout(400) }
  const pasted = async () => { await page.click('#t'); await page.fill('#t', ''); await page.keyboard.press('ControlOrMeta+V'); await page.waitForTimeout(200); return page.inputValue('#t') }
  await click(738)
  if (shots) await page.screenshot({ path: shots + '/share.png' })
  r.copied = await pasted()
  await click(860)
  r.shared = await f().evaluate(() => S)
  await f().evaluate(() => { window.DENY = 1 })
  await click(860) // refused: copies instead
  if (shots) await page.screenshot({ path: shots + '/share_denied.png' })
  return { ok: r.copied === r.code && r.shared.length === 1 && r.shared[0][1], ...r }
}
