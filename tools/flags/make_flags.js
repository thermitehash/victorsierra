// Renders the 40 flags as pictures: node make_flags.js OUT. Playwright's Chromium draws the shapes from flags.py.
const {chromium} = require('playwright'), {execFileSync} = require('child_process'), path = require('path'), fs = require('fs')
const out = process.argv[2]; fs.mkdirSync(out, {recursive: true})
const all = JSON.parse(execFileSync('python3', ['-c', 'import sys,json;sys.path.insert(0,sys.argv[1]);from flags import *;print(json.dumps([[n,*flag(n)] for n in ORDER]))', __dirname]))
;(async () => {
  const b = await chromium.launch(), p = await b.newPage({deviceScaleFactor: 2.56})
  for (const [n, art, edge, w] of all) {
    await p.setViewportSize({width: w, height: 100})
    await p.setContent(`<style>body{margin:0;background:transparent}svg{display:block}</style><svg width="${w}" height="100" viewBox="0 0 ${w} 100"><clipPath id="c"><path d="${edge}"/></clipPath><g clip-path="url(#c)">${art}</g></svg>`)
    await p.screenshot({path: path.join(out, n + '.png'), omitBackground: true})
  }
  await b.close()
})()
