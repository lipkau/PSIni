function Resolve-IniFilePath {
    # Resolves the path Export-Ini writes to, like Out-File does:
    # a path with wildcards must match exactly one existing file, and the path must belong to the FileSystem provider.
    # Like Out-File's errors, a failure is a terminating error of this call only, so Export-Ini goes on with the next
    # object from the pipeline, and -ErrorAction and try/catch behave as they did with Out-File.
    [CmdletBinding()]
    [OutputType( [String] )]
    param(
        [Parameter( Mandatory )]
        [String]
        $Path,

        # The path is used exactly as it's typed
        [Switch]
        $Literal
    )

    $provider = $null
    $drive = $null
    if (-not $Literal -and [System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters($Path)) {
        $matchingPaths = @()
        try {
            $matchingPaths = @($PSCmdlet.SessionState.Path.GetResolvedProviderPathFromPSPath($Path, [ref]$provider))
        }
        catch [System.Management.Automation.ItemNotFoundException] {
            # The folder doesn't exist: reported below like a path that matches no file
            $null = $_
        }
        if ($matchingPaths.Count -gt 1) {
            $errorItem = [System.Management.Automation.ErrorRecord]::new(
                ([System.Management.Automation.PSInvalidOperationException]"Cannot perform operation because the path resolved to more than one file. This command cannot operate on multiple files."),
                'ReadWriteMultipleFilesNotSupported',
                [System.Management.Automation.ErrorCategory]::InvalidArgument,
                $Path
            )
            $PSCmdlet.ThrowTerminatingError($errorItem)
        }
        if ($matchingPaths.Count -eq 0) {
            $errorItem = [System.Management.Automation.ErrorRecord]::new(
                ([System.IO.FileNotFoundException]"Cannot perform operation because the wildcard path $Path did not resolve to a file."),
                'FileOpenFailure',
                [System.Management.Automation.ErrorCategory]::OpenError,
                $Path
            )
            $PSCmdlet.ThrowTerminatingError($errorItem)
        }
        $resolvedPath = $matchingPaths[0]
    }
    else {
        $resolvedPath = $PSCmdlet.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$provider, [ref]$drive)
    }

    if ($provider.Name -ne 'FileSystem') {
        # Otherwise a path such as Env:PATH would be written to a file named PATH in the current directory
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            ([System.Management.Automation.PSInvalidOperationException]"Cannot open file because the current provider ($provider) cannot open a file."),
            'ReadWriteFileNotFileSystemProvider',
            [System.Management.Automation.ErrorCategory]::InvalidArgument,
            $Path
        )
        $PSCmdlet.ThrowTerminatingError($errorItem)
    }

    $resolvedPath
}
