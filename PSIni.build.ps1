[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'The tasks read these parameters; the analyzer does not look inside Invoke-Build task blocks.')]
[CmdletBinding()]
param(
    [ValidateSet('None', 'Normal' , 'Detailed', 'Diagnostic')]
    [String] $PesterVerbosity = 'Normal',

    [Parameter()]
    [String] $VersionToPublish,

    [Parameter()]
    [String] $PSGalleryAPIKey,

    # The PSResourceGet repository the Publish task publishes to. Point it at a local repository to try a release.
    [Parameter()]
    [String] $PublishRepository = 'PSGallery'
)

Import-Module "$PSScriptRoot/tools/BuildTools.psm1" -Force
Import-Module (Get-Dependency) -Force -ErrorAction Stop

$projectName = 'PSIni'
$modulePath = "$BuildRoot/$projectName"
$moduleManifest = "$modulePath/$projectName.psd1"
$buildOutput = "$BuildRoot/release"
# Tests/Helpers/Resolve-ModuleSource.ps1 reads this to test the built module instead of the source.
$env:PSINI_BUILD_OUTPUT = $buildOutput
$OS, $OSVersion = Get-HostInformation
# Add-ToModulePath -Path $buildOutput

if ($VersionToPublish) {
    $VersionToPublish = $VersionToPublish.TrimStart('v') -as [Version]
}
$currentVersion = (Metadata\Get-Metadata -Path $moduleManifest) -as [Version]
$builtManifestPath = "$buildOutput/$projectName/$projectName.psd1"

Task ShowDebugInfo {
    Write-Build Gray
    Write-Build Gray ('ProjectName:                {0}' -f $projectName)
    Write-Build Gray ('BuildRoot:                  {0}' -f $BuildRoot)
    Write-Build Gray ('ModulePath:                 {0}' -f $modulePath)
    Write-Build Gray ('ModuleManifest:             {0}' -f $moduleManifest)
    Write-Build Gray ('BuildOutput:                {0}' -f $buildOutput)
    Write-Build Gray ('builtManifestPath:          {0}' -f $builtManifestPath)
    Write-Build Gray '-------------------------------------------------------'
    Write-Build Gray ('GITHUB_REF_NAME:            {0}' -f $env:GITHUB_REF_NAME)
    Write-Build Gray ('GITHUB_SHA:                 {0}' -f $env:GITHUB_SHA)
    Write-Build Gray ('GITHUB_RUN_NUMBER:          {0}' -f $env:GITHUB_RUN_NUMBER)
    Write-Build Gray ('CurrentVersion              {0}' -f $currentVersion)
    Write-Build Gray ('VersionToPublish            {0}' -f $VersionToPublish)
    Write-Build Gray '-------------------------------------------------------'
    Write-Build Gray ('PowerShell version:         {0}' -f $PSVersionTable.PSVersion.ToString())
    Write-Build Gray ('OS:                         {0}' -f $OS)
    Write-Build Gray ('OS Version:                 {0}' -f $OSVersion)
    Write-Build Gray
}

Task Clean {
    Remove-Item $buildOutput -Force -Recurse -ErrorAction SilentlyContinue
    Remove-Item "Test*.xml" -Force -ErrorAction SilentlyContinue
}

Task Build Clean, {
    if (-not (Test-Path "$buildOutput/$projectName")) {
        $null = New-Item -Path "$buildOutput", "$buildOutput/$projectName" -ItemType Directory
    }
    # TODO:
    # replace data in manifest
}, CopyModuleFiles, CompileModule, UpdateManifest

# Synopsis: Generate ./release structure
Task CopyModuleFiles {
    Copy-Item -Path "$modulePath/*" -Destination "$buildOutput/$projectName" -Recurse -Force
    Copy-Item -Path @(
        "$BuildRoot/CHANGELOG.md"
        "$BuildRoot/LICENSE"
        "$BuildRoot/README.md"
    ) -Destination "$buildOutput/$projectName" -Force

    $null = New-Item -Path "$buildOutput/Tests" -ItemType Directory -ErrorAction SilentlyContinue
    Copy-Item -Path "$BuildRoot/Tests" -Destination $buildOutput -Recurse -Force
    Copy-Item -Path "$BuildRoot/PSScriptAnalyzerSettings.psd1" -Destination $buildOutput -Force
}

