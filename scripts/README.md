# `seo-drip-pages` Pre-Push Compliance, Protected-URL Lock & Image Gate (`MAR-321`)

## 1-Command Install (PC #1 / PC #2 / PC #3)

From the root of your `seo-drip-pages` checkout:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install-prepush-hook.ps1
```

Or run manually before pushing:

```bash
node scripts/verify-drip-prepush.mjs --git-diff origin/main..HEAD
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-drip-prepush.ps1 -Files <paths...>
```

## What It Enforces

1. **Protected-URL Locklist:** Blocks any add/edit/delete of `sathideals.ca/christmas/*`, `sathideals.ca/new-year-2027/*`, `luxwoodkitchen.ca/*`, `renolumerenovations.ca/*`, and `djcustomreno.ca/guides/*` (cooldown until 2027-01-07).
2. **`RULES.md` + Grammar Gate:** Blocks `"free"` (visible text), `"Milton"`, awkward `"GTA <noun>"` prefixes, `"written scope"`, `"written plan"`, `"design review"`, internal tokens (`v2`/`grok`/`OwnCRM`), banned phones (`647-692-1664`, `647-514-0431`), `mylegalbasement.ca`, and brand-phone/address cross-bleed.
3. **Asset & Wiring Gate:** Verifies `/start/*` funnels include `portfolio-lead-intake.saieashh.workers.dev/api/lead` + `data-antispam-guard`, blocks broken external jsDelivr catalog image paths, and enforces additive-only `_manifest/drip-manifest.json` growth.
