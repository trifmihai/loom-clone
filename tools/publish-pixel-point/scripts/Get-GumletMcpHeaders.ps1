#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'GumletCredential.ps1')
$publisherProfile = Read-PublisherProfile (Get-PublisherProfilePath)
if (-not $publisherProfile) {
    throw 'Configure the local Gumlet credential before starting the Gumlet MCP server.'
}

$key = Open-PublisherKey $publisherProfile
$keyPointer = [IntPtr]::Zero
try {
    $keyPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($key)
    # Codex consumes stdout as HTTP headers for the configured Gumlet endpoint.
    @{ GUMLET_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($keyPointer) } |
        ConvertTo-Json -Compress
} finally {
    if ($keyPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($keyPointer)
    }
    $key.Dispose()
}
