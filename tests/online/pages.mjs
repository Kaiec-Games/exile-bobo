import { appendFileSync } from 'fs'
// Two pages with separate storage play together; run by run.sh.
export default async function run(page) {
  const log = { push: l => appendFileSync(process.env.LOG, l + '\n') }, t0 = Date.now(), shots = process.env.SHOTS
  const base = page.url().split('?')[0]
  const other = await (await page.context().browser().newContext({ viewport: { width: 960, height: 540 } })).newPage()
  const say = { host: [], guest: [] }
  // the page keeps its own log (run.sh adds that), because not every driver passes on what is printed
  const read = async (p, who) => {
    const all = await p.evaluate(() => window.LOG || []).catch(() => [])
    for (const l of all.slice(say[who].length)) { say[who].push(l); log.push(`${((Date.now() - t0) / 1000).toFixed(1)} ${l.replace('ONLINE ', '')}`) }
  }
  const until = async (who, re, s) => {
    for (const end = Math.min(Date.now() + s * 1000, t0 + 120000); Date.now() < end;) {
      if (!page.url().startsWith('about')) await read(page, 'host'); await read(other, 'guest')
      const l = say[who].find(x => re.test(x)); if (l) return l
      await new Promise(r => setTimeout(r, 150))
    }
    return null
  }
  await page.goto(base + (process.env.CLOSE ? '?host-close' : '?host'))
  const code = (await until('host', / code /, 30) || '').split(' code ')[1]
  if (!code) return { ok: false }
  if (shots) await page.screenshot({ path: shots + '/online_lobby.png' })
  await other.goto(base + '?guest=' + (process.env.CODE || code))
  const shot = async (p, who) => { if (await until(who, / shot$/, 100) && shots) await p.screenshot({ path: `${shots}/online_${who}.png` }) }
  await Promise.all([shot(page, 'host'), shot(other, 'guest')])
  if (process.env.CLOSE && await until('host', /closing/, 60)) await page.goto('about:blank') // the host just closes the page
  await until('guest', /ALL OK|FAILED/, 60)
  return { ok: (process.env.CLOSE ? [say.guest] : [say.host, say.guest]).every(s => s.some(x => /ALL OK/.test(x))) }
}
