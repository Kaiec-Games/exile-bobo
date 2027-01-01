import { appendFileSync } from 'fs'
// One page as host or guest against an installed version (apps.sh). WHO=host or guest=CODE, LOG=/abs/file; SHOTS=/abs/folder
export default async function run(page) {
  await page.goto(page.url().split('?')[0] + '?' + process.env.WHO)
  const shots = process.env.SHOTS
  let n = 0, t0 = Date.now(), done = false
  while (!done && Date.now() - t0 < 75000) {
    const all = await page.evaluate(() => window.LOG || []).catch(() => [])
    for (const l of all.slice(n)) {
      appendFileSync(process.env.LOG, l + '\n')
      if (/ shot$/.test(l) && shots) await page.screenshot({ path: shots + '/online_one.png' })
      done ||= /ALL OK|FAILED/.test(l)
    }
    n = all.length
    await new Promise(r => setTimeout(r, 200))
  }
  return { done }
}
