function Write-IniFile {
    # Writes lines to a file with any [System.Text.Encoding].
    # Export-Ini can't use Out-File for this: in Windows PowerShell 5.1, Out-File only accepts a fixed set of encoding names.
    # -Append, -NoClobber and -Force behave like they do for Out-File.
    # Like Out-File's errors, a failure is a terminating error of this call only, so Export-Ini goes on with the next
    # object from the pipeline, and -ErrorAction and try/catch behave as they did with Out-File.
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [String[]]
        $InputObject,

        # A file system path, already resolved from a PowerShell path
        [String]
        $Path,

        [System.Text.Encoding]
        $Encoding,

        [Switch]
        $Append,

        [Switch]
        $NoClobber,

        [Switch]
        $Force
    )

    $mode = if ($Append) { [System.IO.FileMode]::Append }
    elseif ($NoClobber) { [System.IO.FileMode]::CreateNew }
    else { [System.IO.FileMode]::Create }
    # The sharing Out-File uses
    $share = if ($Force) { [System.IO.FileShare]::ReadWrite } else { [System.IO.FileShare]::Read }

    # Like Out-File -Force: overwrite a read-only file, and make it read-only again afterwards.
    # Not with -NoClobber, which doesn't write to an existing file anyway.
    $readOnlyFile = $null
    if ($Force -and $mode -ne [System.IO.FileMode]::CreateNew) {
        $file = [System.IO.FileInfo]::new($Path)
        if ($file.Exists -and $file.IsReadOnly) {
            $file.IsReadOnly = $false
            $readOnlyFile = $file
        }
    }

    $stream = $null
    $writer = $null
    try {
        try {
            $stream = [System.IO.FileStream]::new($Path, $mode, [System.IO.FileAccess]::Write, $share)
            # StreamWriter writes the BOM of the encoding only at the start of the stream, so -Append doesn't add one in the middle of the file
            $writer = [System.IO.StreamWriter]::new($stream, $Encoding)
            foreach ($line in $InputObject) {
                $writer.WriteLine($line)
            }
        }
        finally {
            # Inside the outer try: Dispose() writes the rest of the buffer, which can fail too
            if ($writer) { $writer.Dispose() }
            elseif ($stream) { $stream.Dispose() }
        }
    }
    catch {
        $exception = $_.Exception
        if ($exception -is [System.Management.Automation.MethodInvocationException] -and $exception.InnerException) {
            $exception = $exception.InnerException
        }
        $errorId, $category = 'FileOpenFailure', [System.Management.Automation.ErrorCategory]::OpenError
        if ($mode -eq [System.IO.FileMode]::CreateNew -and $exception -is [System.IO.IOException] -and [System.IO.File]::Exists($Path)) {
            # The error Out-File -NoClobber gives
            $errorId, $category = 'NoClobber', [System.Management.Automation.ErrorCategory]::ResourceExists
        }
        # Without a TargetObject, like Out-File's error
        $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, $errorId, $category, $null))
    }
    finally {
        if ($readOnlyFile) { $readOnlyFile.IsReadOnly = $true }
    }
}
