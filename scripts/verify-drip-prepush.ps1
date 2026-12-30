param(
  [string[]]$Files = @(),
  [string]$RootDir = '',
  [string]$BaseManifestPath = ''
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RootDir)) { $RootDir = (Get-Location).Path }

$ProtectedLocklist = @(
  @{ rx = '^sathideals\.ca/christmas(/|$)'; reason = 'Protected live Christmas page' },
  @{ rx = '^sathideals\.ca/new-year-2027(/|$)'; reason = 'Protected approved Dec 25 New Year 2027 page' },
  @{ rx = '^luxwoodkitchen\.ca/'; reason = 'Strictly read-only domain (luxwoodkitchen.ca)' },
  @{ rx = '^renolumerenovations\.ca/'; reason = 'Excluded domain (renolumerenovations.ca)' }
)
$DjCooldownEnd = [DateTime]::Parse('2027-01-07T00:00:00Z').ToUniversalTime()

function Strip-NonVisible([string]$html) {
  $t = [regex]::Replace($html, '<head[\s\S]*?</head>', ' ', 'IgnoreCase')
  $t = [regex]::Replace($t, '<script[\s\S]*?</script>', ' ', 'IgnoreCase')
  $t = [regex]::Replace($t, '<style[\s\S]*?</style>', ' ', 'IgnoreCase')
  $t = [regex]::Replace($t, '<!--[\s\S]*?-->', ' ')
  $t = [regex]::Replace($t, '<[^>]+>', ' ')
  $t = [regex]::Replace($t, '&nbsp;', ' ', 'IgnoreCase')
  return ([regex]::Replace($t, '\s+', ' ')).Trim()
}

if ($Files.Count -eq 0) {
  $gitOut = & git diff --cached --name-only 2>$null
  if ($gitOut) { $Files = @($gitOut) }
}

$totalViolations = 0
foreach ($f in $Files) {
  $norm = ($f -replace '\\','/') -replace '^\./',''
  $full = if ([System.IO.Path]::IsPathRooted($f)) { $f } else { Join-Path $RootDir ($norm -replace '/','\') }
  $errs = New-Object System.Collections.Generic.List[string]

  # 1. Protected-URL Locklist
  foreach ($lk in $ProtectedLocklist) {
    if ($norm -match $lk.rx) { $errs.Add("[LOCKLIST] $($lk.reason): $norm") }
  }
  if ($norm -match '^djcustomreno\.ca/guides/' -and (Get-Date).ToUniversalTime() -lt $DjCooldownEnd) {
    $errs.Add("[LOCKLIST] djcustomreno.ca/guides/* is in Dec 24 cooldown until 2027-01-07: $norm")
  }

  # Manifest additive check
  if ($norm -eq '_manifest/drip-manifest.json' -and (Test-Path $full) -and $BaseManifestPath -and (Test-Path $BaseManifestPath)) {
    $curM = Get-Content -Raw -Encoding UTF8 $full | ConvertFrom-Json
    $oldM = Get-Content -Raw -Encoding UTF8 $BaseManifestPath | ConvertFrom-Json
    if ($curM.pages.Count -lt $oldM.pages.Count) {
      $errs.Add("[MANIFEST] Additive-only shrink blocked: $($oldM.pages.Count) -> $($curM.pages.Count)")
    }
  }

  if ($norm.EndsWith('.html') -and (Test-Path $full)) {
    $content = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
    $visible = Strip-NonVisible $content
    $domain = ($norm -split '/')[0].ToLowerInvariant()

    # 2. RULES.md + Grammar Gate
    $bans = @(
      @{ rx = '\bfree\b'; msg = "Banned word 'free' in visible copy" },
      @{ rx = '\bmilton\b'; msg = "Banned city 'Milton'" },
      @{ rx = '\bGTA\s+(contracts|renovation|renovations|jobs|service\s+zones|contractors|homeowners|projects)\b'; msg = "Awkward 'GTA <noun>' phrasing" },
      @{ rx = '\bwritten\s+(scope|plan)\b'; msg = "Banned phrase 'written scope/plan'" },
      @{ rx = '\bdesign\s+review\b'; msg = "Banned phrase 'design review'" },
      @{ rx = '\b(v2|grok|owncrm)\b'; msg = "Internal leak token (v2/grok/OwnCRM) in visible copy" },
      @{ rx = '647[-.\s]?692[-.\s]?1664|647[-.\s]?514[-.\s]?0431'; msg = "Banned phone number" },
      @{ rx = 'mylegalbasement\.ca'; msg = "Banned domain mylegalbasement.ca" }
    )
    foreach ($b in $bans) {
      if ($visible -match $b.rx) { $errs.Add("[RULES] $($b.msg)") }
    }

    if ($domain -ne 'djcustomreno.ca' -and ($content -match '416[-.\s]?879[-.\s]?7631' -or $content -match '106\s+Production\s+Dr')) {
      $errs.Add("[ISOLATION] DJ phone/address leaked into $domain")
    }
    if ($domain -ne 'sathideals.ca' -and $domain -ne 'creditrepairpath.ca' -and $content -match '647[-.\s]?838[-.\s]?2378') {
      $errs.Add("[ISOLATION] SathiDeals/CreditRepairPath phone leaked into $domain")
    }

    # 3. Asset & Funnel Wiring Gate
    if ($content -match '<img\b[^>]*\bsrc\s*=\s*["''][^"'']*cdn\.jsdelivr\.net/gh/saibuilds/seo-drip-pages[^"'']*/catalog/') {
      $errs.Add("[ASSET] Broken external jsDelivr catalog image path detected")
    }
    if ($norm -match '^[^/]+/start/') {
      if ($content -notmatch 'portfolio-lead-intake\.saieashh\.workers\.dev/api/lead') {
        $errs.Add("[FUNNEL] Missing portfolio-lead-intake.saieashh.workers.dev/api/lead wiring")
      }
      if ($content -notmatch 'data-antispam-guard') {
        $errs.Add("[FUNNEL] Missing data-antispam-guard attribute")
      }
    }
  }

  if ($errs.Count -gt 0) {
    Write-Output "FAIL $norm"
    foreach ($e in $errs) { Write-Output "  - $e" }
    $totalViolations += $errs.Count
  } else {
    Write-Output "PASS $norm"
  }
}

Write-Output "VERIFY_DRIP_PREPUSH: checked=$($Files.Count) violations=$totalViolations"
if ($totalViolations -gt 0) { exit 1 }
exit 0
