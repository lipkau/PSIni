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
        $commentRegex = "^$([regex]::Escape($script:CommentPrefix))\d*$"
    }

    process {
        if (-not ($InputObject.GetEnumerator().Name)) {
            Write-Verbose "$($MyInvocation.MyCommand.Name):: No data found in '$InputObject'."
            return
        }

        # No Write-Verbose per key: each call costs about as much as writing the key itself,
        # even when verbose output is off, so big files took several times longer (#54).
        foreach ($key in $InputObject.GetEnumerator().Name) {
            # Only the names Import-Ini gives comments (__Comment1, __Comment2, ...) are comments.
            # A key such as "__Commentary" is a normal key.
            if ($key -match $commentRegex) {
                if (-not $IgnoreComments) {
                    "$CommentChar$($InputObject[$key])"
                }
            }
            # Only $null (or an empty collection) means "key without a value".
            # Falsy values such as 0, $false and '' are written as values.
            elseif ($null -eq $InputObject[$key] -or ($InputObject[$key] -is [System.Collections.ICollection] -and $InputObject[$key].Count -eq 0)) {
                if ($SkipTrailingEqualSign) { "$key" } else { "${key}${Delimiter}" }
            }
            else {
                foreach ($entry in $InputObject[$key]) {
                    "${key}${Delimiter}${entry}"
                }
            }
        }
    }
}
