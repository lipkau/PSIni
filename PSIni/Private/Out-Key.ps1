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
            # $null, an empty string, an empty collection and a collection whose only entry is $null or an empty string
            # mean "key without a value". The empty-string cases are here because v4.0.1 wrote them without "="
            # when -SkipTrailingEqualSign is used (it tested truthiness, which unwraps a single-entry collection),
            # and winpeshl.ini-style files built with '' depend on that. Other falsy values such as 0 and $false are values.
            $isCollection = $value -is [System.Collections.ICollection]
            $onlyEntry = if ($isCollection -and $value.Count -eq 1) { @($value)[0] } else { $value }
            $hasNoValue = ($null -eq $onlyEntry) -or ($onlyEntry -is [String] -and $onlyEntry.Length -eq 0) -or ($isCollection -and $value.Count -eq 0)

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
