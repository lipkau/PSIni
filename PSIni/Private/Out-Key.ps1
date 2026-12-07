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
            # $null, an empty string and an empty collection mean "key without a value".
            # The empty string is here because v4.0.1 wrote it without "=" when -SkipTrailingEqualSign is used,
            # and winpeshl.ini-style files built with '' depend on that. Other falsy values such as 0 and $false are values.
            elseif ($null -eq $value -or ($value -is [String] -and $value.Length -eq 0) -or ($value -is [System.Collections.ICollection] -and $value.Count -eq 0)) {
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
