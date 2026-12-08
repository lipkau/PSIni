function Resolve-ModuleSource {
    $actualPath = Resolve-Path $PSScriptRoot

    # Invoke-Build sets $env:PSINI_BUILD_OUTPUT, and it stays set in that shell afterwards.
    # So test the build only when these tests run from its Tests folder.
    if (
        (Test-Path "$env:PSINI_BUILD_OUTPUT") -and
        ($actualPath -like "$(Resolve-Path $env:PSINI_BUILD_OUTPUT)/Tests/*")
    ) {
        Join-Path -Path $env:PSINI_BUILD_OUTPUT -ChildPath "PSIni/PSIni.psd1"
    }
    else {
        Join-Path -Path $PSScriptRoot -ChildPath "../../PSIni/PSIni.psd1"
    }
}
