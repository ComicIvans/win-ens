<#
###############################################################################
# PrintsAndLogs.ps1
# Print, logging and message formatting functions
#
# Description:
#   Provides standardized functions for displaying messages with a consistent
#   format and colors, as well as logging to files, and the format of the CSV
#   file of results (delimiter, quoting and the result of each policy).
###############################################################################
#>

# Calculate maximum line width for the console
function Get-ConsoleWidth {
    try {
        $rawUI = (Get-Host).UI.RawUI
        if ($null -ne $rawUI -and $null -ne $rawUI.WindowSize) {
            return [Math]::Max($rawUI.WindowSize.Width - 2, 80)
        }
    }
    catch {
        # Ignore errors in non-interactive consoles
        Write-Verbose "No se ha podido leer el ancho de la consola: $_"
    }
    return 118
}

# Calculates the console layout (line width and widths of the value columns of the results table). Reset-WinEnsState
# sets the widths to 0, so the functions that use them calculate them the first time they need them
function Initialize-ConsoleLayout {
    $script:MaxLineLength = Get-ConsoleWidth
    $script:ExpectedColWidth = [Math]::Ceiling($script:MaxLineLength / 8)
    $script:CurrentColWidth = [Math]::Ceiling($script:MaxLineLength / 8)
}

# Calculates the console layout if it has not been calculated yet in this execution
function Assert-ConsoleLayout {
    if ($script:MaxLineLength -le 0) {
        Initialize-ConsoleLayout
    }
}

# Returns the value of a variable of the caller's scope chain, or $null if it does not exist. Show-TableRow reads
# $PolicyMeta, $PolicyInfo and $GroupName from the policy that prints the row, and StrictMode throws when a variable
# that was never assigned is read
function Get-CallerVariable {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name
    )
    $variable = Get-Variable -Name $Name -ErrorAction SilentlyContinue
    if ($variable) { return $variable.Value }
    return $null
}

# Whether the console host is known to show the symbols used by the tool (Windows Terminal, VS Code, ConEmu, ISE).
# Used by AsciiOutput 'auto'. The output encoding cannot be used: the tool forces UTF-8 when it starts, and it does
# not tell whether the console font has the symbols (the classic console with Consolas or Lucida Console does not
# have the ones of the messages). This heuristic has not been checked on every console
function Test-UnicodeConsoleHost {
    if ($env:WT_SESSION -or $env:TERM_PROGRAM -or "$env:ConEmuANSI" -eq 'ON') { return $true }
    $hostName = "$((Get-Host).Name)"
    return ($hostName -match 'Visual Studio Code|ISE')
}

# Whether the console output uses only ASCII characters. Config key AsciiOutput: true, false or 'auto' (the default,
# also used before the configuration is loaded)
function Test-AsciiOutput {
    $setting = Get-PropertyValue $script:Config 'AsciiOutput'
    if ($setting -is [bool]) { return $setting }
    $text = "$setting".Trim()
    if ($text -eq 'true') { return $true }
    if ($text -eq 'false') { return $false }
    return (-not (Test-UnicodeConsoleHost))
}

# Symbols of the console output: Unicode, or ASCII when AsciiOutput applies. The icons of the results table are one
# character wide, so that the columns do not move
function Get-ConsoleSymbols {
    if (Test-AsciiOutput) {
        return @{
            Info = '[INFO]'; Warning = '[AVISO]'; Error = '[ERROR]'; Success = '[OK]'
            Ok = '+'; Fail = 'x'; Exception = '~'; NotApplicable = '-'
            Double = '='; DoubleSide = '|'; DoubleTopLeft = '+'; DoubleTopRight = '+'; DoubleBottomLeft = '+'; DoubleBottomRight = '+'
            Single = '-'; SingleLeft = '+'; SingleRight = '+'; Column = '|'
        }
    }
    return @{
        Info = 'ℹ'; Warning = '⚠'; Error = '✖'; Success = '✔'
        Ok = '✔'; Fail = '✖'; Exception = '•'; NotApplicable = '-'
        Double = '═'; DoubleSide = '║'; DoubleTopLeft = '╔'; DoubleTopRight = '╗'; DoubleBottomLeft = '╚'; DoubleBottomRight = '╝'
        Single = '─'; SingleLeft = '├'; SingleRight = '┤'; Column = '│'
    }
}

