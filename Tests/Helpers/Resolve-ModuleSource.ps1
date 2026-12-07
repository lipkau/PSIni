function Resolve-ModuleSource {
    $actualPath = Resolve-Path $PSScriptRoot

    # PSIni.build.ps1 sets $env:PSINI_BUILD_OUTPUT; it is empty when `Invoke-Build` is not used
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
