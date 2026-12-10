###############################################################################
# PrintsAndLogs.Tests.ps1
# Pester 5+ tests for the console output (headers, ASCII mode, results table)
# and the CSV file of results (delimiter, quoting, formula injection, yes/no
# values and the result of each policy). The console is replaced by a mock of
# Write-Host and the CSV file by a StringWriter: nothing is written to disk.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
Describe 'Console, CSV and log output' {
  BeforeAll {
    Reset-WinEnsState

    # Every Write-Host call: text, colour and whether it ends the line
    Mock Write-Host { $script:TestHostOutput.Add([PSCustomObject]@{ Text = "$Object"; Color = "$ForegroundColor"; NoNewline = [bool]$NoNewline }) }
    Mock Get-ConsoleWidth { 80 }

    # Lines of the console, joining the calls made with -NoNewline
    function Get-TestConsoleLines {
      $lines = New-Object System.Collections.Generic.List[string]
      $current = ''
      foreach ($call in $script:TestHostOutput) {
        $current += $call.Text
        if (-not $call.NoNewline) { $lines.Add($current); $current = '' }
      }
      return , $lines.ToArray()
    }

    # Lines written to the CSV file (without the trailing empty line)
    function Get-TestCsvLines {
      return , @($script:TestCsvWriter.ToString() -split "`r?`n" | Where-Object { $_ -ne '' })
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  BeforeEach {
    # A clean state also recalculates the console layout with the mocked width
    Reset-WinEnsState
    $script:TestHostOutput = New-Object System.Collections.Generic.List[object]
    $script:Config = [PSCustomObject]@{ AsciiOutput = $false; CsvDelimiter = ';'; SaveResultsAsCSV = $false }
  }

  Describe 'ASCII output' {
    It 'follows AsciiOutput when it is <Value>' -ForEach @(
      @{ Value = $true; Expected = $true }
      @{ Value = $false; Expected = $false }
      @{ Value = 'true'; Expected = $true }
      @{ Value = 'false'; Expected = $false }
    ) {
      $script:Config = [PSCustomObject]@{ AsciiOutput = $Value }
      Test-AsciiOutput | Should -Be $Expected
    }

    It "uses the console host with 'auto' and before the configuration is loaded" {
      Mock Test-UnicodeConsoleHost { $true }
      $script:Config = [PSCustomObject]@{ AsciiOutput = 'auto' }
      Test-AsciiOutput | Should -BeFalse
      $script:Config = $null
      Test-AsciiOutput | Should -BeFalse
      Mock Test-UnicodeConsoleHost { $false }
      Test-AsciiOutput | Should -BeTrue
    }

    It 'recognises Windows Terminal and the classic console' {
      $saved = @{ WT_SESSION = $env:WT_SESSION; TERM_PROGRAM = $env:TERM_PROGRAM; ConEmuANSI = $env:ConEmuANSI }
      try {
        $env:WT_SESSION = $null; $env:TERM_PROGRAM = $null; $env:ConEmuANSI = $null
        Mock Get-Host { [PSCustomObject]@{ Name = 'ConsoleHost' } }
        Test-UnicodeConsoleHost | Should -BeFalse
        $env:WT_SESSION = 'abc'
        Test-UnicodeConsoleHost | Should -BeTrue
      }
      finally {
        $env:WT_SESSION = $saved.WT_SESSION; $env:TERM_PROGRAM = $saved.TERM_PROGRAM; $env:ConEmuANSI = $saved.ConEmuANSI
      }
    }

    It 'prints text labels and ASCII borders in ASCII mode' {
      $script:Config = [PSCustomObject]@{ AsciiOutput = $true }
      Show-Warning 'aviso'
      Show-Error 'fallo'
      Show-Header3Lines 'TITULO'
      $text = (Get-TestConsoleLines) -join "`n"
      $text | Should -Match '\[AVISO\] aviso'
      $text | Should -Match '\[ERROR\] fallo'
      $text | Should -Not -Match '[^\x00-\x7F]'
    }

    It 'prints the symbols when AsciiOutput is false' {
      Show-Success 'hecho'
      (Get-TestConsoleLines)[0] | Should -Be ' ✔ hecho'
    }
  }

  Describe 'Headers' {
    It 'never fill the whole window: every line is at most MaxLineLength characters (<Case>)' -ForEach @(
      @{ Case = 'three lines' }
      @{ Case = 'one line' }
      @{ Case = 'table header' }
    ) {
      switch ($Case) {
        'three lines' { Show-Header3Lines 'PERFIL MEDIA ESTANDAR' }
        'one line' { Show-Header1Line 'op.acc.5' }
        'table header' { Show-TableHeader }
      }
      # Assigned first: the helper returns its lines as one object, which Where-Object would not enumerate
      $consoleLines = Get-TestConsoleLines
      $lines = @($consoleLines | Where-Object { $_ -ne '' })
      $lines.Count | Should -BeGreaterThan 0
      foreach ($line in $lines) { $line.Length | Should -BeLessOrEqual 80 }
    }

    It 'names the columns of the results table in Spanish' {
      Show-TableHeader
      $header = (Get-TestConsoleLines)[1]
      $header | Should -Match '^Política\s'
      $header | Should -Match '│ Esperado\s'
      $header | Should -Match '│ Actual'
    }
  }

  Describe 'Show-TableRow' {
    BeforeEach {
      $meta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.acc.5'; ExpectedValue = 1; CurrentValue = 1 }
    }

    It 'takes the result only from -ValidValue, never from values that look equal' {
      Show-TableRow -PolicyName 'Descripción' -ExpectedValue 'a' -CurrentValue 'a' -PolicyMeta $meta
      $script:TestHostOutput[0].Text | Should -Be '✖ '
      $script:TestHostOutput[0].Color | Should -Be 'Red'
    }

    It 'shows a compliant policy in green' {
      Show-TableRow -PolicyName 'Descripción' -ExpectedValue 1 -CurrentValue 1 -ValidValue -PolicyMeta $meta
      $script:TestHostOutput[0].Text | Should -Be '✔ '
      $script:TestHostOutput[0].Color | Should -Be 'Green'
    }

    It 'shows a label instead of the generic text of a NotEmpty policy, and reports it' {
      $meta | Add-Member -NotePropertyName ComparisonMethod -NotePropertyValue 'NotEmpty'
      Show-TableRow -PolicyName 'Aviso legal' -ExpectedValue ('x' * 400) -CurrentValue 'Texto de la organización' -ValidValue -PolicyMeta $meta
      $meta.ReportedExpected | Should -Be '(cualquier texto no vacío)'
      $meta.ReportedCurrent | Should -Be 'Texto de la organización'
      ((Get-TestConsoleLines) -join '') | Should -Not -Match 'xxxxxxxxxx'
    }

    It 'shows a justified exception, with its justification, instead of a failure' {
      $meta | Add-Member -NotePropertyName Exception -NotePropertyValue ([PSCustomObject]@{ Justification = 'Aplicación heredada'; ApprovedBy = 'CISO'; Date = '2026-01-01'; HasValue = $false; Value = $null })
      Show-TableRow -PolicyName 'Descripción' -ExpectedValue 1 -CurrentValue 0 -PolicyMeta $meta
      $script:TestHostOutput[0].Color | Should -Be 'Cyan'
      ((Get-TestConsoleLines) -join "`n") | Should -Match 'Excepción justificada: Aplicación heredada'
    }

    It 'explains a policy that does not apply to the computer' {
      $meta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue 'Sin efecto en equipo independiente'
      Show-TableRow -PolicyName 'Descripción' -ExpectedValue 1 -CurrentValue 0 -ValidValue -PolicyMeta $meta
      ((Get-TestConsoleLines) -join "`n") | Should -Match 'No aplica: Sin efecto en equipo independiente'
    }

    It 'uses the $PolicyMeta of the caller when -PolicyMeta is not passed' {
      $PolicyMeta = $meta
      Show-TableRow -PolicyName 'Descripción' -ExpectedValue 1 -CurrentValue 2
      $meta.ReportedCurrent | Should -Be 2
    }
  }

  Describe 'CSV file of results' {
    BeforeEach {
      $script:TestCsvWriter = New-Object System.IO.StringWriter
      $script:ResultsWriter = $script:TestCsvWriter
      $script:Config = [PSCustomObject]@{
        AsciiOutput      = $false
        CsvDelimiter     = ';'
        SaveResultsAsCSV = $true
        ScriptsEnabled   = @{ P = @{ G = @{ Pol_A = $true; Pol_B = $false } } }
      }
      $script:Info = [PSCustomObject]@{ Profile = [PSCustomObject]@{ Name = 'P' } }
      $GroupName = 'G'
      $PolicyInfo = [PSCustomObject]@{ Name = 'Pol_A' }
      $meta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.acc.5' }
    }

    AfterEach {
      $script:TestCsvWriter.Dispose()
      Reset-WinEnsState
    }

    It 'has a header with the same delimiter and number of columns as the rows' {
      $script:ResultsWriter.WriteLine((Get-ResultsCsvHeader))
      Show-TableRow -PolicyName 'Longitud mínima' -ExpectedValue 14 -CurrentValue 8 -PolicyMeta $meta
      $lines = Get-TestCsvLines
      $lines[0] | Should -Be '"Grupo";"Política";"Medida ENS";"Descripción";"Esperado";"Actual";"Correcto";"Estado";"Habilitada";"Justificación"'
      ($lines[1] -split '";"').Count | Should -Be (($lines[0] -split '";"').Count)
      $lines[1] | Should -Be '"G";"Pol_A";"op.acc.5";"Longitud mínima";"14";"8";"No";"No conforme";"Sí";""'
    }

    It "writes 'Sí' for a compliant policy and whether it is enabled in the configuration" {
      $PolicyInfo = [PSCustomObject]@{ Name = 'Pol_B' }
      Show-TableRow -PolicyName 'D' -ExpectedValue 1 -CurrentValue 1 -ValidValue -PolicyMeta $meta
      $fields = (Get-TestCsvLines)[0] -split ';'
      $fields[6] | Should -Be '"Sí"'
      $fields[7] | Should -Be '"Correcto"'
      $fields[8] | Should -Be '"No"'
    }

    It 'neutralises values that a spreadsheet would run as formulas, but keeps numbers' {
      Show-TableRow -PolicyName '=HYPERLINK("http://x")' -ExpectedValue '-1' -CurrentValue '@SUM(A1)' -PolicyMeta $meta
      $line = (Get-TestCsvLines)[0]
      $line | Should -Match ([regex]::Escape('"''=HYPERLINK(""http://x"")"'))
      $line | Should -Match ([regex]::Escape(';"-1";'))
      $line | Should -Match ([regex]::Escape('"''@SUM(A1)"'))
    }

    It 'records exceptions and alternative values with their justification' {
      $meta | Add-Member -NotePropertyName Exception -NotePropertyValue ([PSCustomObject]@{ Justification = 'Motivo'; ApprovedBy = ''; Date = '2026-01-01'; HasValue = $true; Value = 10 })
      Show-TableRow -PolicyName 'D' -ExpectedValue 10 -CurrentValue 10 -ValidValue -PolicyMeta $meta
      $fields = (Get-TestCsvLines)[0] -split ';'
      $fields[7] | Should -Be '"Excepción (valor alternativo)"'
      $fields[9] | Should -Be '"Motivo"'
    }

    It "does not write a justified exception as 'No' in the Correcto column" {
      $meta | Add-Member -NotePropertyName Exception -NotePropertyValue ([PSCustomObject]@{ Justification = 'Motivo'; ApprovedBy = ''; Date = '2026-01-01'; HasValue = $false; Value = $null })
      Show-TableRow -PolicyName 'D' -ExpectedValue 1 -CurrentValue 0 -PolicyMeta $meta
      $fields = (Get-TestCsvLines)[0] -split ';'
      $fields[6] | Should -Be '""'
      $fields[7] | Should -Be '"Excepción justificada"'
      $fields[9] | Should -Be '"Motivo"'
    }

    It 'marks the policies that need a restart while the restart is pending' {
      $meta | Add-Member -NotePropertyName RequiresRestart -NotePropertyValue $true
      $script:Info | Add-Member -NotePropertyName PendingRestart -NotePropertyValue ([PSCustomObject]@{ TimeUtc = [DateTime]::UtcNow; ProfileName = 'P'; Action = 'Set' })
      Show-TableRow -PolicyName 'D' -ExpectedValue 1 -CurrentValue 1 -ValidValue -PolicyMeta $meta
      ((Get-TestCsvLines)[0] -split ';')[7] | Should -Be '"Correcto (pendiente de reinicio)"'
    }

    It "uses the list separator of the regional settings with 'auto'" {
      $script:Config.CsvDelimiter = 'auto'
      Mock Get-Culture { [PSCustomObject]@{ TextInfo = [PSCustomObject]@{ ListSeparator = '|' } } }
      Get-CsvDelimiter | Should -Be '|'
      Get-ResultsCsvHeader | Should -Match '^"Grupo"\|"Política"\|'
    }

    It 'falls back to a comma when the regional list separator cannot be used' {
      $script:Config.CsvDelimiter = 'auto'
      Mock Get-Culture { [PSCustomObject]@{ TextInfo = [PSCustomObject]@{ ListSeparator = ';;' } } }
      Get-CsvDelimiter | Should -Be ','
    }

    It 'adds a row for every policy that printed no row, with whether it is enabled' {
      $script:GroupMetaStore = [ordered]@{
        'G' = [PSCustomObject]@{ GroupInfo = [PSCustomObject]@{ Name = 'G'; Status = 'Completed'; Policies = @(
              [PSCustomObject]@{ Name = 'Pol_A'; Status = 'Completed' }
              [PSCustomObject]@{ Name = 'Pol_B'; Status = 'Skipped' }
            )
          }
        }
      }
      $script:PolicyMetaStore = [ordered]@{ 'G' = [ordered]@{ 'Pol_A' = [PSCustomObject]@{ Name = 'Pol_A'; ExpectedValue = 1; ReportedExpected = 1 } } }
      $none = Join-Path $TestDrive 'none'
      Write-UncheckedPolicyCsvRows -ProfileName 'P' -ProfilePath $none -CatalogPath $none
      $lines = Get-TestCsvLines
      $lines.Count | Should -Be 1
      $lines[0] | Should -Be '"G";"Pol_B";"";"";"N/A";"";"";"No comprobada";"No";""'
    }

    It 'doubles the quotes inside a field and writes empty values as empty fields' {
      ConvertTo-CsvField 'a"b' | Should -Be '"a""b"'
      ConvertTo-CsvField $null | Should -Be '""'
      ConvertTo-CsvBoolean $null | Should -Be ''
    }
  }

  Describe 'Get-PolicyResult' {
    It 'returns <Code> for <Case>' -ForEach @(
      @{ Case = 'a compliant policy'; Meta = [PSCustomObject]@{}; Checked = $true; Valid = $true; Code = 'Compliant'; Label = 'Correcto' }
      @{ Case = 'a non-compliant policy'; Meta = [PSCustomObject]@{}; Checked = $true; Valid = $false; Code = 'NonCompliant'; Label = 'No conforme' }
      @{ Case = 'a policy that was not checked'; Meta = $null; Checked = $false; Valid = $false; Code = 'NotChecked'; Label = 'No comprobada' }
      @{ Case = 'a justified exception, checked or not'; Meta = [PSCustomObject]@{ Exception = [PSCustomObject]@{ Justification = 'J'; HasValue = $false } }; Checked = $false; Valid = $false; Code = 'Exception'; Label = 'Excepción justificada' }
      @{ Case = 'an alternative value that is not met'; Meta = [PSCustomObject]@{ Exception = [PSCustomObject]@{ Justification = 'J'; HasValue = $true; Value = 1 } }; Checked = $true; Valid = $false; Code = 'NonCompliant'; Label = 'No conforme (valor alternativo)' }
      @{ Case = 'a policy that does not apply, before an exception'; Meta = [PSCustomObject]@{ NotApplicable = 'No instalado'; Exception = [PSCustomObject]@{ Justification = 'J'; HasValue = $false } }; Checked = $true; Valid = $true; Code = 'NotApplicable'; Label = 'No aplica' }
    ) {
      $result = Get-PolicyResult -PolicyMeta $Meta -Checked $Checked -IsValid $Valid
      $result.Code | Should -Be $Code
      $result.Label | Should -Be $Label
    }
  }

  Describe 'Log lines' {
    It 'start with an ISO 8601 time with the offset from UTC' {
      $writer = New-Object System.IO.StringWriter
      $script:LogWriter = $writer
      try {
        Show-Info 'mensaje de prueba' -NoConsole
        Show-Warning 'aviso de prueba' -NoConsole
      }
      finally {
        $script:LogWriter = $null
      }
      $lines = @($writer.ToString() -split "`r?`n" | Where-Object { $_ })
      $lines[0] | Should -Match '^\[\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}[+-]\d{2}:\d{2}\] \[INFO\] mensaje de prueba$'
      $lines[1] | Should -Match '^\[\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}[+-]\d{2}:\d{2}\] \[WARNING\] aviso de prueba$'
    }
  }

  Describe 'Values of the policy types added in 3.0.0' {
    BeforeEach {
      $script:TestCsvWriter = New-Object System.IO.StringWriter
      $script:ResultsWriter = $script:TestCsvWriter
      $script:Config = [PSCustomObject]@{
        AsciiOutput      = $false
        CsvDelimiter     = ';'
        SaveResultsAsCSV = $true
        ScriptsEnabled   = @{ P = @{ G = @{ Pol_A = $true } } }
      }
      $script:Info = [PSCustomObject]@{ Profile = [PSCustomObject]@{ Name = 'P' } }
      $GroupName = 'G'
      $PolicyInfo = [PSCustomObject]@{ Name = 'Pol_A' }
    }

    AfterEach {
      $script:TestCsvWriter.Dispose()
      Reset-WinEnsState
    }

    It 'shows the settings of an audit subcategory in Spanish' {
      $auditMeta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.exp.8'; Type = 'AuditSubcategory'; ComparisonMethod = 'AuditSetting' }
      Show-TableRow -PolicyName 'Inicio de sesión' -ExpectedValue 'SuccessAndFailure' -CurrentValue 'Success' -PolicyMeta $auditMeta
      $auditMeta.ReportedExpected | Should -Be 'Aciertos y errores'
      $auditMeta.ReportedCurrent | Should -Be 'Aciertos'
      (Get-TestCsvLines)[0] | Should -Be '"G";"Pol_A";"op.exp.8";"Inicio de sesión";"Aciertos y errores";"Aciertos";"No";"No conforme";"Sí";""'
    }

    It 'shows the components that must be absent and the ones that are present' {
      $appsMeta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.exp.2'; Type = 'WindowsComponent'; ComparisonMethod = 'Absent' }
      Show-TableRow -PolicyName 'Noticias' -ExpectedValue 'Absent' -CurrentValue ([string[]]@('Microsoft.BingNews', 'Microsoft.BingWeather')) -PolicyMeta $appsMeta
      $appsMeta.ReportedExpected | Should -Be '(ninguno)'
      @($appsMeta.ReportedCurrent) | Should -Be @('Microsoft.BingNews', 'Microsoft.BingWeather')
      (Get-TestCsvLines)[0] | Should -BeLike '*"(ninguno)";"Microsoft.BingNews, Microsoft.BingWeather";"No"*'
    }

    It 'shows an empty list of components as none' {
      $appsMeta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.exp.2'; Type = 'WindowsComponent'; ComparisonMethod = 'Absent' }
      Show-TableRow -PolicyName 'Noticias' -ExpectedValue 'Absent' -CurrentValue ([string[]]@()) -ValidValue -PolicyMeta $appsMeta
      (Get-TestCsvLines)[0] | Should -BeLike '*"(ninguno)";"(ninguno)";"Sí"*'
    }

    It 'shows the keep list of optional features' {
      $featureMeta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.exp.2'; Type = 'WindowsComponent'; ComparisonMethod = 'KeepOnly' }
      Show-TableRow -PolicyName 'Características' -ExpectedValue @('NetFx4-AdvSrvs') -CurrentValue @('NetFx4-AdvSrvs', 'SMB1Protocol') -PolicyMeta $featureMeta
      (Get-TestCsvLines)[0] | Should -BeLike '*"Solo: NetFx4-AdvSrvs";"NetFx4-AdvSrvs, SMB1Protocol"*'
    }

    It 'shows the DACL of a file as it is' {
      $aclMeta = [PSCustomObject]@{ Name = 'Pol_A'; EnsMeasure = 'op.acc.4'; Type = 'FileSecurity'; ComparisonMethod = 'SecurityDescriptor' }
      Show-TableRow -PolicyName 'at.exe' -ExpectedValue 'D:PAR(A;;FA;;;SY)' -CurrentValue 'D:PAI(A;;FA;;;SY)(A;;FA;;;BA)' -PolicyMeta $aclMeta
      $aclMeta.ReportedExpected | Should -Be 'D:PAR(A;;FA;;;SY)'
      $aclMeta.ReportedCurrent | Should -Be 'D:PAI(A;;FA;;;SY)(A;;FA;;;BA)'
    }
  }
}
}
