<!-- markdownlint-disable MD024 -->
# Changelog

## [NEXT VERSION] - YYYY-MM-DD

## v4.1.0 - 2026-12-08

There is no v4.0.2. The fixes planned for it were never published on their own and are part of this release.

### Added

* Added `config`, `configuration` and `settings` tags and a release notes link to the module manifest @lipkau #187
* Documented the structure of the dictionary `Import-Ini` returns in its help: keys outside a section, comments, repeated keys and keys without `=` @lipkau #202
* Added tab completion of encoding names to `Import-Ini -Encoding` @lipkau #204

### Fixed

* Fixed `Export-Ini` ignoring `-Force`, so read-only files can be overwritten again @lipkau #180
* Fixed `Import-Ini` not finding hidden files, including dotfiles on Linux and macOS @lipkau #182
* Fixed the `-Encoding` argument completer of `Export-Ini`, and another module's `Out-File` no longer changes how `Export-Ini` writes files @lipkau #183 #204
* Fixed `Export-Ini` writing `0` and `$false` as empty values @lipkau #184
* Fixed `Import-Ini` losing duplicate keys when the first value is empty @lipkau #185
* Fixed the help examples and removed links to commands that no longer exist @lipkau #186
* Fixed `Export-Ini` failing on a flat hashtable such as `@{ key = 'value' }`. Values that aren't dictionaries are written as keys without a section, before the first section @lipkau #192
* Fixed `Import-Ini` and `Export-Ini` being slow on large files. In the benchmark in #199 (PowerShell 7), importing and exporting a 50,000-line file went from 11 and 20 seconds to about 1.6 seconds each @lipkau #199
* Fixed `Import-Ini` reading indented comments such as `  ; note` as keys. This worked in v3 and broke in v4.0.0 @lipkau #200
* Fixed `Import-Ini -CommentChar` failing or matching the wrong lines when it contains `]`, `^`, `\` or `-` @lipkau #200
* Fixed a broken link in the examples' README @lipkau #202
* Fixed `Export-Ini -SkipTrailingEqualSign` writing a repeated key without `=` as `key=`, so `Import-Ini` read it back as an empty string instead of `$null` @lipkau #203
* Fixed `Export-Ini -Encoding` rejecting `[System.Text.Encoding]` objects such as `([System.Text.Encoding]::Unicode)`, and `Import-Ini -Encoding` rejecting names such as `ansi` or `unicode`. Both now accept the same values: an encoding name, a code page number such as `936`, a .NET encoding name such as `gbk`, or a `[System.Text.Encoding]` object @lipkau #204
* Fixed `Export-Ini` not being able to write code page encodings such as GBK, or UTF-8 without a BOM, in Windows PowerShell 5.1 @lipkau #204
* Fixed `Export-Ini -FilePath` rejecting paths with the wildcards `*` or `?` on Windows. Like on Linux and macOS, they now write to the one existing file they match @lipkau #209

### Changed

* `Import-Ini` keeps every occurrence of a repeated key, including ones without `=`, instead of overwriting earlier values. Check code that reads keys which can appear more than once: their value is now an `ArrayList` @lipkau #185
* Piping several dictionaries into one `Export-Ini` call writes all of them. Before, unless you used `-Append`, each one replaced the file and only the last was kept. Now the first replaces the file and the others are appended @lipkau #192
* `Export-Ini` warns when `-Append` adds keys without a section to a file that already has sections, because `Import-Ini` reads them as part of the last section @lipkau #192
* `Export-Ini` only writes keys named like the comments `Import-Ini` creates (`__Comment1`, `__Comment2`, …) as comments. Other keys that start with `__Comment`, such as `__Commentary` or `__Comment` without a number, are written as normal keys and `-IgnoreComments` no longer drops them @lipkau #192 #203
* `Export-Ini -CommentChar` is now a `[Char]` instead of a `[String]`. A value longer than one character already failed when writing @lipkau #200
* The `-Encoding` parameter of `Import-Ini` and `Export-Ini` is now of type `[Object]`. Encoding names keep the meaning they have for `Out-File` in the running PowerShell, so `utf8` still writes a BOM in Windows PowerShell 5.1 and none in PowerShell 7. Use `utf8BOM` or `utf8NoBOM`, which now also work in 5.1, to get the same file in both @lipkau #204
* `Export-Ini` writes files itself instead of calling `Out-File`. The bytes it writes, `-Append`, `-NoClobber`, `-Force`, `-WhatIf` and wildcards in `-FilePath` behave as before, and a failed write still only stops writing that dictionary. Errors keep the error ID, category and exception type `Out-File` gave them (such as `NoClobber` or `FileOpenFailure`), but their `FullyQualifiedErrorId` no longer ends in `,Microsoft.PowerShell.Commands.OutFileCommand`, and `-ErrorVariable` and `$Error` can hold more than one record per failed write. Check scripts that compare the full `FullyQualifiedErrorId` or count the errors @lipkau #204
* `Import-Ini` reads lines with whitespace before the comment character as comments. If your files have indented lines that start with the comment character, check code that read them as keys @lipkau #200

## v4.0.1 - 2025-05-27

### Fixed

* Fixed the enumeration of keys @lipkau #125

## v4.0.0 - 2025-05-17

`v4` is a breaking change:

* the commands of the module were refactored and renamed.
* the behaviour of parsing quotation marks was changes, as per [ADR #95](https://github.com/lipkau/PSIni/discussions/95).

Details on how to upgrade are documented in the [Migrating to PSIni v4](docs/Migrating-to-v4.md)

### Added

* Add `-IgnoreEmptySection` parameter to `Import-Ini` @kevinholtkamp #69
* Added `-CommentChar` to `Export-Ini` @lipkau #103
* Added `-LiteralPath` to `Import-Ini` @lipkau #105
* Added `-Encoding` to `Import-Ini` @lipkau #111
* Added `-InputString` to `Import-Ini` @lipkau #111
  * In order to implement this, a slight performance buff was implemented:\
    files are now read with `[System.IO.File]::ReadAllLines()` instead for `switch -file`\
    Read more: <https://devdojo.com/hcritter/powershell-performance-test-file-reading>

### Fixed

* No longer reading empty lines as keys  @HighPriest #79
* Improve performance by operating in-memory @HighPriest #80
* Fix tests for ending empty line behaviour in pretty print @HighPriest #90
* Writing of empty sections @lipkau #104
* Fixed positional parameters @lipkau #108
* Fixed `Comment` to be a valid key @lipkau #109

### Changed

* **BREAKING**: `Get-IniContent` is replaced with `Import-Ini` @lipkau
* **BREAKING**: `Out-IniFile` is replaced with `Export-Ini` @lipkau
* **BREAKING**: Changed behaviour of how quotation marks are parsed @lipkau #100
* **BREAKING**: Changed `Export-Ini` parameters to match the behaviour of other `Export-*` functions @lipkau #118

### Removed

* **BREAKING**: Removed support for Powershell v2, v3 and v4 @lipkau

## v3 - 2019-03-23

_This is a collection of changes in `v3.*`._

PR#42 caused a breaking change, as the change to the quotations marks could result in a different behaviour than current users are accustomed to.

### Added

* Allow whitespaces in the beginning of comments @ildar-shaimordanov #42
* Allow whitespaces around sections and key/value/pairs @ildar-shaimordanov #42
* Allow quotation for values @ildar-shaimordanov #42
* Move the important regexp settings out of the `Process` block @ildar-shaimordanov #42

### Fixed

### Changed

* Removed behaviour to create a nested `arraylist` on the first item when keynames are the same. Which caused the first items to be doubled up into two lists. @tcartwright #73

### Removed

## v2 - 2018-01-22

_This is a collection of changes in `v2.*`._

Issue#37 identified a breaking change from `v1.*`.

### Added

* Added parameter `-Pretty` for writing Ini files @lipkau #39
* Read Multiple Values for Common Key into Array @heilkn #43

### Fixed

* Fixed parameter property declaration for Powershell v2 compatibility @lipkau #41
* Fixed backwards compatibility: Values should only be of type `[array]` when necessary; `[string]` otherwise @lipkau
* Fix random `Add-Content : Stream was not readable` error @michaelPf85 #44

### Changed

### Removed

* Removed Strict Mode @lipkau #45

## v1 - 2010-03-12

_This is a collection of changes in `v1.*`._

It was first published on the [Microsoft Script Gallery](http://gallery.technet.microsoft.com/scriptcenter/):\
<http://gallery.technet.microsoft.com/scriptcenter/ea40c1ef-c856-434b-b8fb-ebd7a76e8d91>

It was published on the [Hey Scripting Guy Blog](https://devblogs.microsoft.com/scripting/) on 2011-08-20:\
[Use PowerShell to Work with Any INI File](https://devblogs.microsoft.com/scripting/use-powershell-to-work-with-any-ini-file/)

### Added

* Added unit tests. @craibuc #3
* Use `OrderedDictionary`, support `#` comments, utf8 by default and better round tripping. @colinbate #7
* Accepts whitespaces in `[section]` line of INI file @lipkau #22
* Add Comment, Uncomment, Remove and Update functions @seanjseymour #24
* Support empty sections @popojargo #27

### Fixed

* Bugfix/Added example to help @IngmarVerheij
* Improved handling for missing output file @SLDR
* Fixed typos @SLDR & @DaveStiff
* Fixed parameters in nested function @lipkau
* Bug `Out-IniFile`: `$delimiter` misspelt as `$equal` @jpaugh #32
* Fix accessing dictionary keys @SeverinLeonhardt #36

### Changed

* Improvment to switch @Tallandtree
* Migrate to semantic versioning @lipkau #4
* Changed .outputs section to be `OrderedDictionary` @craibuc #15

### Removed

* Removed need for delimiters by making Sections a string array and NameValuePairs a hashtable
* Removed extra `\r\n` at end of file @craibuc
* Remove check for `.ini` extension @lipkau #6
* Remove the need for delimiters from certain parameters @seanjseymour #31
