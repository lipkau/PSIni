function Invoke-ConditionalParameterValidationPath {
    param(
        $InputObject
    )

    # -FilePath resolves * and ? as wildcards, but Windows doesn't allow them in file names, so -IsValid would reject
    # every wildcard path there. Check the rest of the path.
    if (-not (Test-Path ($InputObject -replace '[*?]', '_') -IsValid)) {
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            ([System.ArgumentException]"Path not found"),
            'ParameterValue.FileNotFound',
            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
            $InputObject
        )
        $errorItem.ErrorDetails = "Invalid path '$InputObject'."
        $PSCmdlet.ThrowTerminatingError($errorItem)
    }
    else {
        return $true
    }
}
