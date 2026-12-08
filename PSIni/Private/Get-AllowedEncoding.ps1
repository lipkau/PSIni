function Get-AllowedEncoding {
    # The encoding names ConvertTo-Encoding accepts, for the argument completer and error messages.
    # Use the built-in cmdlet; another module can define its own Out-File
    $command = Get-Command -Name Out-File -Module Microsoft.PowerShell.Utility -CommandType Cmdlet

    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $names = (
            $command.Parameters['Encoding'].Attributes |
                Where-Object { $_ -is [ArgumentCompletions] }
        )[0].CompleteArgument('Out-File', 'Encoding', '*', $null, @{ }).CompletionText
        $names
        # Out-File only knows "ansi" since PowerShell 7.4; ConvertTo-Encoding also accepts it before
        if ($names -notcontains 'ansi') { 'ansi' }
    }
    else {
        (
            $command.Parameters['Encoding'].Attributes |
                Where-Object { $_.TypeId -eq [ValidateSet] }
        )[0].ValidValues
        # Names only PowerShell 7 knows, which ConvertTo-Encoding also accepts in Windows PowerShell 5.1
        'ansi', 'utf8BOM', 'utf8NoBOM', 'bigendianutf32'
    }
}