# Print a three-line header with centered text. The lines are MaxLineLength characters long, borders included, so
# that they never fill the whole width of the window (that adds an empty line in some consoles)
function Show-Header3Lines {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )
    Assert-ConsoleLayout
    $symbols = Get-ConsoleSymbols
    $inner = $script:MaxLineLength - 2
    $border = $symbols.Double * $inner
    $leftWidth = [Math]::Ceiling(($inner + $Text.Length) / 2)
    $centeredText = $Text.PadLeft($leftWidth).PadRight($inner)

    Write-Host ""
    Write-Host "$($symbols.DoubleTopLeft)$border$($symbols.DoubleTopRight)" -ForegroundColor Yellow
    Write-Host "$($symbols.DoubleSide)$centeredText$($symbols.DoubleSide)" -ForegroundColor Cyan
    Write-Host "$($symbols.DoubleBottomLeft)$border$($symbols.DoubleBottomRight)" -ForegroundColor Yellow
    Write-Host ""
}

# Print a one-line header with centered text, MaxLineLength characters long
function Show-Header1Line {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )
    Assert-ConsoleLayout
    $symbols = Get-ConsoleSymbols
    $maxLine = $script:MaxLineLength
    $inner = $maxLine - 2
    $textForm = " $Text "
    $textLength = $textForm.Length

    Write-Host ""
    if ($textLength -ge $inner) {
        Write-Host $textForm.Substring(0, [Math]::Min($textLength, $maxLine)) -ForegroundColor Cyan
    }
    else {
        $remaining = $inner - $textLength
        $leftLen = [Math]::Floor($remaining / 2)
        $rightLen = $remaining - $leftLen
        $leftPad = $symbols.Single * $leftLen
        $rightPad = $symbols.Single * $rightLen
        Write-Host "$($symbols.SingleLeft)$leftPad" -ForegroundColor DarkCyan -NoNewline
        Write-Host $textForm -ForegroundColor Cyan -NoNewline
        Write-Host "$rightPad$($symbols.SingleRight)" -ForegroundColor DarkCyan
    }
    Write-Host ""
}

# Time of a line of the log: ISO 8601 with the offset from UTC (ENS op.exp.8), the same whatever the culture
function Get-LogTimestamp {
    return (Get-Date).ToString("yyyy-MM-dd'T'HH:mm:ss.fffzzz", [System.Globalization.CultureInfo]::InvariantCulture)
}

# Log and/or print an informational message
function Show-Info {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [Parameter()]
        [switch]$NoConsole,
        [Parameter()]
        [switch]$NoLog
    )
    if (-not $NoConsole) {
        Write-Host " $((Get-ConsoleSymbols).Info) " -ForegroundColor DarkGray -NoNewline
        Write-Host $Message -ForegroundColor DarkGray
    }
    if (-not $NoLog -and $script:LogWriter) {
        $timestamp = Get-LogTimestamp
        $script:LogWriter.WriteLine("[$timestamp] [INFO] $Message")
    }
}

# Log and/or print a warning message
function Show-Warning {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [Parameter()]
        [switch]$NoConsole,
        [Parameter()]
        [switch]$NoLog
    )
    if (-not $NoConsole) {
        Write-Host " $((Get-ConsoleSymbols).Warning) " -ForegroundColor Yellow -NoNewline
        Write-Host $Message -ForegroundColor Yellow
    }
    if (-not $NoLog -and $script:LogWriter) {
        $timestamp = Get-LogTimestamp
        $script:LogWriter.WriteLine("[$timestamp] [WARNING] $Message")
    }
}

# Log and/or print an error message
function Show-Error {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [Parameter()]
        [switch]$NoConsole,
        [Parameter()]
        [switch]$NoLog
    )
    if (-not $NoConsole) {
        Write-Host " $((Get-ConsoleSymbols).Error) " -ForegroundColor Red -NoNewline
        Write-Host $Message -ForegroundColor Red
    }
    if (-not $NoLog -and $script:LogWriter) {
        $timestamp = Get-LogTimestamp
        $script:LogWriter.WriteLine("[$timestamp] [ERROR] $Message")
    }
}

# Log and/or print a success message
function Show-Success {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [Parameter()]
        [switch]$NoConsole,
        [Parameter()]
        [switch]$NoLog
    )
    if (-not $NoConsole) {
        Write-Host " $((Get-ConsoleSymbols).Success) " -ForegroundColor Green -NoNewline
        Write-Host $Message -ForegroundColor Green
    }
    if (-not $NoLog -and $script:LogWriter) {
        $timestamp = Get-LogTimestamp
        $script:LogWriter.WriteLine("[$timestamp] [OK] $Message")
    }
}

