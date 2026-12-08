function Import-Ini {
    <#
    .Synopsis
        Gets the content of an INI file

    .Description
        Gets the content of an INI file and returns it as a dictionary.

        The result is an OrderedDictionary with one entry per section. Each section is an OrderedDictionary of its keys.
        Section and key names are case-insensitive, and the order of the file is kept.
        If a section header appears more than once, the section stays at the position of its first header,
        but only the keys after its last header are kept.

        - Keys before the first section are stored in the section "_".
        - Comments are stored as the keys "__Comment1", "__Comment2", and so on, numbered per section, unless -IgnoreComments is used.
        - A key that appears more than once within a section holds an ArrayList with one value per occurrence, in file order.
        - A line without "=" is a key with the value $null. A line such as "key=" is a key with an empty string.
        - Whitespace around key names and values is removed. Quotation marks around values are kept.

        Export-Ini writes this structure back to a file.

    .Inputs
        System.String

    .Outputs
        System.Collections.Specialized.OrderedDictionary

    .Example
        $FileContent = Import-Ini "C:\myinifile.ini"
        -----------
        Description
        Saves the content of the c:\myinifile.ini in a hashtable called $FileContent

    .Example
        $FileContent = Get-ChildItem "C:\*.ini" | Import-Ini
        -----------
        Description
        Gets the content of the ini files passed through the pipe. $FileContent holds one dictionary per file

    .Example
        $FileContent = Import-Ini "C:\settings.ini"
        $FileContent["Section"]["Key"]
        -----------
        Description
        Returns the key "Key" of the section "Section" from the C:\settings.ini file

    .Example
        $FileContent = Import-Ini "C:\settings.ini" -Encoding ansi
        -----------
        Description
        Reads a file saved in the ANSI code page of the system, such as GBK on a Chinese Windows.
        -Encoding 936, -Encoding gbk and -Encoding ([System.Text.Encoding]::GetEncoding(936)) read a GBK file on any system.

    .Link
        Export-Ini
    #>

    [CmdletBinding()]
    [OutputType( [System.Collections.Specialized.OrderedDictionary] )]
    param(
        # Specifies the path to an item.
        # This cmdlet gets the item at the specified location.
        # Wildcard characters are permitted.
        # This parameter is required, but the parameter name Path is optional.
        #
        # Use a dot (`.`) to specify the current location. Use the wildcard character (`*`) to specify all the items in the current location.
        # Wildcards don't match hidden files (on Linux and macOS, files whose name starts with a dot).
        # To read a hidden file, specify its full name.
        [Parameter( Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName, ParameterSetName = "Path", Position = 0 )]
        [ValidateNotNullOrEmpty()]
        [Alias("PSPath", "FullName")]
        [String[]]
        $Path,

        # Specifies a path to one or more locations.
        # The value of LiteralPath is used exactly as it's typed.
        # No characters are interpreted as wildcards.
        # If the path includes escape characters, enclose it in single quotation marks.
        # Single quotation marks tell PowerShell not to interpret any characters as escape sequences.
        #
        # For more information, see about_Quoting_Rules
        [Parameter( Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName, ParameterSetName = "LiteralPath" )]
        [ValidateNotNullOrEmpty()]
        [String[]]
        $LiteralPath,

        # The string representation of the INI file.
        [Parameter( Mandatory, ParameterSetName = "String" )]
        [ValidateNotNullOrEmpty()]
        [String]
        $InputString,

        # Specifies the file encoding.
        # The default is UTF8.
        # A byte order mark (BOM) at the start of the file takes precedence, so UTF-16 and UTF-32 files with a BOM are read correctly with any value.
        #
        # Accepts the same values as Export-Ini -Encoding:
        #  - an encoding name, such as utf8, unicode, ansi or oem. Press Tab after -Encoding to list them.
        #  - a code page number, such as 936 or 1252.
        #  - a .NET encoding name, such as gbk or windows-1252.
        #  - a System.Text.Encoding object, such as ([System.Text.Encoding]::Unicode).
        # "default" and [System.Text.Encoding]::Default mean the ANSI code page in Windows PowerShell 5.1, but UTF-8 in PowerShell 7.
        # Use ansi for the ANSI code page in both.
        [Parameter( ParameterSetName = "Path" )]
        [Parameter( ParameterSetName = "LiteralPath" )]
        [ValidateNotNullOrEmpty()]
        [Object]
        $Encoding = [System.Text.Encoding]::UTF8,

        # Specify what characters should be describe a comment.
        # Lines starting with the characters provided will be rendered as comments.
        # Whitespace before the comment character is allowed.
        # Default: ";"
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [Char[]]
        $CommentChar = @(";"),

        # Remove lines determined to be comments from the resulting dictionary.
        [Switch]
        $IgnoreComments,

        # Remove sections without any key
        [Switch]
        $IgnoreEmptySections
    )

    begin {
        Write-Verbose "$($MyInvocation.MyCommand.Name):: Function started"

        # ConvertTo-Encoding throws an ErrorRecord. Rethrowing it with ThrowTerminatingError makes it an error of this command:
        # its ID ends in ",Import-Ini", it points at the caller's line instead of the module, and -ErrorAction SilentlyContinue
        # can't swallow it, which would let the command go on without an encoding.
        try {
            $fileEncoding = ConvertTo-Encoding -InputObject $Encoding
        }
        catch {
            $PSCmdlet.ThrowTerminatingError($_)
        }

        # Written as \uXXXX so that characters such as ']', '^', '\' and '-' are literal inside a character class.
        # [regex]::Escape() doesn't escape ']' or '-'.
        $commentCharClass = -join ($CommentChar | ForEach-Object { '\u{0:X4}' -f [int]$_ })
        $commentRegex = "^\s*[$commentCharClass](.*)$"
        $sectionRegex = "^\s*\[(.+)\]"
        $keyRegex = "^([^$commentCharClass]+?)=(.*)$"

        Write-DebugMessage ("commentRegex is $commentRegex")
        Write-DebugMessage ("sectionRegex is $sectionRegex")
        Write-DebugMessage ("keyRegex is $keyRegex")
    }

    process {
        if ($Path) { $Sources = (Resolve-Path $Path) }
        elseif ($LiteralPath) { $Sources = $LiteralPath }
        elseif ($InputString) { $Sources = $InputString }

        foreach ($source in $Sources) {
            if ($LiteralPath -or $Path) {
                Write-Verbose "$($MyInvocation.MyCommand.Name):: Processing file: $source"

                $source = (Get-Item -LiteralPath $source -Force).FullName
                try { $fileContent = [System.IO.File]::ReadAllLines($source, $fileEncoding) }
                catch {
                    Write-Error "Could not find file '$source'"
                    continue
                }
            }
            else {
                Write-Verbose "$($MyInvocation.MyCommand.Name):: Processing a string"
                $fileContent = $source.split("`n")
            }

            $comparer = [System.StringComparer]::OrdinalIgnoreCase
            $ini = [System.Collections.Specialized.OrderedDictionary]::new($comparer)
            $sectionValues = $null
            $commentCount = 0

            # In this loop, $PSCmdlet.WriteVerbose() and .WriteDebug() instead of Write-Verbose and Write-Debug:
            # calling a cmdlet for every line made big files several times slower, even with the output turned off (#54).
            :parseLines foreach ($line in $fileContent) {
                switch -Regex ($line) {
                    $sectionRegex {
                        $section = $matches[1]
                        $PSCmdlet.WriteDebug("$($MyInvocation.MyCommand.Name):: Adding section : $section")
                        $sectionValues = [System.Collections.Specialized.OrderedDictionary]::new($comparer)
                        $ini[$section] = $sectionValues
                        $commentCount = 0
                        continue parseLines
                    }
                    $commentRegex {
                        if ($IgnoreComments) {
                            continue parseLines
                        }
                        $value = $matches[1].Trim()
                        $commentCount++
                        $name = "$script:CommentPrefix$commentCount"
                        $isComment = $true
                        break
                    }
                    $keyRegex {
                        $name = $matches[1].Trim()
                        $value = $matches[2].Trim()
                        $isComment = $false
                        break
                    }
                    default {
                        # As seen in https://github.com/lipkau/PSIni/issues/65, some software write keys without the `=` sign.
                        $name = $line.Trim()
                        $value = $null
                        $isComment = $false
                    }
                }

                if ($null -eq $sectionValues) {
                    $sectionValues = [System.Collections.Specialized.OrderedDictionary]::new($comparer)
                    $ini[$script:NoSection] = $sectionValues
                }
                if ($isComment) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Adding $name with value: $value")
                    $sectionValues[$name] = $value
                    continue
                }
                if ([string]::IsNullOrWhiteSpace($name)) {
                    continue
                }

                if ($null -eq $value) {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Adding key $name without a value")
                }
                else {
                    $PSCmdlet.WriteVerbose("$($MyInvocation.MyCommand.Name):: Adding key $name with value: $value")
                }

                # A key that appears more than once becomes an ArrayList with one entry per occurrence, in file order.
                # This also applies to empty values and to keys without an `=` sign, which add a $null entry.
                # Inline rather than a helper function: a function call per key made big files slow (#54).
                if ($sectionValues.Contains($name)) {
                    $values = $sectionValues[$name]
                    if ($values -isnot [System.Collections.ArrayList]) {
                        $values = [System.Collections.ArrayList]::new()
                        $null = $values.Add($sectionValues[$name])
                        $sectionValues[$name] = $values
                    }
                    $null = $values.Add($value)
                }
                else {
                    $sectionValues[$name] = $value
                }
            }

            if ($IgnoreEmptySections) {
                $ToRemove = [System.Collections.ArrayList]@()
                foreach ($Section in $ini.GetEnumerator().Name) {
                    if (($ini[$Section]).Count -eq 0) {
                        $null = $ToRemove.Add($Section)
                    }
                }
                foreach ($Section in $ToRemove) {
                    Write-Verbose "$($MyInvocation.MyCommand.Name):: Removing empty section $Section"
                    $null = $ini.Remove($Section)
                }
            }

            $ini
        }
    }

    end {
        Write-Verbose "$($MyInvocation.MyCommand.Name):: Function ended"
    }
}

Set-Alias ipini Import-Ini
