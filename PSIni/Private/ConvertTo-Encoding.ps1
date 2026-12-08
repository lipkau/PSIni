function ConvertTo-Encoding {
    # Turns the value of an -Encoding parameter into a [System.Text.Encoding].
    # Accepts an encoding object, a code page number, a name from Get-AllowedEncoding,
    # or any name [System.Text.Encoding]::GetEncoding() knows, such as "gbk" or "windows-1252".
    # Throws an ErrorRecord, so the calling command can report it as its own error with $PSCmdlet.ThrowTerminatingError($_).
    [CmdletBinding()]
    [OutputType( [System.Text.Encoding] )]
    param(
        [Parameter( Mandatory )]
        [AllowNull()]
        [Object]
        $InputObject
    )

    if ($InputObject -is [System.Text.Encoding]) {
        return $InputObject
    }

    $name = "$InputObject".Trim()
    try {
        if ($name -match '^\d+$') {
            return [System.Text.Encoding]::GetEncoding([Int32]$name)
        }

        if ($PSVersionTable.PSVersion.Major -ge 6) {
            if ($name -eq 'ansi' -and $PSVersionTable.PSVersion -lt [Version]'7.4') {
                # Out-File only knows "ansi" since PowerShell 7.4, where it means the ANSI code page of the current culture
                return [System.Text.Encoding]::GetEncoding([System.Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage)
            }

            # Let the built-in Out-File convert the name, so a name means the same as in the rest of PowerShell 7,
            # e.g. "utf8" has no BOM and "ansi" uses the ANSI code page of the current culture.
            $outFile = Get-Command -Name Out-File -Module Microsoft.PowerShell.Utility -CommandType Cmdlet
            $transformation = $outFile.Parameters['Encoding'].Attributes |
                Where-Object { $_ -is [System.Management.Automation.ArgumentTransformationAttribute] } |
                Select-Object -First 1
            return $transformation.Transform($ExecutionContext, $name)
        }

        # Windows PowerShell 5.1: the names its Out-File accepts, with the same meaning,
        # plus the names that only PowerShell 7 knows, so a script can use them in both.
        switch ($name) {
            { $_ -in 'unknown', 'string', 'unicode' } { return [System.Text.Encoding]::Unicode }
            'bigendianunicode' { return [System.Text.Encoding]::BigEndianUnicode }
            'utf7' { return [System.Text.Encoding]::UTF7 }
            { $_ -in 'utf8', 'utf8BOM' } { return [System.Text.UTF8Encoding]::new($true) }
            'utf8NoBOM' { return [System.Text.UTF8Encoding]::new($false) }
            'utf32' { return [System.Text.Encoding]::UTF32 }
            'bigendianutf32' { return [System.Text.UTF32Encoding]::new($true, $true) }
            'ascii' { return [System.Text.Encoding]::ASCII }
            { $_ -in 'default', 'ansi' } { return [System.Text.Encoding]::Default }
            'oem' {
                # Like Out-File in 5.1: the OEM code page of the system, which can differ from the one of the current culture
                $oemCodePage = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage' -Name OEMCP).OEMCP
                return [System.Text.Encoding]::GetEncoding([Int32]$oemCodePage)
            }
        }
        return [System.Text.Encoding]::GetEncoding($name)
    }
    catch {
        $message = "'$name' is not a supported encoding. Use one of $((Get-AllowedEncoding) -join ', '), a code page number, an encoding name such as 'windows-1252', or a [System.Text.Encoding] object."
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            [System.ArgumentException]::new($message, $_.Exception),
            'InvalidEncoding',
            # The category the -Encoding validation of Export-Ini used before
            [System.Management.Automation.ErrorCategory]::InvalidType,
            $InputObject
        )
        $errorItem.ErrorDetails = "Cannot process argument of parameter 'Encoding'. $message"
        throw $errorItem
    }
}