# Print table header for displaying policy results. The layout is calculated again for every table, so that a window
# resized during the execution is used
function Show-TableHeader {
    Initialize-ConsoleLayout
    $symbols = Get-ConsoleSymbols
    $col2 = $script:ExpectedColWidth
    $col3 = $script:CurrentColWidth
    $col1 = $script:MaxLineLength - 6 - $col2 - $col3
    $bar = $symbols.Column

    $separator = $symbols.Single * $script:MaxLineLength
    Write-Host $separator -ForegroundColor DarkGray

    $headerLine = ("{0, -$col1} $bar {1, -$col2} $bar {2, -$col3}" -f "Política", "Esperado", "Actual")
    Write-Host $headerLine -ForegroundColor Yellow
    Write-Host $separator -ForegroundColor DarkGray
}

# Split a string into fixed-width chunks using plain Substring (regex-based split
# with \G in lookbehinds is unreliable in .NET for large widths / non-ASCII text).
function Split-FixedWidth {
    param([string]$Text, [int]$Width)
    if ($Width -le 0 -or $Text.Length -eq 0) { return , @($Text) }
    $chunks = [System.Collections.Generic.List[string]]::new()
    $i = 0
    while ($i -lt $Text.Length) {
        $chunks.Add($Text.Substring($i, [Math]::Min($Width, $Text.Length - $i)))
        $i += $Width
    }
    return , $chunks.ToArray()
}

# Word-wrap a string into lines. The first line is limited to FirstWidth chars and
# subsequent lines to NextWidth chars. Words that exceed the limit are hard-split.
function Split-WordWrap {
    param([string]$Text, [int]$FirstWidth, [int]$NextWidth)
    if ($Text.Length -eq 0) { return , @('') }

    $lines   = [System.Collections.Generic.List[string]]::new()
    $width   = $FirstWidth
    $current = ''

    foreach ($word in ($Text -split ' ')) {
        # If the word alone exceeds the current line width, hard-split it
        while ($word.Length -gt $width) {
            $fits    = $width - $current.Length - $(if ($current.Length -gt 0) { 1 } else { 0 })
            if ($fits -le 0) {
                # Flush current line and start fresh
                $lines.Add($current)
                $current = ''
                $width   = $NextWidth
            } else {
                $prefix  = if ($current.Length -gt 0) { "$current $($word.Substring(0, $fits))" } else { $word.Substring(0, $fits) }
                $lines.Add($prefix)
                $word    = $word.Substring($fits)
                $current = ''
                $width   = $NextWidth
            }
        }

        if ($current.Length -eq 0) {
            $current = $word
        } elseif ($current.Length + 1 + $word.Length -le $width) {
            $current = "$current $word"
        } else {
            $lines.Add($current)
            $current = $word
            $width   = $NextWidth
        }
    }

    $lines.Add($current)
    return , $lines.ToArray()
}

# Expected value shown in the reports (console, CSV and evidence). A NotEmpty policy accepts any text, so the generic
# value of its definition is not shown as if that exact text were required. The values of the policy types added in
# 3.0.0 are shown as ConvertTo-PolicySchemaDisplayValue describes (the Spanish text of an audit setting, '(ninguno)'
# for the Windows components that must be absent)
function Get-ReportedExpectedValue {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$PolicyMeta,
        [Parameter()]
        [AllowNull()]
        [object]$ExpectedValue
    )
    if ("$(Get-PropertyValue $PolicyMeta 'ComparisonMethod')" -eq 'NotEmpty') {
        return '(cualquier texto no vacío)'
    }
    $ExpectedValue = ConvertTo-PolicySchemaDisplayValue -PolicyMeta $PolicyMeta -Value $ExpectedValue -Role Expected
    # An array of one element is returned as it is, not unrolled
    if ($ExpectedValue -is [System.Array]) { return , $ExpectedValue }
    return $ExpectedValue
}

