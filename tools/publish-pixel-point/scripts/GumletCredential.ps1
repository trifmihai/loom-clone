function Get-PublisherProfilePath {
    Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'PixelPoint/Publisher/gumlet.json'
}

function Read-PublisherProfile([string]$Path) {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or
        -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return
    }
    try {
        $saved = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
        if ($saved.workspaceId -notmatch '^[0-9a-fA-F]{24}$' -or -not $saved.encryptedApiKey) {
            throw 'Invalid profile'
        }
        $saved
    } catch {
        throw 'The local Gumlet profile could not be read. Run -ConfigureCredential again under your Windows account.'
    }
}

function Open-PublisherKey($Profile) {
    try {
        $Profile.encryptedApiKey | ConvertTo-SecureString
    } catch {
        throw 'Windows could not unlock the saved Gumlet key. Run -ConfigureCredential under your Windows account.'
    }
}
