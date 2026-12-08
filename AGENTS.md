# AGENTS.md

PSIni is a PowerShell module that reads INI files into dictionaries (`Import-Ini`) and writes dictionaries to INI files (`Export-Ini`).
It supports Windows PowerShell 5.1 and PowerShell 7.
CI builds the module once, with PowerShell 7 on Ubuntu. Every test job (Windows PowerShell 5.1, and PowerShell 7 on Windows, Linux and macOS) and the release use that same `release/` artifact, so the compiled module has to work on 5.1 even though it was built with PowerShell 7.

## Commands

Install the build dependencies once. Their versions are pinned in `tools/build.requirements.psd1`:

```powershell
./tools/setup.ps1
```

| Command | What it does |
| --- | --- |
| `Invoke-Build` | Clean, Build and Test. Use this on a fresh checkout and after every change |
| `Invoke-Build -Task Build` | Compile the module into `release/` |
| `Invoke-Build -Task Test` | Test an existing build: run every Pester test in `release/Tests` |
| `Invoke-Build -Task Test -PesterVerbosity Detailed` | The same, listing every test |
| `Invoke-Pester -Path Tests/Export-Ini.Unit.Tests.ps1 -FullNameFilter '*empty section*'` | Run one file or matching tests against the source in `PSIni/`, no build needed |
| `./tools/update.dependencies.ps1` | Raise the pinned build dependencies to their latest PSGallery versions |

The Test task doesn't build first. It runs the copy of `Tests/` that the last Build put in `release/Tests`, against the module from that build. On a fresh checkout it has nothing to run, and after a change it tests the old code.
`Invoke-Pester` needs Pester 6.2, the version `setup.ps1` installs.

PSScriptAnalyzer runs as part of the tests (`Tests/PSScriptAnalyzer.Tests.ps1`), with the rules in `PSScriptAnalyzerSettings.psd1`.

## How the module is put together

- `PSIni/PSIni.psm1` dot-sources every file in `Public/` and `Private/` and exports the public functions. The Build task compiles all of them into one `release/PSIni/PSIni.psm1`. It keeps only the `#region Configuration` and `#region Dependencies` blocks of the source `.psm1`, so module-level variables must live inside one of those regions.
- `Tests/Helpers/Resolve-ModuleSource.ps1` chooses what the tests import: the built module when the tests run from `release/Tests` under Invoke-Build, otherwise `PSIni/PSIni.psd1`.
- The data model shared by `Import-Ini` (the parser) and `Export-Ini` with `Private/Out-Key.ps1` (the writer):
  - The result is an `OrderedDictionary` (case-insensitive) of sections. Each section is an `OrderedDictionary` of keys.
  - Keys before the first section are stored under the section `_` (`$script:NoSection`).
  - Comments are stored as keys `__Comment1`, `__Comment2`, … (`$script:CommentPrefix`), numbered per section.
  - A key that appears more than once holds an `ArrayList` of its values. A key without `=` holds `$null`; `key=` holds `''`.
  - When you change how this model is read or written, change the parser and the writer together, so that a value keeps its meaning after `Export-Ini` → `Import-Ini`. The round trip doesn't keep the exact text: whitespace is trimmed, and the format depends on `-Format` and `-SkipTrailingEqualSign`.
- `-Encoding` of `Import-Ini` and `Export-Ini` takes a name, a code page number or a `System.Text.Encoding`, so its type is `[Object]`: a PowerShell class as an argument transformation attribute can't be resolved across the dot-sourced files. `Private/ConvertTo-Encoding.ps1` turns the value into an encoding. In PowerShell 7 it converts names with the built-in `Out-File`'s transformation; in Windows PowerShell 5.1 it has its own table. `Private/Get-AllowedEncoding.ps1` lists the names for the completer.
- `Export-Ini` writes with `Private/Write-IniFile.ps1`, not `Out-File`, because 5.1's `Out-File` only takes a fixed set of encoding names. `Private/Resolve-IniFilePath.ps1` and `Write-IniFile` copy `Out-File`'s behaviour: wildcards in `-FilePath`, `-Append`, `-NoClobber`, `-Force`, and the error IDs and exception types. They're advanced functions that fail with `$PSCmdlet.ThrowTerminatingError()`, so a failed write stops only that call, as an `Out-File` error did: `Export-Ini` goes on with the next pipeline object, and `-ErrorAction` and `try/catch` behave as before. Don't replace that with an error of `Export-Ini` itself.

## Rules the tests enforce

- Every public function has a `Tests/<Name>.Unit.Tests.ps1` file, and every file in `Public/` is exported.
- Comment-based help needs a synopsis, a description, and at least as many examples as the function has parameter sets. Every example needs a description, and every parameter needs a help comment.
- Source files have no trailing whitespace and end with a newline.
- `ModuleVersion` in `PSIni/PSIni.psd1` only has major and minor (`4.0`). The release workflow sets the full version from the git tag. Don't change it in a PR.

## Files

- `.ps1`, `.psm1` and `.psd1` files use CRLF line endings. Most start with a UTF-8 BOM, so keep the BOM a file already has; Windows PowerShell 5.1 reads a file without a BOM as ANSI. `.gitattributes` and `.editorconfig` set the line endings of the other file types.
- Code style is Stroustrup braces with 4-space indents, checked by PSScriptAnalyzer. Write full cmdlet and parameter names, not aliases or positional arguments.

## Changelog and documentation

The changelog entry and the documentation of a change are part of the PR that makes the change, not of a later release-notes PR.
They're in scope even when the issue's task list or "Files likely touched" doesn't mention them.

A PR needs a changelog entry when users of the module can notice the change: return values, the files it writes, errors, warnings, parameters, help, or speed.
Changes that only touch tests, CI, the build, or the devcontainer don't get one.

- Add an entry to `CHANGELOG.md` under `## [NEXT VERSION]`, in `### Added`, `### Fixed`, `### Changed` or `### Removed` (add the heading if it's missing), in the form `* <user-facing change> @<author> #<PR>`.
  - `#<PR>` is the number of your own PR. You only get it from `gh pr create`, so open the PR, then add the number and push.
  - When existing behavior changes, add a `### Changed` entry that says what users should check, also when the change is a fix.
  - If `CHANGELOG.md` conflicts when you rebase, keep the entries from both sides.
- Update the comment-based help of every function whose behavior or parameters change, and `README.md`, `docs/` or `Examples/` wherever they describe that behavior.

Releasing:

- Choose the version from the `## [NEXT VERSION]` section: major when it contains a breaking change, minor when it has `### Added` or `### Changed` entries, patch when it has only `### Fixed` entries.
- Before the version is tagged, rename `## [NEXT VERSION] - YYYY-MM-DD` to the version and date, such as `## v4.1.0 - 2026-12-01`, and add a new empty `## [NEXT VERSION] - YYYY-MM-DD` above it.
- The release workflow copies the section whose heading matches the tag into the GitHub release. With no matching heading, the release gets no notes.