# Result of a policy for the reports, from its runtime properties (Exception and NotApplicable, added when the
# policies are loaded; they may be missing) and the result of its check. Codes, mutually exclusive:
#   NotApplicable  the policy does not apply to this computer (NotApplicable holds the reason)
#   Exception      justified exception without an alternative value: neither checked against the profile nor applied
#   NotChecked     the policy was not checked (disabled in the configuration, or its check failed)
#   Compliant      it has the expected value (the alternative value of an exception, when it has one)
#   NonCompliant   it does not have the expected value
# Returns @{ Code; Label (Spanish); Reason (justification or reason, or $null); ExceptionKind ('Justified',
# 'AlternativeValue' or $null); Exception (the Exception object, or $null) }
function Get-PolicyResult {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$PolicyMeta,
        [Parameter()]
        [bool]$Checked = $true,
        [Parameter()]
        [bool]$IsValid = $false
    )

    $exception = Get-PropertyValue $PolicyMeta 'Exception'
    $notApplicable = Get-PropertyValue $PolicyMeta 'NotApplicable'
    $hasValue = $null -ne $exception -and [bool](Get-PropertyValue $exception 'HasValue')
    $justification = if ($null -ne $exception) { "$(Get-PropertyValue $exception 'Justification')" } else { $null }
    $exceptionKind = if ($null -eq $exception) { $null } elseif ($hasValue) { 'AlternativeValue' } else { 'Justified' }

    $code = 'NonCompliant'
    $label = 'No conforme'
    $reason = $null
    if ($null -ne $notApplicable -and "$notApplicable" -ne '' -and $notApplicable -ne $false) {
        $code = 'NotApplicable'
        $label = 'No aplica'
        $reason = if ($notApplicable -is [bool]) { $null } else { "$notApplicable" }
    }
    elseif ($null -ne $exception -and -not $hasValue) {
        $code = 'Exception'
        $label = 'Excepción justificada'
        $reason = $justification
    }
    elseif (-not $Checked) {
        $code = 'NotChecked'
        $label = 'No comprobada'
    }
    elseif ($IsValid) {
        $code = 'Compliant'
        $label = if ($hasValue) { 'Excepción (valor alternativo)' } else { 'Correcto' }
        if ($hasValue) { $reason = $justification }
    }
    elseif ($hasValue) {
        $label = 'No conforme (valor alternativo)'
        $reason = $justification
    }

    return [PSCustomObject]@{
        Code          = $code
        Label         = $label
        Reason        = $(if ($reason) { $reason } else { $null })
        ExceptionKind = $exceptionKind
        Exception     = $exception
    }
}

# Whether the value of a policy may not be in effect yet: the policy only takes effect after a restart
# (RequiresRestart) and the computer has not restarted since the last application or restore (pending restart marker)
function Test-PolicyPendingRestart {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$PolicyMeta,
        [Parameter()]
        [AllowNull()]
        [object]$PendingRestart
    )
    return ($null -ne $PendingRestart -and [bool](Get-PropertyValue $PolicyMeta 'RequiresRestart'))
}

# Whether a policy is enabled in ScriptsEnabled for a profile: $true, $false, or $null when the configuration does
# not have it. A group or profile set to false disables its policies
function Get-PolicyEnabledState {
    param(
        [Parameter()]
        [string]$ProfileName,
        [Parameter()]
        [string]$GroupName,
        [Parameter()]
        [string]$PolicyName
    )
    if (-not $ProfileName -or -not $GroupName -or -not $PolicyName) { return $null }
    $entry = Get-ScriptsEnabledEntry -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyName
    if ($null -ne $entry) { return ($entry -eq $true) }
    if ((Get-ScriptsEnabledEntry -ProfileName $ProfileName -GroupName $GroupName) -eq $false) { return $false }
    if ((Get-ScriptsEnabledEntry -ProfileName $ProfileName) -eq $false) { return $false }
    return $null
}

# Delimiter of the CSV file of results. Config key CsvDelimiter: 'auto' (the default: the list separator of the
# regional settings, ';' in Spanish, so that Excel opens the file in columns) or one character other than double
# quotes and line breaks. Any other value is treated as 'auto'
function Get-CsvDelimiter {
    $setting = Get-PropertyValue $script:Config 'CsvDelimiter'
    $text = if ($null -eq $setting) { '' } else { "$setting" }
    if ($text.Length -eq 1 -and $text -notmatch '["\r\n]') { return $text }
    $separator = "$((Get-Culture).TextInfo.ListSeparator)"
    if ($separator.Length -eq 1 -and $separator -notmatch '["\r\n]') { return $separator }
    return ','
}

