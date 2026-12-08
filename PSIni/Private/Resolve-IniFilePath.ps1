function Resolve-IniFilePath {
    # Resolves the path Export-Ini writes to, like Out-File does:
    # a path with wildcards must match exactly one existing file, and the path must belong to the FileSystem provider.
    # Like Out-File's errors, a failure is a terminating error of this call only, so Export-Ini goes on with the next
    # object from the pipeline, and -ErrorAction and try/catch behave as they did with Out-File.
    [CmdletBinding( DefaultParameterSetName = "Path" )]
    [OutputType( [String] )]
    param(
        # Wildcards are resolved
        [Parameter( Mandatory, ParameterSetName = "Path" )]
        [String]
        $Path,

        # Used exactly as it's typed
        [Parameter( Mandatory, ParameterSetName = "LiteralPath" )]
        [String]
        $LiteralPath
    )

    $isLiteral = $PSCmdlet.ParameterSetName -eq "LiteralPath"
    if ($isLiteral) { $Path = $LiteralPath }

    # The error records copy Out-File's, including their TargetObject.
    $provider = $null
    $drive = $null
    $resolvedPath = $PSCmdlet.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$provider, [ref]$drive)

    if ($provider.Name -ne 'FileSystem') {
        # Otherwise a path such as Env:PATH would be written to a file named PATH in the current directory
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            ([System.Management.Automation.PSInvalidOperationException]"Cannot open file because the current provider ($provider) cannot open a file."),
            'ReadWriteFileNotFileSystemProvider',
            [System.Management.Automation.ErrorCategory]::InvalidArgument,
            $null
        )
        $PSCmdlet.ThrowTerminatingError($errorItem)
    }

    if (-not $isLiteral -and [System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters($Path)) {
        $matchingPaths = $null
        try {
            $matchingProvider = $null
            $matchingPaths = @($PSCmdlet.SessionState.Path.GetResolvedProviderPathFromPSPath($Path, [ref]$matchingProvider))
        }
        catch [System.Management.Automation.ItemNotFoundException] {
            # The folder doesn't exist. Out-File in PowerShell 7 then fails to open the path as typed, with a
            # DirectoryNotFoundException. Opening it here would throw an ArgumentException in Windows PowerShell 5.1
            # instead, because .NET Framework rejects * and ? in a path before it looks for the folder.
            $errorItem = [System.Management.Automation.ErrorRecord]::new(
                ([System.IO.DirectoryNotFoundException]"Could not find a part of the path '$resolvedPath'."),
                'FileOpenFailure',
                [System.Management.Automation.ErrorCategory]::OpenError,
                $null
            )
            $PSCmdlet.ThrowTerminatingError($errorItem)
        }
        if ($null -ne $matchingPaths) {
            if ($matchingPaths.Count -gt 1) {
                $errorItem = [System.Management.Automation.ErrorRecord]::new(
                    ([System.Management.Automation.PSInvalidOperationException]"Cannot perform operation because the path resolved to more than one file. This command cannot operate on multiple files."),
                    'ReadWriteMultipleFilesNotSupported',
                    [System.Management.Automation.ErrorCategory]::InvalidArgument,
                    $null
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
    }

    $resolvedPath
}
