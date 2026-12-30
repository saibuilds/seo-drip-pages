#!/usr/bin/env node
/**
 * verify-drip-prepush.mjs — 15-Site Pre-Push Compliance, Protected-URL Lock & Image Gate
 * Zero-dependency Node ESM gate for saibuilds/seo-drip-pages.
 *
 * Usage:
 *   node scripts/verify-drip-prepush.mjs --files path1.html path2.html
 *   node scripts/verify-drip-prepush.mjs --git-diff origin/main..HEAD
 */
import fs from "node:fs";
import path from "node:path";
import { execSync } from "node:child_process";

const PROTECTED_LOCKLIST = [
  { pattern: /^sathideals\.ca\/christmas(\/|$)/i, reason: "Protected live Christmas page" },
  { pattern: /^sathideals\.ca\/new-year-2027(\/|$)/i, reason: "Protected approved Dec 25 New Year 2027 page" },
  { pattern: /^luxwoodkitchen\.ca\//i, reason: "Strictly read-only domain (luxwoodkitchen.ca)" },
  { pattern: /^renolumerenovations\.ca\//i, reason: "Excluded domain (renolumerenovations.ca)" },
];

const DJ_COOLDOWN_END_UTC = new Date("2027-01-07T00:00:00Z");

function stripNonVisible(html) {
  return html
    .replace(/<head[\s\S]*?<\/head>/gi, " ")
    .replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<!--[\s\S]*?-->/g, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/gi, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export function checkFile(relPath, content) {
  const norm = relPath.replace(/\\/g, "/").replace(/^\.\//, "");
  const errors = [];

  // 1. Protected-URL Locklist
  for (const lock of PROTECTED_LOCKLIST) {
    if (lock.pattern.test(norm)) {
      errors.push(`[LOCKLIST] ${lock.reason}: ${norm}`);
    }
  }
  if (/^djcustomreno\.ca\/guides\//i.test(norm) && new Date() < DJ_COOLDOWN_END_UTC) {
    errors.push(`[LOCKLIST] djcustomreno.ca/guides/* is in Dec 24 cooldown until 2027-01-07: ${norm}`);
  }

  if (!norm.endsWith(".html")) return errors;

  const domain = norm.split("/")[0].toLowerCase();
  const visible = stripNonVisible(content);

  // 2. RULES.md + Grammar Gate (visible text)
  const visibleBans = [
    { rx: /\bfree\b/i, label: "Banned word 'free' in visible copy" },
    { rx: /\bmilton\b/i, label: "Banned city 'Milton'" },
    { rx: /\bGTA\s+(contracts|renovation|renovations|jobs|service\s+zones|contractors|homeowners|projects)\b/i, label: "Awkward 'GTA <noun>' phrasing" },
    { rx: /\bwritten\s+(scope|plan)\b/i, label: "Banned phrase 'written scope/plan'" },
    { rx: /\bdesign\s+review\b/i, label: "Banned phrase 'design review'" },
    { rx: /\b(v2|grok|owncrm)\b/i, label: "Internal/dev leak token (v2/grok/OwnCRM) in visible copy" },
    { rx: /647[-.\s]?692[-.\s]?1664|647[-.\s]?514[-.\s]?0431/, label: "Banned phone number (647-692-1664 / 647-514-0431)" },
    { rx: /mylegalbasement\.ca/i, label: "Banned domain mylegalbasement.ca" },
  ];
  for (const b of visibleBans) {
    if (b.rx.test(visible)) errors.push(`[RULES] ${b.label}`);
  }

  // Strict brand phone & address isolation
  if (domain !== "djcustomreno.ca" && (/416[-.\s]?879[-.\s]?7631/.test(content) || /106\s+Production\s+Dr/i.test(content))) {
    errors.push(`[ISOLATION] DJ phone/address (416-879-7631 / 106 Production Dr) leaked into ${domain}`);
  }
  if (domain !== "sathideals.ca" && domain !== "creditrepairpath.ca" && /647[-.\s]?838[-.\s]?2378/.test(content)) {
    errors.push(`[ISOLATION] SathiDeals/CreditRepairPath phone (647-838-2378) leaked into ${domain}`);
  }

  // 3. Asset & Funnel Wiring Gate
  if (/<img\b[^>]*\bsrc\s*=\s*["'][^"']*cdn\.jsdelivr\.net\/gh\/saibuilds\/seo-drip-pages[^"']*\/catalog\//i.test(content)) {
    errors.push("[ASSET] External jsDelivr catalog image path detected — use root-relative /images/catalog/ path");
  }
  if (/^[^/]+\/start\//i.test(norm)) {
    if (!/portfolio-lead-intake\.saieashh\.workers\.dev\/api\/lead/i.test(content)) {
      errors.push("[FUNNEL] Missing portfolio-lead-intake.saieashh.workers.dev/api/lead wiring");
    }
    if (!/data-antispam-guard/i.test(content)) {
      errors.push("[FUNNEL] Missing data-antispam-guard attribute");
    }
  }

  return errors;
}

function getTargetFiles(argv) {
  const idxFiles = argv.indexOf("--files");
  if (idxFiles >= 0) return argv.slice(idxFiles + 1).filter((x) => !x.startsWith("--"));
  const idxDiff = argv.indexOf("--git-diff");
  const range = idxDiff >= 0 && argv[idxDiff + 1] ? argv[idxDiff + 1] : "origin/main..HEAD";
  try {
    const out = execSync(`git diff --name-only ${range}`, { encoding: "utf8" }).trim();
    return out ? out.split(/\r?\n/).filter(Boolean) : [];
  } catch {
    const out = execSync("git diff --cached --name-only", { encoding: "utf8" }).trim();
    return out ? out.split(/\r?\n/).filter(Boolean) : [];
  }
}

const files = getTargetFiles(process.argv);
let totalErrors = 0;

for (const f of files) {
  if (f.replace(/\\/g, "/") === "_manifest/drip-manifest.json") {
    try {
      const cur = JSON.parse(fs.readFileSync(f, "utf8"));
      const prevRaw = execSync("git show origin/main:_manifest/drip-manifest.json", { encoding: "utf8" });
      const prev = JSON.parse(prevRaw);
      if ((cur.pages?.length || 0) < (prev.pages?.length || 0)) {
        console.error(`[MANIFEST] Shrink blocked: ${prev.pages.length} -> ${cur.pages.length}`);
        totalErrors++;
      }
      const badEntries = (cur.pages || []).filter((p) => !p || !p.domain || !p.path || !p.url);
      if (badEntries.length > 0) {
        console.error(`[MANIFEST] ${badEntries.length} entry(s) missing required 'domain', 'path', or 'url' (site-only entries are blocked): ${JSON.stringify(badEntries[0])}`);
        totalErrors++;
      }
    } catch {}
    continue;
  }
  const content = fs.existsSync(f) ? fs.readFileSync(f, "utf8") : "";
  const errs = checkFile(f, content);
  if (errs.length) {
    console.error(`FAIL ${f}:`);
    errs.forEach((e) => console.error(`  - ${e}`));
    totalErrors += errs.length;
  } else {
    console.log(`PASS ${f}`);
  }
}

console.log(`VERIFY_DRIP_PREPUSH: checked=${files.length} violations=${totalErrors}`);
process.exit(totalErrors > 0 ? 1 : 0);
