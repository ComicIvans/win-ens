###############################################################################
# Evidence.Tests.ps1
# Pester 5+ tests for the evidence report of a profile check. Everything is
# written to the Pester TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState
    $commitA = 'a' * 40
    $commitB = 'b' * 40
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Get-WinEnsCommit' {
    It 'reads the commit of a branch from its ref file' {
      $root = Join-Path $TestDrive 'loose'
      New-Item -ItemType Directory -Path (Join-Path $root '.git\refs\heads\feature') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $root '.git\HEAD') -Value 'ref: refs/heads/feature/x'
      Set-Content -LiteralPath (Join-Path $root '.git\refs\heads\feature\x') -Value $commitA
      Get-WinEnsCommit -RootPath $root | Should -Be $commitA
    }

    It 'reads the commit of a branch from packed-refs' {
      $root = Join-Path $TestDrive 'packed'
      New-Item -ItemType Directory -Path (Join-Path $root '.git') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $root '.git\HEAD') -Value 'ref: refs/heads/master'
      Set-Content -LiteralPath (Join-Path $root '.git\packed-refs') -Value @('# pack-refs with: peeled fully-peeled sorted', "$commitB refs/heads/other", "$commitA refs/heads/master")
      Get-WinEnsCommit -RootPath $root | Should -Be $commitA
    }

    It 'reads a detached HEAD' {
      $root = Join-Path $TestDrive 'detached'
      New-Item -ItemType Directory -Path (Join-Path $root '.git') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $root '.git\HEAD') -Value $commitB
      Get-WinEnsCommit -RootPath $root | Should -Be $commitB
    }

    It 'returns $null outside a git clone or with an invalid HEAD' {
      Get-WinEnsCommit -RootPath (Join-Path $TestDrive 'none') | Should -BeNullOrEmpty
      $root = Join-Path $TestDrive 'invalid'
      New-Item -ItemType Directory -Path (Join-Path $root '.git') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $root '.git\HEAD') -Value 'ref: ../../outside'
      Get-WinEnsCommit -RootPath $root | Should -BeNullOrEmpty
    }
  }

  Describe 'Get-ProfileFingerprint' {
    BeforeEach {
      $profilePath = Join-Path $TestDrive "profile$([guid]::NewGuid())"
      New-Item -ItemType Directory -Path (Join-Path $profilePath 'G1') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $profilePath 'profile.manifest.json') -Value '{}'
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\P1.ps1') -Value 'one'
    }

    It 'is stable and changes when a policy changes' {
      $first = Get-ProfileFingerprint -ProfilePath $profilePath
      $first | Should -Match '\A[0-9A-F]{64}\z'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Be $first
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\P1.ps1') -Value 'two'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Not -Be $first
    }

    It 'changes when a policy is renamed and ignores other files' {
      $first = Get-ProfileFingerprint -ProfilePath $profilePath
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\notes.txt') -Value 'x'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Be $first
      Rename-Item -LiteralPath (Join-Path $profilePath 'G1\P1.ps1') -NewName 'P2.ps1'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Not -Be $first
    }

    It 'does not depend on the BOM, the line endings or the format of the manifest' {
      $policy = Join-Path $profilePath 'G1\P1.ps1'
      $manifest = Join-Path $profilePath 'profile.manifest.json'
      [System.IO.File]::WriteAllText($policy, "line 1`nline 2`n", [System.Text.UTF8Encoding]::new($false))
      [System.IO.File]::WriteAllText($manifest, '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB23","Category":"MEDIA","Information":"Estándar"},"Groups":[{"Name":"G1","Policies":["P1"]}]}', [System.Text.UTF8Encoding]::new($false))
      $first = Get-ProfileFingerprint -ProfilePath $profilePath
      [System.IO.File]::WriteAllText($policy, "line 1`r`nline 2`r`n", [System.Text.UTF8Encoding]::new($true))
      [System.IO.File]::WriteAllText($manifest, "{`r`n    `"Name`":  `"P`",`r`n    `"Baseline`":  { `"Guide`": `"CCN-STIC-599AB23`", `"Category`": `"MEDIA`", `"Information`": `"Estándar`" },`r`n    `"Groups`":  [ { `"Name`": `"G1`", `"Policies`": [ `"P1`" ] } ]`r`n}", [System.Text.UTF8Encoding]::new($true))
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Be $first
    }

    It 'does not depend on the regional settings' {
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\ch.ps1') -Value 'one'
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\cz.ps1') -Value 'two'
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\d.ps1') -Value 'three'
      $culture = [System.Threading.Thread]::CurrentThread.CurrentCulture
      try {
        $first = Get-ProfileFingerprint -ProfilePath $profilePath
        [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::GetCultureInfo('cs-CZ')
        Get-ProfileFingerprint -ProfilePath $profilePath | Should -Be $first
      }
      finally { [System.Threading.Thread]::CurrentThread.CurrentCulture = $culture }
    }

    It 'covers the policies taken from the catalog and which file defines each one' {
      $tool = Join-Path $TestDrive "tool$([guid]::NewGuid())"
      $catalog = Join-Path $tool 'Policies'
      $own = Join-Path $tool 'Profiles\P'
      New-Item -ItemType Directory -Path (Join-Path $catalog 'G2'), $own -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $catalog 'G2\C1.ps1') -Value 'shared'
      Set-Content -LiteralPath (Join-Path $catalog 'G2\Unused.ps1') -Value 'unused'
      Set-Content -LiteralPath (Join-Path $own 'profile.manifest.json') -Value '{"Name":"P","Groups":[{"Name":"G2","Policies":["C1"]}]}'
      $first = Get-ProfileFingerprint -ProfilePath $own
      # A policy of the catalog that the profile does not use does not count
      Set-Content -LiteralPath (Join-Path $catalog 'G2\Unused.ps1') -Value 'changed'
      Get-ProfileFingerprint -ProfilePath $own | Should -Be $first
      # A change in a policy of the catalog that the profile uses does
      Set-Content -LiteralPath (Join-Path $catalog 'G2\C1.ps1') -Value 'shared 2'
      $second = Get-ProfileFingerprint -ProfilePath $own
      $second | Should -Not -Be $first
      # Replacing it with a file of the profile, even with the same content, too
      New-Item -ItemType Directory -Path (Join-Path $own 'G2') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $own 'G2\C1.ps1') -Value 'shared 2'
      Get-ProfileFingerprint -ProfilePath $own | Should -Not -Be $second
    }

    It 'changes when the order or the guide of the manifest changes' {
      $manifest = Join-Path $profilePath 'profile.manifest.json'
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\P2.ps1') -Value 'two'
      Set-Content -LiteralPath $manifest -Value '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB23","Category":"MEDIA","Information":"X"},"Groups":[{"Name":"G1","Policies":["P1","P2"]}]}'
      $first = Get-ProfileFingerprint -ProfilePath $profilePath
      Set-Content -LiteralPath $manifest -Value '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB23","Category":"MEDIA","Information":"X"},"Groups":[{"Name":"G1","Policies":["P2","P1"]}]}'
      $second = Get-ProfileFingerprint -ProfilePath $profilePath
      $second | Should -Not -Be $first
      Set-Content -LiteralPath $manifest -Value '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB25","Category":"MEDIA","Information":"X"},"Groups":[{"Name":"G1","Policies":["P2","P1"]}]}'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Not -Be $second
    }
  }

  Describe 'New-EvidenceReport and Save-EvidenceReport' {
    BeforeEach {
      $groupInfo = [PSCustomObject]@{ Name = 'OP_EXP_8'; Status = 'Completed'; Policies = @(
          [PSCustomObject]@{ Name = 'Audit_A'; Status = 'Compliant' }
          [PSCustomObject]@{ Name = 'Audit_B'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Audit_C'; Status = 'Aborted' }
          [PSCustomObject]@{ Name = 'Audit_D'; Status = 'Skipped' }
        )
      }
      $script:GroupMetaStore = [ordered]@{
        'OP_EXP_8' = [PSCustomObject]@{ GroupInfo = $groupInfo }
        'SVCS'     = [PSCustomObject]@{ GroupInfo = [PSCustomObject]@{ Name = 'SVCS'; Status = 'Skipped'; Policies = @() } }
      }
      $script:PolicyMetaStore = [ordered]@{ 'OP_EXP_8' = [ordered]@{
          'Audit_A' = [PSCustomObject]@{ Description = 'A'; EnsMeasure = 'op.exp.8'; ExpectedValue = 3; CurrentValue = 3; IsValid = $true; Initialized = $true }
          'Audit_B' = [PSCustomObject]@{ Description = 'B'; EnsMeasure = 'op.exp.8'; ExpectedValue = @('x', 'y'); CurrentValue = $null; IsValid = $false; Initialized = $true }
          'Audit_C' = [PSCustomObject]@{ Description = 'C'; ExpectedValue = 1; CurrentValue = $null; IsValid = $false; Initialized = $false }
        }
      }
      $script:Info = [PSCustomObject]@{
        Action        = 'Test'
        MachineId     = 'machine'
        Profile       = [PSCustomObject]@{ Baseline = [PSCustomObject]@{ Guide = 'CCN-STIC-599AB23'; Category = 'MEDIA'; Information = 'Estándar' } }
        ManualActions = @([PSCustomObject]@{ Group = 'OP_EXP_8'; Policy = 'Audit_B'; Reason = 'manual' })
        Error         = ''
        System        = $null
      }
      $profilePath = Join-Path $TestDrive 'P'
      New-Item -ItemType Directory -Path $profilePath -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $profilePath 'profile.manifest.json') -Value '{}'
    }

    AfterEach {
      Reset-WinEnsState
    }

    It 'records every policy with its ENS measure and result' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.Profile | Should -Be 'P'
      $report.Baseline.Guide | Should -Be 'CCN-STIC-599AB23'
      $report.Policies.Count | Should -Be 4
      $report.Policies[0].EnsMeasure | Should -Be 'op.exp.8'
      $report.Policies[0].Compliant | Should -BeTrue
      $report.Policies[1].Expected | Should -Be @('x', 'y')
      $report.Policies[1].Compliant | Should -BeFalse
      $report.Policies[1].ManualAction | Should -Be 'manual'
      $report.Policies[2].Compliant | Should -BeNullOrEmpty
      $report.Policies[2].EnsMeasure | Should -BeNullOrEmpty
      $report.Policies[3].Policy | Should -Be 'Audit_D'
      $report.Policies[3].Compliant | Should -BeNullOrEmpty
      $report.Policies[3].Status | Should -Be 'Skipped'
      $report.SkippedGroups | Should -Be @('SVCS')
      $report.Summary.Checked | Should -Be 2
      $report.Summary.Compliant | Should -Be 1
      $report.Summary.NonCompliant | Should -Be 1
      $report.Summary.NotChecked | Should -Be 2
      $report.Summary.SkippedGroups | Should -Be 1
      $report.Summary.ManualActions | Should -Be 1
      $report.Operator.Sid | Should -Match '\AS-1-'
      $report.Tool.ProfileFingerprint | Should -Match '\A[0-9A-F]{64}\z'
      [datetimeoffset]::Parse($report.Date) | Should -Not -BeNullOrEmpty
    }

    It 'records the manual action that a non-compliant policy requires, although a check does not register it' {
      $script:Info.ManualActions = @()
      $meta = $script:PolicyMetaStore['OP_EXP_8']['Audit_B']
      $meta | Add-Member -NotePropertyName RequiresManualAction -NotePropertyValue $true -Force
      $meta | Add-Member -NotePropertyName ManualActionReason -NotePropertyValue 'Activa el antivirus.' -Force
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.Policies[1].ManualAction | Should -Be 'Activa el antivirus.'
      $report.Policies[0].ManualAction | Should -BeNullOrEmpty
    }

    It 'records the values shown in the results table, which custom policies do not keep in their metadata' {
      $meta = $script:PolicyMetaStore['OP_EXP_8']['Audit_A']
      $meta | Add-Member -NotePropertyName ReportedExpected -NotePropertyValue 'Activado' -Force
      $meta | Add-Member -NotePropertyName ReportedCurrent -NotePropertyValue @('Desactivado') -Force
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.Policies[0].Expected | Should -Be 'Activado'
      $report.Policies[0].Current | Should -Be @('Desactivado')
    }

    It 'writes the report as JSON without BOM and a sha256sum file that matches it' {
      $path = Join-Path $TestDrive 'report.json'
      Save-EvidenceReport -Report (New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath) -Path $path | Should -Be $path
      $bytes = [System.IO.File]::ReadAllBytes($path)
      ($bytes[0] -eq 0xEF) | Should -BeFalse
      $json = [System.IO.File]::ReadAllText($path) | ConvertFrom-Json
      $json.Policies.Count | Should -Be 4
      $json.Baseline.Information | Should -Be 'Estándar'
      $line = [System.IO.File]::ReadAllText("$path.sha256").Trim()
      $line | Should -Be "$((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant())  report.json"
    }
  }

  Describe 'Edition of the reference guide in the fingerprint' {
    It 'changes the fingerprint when the manifest records the edition of the guide' {
      $profilePath = Join-Path $TestDrive "edition$([guid]::NewGuid())"
      New-Item -ItemType Directory -Path (Join-Path $profilePath 'G1') -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $profilePath 'G1\P1.ps1') -Value 'one'
      $manifest = Join-Path $profilePath 'profile.manifest.json'
      Set-Content -LiteralPath $manifest -Value '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB25","Category":"MEDIA","Information":"X"},"Groups":[{"Name":"G1","Policies":["P1"]}]}'
      $first = Get-ProfileFingerprint -ProfilePath $profilePath
      Set-Content -LiteralPath $manifest -Value '{"Name":"P","Baseline":{"Guide":"CCN-STIC-599AB25","Category":"MEDIA","Information":"X","Edition":"2025"},"Groups":[{"Name":"G1","Policies":["P1"]}]}'
      Get-ProfileFingerprint -ProfilePath $profilePath | Should -Not -Be $first
    }
  }

  Describe 'Exceptions, configuration, scope and summary of the evidence report' {
    BeforeEach {
      $exception = [PSCustomObject]@{ Justification = 'Aplicación heredada'; ApprovedBy = 'Responsable de Seguridad'; Date = [DateTime]'2026-03-01'; HasValue = $false; Value = $null }
      $alternative = [PSCustomObject]@{ Justification = 'Valor acordado'; ApprovedBy = ''; Date = '2026-04-01'; HasValue = $true; Value = 10 }
      $groupInfo = [PSCustomObject]@{ Name = 'G'; Status = 'Completed'; Policies = @(
          [PSCustomObject]@{ Name = 'Ok'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Bad'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Exc'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Alt'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Na'; Status = 'NotApplicable' }
          [PSCustomObject]@{ Name = 'Legal'; Status = 'Completed' }
        )
      }
      $script:GroupMetaStore = [ordered]@{ 'G' = [PSCustomObject]@{ GroupInfo = $groupInfo } }
      $script:PolicyMetaStore = [ordered]@{ 'G' = [ordered]@{
          'Ok'    = [PSCustomObject]@{ Description = 'Ok'; EnsMeasure = 'op.acc.5'; ExpectedValue = 1; CurrentValue = 1; IsValid = $true; Initialized = $true; RequiresRestart = $true; Exception = $null; NotApplicable = $null }
          'Bad'   = [PSCustomObject]@{ Description = 'Bad'; EnsMeasure = 'op.acc.5'; ExpectedValue = 1; CurrentValue = 0; IsValid = $false; Initialized = $true; RequiresRestart = $false; Exception = $null; NotApplicable = $null }
          'Exc'   = [PSCustomObject]@{ Description = 'Exc'; EnsMeasure = 'op.exp.2'; ExpectedValue = 1; CurrentValue = 0; IsValid = $false; Initialized = $true; RequiresRestart = $false; Exception = $exception; NotApplicable = $null }
          'Alt'   = [PSCustomObject]@{ Description = 'Alt'; EnsMeasure = 'op.exp.2'; ExpectedValue = 10; CurrentValue = 10; IsValid = $true; Initialized = $true; RequiresRestart = $false; Exception = $alternative; NotApplicable = $null }
          'Na'    = [PSCustomObject]@{ Description = 'Na'; ExpectedValue = 'Disabled'; CurrentValue = 'No instalado'; IsValid = $true; Initialized = $true; RequiresRestart = $true; Exception = $null; NotApplicable = 'No instalado' }
          'Legal' = [PSCustomObject]@{ Description = 'Legal'; EnsMeasure = 'mp.eq.2'; ExpectedValue = 'Texto genérico'; ComparisonMethod = 'NotEmpty'; CurrentValue = 'Texto'; IsValid = $true; Initialized = $true; RequiresRestart = $false; Exception = $null; NotApplicable = $null }
        }
      }
      $script:Config = [PSCustomObject]@{ ScriptsEnabled = @{ P = @{ G = @{ Ok = $true; Bad = $false; Exc = $true; Alt = $true; Na = $true } } } }
      $script:Info = [PSCustomObject]@{
        Action         = 'Test'
        MachineId      = 'machine'
        ComputerName   = 'PC-01'
        Operator       = [PSCustomObject]@{ Name = 'DOM\operador'; Sid = 'S-1-5-21-1-2-3-1001' }
        StartTime      = '2026-12-09T10:00:00.0000000+01:00'
        Profile        = [PSCustomObject]@{ Name = 'P'; Baseline = [PSCustomObject]@{ Guide = 'CCN-STIC-599AB25'; Category = 'MEDIA'; Information = 'Estándar'; Edition = '2025' } }
        ManualActions  = @()
        Error          = @()
        NotConfigured  = @('G/Legal')
        PendingRestart = [PSCustomObject]@{ TimeUtc = [DateTime]::SpecifyKind([DateTime]'2026-12-09 08:00:00', [DateTimeKind]::Utc); ProfileName = 'P'; Action = 'Set' }
        System         = $null
      }
      $profilePath = Join-Path $TestDrive 'P'
      New-Item -ItemType Directory -Path $profilePath -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $profilePath 'profile.manifest.json') -Value '{}'
    }

    AfterEach {
      Reset-WinEnsState
    }

    It 'reports each result, justified exceptions apart from the policies that do not comply' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $byName = @{}
      foreach ($policy in $report.Policies) { $byName[$policy.Policy] = $policy }
      $byName['Ok'].Result | Should -Be 'Compliant'
      $byName['Bad'].Result | Should -Be 'NonCompliant'
      $byName['Exc'].Result | Should -Be 'Exception'
      $byName['Exc'].ResultLabel | Should -Be 'Excepción justificada'
      $byName['Exc'].Exception.Kind | Should -Be 'Justified'
      $byName['Exc'].Exception.Justification | Should -Be 'Aplicación heredada'
      $byName['Exc'].Exception.ApprovedBy | Should -Be 'Responsable de Seguridad'
      $byName['Exc'].Exception.Date | Should -Be '2026-03-01'
      $byName['Alt'].Result | Should -Be 'Compliant'
      $byName['Alt'].ResultLabel | Should -Be 'Excepción (valor alternativo)'
      $byName['Alt'].Exception.Kind | Should -Be 'AlternativeValue'
      $byName['Alt'].Exception.Value | Should -Be '10'
      $byName['Na'].Result | Should -Be 'NotApplicable'
      $byName['Na'].NotApplicable | Should -Be 'No instalado'
      $byName['Ok'].Exception | Should -BeNullOrEmpty
    }

    It 'shows a label instead of the generic text of a NotEmpty policy' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      ($report.Policies | Where-Object { $_.Policy -eq 'Legal' }).Expected | Should -Be '(cualquier texto no vacío)'
    }

    It 'records whether each policy is enabled in the configuration' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      ($report.Policies | Where-Object { $_.Policy -eq 'Ok' }).Enabled | Should -BeTrue
      ($report.Policies | Where-Object { $_.Policy -eq 'Bad' }).Enabled | Should -BeFalse
      ($report.Policies | Where-Object { $_.Policy -eq 'Legal' }).Enabled | Should -BeNullOrEmpty
      $report.Summary.Disabled | Should -Be 1
      $report.NotConfigured | Should -Be @('G/Legal')
      $report.Summary.NotConfigured | Should -Be 1
    }

    It 'has mutually exclusive counts and a summary by ENS measure' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $summary = $report.Summary
      $summary.Compliant | Should -Be 3
      $summary.NonCompliant | Should -Be 1
      $summary.Exceptions | Should -Be 1
      $summary.AlternativeValues | Should -Be 1
      $summary.NotApplicable | Should -Be 1
      $summary.NotChecked | Should -Be 0
      ($summary.Checked + $summary.Exceptions + $summary.NotApplicable + $summary.NotChecked) | Should -Be $summary.Policies
      @($summary.ByMeasure.Keys) | Should -Be @('(sin medida)', 'mp.eq.2', 'op.acc.5', 'op.exp.2')
      $summary.ByMeasure['op.acc.5'].Compliant | Should -Be 1
      $summary.ByMeasure['op.acc.5'].NonCompliant | Should -Be 1
      $summary.ByMeasure['op.exp.2'].Exceptions | Should -Be 1
      $summary.ByMeasure['op.exp.2'].Compliant | Should -Be 1
      $summary.ByMeasure['(sin medida)'].NotApplicable | Should -Be 1
    }

    It 'records the pending restart and the policies that may not be in effect yet' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.PendingRestart.ProfileName | Should -Be 'P'
      $report.PendingRestart.TimeUtc | Should -BeOfType [string]
      [datetimeoffset]::Parse($report.PendingRestart.TimeUtc) | Should -Not -BeNullOrEmpty
      ($report.Policies | Where-Object { $_.Policy -eq 'Ok' }).PendingRestart | Should -BeTrue
      ($report.Policies | Where-Object { $_.Policy -eq 'Bad' }).PendingRestart | Should -BeFalse
      $report.Summary.PendingRestart | Should -Be 2
    }

    It 'has no pending restart when the run information says so' {
      $script:Info.PendingRestart = $null
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.PendingRestart | Should -BeNullOrEmpty
      $report.Summary.PendingRestart | Should -Be 0
    }

    It 'states its scope with the guide and its edition, and that it does not accredit ENS conformity' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.Scope | Should -Match 'CCN-STIC-599AB25 \(edición 2025\)'
      $report.Scope | Should -Match 'No acredita la conformidad'
      $report.Baseline.Edition | Should -Be '2025'
    }

    It 'takes the computer and the operator from the run information' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.Computer.Name | Should -Be 'PC-01'
      $report.Operator.Name | Should -Be 'DOM\operador'
      $report.Operator.Sid | Should -Be 'S-1-5-21-1-2-3-1001'
      $report.StartTime | Should -Be '2026-12-09T10:00:00.0000000+01:00'
    }

    It 'can be written as JSON with every date as text' {
      $path = Join-Path $TestDrive 'exceptions.json'
      Save-EvidenceReport -Report (New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath) -Path $path | Out-Null
      $text = [System.IO.File]::ReadAllText($path)
      $text | Should -Not -Match '\\/Date\('
      ($text | ConvertFrom-Json).Summary.Exceptions | Should -Be 1
    }
  }

  Describe 'Policies that were not loaded' {
    BeforeEach {
      $tool = Join-Path $TestDrive "tool$([guid]::NewGuid())"
      $profilePath = Join-Path $tool 'Profiles\P'
      New-Item -ItemType Directory -Path (Join-Path $tool 'Policies\G'), (Join-Path $tool 'Policies\H'), $profilePath -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $tool 'Policies\G\P1.psd1') -Value "@{ Name = 'P1'; Description = 'Primera'; Type = 'Registry'; EnsMeasure = 'op.acc.5' }"
      Set-Content -LiteralPath (Join-Path $tool 'Policies\H\P2.psd1') -Value "@{ Name = 'P2'; Description = 'Segunda'; Type = 'Registry'; EnsMeasure = 'op.exp.2' }"
      Set-Content -LiteralPath (Join-Path $profilePath 'profile.manifest.json') -Value '{"Name":"P","Groups":[{"Name":"G","Policies":["P1"]},{"Name":"H","Policies":["P2"]}]}'
      $script:GroupMetaStore = [ordered]@{
        'G' = [PSCustomObject]@{ GroupInfo = [PSCustomObject]@{ Name = 'G'; Status = 'Completed'; Policies = @([PSCustomObject]@{ Name = 'P1'; Status = 'Skipped' }) } }
        'H' = [PSCustomObject]@{ GroupInfo = [PSCustomObject]@{ Name = 'H'; Status = 'Skipped'; Policies = @() } }
      }
      $script:PolicyMetaStore = [ordered]@{}
      $script:Info = [PSCustomObject]@{ Action = 'Test'; MachineId = 'machine'; ManualActions = @(); Error = @(); System = $null; Profile = $null }
    }

    AfterEach {
      Reset-WinEnsState
    }

    It 'reports the description and ENS measure of a policy skipped by the configuration, read from its file' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $p1 = $report.Policies | Where-Object { $_.Policy -eq 'P1' }
      $p1.Description | Should -Be 'Primera'
      $p1.EnsMeasure | Should -Be 'op.acc.5'
      $p1.Result | Should -Be 'NotChecked'
      $p1.Compliant | Should -BeNullOrEmpty
    }

    It 'lists the policies of a group that was skipped, which were never loaded' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
      $report.SkippedGroups | Should -Be @('H')
      $p2 = $report.Policies | Where-Object { $_.Policy -eq 'P2' }
      $p2.Group | Should -Be 'H'
      $p2.EnsMeasure | Should -Be 'op.exp.2'
      $p2.Status | Should -Be 'Skipped'
      $report.Summary.ByMeasure['op.exp.2'].NotChecked | Should -Be 1
    }
  }

  Describe 'Values of the policy types added in 3.0.0 in the evidence report' {
    BeforeEach {
      $groupInfo = [PSCustomObject]@{ Name = 'G'; Status = 'Completed'; Policies = @(
          [PSCustomObject]@{ Name = 'Audit'; Status = 'Completed' }
          [PSCustomObject]@{ Name = 'Apps'; Status = 'Completed' }
        )
      }
      $script:GroupMetaStore = [ordered]@{ 'G' = [PSCustomObject]@{ GroupInfo = $groupInfo } }
      $script:PolicyMetaStore = [ordered]@{ 'G' = [ordered]@{
          'Audit' = [PSCustomObject]@{ Description = 'Inicio de sesión'; EnsMeasure = 'op.exp.8'; Type = 'AuditSubcategory'; ComparisonMethod = 'AuditSetting'; ExpectedValue = 'SuccessAndFailure'; CurrentValue = 'Success'; IsValid = $false; Initialized = $true; RequiresRestart = $false; Exception = $null; NotApplicable = $null }
          'Apps'  = [PSCustomObject]@{ Description = 'Aplicaciones'; EnsMeasure = 'op.exp.2'; Type = 'WindowsComponent'; Kind = 'AppxPackage'; ComparisonMethod = 'Absent'; ExpectedValue = 'Absent'; CurrentValue = [string[]]@('Microsoft.BingNews', 'Microsoft.BingWeather'); IsValid = $false; Initialized = $true; RequiresRestart = $false; Exception = $null; NotApplicable = $null }
        }
      }
      $script:Config = [PSCustomObject]@{ ScriptsEnabled = @{ P = @{ G = @{ Audit = $true; Apps = $true } } } }
      $script:Info = [PSCustomObject]@{ Action = 'Test'; MachineId = 'machine'; ManualActions = @(); Error = @(); System = $null; Profile = [PSCustomObject]@{ Name = 'P' } }
      $evidenceProfilePath = Join-Path $TestDrive 'P3'
      New-Item -ItemType Directory -Path $evidenceProfilePath -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $evidenceProfilePath 'profile.manifest.json') -Value '{}'
    }

    AfterEach {
      Remove-Item -LiteralPath $evidenceProfilePath -Recurse -Force -ErrorAction SilentlyContinue
      Reset-WinEnsState
    }

    It 'reports the audit settings in Spanish and the components by name' {
      $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $evidenceProfilePath
      $audit = $report.Policies | Where-Object { $_.Policy -eq 'Audit' }
      $audit.Expected | Should -Be 'Aciertos y errores'
      $audit.Current | Should -Be 'Aciertos'
      $apps = $report.Policies | Where-Object { $_.Policy -eq 'Apps' }
      $apps.Expected | Should -Be '(ninguno)'
      @($apps.Current) | Should -Be @('Microsoft.BingNews', 'Microsoft.BingWeather')
    }
  }
}
