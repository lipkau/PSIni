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
            # A key has no value when PowerShell treats its value as false, as in v4.0.1, so that files such as
            # winpeshl.ini written with -SkipTrailingEqualSign keep their bare keys for $null, '' and @().
            # The exception are falsy value types other than [char]: 0, $false, [switch]$false and enums with the value 0.
            # v4.0.1 dropped those values (#184).
            # PowerShell's truthiness looks into a list with a single entry, so that entry decides whether it's a value type.
            # It's assigned directly, because the output of an if statement would unroll an entry that is itself a list.
            $onlyEntry = $value
            if ($value -is [System.Collections.IList] -and $value.Count -eq 1) { $onlyEntry = $value[0] }
            $hasNoValue = (-not $value) -and -not ($onlyEntry -is [ValueType] -and $onlyEntry -isnot [Char])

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
