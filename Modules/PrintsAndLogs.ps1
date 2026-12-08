<#
###############################################################################
# PrintsAndLogs.ps1
# Print, logging and message formatting functions
#
# Description:
#   Provides standardized functions for displaying messages with a consistent
#   format and colors, as well as logging to files.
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

$Global:MaxLineLength = Get-ConsoleWidth
$Global:ExpectedColWidth = [Math]::Ceiling($Global:MaxLineLength / 8)
$Global:CurrentColWidth = [Math]::Ceiling($Global:MaxLineLength / 8)

# Print a three-line header with centered text
function Show-Header3Lines {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )
    $maxLine = $Global:MaxLineLength
    $border = "═" * $maxLine
    $leftWidth = [Math]::Ceiling(($maxLine + $Text.Length) / 2)
    $centeredText = $Text.PadLeft($leftWidth).PadRight($maxLine)

    Write-Host ""
    Write-Host "╔$border╗" -ForegroundColor Yellow
    Write-Host "║$centeredText║" -ForegroundColor Cyan
    Write-Host "╚$border╝" -ForegroundColor Yellow
    Write-Host ""
}

# Print a one-line header with centered text
function Show-Header1Line {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )
    $maxLine = $Global:MaxLineLength
    $textForm = " $Text "
    $textLength = $textForm.Length

    Write-Host ""
    if ($textLength -ge $maxLine) {
        Write-Host $textForm.Substring(0, $maxLine) -ForegroundColor Cyan
    }
    else {
        $remaining = $maxLine - $textLength
        $leftLen = [Math]::Floor($remaining / 2)
        $rightLen = $remaining - $leftLen
        $leftPad = "─" * $leftLen
        $rightPad = "─" * $rightLen
        Write-Host "├$leftPad" -ForegroundColor DarkCyan -NoNewline
        Write-Host $textForm -ForegroundColor Cyan -NoNewline
        Write-Host "$rightPad┤" -ForegroundColor DarkCyan
    }
    Write-Host ""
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
        Write-Host " ℹ " -ForegroundColor DarkGray -NoNewline
        Write-Host $Message -ForegroundColor DarkGray
    }
    if (-not $NoLog -and $Global:LogWriter) {
        $timestamp = (Get-Date).ToString("HH:mm:ss.fff")
        $Global:LogWriter.WriteLine("[$timestamp] [INFO] $Message")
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
        Write-Host " ⚠ " -ForegroundColor Yellow -NoNewline
        Write-Host $Message -ForegroundColor Yellow
    }
    if (-not $NoLog -and $Global:LogWriter) {
        $timestamp = (Get-Date).ToString("HH:mm:ss.fff")
        $Global:LogWriter.WriteLine("[$timestamp] [WARNING] $Message")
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
        Write-Host " ✖ " -ForegroundColor Red -NoNewline
        Write-Host $Message -ForegroundColor Red
    }
    if (-not $NoLog -and $Global:LogWriter) {
        $timestamp = (Get-Date).ToString("HH:mm:ss.fff")
        $Global:LogWriter.WriteLine("[$timestamp] [ERROR] $Message")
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
        Write-Host " ✔ " -ForegroundColor Green -NoNewline
        Write-Host $Message -ForegroundColor Green
    }
    if (-not $NoLog -and $Global:LogWriter) {
        $timestamp = (Get-Date).ToString("HH:mm:ss.fff")
        $Global:LogWriter.WriteLine("[$timestamp] [OK] $Message")
    }
}

