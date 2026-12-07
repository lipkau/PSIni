function Invoke-ConditionalParameterValidationEncoding {
    param( [Object] $InputObject )

    try {
        $null = ConvertTo-Encoding -InputObject $InputObject
    }
    catch {
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            $_.Exception,
            'InvalidEncoding',
            [System.Management.Automation.ErrorCategory]::InvalidArgument,
            $InputObject
        )
        $errorItem.ErrorDetails = "Cannot validate argument on parameter 'Encoding'. $($_.Exception.Message)"
        $PSCmdlet.ThrowTerminatingError($errorItem)
    }

    return $true
}
