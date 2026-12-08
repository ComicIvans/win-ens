###############################################################################
# Evidence.Tests.ps1
# Pester 5+ tests for the evidence report of a profile check. Everything is
# written to the Pester TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Evidence.ps1')
  $commitA = 'a' * 40
  $commitB = 'b' * 40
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
    $Global:GroupMetaStore = [ordered]@{
      'OP_EXP_8' = [PSCustomObject]@{ GroupInfo = $groupInfo }
      'SVCS'     = [PSCustomObject]@{ GroupInfo = [PSCustomObject]@{ Name = 'SVCS'; Status = 'Skipped'; Policies = @() } }
    }
    $Global:PolicyMetaStore = [ordered]@{ 'OP_EXP_8' = [ordered]@{
        'Audit_A' = [PSCustomObject]@{ Description = 'A'; EnsMeasure = 'op.exp.8'; ExpectedValue = 3; CurrentValue = 3; IsValid = $true; Initialized = $true }
        'Audit_B' = [PSCustomObject]@{ Description = 'B'; EnsMeasure = 'op.exp.8'; ExpectedValue = @('x', 'y'); CurrentValue = $null; IsValid = $false; Initialized = $true }
        'Audit_C' = [PSCustomObject]@{ Description = 'C'; ExpectedValue = 1; CurrentValue = $null; IsValid = $false; Initialized = $false }
      }
    }
    $Global:Info = [PSCustomObject]@{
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
    Remove-Variable -Name GroupMetaStore, PolicyMetaStore, Info -Scope Global -ErrorAction SilentlyContinue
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
    $Global:Info.ManualActions = @()
    $meta = $Global:PolicyMetaStore['OP_EXP_8']['Audit_B']
    $meta | Add-Member -NotePropertyName RequiresManualAction -NotePropertyValue $true -Force
    $meta | Add-Member -NotePropertyName ManualActionReason -NotePropertyValue 'Activa el antivirus.' -Force
    $report = New-EvidenceReport -ProfileName 'P' -ProfilePath $profilePath
    $report.Policies[1].ManualAction | Should -Be 'Activa el antivirus.'
    $report.Policies[0].ManualAction | Should -BeNullOrEmpty
  }

  It 'records the values shown in the results table, which custom policies do not keep in their metadata' {
    $meta = $Global:PolicyMetaStore['OP_EXP_8']['Audit_A']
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
