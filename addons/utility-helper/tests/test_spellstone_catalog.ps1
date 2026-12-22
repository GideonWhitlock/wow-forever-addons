$catalog = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\addon\Catalog.lua')

$required = @(
    'U.VERSION = "0.1.40"',
    'local spellstoneItems = {13603, 13602, 5522}',
    'a("WARLOCK", 2362, "Create Spellstone", "missingitem", "player",',
    'missingItems = spellstoneItems',
    'outOfCombat = true',
    'restOnly = true'
)

foreach ($needle in $required) {
    if (-not $catalog.Contains($needle)) {
        throw "Missing Spellstone catalogue assertion: $needle"
    }
}

Write-Output 'Utility Helper Spellstone catalogue checks passed'
