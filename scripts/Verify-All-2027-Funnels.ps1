# Verify-All-2027-Funnels.ps1 — Live End-to-End QA Sweep Across All 12 Brand-New 2027 FloorLaunch Funnels (MAR-326)
$ErrorActionPreference = "Stop"
@'
const urls = [
  'https://djcustomreno.ca/start/2027-renovation-planner/',
  'https://cabinetspray.ca/start/2027-cabinet-refresh/',
  'https://closetnorth.ca/start/2027-custom-closets/',
  'https://commercialbuildouts.ca/start/2027-commercial-fitout/',
  'https://refinishdepot.ca/start/2027-cabinet-refinishing/',
  'https://gardensuite4you.ca/start/2027-garden-suite-planner/',
  'https://torontobuildingsupply.ca/start/2027-contractor-supply-pack/',
  'https://creditrepairpath.ca/start/2027-credit-rebuild-plan/',
  'https://closetdepot.ca/start/2027-custom-closets/',
  'https://commercialfixtures.ca/start/2027-store-fixtures/',
  'https://fastenerdirect.ca/start/2027-trade-fasteners/',
  'https://infobuyerscanada.ca/start/2027-home-buyer-roadmap/'
];
(async () => {
  let passCount = 0;
  for (const u of urls) {
    const r = await fetch(u + '?cb=' + Date.now());
    const t = await r.text();
    const title = (t.match(/<title>([^<]+)<\/title>/i) || [])[1] || '';
    const h1 = (t.match(/<h1[^>]*>([\s\S]*?)<\/h1>/i) || [])[1]?.replace(/<[^>]+>/g,'').trim() || '';
    const is2027 = /2027/i.test(title) || /2027/i.test(h1);
    const intake = t.includes('portfolio-lead-intake.saieashh.workers.dev/api/lead');
    const guard = t.includes('data-antispam-guard');
    const vis = t.replace(/<script[\s\S]*?<\/script>/gi,'').replace(/<style[\s\S]*?<\/style>/gi,'');
    const free = (vis.match(/\bfree\b/gi) || []).length;
    const milton = (vis.match(/\bmilton\b/gi) || []).length;
    const gtaN = (vis.match(/\bGTA\s+[A-Z][a-z]+/g) || []).length;
    const imgs = [...t.matchAll(/<img[^>]+src="([^"]+)"/gi)].map(m => m[1]).filter(s => !s.includes('facebook.com/tr'));
    let imgOk = 0, imgBad = [];
    for (const src of imgs) {
      const full = src.startsWith('http') ? src : new URL(src, u).href;
      try {
        const ir = await fetch(full);
        if (ir.status === 200) imgOk++; else imgBad.push(ir.status + ':' + src);
      } catch { imgBad.push('ERR:' + src); }
    }
    const pass = r.status === 200 && is2027 && intake && guard && free === 0 && milton === 0 && imgBad.length === 0;
    if (pass) passCount++;
    console.log((pass ? 'PASS' : 'FAIL') + ' | ' + r.status + ' | ' + u + ' | 2027=' + is2027 + ' | intake=' + intake + ' | guard=' + guard + ' | free=' + free + ' | milton=' + milton + ' | gtaN=' + gtaN + ' | imgs=' + imgOk + '/' + imgs.length + (imgBad.length ? ' BAD:' + JSON.stringify(imgBad) : '') + ' | title=' + title);
  }
  console.log('SUMMARY: ' + passCount + '/' + urls.length + ' PASS');
  process.exit(passCount === urls.length ? 0 : 1);
})();
'@ | node