# Synopsis: Compile all functions into the .psm1 file
Task CompileModule {
    $regionsToKeep = @('Dependencies', 'Configuration')

    $targetFile = "$buildOutput/$projectName/$projectName.psm1"
    $content = Get-Content -Encoding UTF8 -LiteralPath $targetFile
    $capture = $false
    $compiled = ""

    foreach ($line in $content) {
        if ($line -match "^#region ($($regionsToKeep -join "|"))$") {
            $capture = $true
        }
        if (($capture -eq $true) -and ($line -match "^#endregion")) {
            $capture = $false
        }

        if ($capture) {
            $compiled += "$line`r`n"
        }
    }

    $PublicFunctions = @( Get-ChildItem -Path "$buildOutput/$projectName/Public/*.ps1" -ErrorAction SilentlyContinue )
    $PrivateFunctions = @( Get-ChildItem -Path "$buildOutput/$projectName/Private/*.ps1" -ErrorAction SilentlyContinue )

    foreach ($function in @($PublicFunctions + $PrivateFunctions)) {
        $compiled += (Get-Content -Path $function.FullName -Raw)
        $compiled += "`r`n"
    }

    Set-Content -LiteralPath $targetFile -Value $compiled -Encoding UTF8 -Force
    Remove-Utf8Bom -Path $targetFile

    "Private", "Public" | ForEach-Object { Remove-Item -Path "$buildOutput/$projectName/$_" -Recurse -Force }
}

# Synopsis: Update the manifest of the module
Task UpdateManifest {
    Remove-Module $projectName -ErrorAction SilentlyContinue
    Import-Module $moduleManifest -Force
    $moduleAlias = Get-Alias | Where-Object { $_.ModuleName -eq "$projectName" }
    $moduleFunctions = (Get-ChildItem "$modulePath/Public/*.ps1").BaseName

    Metadata\Update-Metadata -Path $builtManifestPath -PropertyName "FunctionsToExport" -Value @($moduleFunctions)
    Metadata\Update-Metadata -Path $builtManifestPath -PropertyName "AliasesToExport" -Value ''
    if ($moduleAlias) {
        Metadata\Update-Metadata -Path $builtManifestPath -PropertyName "AliasesToExport" -Value @($moduleAlias.Name)
    }
}

Task SetVersion {
    Assert-True { $VersionToPublish -as [Version] } "Invalid version format: $VersionToPublish"
    Assert-True { $VersionToPublish -gt $currentVersion } "Version must be greater than the current version: $currentVersion"

    Metadata\Update-Metadata -Path $builtManifestPath -PropertyName "ModuleVersion" -Value $VersionToPublish.ToString()
}

Task Test {
    $pesterConfig = [PesterConfiguration]::Default
    $pesterConfig.Output.Verbosity = $PesterVerbosity
    $pesterConfig.Run.path = @("$buildOutput/Tests")
    $pesterConfig.Run.PassThru = $true
    $PesterConfig.TestResult.Enabled = $true
    $pesterConfig.TestResult.OutputFormat = 'NUnitXml'
    $pesterConfig.TestResult.OutputPath = "TestResults.xml"

    # Invoke-Pester returns nothing when it fails after running the tests, such as while writing TestResults.xml.
    $result = Invoke-Pester -Configuration $pesterConfig
    if ($result.Result -ne 'Passed') {
        throw "Tests failed"
    }
}

Task Publish SetVersion, SignCode, Package, {
    Assert-True (-not [String]::IsNullOrEmpty($PSGalleryAPIKey)) "No key for the PSGallery"

    # Publish-PSResource writes NuGet/NuGet.Config into the working directory of the process, which Set-Location
    # doesn't change. Keep it out of the repository.
    $workingDirectory = [Environment]::CurrentDirectory
    [Environment]::CurrentDirectory = $buildOutput
    try {
        Publish-PSResource -Path "$buildOutput/$projectName" -Repository $PublishRepository -ApiKey $PSGalleryAPIKey
    }
    finally {
        [Environment]::CurrentDirectory = $workingDirectory
    }
}

Task SignCode {
    # TODO: waiting for certificates
}

Task Package {
    $source = "$buildOutput\$projectName"
    $destination = "$buildOutput\$projectName.zip"

    Assert-True { Test-Path $source } "Missing files to package"

    Remove-Item $destination -ErrorAction SilentlyContinue
    $null = Compress-Archive -Path $source -DestinationPath $destination
}

Task . Clean, Build, Test