# Converts a value into a quoted CSV field. A text that starts with = + - @, a tab or a carriage return is prefixed
# with a single quote, so that a spreadsheet does not run it as a formula (CSV injection). Plain numbers are kept
function ConvertTo-CsvField {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$Value
    )
    $text = if ($null -eq $Value) { '' } else { "$Value" }
    if ($text -match '\A[=+\-@\t\r]' -and $text -notmatch '\A[+-]?\d+([.,]\d+)?\z') {
        $text = "'" + $text
    }
    return '"' + $text.Replace('"', '""') + '"'
}

# Builds a line of the CSV file of results with the configured delimiter
function ConvertTo-CsvLine {
    param(
        [Parameter()]
        [AllowNull()]
        [object[]]$Fields = @()
    )
    $delimiter = Get-CsvDelimiter
    return (@($Fields | ForEach-Object { ConvertTo-CsvField $_ }) -join $delimiter)
}

# A yes/no value of the CSV file: 'Sí', 'No', or empty when it is unknown
function ConvertTo-CsvBoolean {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$Value
    )
    if ($null -eq $Value) { return '' }
    if ([bool]$Value) { return 'Sí' }
    return 'No'
}

# Columns of the CSV file of results. The first seven are the ones of version 2.0.0, in the same order
$script:ResultsCsvColumns = @('Grupo', 'Política', 'Medida ENS', 'Descripción', 'Esperado', 'Actual', 'Correcto', 'Estado', 'Habilitada', 'Justificación')

# First line of the CSV file of results, with the configured delimiter. The file must be created with it
function Get-ResultsCsvHeader {
    return (ConvertTo-CsvLine -Fields $script:ResultsCsvColumns)
}

# Writes a line of the CSV file of results, if it is open. Used by Show-TableRow, and for the policies that are not
# checked and therefore print no row
function Write-ResultsCsvRow {
    param(
        [Parameter()]
        [string]$GroupName = '',
        [Parameter()]
        [string]$PolicyName = '',
        [Parameter()]
        [AllowNull()]
        [object]$EnsMeasure,
        [Parameter()]
        [AllowNull()]
        [object]$Description,
        [Parameter()]
        [AllowNull()]
        [object]$ExpectedText,
        [Parameter()]
        [AllowNull()]
        [object]$CurrentText,
        [Parameter()]
        [AllowNull()]
        [object]$IsValid,
        [Parameter()]
        [string]$Status = '',
        [Parameter()]
        [AllowNull()]
        [object]$Enabled,
        [Parameter()]
        [AllowNull()]
        [object]$Reason
    )
    if (-not (Get-PropertyValue $script:Config 'SaveResultsAsCSV') -or -not $script:ResultsWriter) { return }
    $enabledText = if ($null -eq $Enabled) { 'No configurada' } else { ConvertTo-CsvBoolean $Enabled }
    $line = ConvertTo-CsvLine -Fields @($GroupName, $PolicyName, $EnsMeasure, $Description, $ExpectedText, $CurrentText, (ConvertTo-CsvBoolean $IsValid), $Status, $enabledText, $Reason)
    $script:ResultsWriter.WriteLine($line)
}

