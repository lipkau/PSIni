#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2"; MaximumVersion = "6.999" }

# Guards against the slowdown reported in #54: a 5MB file took 30 seconds to import.
# The limits are several times what a CI runner needs, so that a slow runner doesn't fail
# the build; they only catch code that gets slower with every line, such as `$array += ...`.
Describe "PSIni performance" -Tag "Performance" {
    BeforeAll {
        . "$PSScriptRoot/Helpers/Resolve-ModuleSource.ps1"
        $script:moduleToTest = Resolve-ModuleSource

        Remove-Module PSIni -ErrorAction SilentlyContinue
        Import-Module $moduleToTest -Force -ErrorAction Stop

        $script:timeLimit = [TimeSpan]::FromSeconds(10)

        # About 50,000 lines (1 MB), written the way Export-Ini writes them,
        # so the exported file must be identical to this one.
        $lines = [System.Collections.Generic.List[String]]::new()
        foreach ($section in 1..2500) {
            $lines.Add("[Section$section]")
            $lines.Add(";Comment for section $section")
            foreach ($key in 1..16) {
                $lines.Add("Key$key = Value $section.$key")
            }
            $lines.Add("List = first")
            $lines.Add("List = second")
            $lines.Add("")
        }
        $script:sourceFile = Join-Path $TestDrive "large.ini"
        $script:exportFile = Join-Path $TestDrive "large.export.ini"
        [System.IO.File]::WriteAllLines($sourceFile, $lines)
    }

    It "imports a file of 50,000 lines in less than 10 seconds" {
        $duration = Measure-Command { $script:imported = Import-Ini -LiteralPath $sourceFile -ErrorAction Stop }

        $duration | Should -BeLessThan $timeLimit
        $imported.Count | Should -Be 2500
        $imported["Section2500"].Count | Should -Be 18
        $imported["Section2500"]["List"] | Should -Be @("first", "second")
    }

    It "exports a file of 50,000 lines in less than 10 seconds" {
        $duration = Measure-Command { Export-Ini -InputObject $imported -LiteralPath $exportFile -ErrorAction Stop }

        $duration | Should -BeLessThan $timeLimit
        Get-Content -LiteralPath $exportFile -Raw | Should -BeExactly (Get-Content -LiteralPath $sourceFile -Raw)
    }
}
