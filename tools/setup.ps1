[CmdletBinding()]
param()

# PSResourceGet installs the build dependencies. PowerShell 7.4 and newer include it, Windows PowerShell 5.1 doesn't.
# Download it from the PowerShell Gallery instead of installing it with PowerShellGet v2,
# which on 5.1 first has to bootstrap the NuGet package provider.
$psResourceGet = @{
    Name    = 'Microsoft.PowerShell.PSResourceGet'
    Version = '1.3.1'
    # SHA-256 of the .nupkg of this version. Update it together with the version.
    Sha256  = '7C44D538C474583B865DE67C7276C77AEF3DFBF0D6744840FF5602BC420A3490'
}

if (-not (Get-Module -Name $psResourceGet.Name -ListAvailable)) {
    if ($PSVersionTable.PSEdition -ne 'Desktop') {
        throw "PowerShell $($PSVersionTable.PSVersion) doesn't include $($psResourceGet.Name). Use PowerShell 7.4 or newer."
    }
    Write-Output "Installing $($psResourceGet.Name) $($psResourceGet.Version)"

    # DoNotVerify: without it, GetFolderPath returns '' when the Documents folder doesn't exist yet.
    $userModules = Join-Path -Path ([Environment]::GetFolderPath('MyDocuments', 'DoNotVerify')) -ChildPath 'WindowsPowerShell/Modules'
    $destination = Join-Path -Path $userModules -ChildPath "$($psResourceGet.Name)/$($psResourceGet.Version)"
    # Extract next to the destination and rename it when complete, so a failed run doesn't leave a partial module
    # that the next run takes for an installed one. A rename can't move a folder to another drive, so not in TEMP.
    $staging = "$destination.$([Guid]::NewGuid())"
    $package = Join-Path -Path ([IO.Path]::GetTempPath()) -ChildPath "$($psResourceGet.Name).$([Guid]::NewGuid()).nupkg"

    # Windows PowerShell 5.1 may not offer TLS 1.2 by default, and the PowerShell Gallery requires it.
    $securityProtocol = [Net.ServicePointManager]::SecurityProtocol
    [Net.ServicePointManager]::SecurityProtocol = $securityProtocol -bor [Net.SecurityProtocolType]::Tls12
    try {
        Invoke-WebRequest -Uri "https://www.powershellgallery.com/api/v2/package/$($psResourceGet.Name)/$($psResourceGet.Version)" -OutFile $package -UseBasicParsing -ErrorAction Stop
        $hash = (Get-FileHash -Path $package -Algorithm SHA256).Hash
        if ($hash -ne $psResourceGet.Sha256) {
            throw "SHA-256 of $package is $hash, expected $($psResourceGet.Sha256)"
        }

        # A .nupkg is a zip file. Expand-Archive on 5.1 only accepts files named *.zip.
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($package, $staging)

        # Remove the package metadata that isn't part of the module, as Install-PSResource does.
        foreach ($item in '_rels', 'package', '[Content_Types].xml', '.signature.p7s', "$($psResourceGet.Name).nuspec") {
            Remove-Item -LiteralPath (Join-Path -Path $staging -ChildPath $item) -Recurse -Force -ErrorAction SilentlyContinue
        }
        try {
            # Unlike Move-Item, this fails if the destination exists instead of moving the folder into it.
            [IO.Directory]::Move($staging, $destination)
        }
        catch {
            # The rename is atomic, so a manifest there means another run installed the module first.
            if (-not (Test-Path -LiteralPath (Join-Path -Path $destination -ChildPath "$($psResourceGet.Name).psd1"))) {
                throw
            }
        }
    }
    finally {
        [Net.ServicePointManager]::SecurityProtocol = $securityProtocol
        Remove-Item -LiteralPath $package, $staging -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Output "Installing Dependencies"
Import-Module "$PSScriptRoot/BuildTools.psm1" -Force
Install-Dependency