# Print table header for displaying policy results
function Show-TableHeader {
    $col2 = $Global:ExpectedColWidth
    $col3 = $Global:CurrentColWidth
    $col1 = $Global:MaxLineLength - 6 - $col2 - $col3

    $separator = "─" * $Global:MaxLineLength
    Write-Host $separator -ForegroundColor DarkGray

    $headerLine = ("{0, -$col1} │ {1, -$col2} │ {2, -$col3}" -f "Policy", "Expected", "Current")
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

# Print a row in the policy results table
function Show-TableRow {
    param(
        [string]$PolicyName,
        [object]$ExpectedValue,
        [object]$CurrentValue,
        [switch]$ValidValue
    )
    # The evidence report uses the values shown here: some custom policies do not keep them in their metadata.
    # $PolicyMeta comes from the scope of the policy that prints the row
    if ($PolicyMeta -is [System.Management.Automation.PSCustomObject]) {
        $PolicyMeta | Add-Member -NotePropertyName ReportedExpected -NotePropertyValue $ExpectedValue -Force
        $PolicyMeta | Add-Member -NotePropertyName ReportedCurrent -NotePropertyValue $CurrentValue -Force
    }
    $col2 = $Global:ExpectedColWidth
    $col3 = $Global:CurrentColWidth
    $col1 = $Global:MaxLineLength - 6 - $col2 - $col3

    $isValid = $ValidValue -or $ExpectedValue -eq $CurrentValue
    $rowColor = if ($isValid) { "Green" } else { "Red" }
    $statusIcon = if ($isValid) { "✔" } else { "✖" }

    # Normalize ExpectedValue
    $ExpectedValue = switch ($true) {
        { $null -eq $ExpectedValue -or ($ExpectedValue -is [string] -and [string]::IsNullOrWhiteSpace($ExpectedValue)) } { "N/A" }
        { $ExpectedValue -is [System.Array] } { $ExpectedValue -join ", " }
        default { [string]$ExpectedValue }
    }

    # Normalize CurrentValue
    $CurrentValue = switch ($true) {
        { $null -eq $CurrentValue -or ($CurrentValue -is [string] -and [string]::IsNullOrWhiteSpace($CurrentValue)) } { "N/A" }
        { $CurrentValue -is [System.Array] } { $CurrentValue -join ", " }
        default { [string]$CurrentValue }
    }

    # Split the policy name by word boundaries; first line is 2 chars shorter because
    # the "✔ "/"✖ " icon prefix is printed separately and consumes those 2 columns.
    $policyChunks   = Split-WordWrap   -Text $PolicyName   -FirstWidth ($col1 - 2) -NextWidth $col1
    $expectedChunks = Split-FixedWidth -Text $ExpectedValue -Width $col2
    $currentChunks  = Split-FixedWidth -Text $CurrentValue  -Width $col3

    $maxLines = [Math]::Max($policyChunks.Count, [Math]::Max($expectedChunks.Count, $currentChunks.Count))

    for ($i = 0; $i -lt $maxLines; $i++) {
        $p = if ($i -lt $policyChunks.Count) { $policyChunks[$i] } else { "" }
        $e = if ($i -lt $expectedChunks.Count) { $expectedChunks[$i] } else { "" }
        $c = if ($i -lt $currentChunks.Count) { $currentChunks[$i] } else { "" }

        # Add status icon on the first line
        if ($i -eq 0) {
            Write-Host "$statusIcon " -ForegroundColor $rowColor -NoNewline
            $line = ("{0, -$($col1-2)} │ {1, -$col2} │ {2, -$col3}" -f $p, $e, $c)
        }
        else {
            $line = ("{0, -$col1} │ {1, -$col2} │ {2, -$col3}" -f $p, $e, $c)
        }
        Write-Host $line -ForegroundColor $rowColor
    }

    # Spacer line
    $spacer = ("{0, -$col1} │ {1, -$col2} │ {2, -$col3}" -f "", "", "")
    Write-Host $spacer -ForegroundColor DarkGray

    # Save to CSV if enabled
    if ($Global:Config.SaveResultsAsCSV -and $Global:ResultsWriter) {
        $csvP = '"' + ($PolicyName -replace '"', '""') + '"'
        $csvE = '"' + ($ExpectedValue -replace '"', '""') + '"'
        $csvC = '"' + ($CurrentValue -replace '"', '""') + '"'
        $csvV = if ($isValid) { "true" } else { "false" }
        # $PolicyMeta comes from the scope of the policy that prints the row
        $csvM = if ($PolicyMeta -and $PolicyMeta.EnsMeasure) { "$($PolicyMeta.EnsMeasure)" } else { "" }
        $Global:ResultsWriter.WriteLine("$($GroupName),$($PolicyInfo.Name),$csvM,$csvP,$csvE,$csvC,$csvV")
    }
}