# Writes to the CSV file of results the policies of the profile that printed no row: not checked (disabled in the
# configuration with TestOnlyEnabled, or their check failed) or justified exceptions that were not checked. The file
# then lists every loaded policy, like the evidence report. Called once at the end of a Test
function Write-UncheckedPolicyCsvRows {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProfileName,
        [Parameter()]
        [string]$ProfilePath = (Join-Path (Get-ProfilesRootPath) $ProfileName),
        [Parameter()]
        [string]$CatalogPath = (Get-PolicyCatalogPath)
    )
    if (-not (Get-PropertyValue $script:Config 'SaveResultsAsCSV') -or -not $script:ResultsWriter) { return }
    foreach ($groupName in @($script:GroupMetaStore.Keys)) {
        $groupInfo = Get-PropertyValue $script:GroupMetaStore[$groupName] 'GroupInfo'
        $groupPolicyList = Get-PropertyValue $groupInfo 'Policies'
        foreach ($policyInfo in @($groupPolicyList | Where-Object { $_ })) {
            $policyName = "$(Get-PropertyValue $policyInfo 'Name')"
            if (-not $policyName) { continue }
            $meta = $null
            if ($script:PolicyMetaStore.Contains($groupName) -and $script:PolicyMetaStore[$groupName].Contains($policyName)) {
                $meta = $script:PolicyMetaStore[$groupName][$policyName]
                # The policy printed its row (Show-TableRow records the values it showed)
                if (Test-HasProperty $meta 'ReportedExpected') { continue }
            }
            else {
                $meta = Get-EvidencePolicyDefinition -ProfileName $ProfileName -ProfilePath $ProfilePath -CatalogPath $CatalogPath -GroupName $groupName -PolicyName $policyName
            }
            $result = Get-PolicyResult -PolicyMeta $meta -Checked $false
            $ensMeasure = Get-PropertyValue $meta 'EnsMeasure'
            $expected = Get-ReportedExpectedValue -PolicyMeta $meta -ExpectedValue (Get-PropertyValue $meta 'ExpectedValue')
            $expectedText = ConvertTo-TableText (ConvertTo-PolicySchemaDisplayValue -PolicyMeta $meta -Value $expected -Role Expected -AsText)
            Write-ResultsCsvRow -GroupName $groupName -PolicyName $policyName -EnsMeasure $(if ($ensMeasure) { "$ensMeasure" } else { '' }) `
                -Description "$(Get-PropertyValue $meta 'Description')" -ExpectedText $expectedText -CurrentText '' -IsValid $null `
                -Status $result.Label -Enabled (Get-PolicyEnabledState -ProfileName $ProfileName -GroupName $groupName -PolicyName $policyName) -Reason $result.Reason
        }
    }
}

# Text of a value in the results table and the CSV file
function ConvertTo-TableText {
    param(
        [Parameter()]
        [AllowNull()]
        [object]$Value
    )
    if ($null -eq $Value -or ($Value -is [string] -and [string]::IsNullOrWhiteSpace($Value))) { return "N/A" }
    if ($Value -is [System.Array]) { return ($Value -join ", ") }
    return [string]$Value
}

