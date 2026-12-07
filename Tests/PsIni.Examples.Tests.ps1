#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2"; MaximumVersion = "6.999" }

Describe "Example scripts" -Tag "Examples" {
    BeforeDiscovery {
        # The build copies Tests/ into release/, but not Examples/.
        . "$PSScriptRoot/Helpers/Resolve-ProjectRoot.ps1"
        $script:examples = Get-ChildItem -Path (Join-Path -Path (Resolve-ProjectRoot) -ChildPath "Examples") -Filter "*.ps1" |
            ForEach-Object { @{ Name = $_.Name } }
    }

    BeforeAll {
        . "$PSScriptRoot/Helpers/Resolve-ModuleSource.ps1"
        . "$PSScriptRoot/Helpers/Resolve-ProjectRoot.ps1"
        $script:moduleToTest = Resolve-ModuleSource

        Remove-Module PSIni -ErrorAction SilentlyContinue
        Import-Module $moduleToTest -Force -ErrorAction Stop

        $script:moduleBase = (Get-Module PSIni).ModuleBase
        $script:examplesSource = Join-Path -Path (Resolve-ProjectRoot) -ChildPath "Examples"
    }

    BeforeEach {
        # The examples write their output next to themselves, so run copies in TestDrive:
        # to keep Examples/ clean and to give each example an untouched settings.ini.
        $script:workDir = Join-Path -Path $TestDrive -ChildPath ([Guid]::NewGuid())
        $null = New-Item -Path $workDir -ItemType Directory
        Copy-Item -Path "$examplesSource/*" -Destination $workDir -Recurse
    }

    It "<Name> runs without errors" -TestCases $examples {
        $settingsHash = (Get-FileHash -Path "$workDir/settings.ini").Hash

        # Errors that PSIni writes are non-terminating for the example: its $ErrorActionPreference
        # does not reach into the module. So collect them as well as letting a throw fail the test.
        $errors = & (Join-Path -Path $workDir -ChildPath $Name) 2>&1 6>$null |
            Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }

        $errors | Should -BeNullOrEmpty

        (Get-Module PSIni).ModuleBase | Should -Be $moduleBase
        (Get-FileHash -Path "$workDir/settings.ini").Hash | Should -Be $settingsHash
    }
}
