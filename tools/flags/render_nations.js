// node render_nations.js FOLDER_OF_SVGS OUT
const { chromium } = require('playwright'), fs = require('fs'), [, , from, to] = process.argv;
(async () => {
  fs.mkdirSync(to, { recursive: true }); const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 480, height: 360 } });
  for (const f of fs.readdirSync(from).filter(f => /^[a-z]{2}\.svg$/.test(f))) {
    await p.setContent(`<body style="margin:0;background:transparent"><img width=480 height=360 src="data:image/svg+xml;base64,${fs.readFileSync(from + '/' + f).toString('base64')}">`);
    await p.waitForFunction(() => document.images[0].complete); await p.screenshot({ path: `${to}/${f.slice(0, 2)}.png`, omitBackground: true });
  }
  await b.close();
})();
