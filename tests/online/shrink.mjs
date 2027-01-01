// The frame of the game shrinks to nothing and comes back, as on a phone that leaves full screen; then a match starts by touch.
// Look at the picture: all buttons must be there. Serve a folder with the exported page (args "--", "--touch") and a page
// that holds it in <iframe id=g> of 1280 x 576, then: V=name SHOTS=/abs node .../browser.mjs <that page> --script tests/online/shrink.mjs
export default async function run(page) {
  const S = process.env.SHOTS, v = process.env.V
  await page.waitForTimeout(9000)
  const f = (w, h) => page.evaluate(([w, h]) => { const g = document.getElementById('g'); g.style.width = w; g.style.height = h }, [w, h])
  for (const [w, h] of [['1240px', '0px'], ['1280px', '576px'], ['0px', '500px'], ['1280px', '576px'], ['380px', '0px'], ['1280px', '576px']]) { await f(w, h); await page.waitForTimeout(700) }
  await page.screenshot({ path: `${S}/shr_${v}_home.png` })
  const c = await page.context().newCDPSession(page)
  await c.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: 185, y: 242 }] }); await page.waitForTimeout(120)
  await c.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }); await page.waitForTimeout(6000)
  await page.screenshot({ path: `${S}/shr_${v}.png` })
  return 1
}
