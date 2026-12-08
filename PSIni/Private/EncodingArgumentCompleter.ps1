# Completes -Encoding of Import-Ini and Export-Ini, which accept the same values
Register-ArgumentCompleter -CommandName Export-Ini, Import-Ini -ParameterName Encoding -ScriptBlock {
    # PowerShell passes five positional arguments; only the third, the word being completed, is needed.
    # A param() block naming all five fails PSReviewUnusedParameter, which can't be suppressed in a script block.
    $wordToComplete = $args[2]

    Get-AllowedEncoding |
        Where-Object { $_ -like "$wordToComplete*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new(
                $_,
                $_,
                [System.Management.Automation.CompletionResultType]::ParameterValue,
                $_
            )
        }
}
