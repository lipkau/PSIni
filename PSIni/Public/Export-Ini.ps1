function Export-Ini {
    <#
    .Synopsis
        Write hash content to INI file

    .Description
        Writes the content of a dictionary (such as a hashtable or the result of Import-Ini) to an INI file.

        Every key of the dictionary whose value is another dictionary becomes a section, and that dictionary holds the keys of the section.
        Every key whose value is not a dictionary is written as a key without a section.
        Keys stored under the section "_" (as Import-Ini does for keys outside of any section) are also written without a section header.
        Keys without a section are written before the first section of the InputObject (see -Append for an exception).
        Comments that Import-Ini read from a file are written back as comments, unless -IgnoreComments is used.

    .Inputs
        System.String
        System.Collections.IDictionary

    .Example
        Export-Ini "C:\myinifile.ini" -InputObject $IniVar
        -----------
        Description
        Saves the content of the $IniVar Hashtable to the INI File c:\myinifile.ini

    .Example
        $IniVar | Export-Ini "C:\myinifile.ini" -Force
        -----------
        Description
        Saves the content of the $IniVar Hashtable to the INI File c:\myinifile.ini and overwrites the file if it is already present

    .Example
        Export-Ini -InputObject $IniVar -LiteralPath "C:\[config]\myinifile.ini"
        -----------
        Description
        Saves the content of the $IniVar Hashtable to the INI File C:\[config]\myinifile.ini. LiteralPath does not treat the square brackets as wildcards.

    .Example
        $Category1 = @{"Key1"="Value1";"Key2"="Value2"}
        $Category2 = @{"Key1"="Value1";"Key2"="Value2"}
        $NewINIContent = @{"Category1"=$Category1;"Category2"=$Category2}
        Export-Ini -InputObject $NewINIContent -FilePath "C:\MyNewFile.ini"
        -----------
        Description
        Creating a custom Hashtable and saving it to C:\MyNewFile.ini

    .Example
        $NewINIContent = [ordered]@{ Name = "Value"; Section = @{ Key = "Value" } }
        Export-Ini -InputObject $NewINIContent -FilePath "C:\MyNewFile.ini"
        -----------
        Description
        Writes the key "Name" without a section at the top of the file, followed by the section "[Section]"

    .Example
        $Winpeshl = @{
            LaunchApp = @{
                AppPath = "%SYSTEMDRIVE%\Fabrikam\shell.exe"
            }
            LaunchApps = @{
                "%SYSTEMDRIVE%\Fabrikam\app1.exe" = $null
                '%SYSTEMDRIVE%\Fabrikam\app2.exe, /s "C:\Program Files\App3"' = $null
            }
        }
        Export-Ini -InputObject $Winpeshl -FilePath "winpeshl.ini" -SkipTrailingEqualSign
        -----------
        Description
        Example as per https://docs.microsoft.com/en-us/windows-hardware/manufacture/desktop/winpeshlini-reference-launching-an-app-when-winpe-starts

    .Example
        $IniVar = Import-Ini "C:\myinifile.ini" -Encoding 936
        Export-Ini -InputObject $IniVar -FilePath "C:\myinifile.ini" -Encoding ([System.Text.Encoding]::GetEncoding(936))
        -----------
        Description
        Reads and writes a file in the Chinese GBK code page. -Encoding takes the same values in Import-Ini and Export-Ini.

    .Link
        Import-Ini
    #>

    [CmdletBinding( SupportsShouldProcess )]
    [OutputType( [Void] )]
    param(
        # Specifies the Hashtable to be written to the file.
        # Values that are dictionaries are written as sections, all other values as keys without a section.
        # Enter a variable that contains the objects or type a command or expression that gets the objects.
        [Parameter( Mandatory, ValueFromPipeline )]
        [System.Collections.IDictionary]
        $InputObject,

        # Specifies the path to the output file.
        # Like Out-File, a path with wildcard characters writes to the existing file it matches, and fails if it matches more than one.
        # When it matches no file, the path is used as it's typed.
        [Parameter( Mandatory, Position = 0, ParameterSetName = "Path") ]
        [ValidateScript( { Invoke-ConditionalParameterValidationPath -InputObject $_ } )]
        [Alias( "Path" )]
        [String]
        $FilePath,

        # Specifies the path to the output file.
        # The LiteralPath parameter is used exactly as it's typed.
        # Wildcard characters aren't accepted.
        # If the path includes escape characters, enclose it in single quotation marks.
        # Single quotation marks tell PowerShell not to interpret any characters as escape sequences.
        # For more information, see about_Quoting_Rules.
        [Parameter( Mandatory, ValueFromPipelineByPropertyName, ParameterSetName = "LiteralPath" )]
        [Alias( "PSPath", "LP" )]
        [String]
        $LiteralPath,

        # Adds the output to the end of an existing file, instead of replacing the file contents.
        # Keys without a section are written at the end of the file too, so when the file already
        # contains sections, Import-Ini reads them as part of the last section. A warning is written in that case.
        # Without -Append, the first object from the pipeline replaces the file and the next ones are appended to it.
        # When two objects contain the same section, the file contains that section twice, and Import-Ini keeps only the last one.
        [Switch]
        $Append,

        # Specifies the file encoding.
        # The default is UTF8. In PowerShell 7, UTF8 writes no byte order mark (BOM); in Windows PowerShell 5.1, it writes one.
        # Use utf8BOM or utf8NoBOM to get the same file in both.
        #
        # Accepts the same values as Import-Ini -Encoding:
        #  - an encoding name, such as utf8, utf8NoBOM, unicode, ansi or oem. Press Tab after -Encoding to list them.
        #    The names mean the same as for Out-File in the running PowerShell; utf8BOM, utf8NoBOM, ansi and bigendianutf32 also work in Windows PowerShell 5.1.
        #  - a code page number, such as 936 or 1252.
        #  - a .NET encoding name, such as gbk or windows-1252.
        #  - a System.Text.Encoding object, such as ([System.Text.Encoding]::Unicode).
        # "default" and [System.Text.Encoding]::Default mean the ANSI code page in Windows PowerShell 5.1, but UTF-8 in PowerShell 7.
        # Use ansi for the ANSI code page in both.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [Object]
        $Encoding = "UTF8",

        # Allows the cmdlet to overwrite an existing read-only file.
        # Even using the Force parameter, the cmdlet cannot override security restrictions.
        [Parameter()]
        [Switch]
        $Force,

        # NoClobber prevents an existing file from being overwritten and displays a message
        # that the file already exists.
        # By default, if a file exists in the specified path, it will be overwritten without warning.
        [Parameter()]
        [Alias( "NoOverwrite" )]
        [Switch]
        $NoClobber,

        # Specifies the character used to indicate a comment.
        # Only a single character is accepted, because Import-Ini only recognizes single-character comment markers.
        [Parameter()]
        [Char]
        $CommentChar = ";",

        # Determines the format of how to write the file.
        #
        # The following values are supported:
        #  - pretty: will write the file with an empty line between sections and whitespaces around the `=` sign
        #  - minified: will write the file in as few characters as possible
        [Parameter()]
        [ValidateSet("pretty", "minified")]
        [String]
        $Format = "pretty",

        # Will not write comments to the output file
        [Parameter()]
        [Switch]
        $IgnoreComments,

        # Does not add trailing = sign to keys without value.
        # A key has no value when PowerShell treats its value as false, such as $null, an empty string, an empty array,
        # or an array whose only entry is one of those. Numbers, $false and other value types are written as values,
        # even when they are 0 or false.
        # Import-Ini reads such a key back as $null, also when it was an empty string.
        # In a collection with more than one entry, only the $null entries are written without the = sign.
        # This behavior is needed for specific OS files, such as:
        # https://docs.microsoft.com/en-us/windows-hardware/manufacture/desktop/winpeshlini-reference-launching-an-app-when-winpe-starts
        [Parameter()]
        [Switch]
        $SkipTrailingEqualSign
    )

    begin {
        Write-Verbose "$($MyInvocation.MyCommand.Name):: Function started"

        $delimiter = if ($Format -eq "pretty") { ' = ' } else { '=' }

        $targetPath = if ($LiteralPath) { $LiteralPath } else { $FilePath }

        # Same pattern Import-Ini uses to find a section header
        $sectionRegex = "^\s*\[(.+)\]"

        # Files written by this call, so the next object in the pipeline is appended to them
        $writtenPaths = New-Object -TypeName "System.Collections.Generic.HashSet[String]"

        try {
            $fileEncoding = ConvertTo-Encoding -InputObject $Encoding
        }
        catch {
            $PSCmdlet.ThrowTerminatingError($_)
        }
        if ($PSVersionTable.PSVersion.Major -ge 6 -and $fileEncoding.CodePage -eq 65000) {
            # The warning Out-File gives in PowerShell 7, so -WarningAction Stop still prevents writing a UTF-7 file
            Write-Warning "Encoding 'UTF-7' is obsolete, please use UTF-8."
        }

        $fileParameters = @{
            Encoding = $fileEncoding.WebName
            Path     = $targetPath
            Force    = $Force
        }
        Write-DebugMessage "Using the following parameters when writing to file:"
        Write-DebugMessage ($fileParameters | Out-String)
    }

    process {
        Write-Verbose "$($MyInvocation.MyCommand.Name):: Creating file content in memory"
        # Lists, not arrays: `$array += ...` copies the whole array on every line, which made
        # exporting big files take minutes (#54).
        $fileContent = [System.Collections.Generic.List[String]]::new()
        $keysWithoutSection = [System.Collections.Generic.List[String]]::new()
        $sections = [System.Collections.Generic.List[Object]]::new()

        $outKeyParam = @{
            Delimiter             = $delimiter
            IgnoreComments        = $IgnoreComments
            CommentChar           = $CommentChar
            SkipTrailingEqualSign = $SkipTrailingEqualSign
        }

        # A value that is a dictionary is a section. Any other value is a key
        # without a section, like the `$script:NoSection` section Import-Ini creates.
        # Keys without a section must come before the first section header,
        # otherwise they would be read back as part of that section.
        foreach ($entry in $InputObject.GetEnumerator()) {
            if ($entry.Value -isnot [System.Collections.IDictionary]) {
                $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing key without section: $($entry.Key)")
                $keysWithoutSection.AddRange([String[]]@(Out-Key @outKeyParam -InputObject @{ $entry.Key = $entry.Value }))
            }
            elseif ($entry.Key -eq $script:NoSection) {
                Write-Verbose "$($MyInvocation.MyCommand.Name):: Writing keys without section"
                $keysWithoutSection.AddRange([String[]]@(Out-Key @outKeyParam -InputObject $entry.Value))
            }
            else {
                $sections.Add($entry)
            }
        }

        if ($keysWithoutSection.Count) {
            $fileContent.AddRange($keysWithoutSection)

            # Separate Sections with whiteSpace
            if ($Format -eq "pretty") { $fileContent.Add("") }
        }

        foreach ($section in $sections) {
            $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Writing Section: [$($section.Key)]")

            $fileContent.Add("[$($section.Key)]")
            $fileContent.AddRange([String[]]@(Out-Key @outKeyParam -InputObject $section.Value))

            # Separate Sections with whiteSpace
            if ($Format -eq "pretty") { $fileContent.Add("") }
        }

        $path = if ($LiteralPath) { $LiteralPath } else { $FilePath }
        $provider = $null
        $drive = $null
        $matchingPaths = @()
        if ($FilePath -and [System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters($FilePath)) {
            # Like Out-File -FilePath: write to the one existing file the wildcards match.
            # Unlike Out-File, a path that matches no file, such as "[config].ini", is used as it's typed instead of failing.
            try {
                $matchingPaths = @($PSCmdlet.SessionState.Path.GetResolvedProviderPathFromPSPath($FilePath, [ref]$provider))
            }
            catch [System.Management.Automation.ItemNotFoundException] {
                # The folder doesn't exist; writing to the path as typed reports that
                $matchingPaths = @()
            }
        }
        if ($matchingPaths.Count -eq 1) {
            $resolvedPath = $matchingPaths[0]
        }
        else {
            $resolvedPath = $PSCmdlet.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path, [ref]$provider, [ref]$drive)
        }

        if ($provider.Name -ne 'FileSystem') {
            # Like Out-File. Otherwise a path such as Env:PATH would be written to a file named PATH in the current directory.
            $errorItem = [System.Management.Automation.ErrorRecord]::new(
                ([System.NotSupportedException]"Export-Ini only writes to the FileSystem provider, not to the $($provider.Name) provider of '$path'."),
                'ReadWriteFileNotFileSystemProvider',
                [System.Management.Automation.ErrorCategory]::InvalidArgument,
                $path
            )
            $PSCmdlet.ThrowTerminatingError($errorItem)
        }
        if ($matchingPaths.Count -gt 1) {
            $errorItem = [System.Management.Automation.ErrorRecord]::new(
                ([System.ArgumentException]"The path '$FilePath' matches more than one file: $($matchingPaths -join ', ')."),
                'ReadWriteMultipleFilesNotSupported',
                [System.Management.Automation.ErrorCategory]::InvalidArgument,
                $FilePath
            )
            $PSCmdlet.ThrowTerminatingError($errorItem)
        }

        # When several dictionaries are piped in, append every one after the first,
        # instead of replacing the file each time.
        $appendToFile = $Append -or $writtenPaths.Contains($resolvedPath)

        if ($PSCmdlet.ShouldProcess((Split-Path $path -Leaf), "Write")) {
            # Keys without a section can't be placed before the sections that are already in the file.
            if ($appendToFile -and $keysWithoutSection.Count -and (Test-Path -LiteralPath $resolvedPath -PathType Leaf)) {
                $existingSection = $false
                $stream = $null
                $reader = $null
                try {
                    # Stop at the first section header, and close the file before it's written to.
                    # ReadWrite sharing, so a file another program holds open can still be appended to, as with Out-File.
                    $stream = [System.IO.FileStream]::new($resolvedPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                    $reader = [System.IO.StreamReader]::new($stream, $fileEncoding)
                    while ($null -ne ($line = $reader.ReadLine())) {
                        if ($line -match $sectionRegex) {
                            $existingSection = $true
                            break
                        }
                    }
                }
                catch {
                    # Only the warning depends on this. If the file can't be written either, writing it reports why.
                    Write-DebugMessage "Could not read '$resolvedPath' to look for sections: $_"
                }
                finally {
                    if ($reader) { $reader.Dispose() }
                    elseif ($stream) { $stream.Dispose() }
                }
                if ($existingSection) {
                    Write-Warning "Appending keys without a section to '$path', which already contains sections. Import-Ini will read these keys as part of the last section."
                }
            }

            Write-Verbose "$($MyInvocation.MyCommand.Name):: Writing to file: $path"
            $writeParameters = @{
                InputObject = $fileContent
                Path        = $resolvedPath
                Encoding    = $fileEncoding
                NoClobber   = $NoClobber
                Append      = $appendToFile
                Force       = $Force
            }
            try {
                Write-IniFile @writeParameters
            }
            catch {
                # Reported as an error of Export-Ini, not of the private function
                $PSCmdlet.ThrowTerminatingError($_)
            }
            $null = $writtenPaths.Add($resolvedPath)
        }
    }

    end {
        Write-Verbose "$($MyInvocation.MyCommand.Name):: Function ended"
    }
}

Set-Alias epini Export-Ini

# Completes -Encoding of both commands, which accept the same values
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
