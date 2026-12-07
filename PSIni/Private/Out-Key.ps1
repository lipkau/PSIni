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
            # Only the names Import-Ini gives comments (__Comment1, __Comment2, ...) are comments.
            # A key such as "__Commentary" is a normal key.
            if ($key -match $commentRegex) {
                if ($IgnoreComments) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Skipping comment: $key")
                }
                else {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing comment: $key")
                    "$CommentChar$($InputObject[$key])"
                }
            }
            # Only $null (or an empty collection) means "key without a value".
            # Falsy values such as 0, $false and '' are written as values.
            elseif ($null -eq $InputObject[$key] -or ($InputObject[$key] -is [System.Collections.ICollection] -and $InputObject[$key].Count -eq 0)) {
                $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing key: $key without value")
                if ($SkipTrailingEqualSign) { "$key" } else { "${key}${Delimiter}" }
            }
            else {
                foreach ($entry in $InputObject[$key]) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing key: $key")
                    # A $null entry is a repeated key without "=", as Import-Ini reads it.
                    if ($null -eq $entry -and $SkipTrailingEqualSign) { "$key" } else { "${key}${Delimiter}${entry}" }
                }
            }
        }
    }
}