# Print a row in the policy results table. -PolicyMeta is the metadata of the policy (exception, not applicable,
# measure...); when it is not passed, the $PolicyMeta of the caller's scope is used. The result comes only from
# -ValidValue: a row is never shown as compliant because the expected and current values look the same
function Show-TableRow {
    param(
        [string]$PolicyName,
        [object]$ExpectedValue,
        [object]$CurrentValue,
        [switch]$ValidValue,
        [Parameter()]
        [AllowNull()]
        [object]$PolicyMeta = $null
    )
    if ($PSBoundParameters.ContainsKey('PolicyMeta')) {
        $rowMeta = $PolicyMeta
    }
    else {
        # The parameter would hide the variable of the caller with the same name
        Remove-Variable -Name PolicyMeta -Scope Local
        $rowMeta = Get-CallerVariable -Name 'PolicyMeta'
    }

    $isValid = [bool]$ValidValue
    $result = Get-PolicyResult -PolicyMeta $rowMeta -Checked $true -IsValid $isValid
    $ExpectedValue = Get-ReportedExpectedValue -PolicyMeta $rowMeta -ExpectedValue $ExpectedValue
    # The current value of the policy types added in 3.0.0 as the reports show it (the Spanish text of an audit setting)
    $CurrentValue = ConvertTo-PolicySchemaDisplayValue -PolicyMeta $rowMeta -Value $CurrentValue -Role Current

    # The evidence report uses the values shown here: some custom policies do not keep them in their metadata
    if ($rowMeta -is [System.Management.Automation.PSCustomObject]) {
        $rowMeta | Add-Member -NotePropertyName ReportedExpected -NotePropertyValue $ExpectedValue -Force
        $rowMeta | Add-Member -NotePropertyName ReportedCurrent -NotePropertyValue $CurrentValue -Force
    }
    Assert-ConsoleLayout
    $symbols = Get-ConsoleSymbols
    $bar = $symbols.Column
    $col2 = $script:ExpectedColWidth
    $col3 = $script:CurrentColWidth
    $col1 = $script:MaxLineLength - 6 - $col2 - $col3

    switch ($result.Code) {
        'Compliant' { $rowColor = 'Green'; $statusIcon = $symbols.Ok }
        'Exception' { $rowColor = 'Cyan'; $statusIcon = $symbols.Exception }
        'NotApplicable' { $rowColor = 'Gray'; $statusIcon = $symbols.NotApplicable }
        default { $rowColor = 'Red'; $statusIcon = $symbols.Fail }
    }

    # Lists of Windows components are joined, and an empty one is shown as '(ninguno)'
    $expectedText = ConvertTo-TableText (ConvertTo-PolicySchemaDisplayValue -PolicyMeta $rowMeta -Value $ExpectedValue -Role Expected -AsText)
    $currentText = ConvertTo-TableText (ConvertTo-PolicySchemaDisplayValue -PolicyMeta $rowMeta -Value $CurrentValue -Role Current -AsText)

    # Split the policy name by word boundaries; first line is 2 chars shorter because
    # the icon prefix is printed separately and consumes those 2 columns.
    $policyChunks   = Split-WordWrap   -Text $PolicyName   -FirstWidth ($col1 - 2) -NextWidth $col1
    $expectedChunks = Split-FixedWidth -Text $expectedText -Width $col2
    $currentChunks  = Split-FixedWidth -Text $currentText  -Width $col3

    $maxLines = [Math]::Max($policyChunks.Count, [Math]::Max($expectedChunks.Count, $currentChunks.Count))

    for ($i = 0; $i -lt $maxLines; $i++) {
        $p = if ($i -lt $policyChunks.Count) { $policyChunks[$i] } else { "" }
        $e = if ($i -lt $expectedChunks.Count) { $expectedChunks[$i] } else { "" }
        $c = if ($i -lt $currentChunks.Count) { $currentChunks[$i] } else { "" }

        # Add status icon on the first line
        if ($i -eq 0) {
            Write-Host "$statusIcon " -ForegroundColor $rowColor -NoNewline
            $line = ("{0, -$($col1-2)} $bar {1, -$col2} $bar {2, -$col3}" -f $p, $e, $c)
        }
        else {
            $line = ("{0, -$col1} $bar {1, -$col2} $bar {2, -$col3}" -f $p, $e, $c)
        }
        Write-Host $line -ForegroundColor $rowColor
    }

    # Exceptions, alternative values and policies that do not apply are explained below the row
    if ($result.Code -in @('Exception', 'NotApplicable') -or $result.ExceptionKind -eq 'AlternativeValue') {
        $detail = if ($result.Reason) { "$($result.Label): $($result.Reason)" } else { $result.Label }
        foreach ($detailLine in (Split-WordWrap -Text $detail -FirstWidth ($script:MaxLineLength - 2) -NextWidth ($script:MaxLineLength - 2))) {
            Write-Host "  $detailLine" -ForegroundColor $rowColor
        }
    }

    # Spacer line
    $spacer = ("{0, -$col1} $bar {1, -$col2} $bar {2, -$col3}" -f "", "", "")
    Write-Host $spacer -ForegroundColor DarkGray

    # Save to CSV if enabled. $GroupName and $PolicyInfo come from the scope of the policy that prints the row
    if ((Get-PropertyValue $script:Config 'SaveResultsAsCSV') -and $script:ResultsWriter) {
        $callerGroupName = "$(Get-CallerVariable -Name 'GroupName')"
        $callerPolicyName = "$(Get-PropertyValue (Get-CallerVariable -Name 'PolicyInfo') 'Name')"
        if (-not $callerPolicyName) { $callerPolicyName = "$(Get-PropertyValue $rowMeta 'Name')" }
        $ensMeasure = Get-PropertyValue $rowMeta 'EnsMeasure'
        $profileName = "$(Get-PropertyValue (Get-PropertyValue $script:Info 'Profile') 'Name')"
        $status = $result.Label
        if (Test-PolicyPendingRestart -PolicyMeta $rowMeta -PendingRestart (Get-PropertyValue $script:Info 'PendingRestart')) {
            $status = "$status (pendiente de reinicio)"
        }
        # 'Correcto' is 'No' only for a policy that does not comply: a policy that does not apply is compliant, and a
        # justified exception is neither (the 'Estado' column says it)
        $csvValid = switch ($result.Code) { 'Compliant' { $true } 'NotApplicable' { $true } 'NonCompliant' { $false } default { $null } }
        Write-ResultsCsvRow -GroupName $callerGroupName -PolicyName $callerPolicyName -EnsMeasure $(if ($ensMeasure) { "$ensMeasure" } else { '' }) `
            -Description $PolicyName -ExpectedText $expectedText -CurrentText $currentText -IsValid $csvValid -Status $status `
            -Enabled (Get-PolicyEnabledState -ProfileName $profileName -GroupName $callerGroupName -PolicyName $callerPolicyName) -Reason $result.Reason
    }
}
