function Out-Key {
    param(
        [Parameter( Mandatory )]
        [Char]
        $CommentChar,

        [Parameter( Mandatory )]
        [String]
        $Delimiter,

        [Parameter( ValueFromPipeline )]
        [System.Collections.IDictionary]
        $InputObject,

        [Parameter()]
        [Switch]
        $IgnoreComments,

        [Parameter()]
        [Switch]
        $SkipTrailingEqualSign
    )

    begin {
        $commentRegex = "^$([regex]::Escape($script:CommentPrefix))\d+$"
    }

    process {
        if (-not ($InputObject.GetEnumerator().Name)) {
            Write-Verbose "$($MyInvocation.MyCommand.Name):: No data found in '$InputObject'."
            return
        }

        # $PSCmdlet.WriteVerbose() instead of Write-Verbose: calling a cmdlet for every key
        # made big files several times slower, even with verbose output turned off (#54).
        foreach ($key in $InputObject.GetEnumerator().Name) {
            $value = $InputObject[$key]
            # A key has no value when its value, or the only entry of a collection, is $null, an empty string
            # or an empty collection. This matches how v4.0.1 decided it (PowerShell truthiness, which looks into a
            # single-entry collection one level deep), except that 0 and $false are values now: v4.0.1 dropped them.
            # winpeshl.ini-style files written with -SkipTrailingEqualSign depend on '' being written without "=".
            # Assigned directly, not as the output of an if statement, which would unroll an entry that is itself an array.
            $onlyEntry = $value
            if ($value -is [System.Collections.ICollection] -and $value.Count -eq 1) { $onlyEntry = @($value)[0] }
            $hasNoValue = ($null -eq $onlyEntry) -or
            ($onlyEntry -is [String] -and $onlyEntry.Length -eq 0) -or
            ($onlyEntry -is [System.Collections.ICollection] -and $onlyEntry.Count -eq 0)

            # Only the names Import-Ini gives comments (__Comment1, __Comment2, ...) are comments.
            # A key such as "__Commentary" is a normal key.
            if ($key -match $commentRegex) {
                if ($IgnoreComments) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Skipping comment: $key")
                }
                else {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing comment: $key")
                    "$CommentChar$value"
                }
            }
            elseif ($hasNoValue) {
                $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing key: $key without value")
                if ($SkipTrailingEqualSign) { "$key" } else { "${key}${Delimiter}" }
            }
            else {
                foreach ($entry in $value) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing key: $key")
                    # A $null entry is a repeated key without "=", as Import-Ini reads it.
                    if ($null -eq $entry -and $SkipTrailingEqualSign) { "$key" } else { "${key}${Delimiter}${entry}" }
                }
            }
        }
    }
}
