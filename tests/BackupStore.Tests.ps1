###############################################################################
# BackupStore.Tests.ps1
# Pester 5+ tests for backup metadata, integrity checks, restore plans and the
# pending restart marker. Backups are built in TestDrive, including copies in
# the format used before metadata existed.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Utils.ps1')
  . (Join-Path $PSScriptRoot '..\Modules\BackupStore.ps1')
  . (Join-Path $PSScriptRoot '..\Modules\SafeOperation.ps1')

  $Global:Info = [PSCustomObject]@{ Timestamp = '2026-01-01_10-00-00'; MachineId = 'machine-a' }

  # Creates a backup folder with one JSON file per group: @{ Group = @{ Policy = value } }
  function New-TestBackup {
    param([string]$Root, [string]$Name, [hashtable]$Groups, [string]$Kind, [string]$ProfileName = 'Media_Estandar')
    $folder = Join-Path $Root $Name
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
    foreach ($group in $Groups.Keys) {
      [IO.File]::WriteAllText((Join-Path $folder "$group.json"), ([PSCustomObject]$Groups[$group] | ConvertTo-Json -Depth 5))
    }
    if ($Kind) {
      $metadata = New-BackupMetadata -Kind $Kind -ProfileName $ProfileName
      Complete-BackupMetadata -FolderPath $folder -Metadata $metadata -GroupOrder @($Groups.Keys | Sort-Object)
    }
    return $folder
  }
}

AfterAll {
  Remove-Variable -Name Info -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Test-SafeName' {
  It 'accepts plain names' -ForEach @('Media_Estandar', 'OP_ACC_5', 'Pwd-ExpireEnabled', 'A1') {
    Test-SafeName $_ | Should -BeTrue
  }

  It 'rejects names that could escape a folder or are not strings: <_>' -ForEach @('..', '..\Media', 'a/b', 'a.b', 'a b', '', 'C:', "a`n") {
    Test-SafeName $_ | Should -BeFalse
  }

  It 'rejects non-string values' {
    Test-SafeName $null | Should -BeFalse
    Test-SafeName 5 | Should -BeFalse
    Test-SafeName @('a') | Should -BeFalse
  }
}

Describe 'Backup metadata and integrity' {
  BeforeEach {
    $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -Path $root -ItemType Directory | Out-Null
  }

  It 'records groups, policies and hashes, and passes the integrity check' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8; Pwd_History = 5 } }
    $metadata = Read-BackupMetadata -FolderPath $folder
    $metadata.Complete | Should -BeTrue
    $metadata.Kind | Should -Be 'Set'
    $metadata.Groups[0].Name | Should -Be 'OP_ACC_5'
    $metadata.Groups[0].Policies | Should -Contain 'Pwd_MinLength'
    $result = Test-BackupIntegrity -FolderPath $folder
    $result.Errors | Should -BeNullOrEmpty
    $result.Warnings | Should -BeNullOrEmpty
  }

  It 'detects a group file modified after the backup was taken' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    [IO.File]::WriteAllText((Join-Path $folder 'OP_ACC_5.json'), '{ "Pwd_MinLength": 0 }')
    (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
  }

  It 'detects a group file that is not listed in the metadata' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    [IO.File]::WriteAllText((Join-Path $folder 'OP_EXP_2.json'), '{ "UserRights_DenyRDP": [] }')
    (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
  }

  It 'detects a backup taken on another computer' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    $Global:Info.MachineId = 'machine-b'
    try {
      (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
    }
    finally {
      $Global:Info.MachineId = 'machine-a'
    }
  }

  It 'detects group files with unsafe names' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Groups @{ 'OP.ACC' = @{ Pwd_MinLength = 8 } }
    (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
  }

  It 'only warns for a backup in the previous format (without metadata)' {
    $folder = New-TestBackup -Root $root -Name '2025-06-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    $result = Test-BackupIntegrity -FolderPath $folder
    $result.Errors | Should -BeNullOrEmpty
    $result.Warnings | Should -Not -BeNullOrEmpty
  }

  It 'reports invalid metadata as an error' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    [IO.File]::WriteAllText((Join-Path $folder '_metadata.json'), '{ not json')
    (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
  }

  It 'removes a backup folder that only holds metadata' {
    $folder = Join-Path $root 'empty'
    New-Item -Path $folder -ItemType Directory | Out-Null
    Save-BackupMetadata -FolderPath $folder -Metadata (New-BackupMetadata -Kind Set -ProfileName 'Media_Estandar')
    Remove-EmptyBackupFolder -FolderPath $folder
    Test-Path -LiteralPath $folder | Should -BeFalse
  }

  It 'keeps a backup folder that holds group files' {
    $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    Remove-EmptyBackupFolder -FolderPath $folder
    Test-Path -LiteralPath $folder | Should -BeTrue
  }
}

Describe 'Backup selection' {
  BeforeEach {
    $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -Path $root -ItemType Directory | Out-Null
  }

  It 'takes the profile name from the folder name of a legacy backup' {
    $folder = New-TestBackup -Root $root -Name '2025-06-01_10-00-00_Alta_UsoOficial' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    $summary = Get-BackupSummary -Folder (Get-Item -LiteralPath $folder)
    $summary.ProfileName | Should -Be 'Alta_UsoOficial'
    $summary.Kind | Should -Be 'Set'
    $summary.HasMetadata | Should -BeFalse
    $summary.PolicyCount | Should -Be 1
  }

  It 'does not accept an unsafe profile name from the folder name' {
    $folder = New-TestBackup -Root $root -Name '2025-06-01_10-00-00_a.b' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    (Get-BackupSummary -Folder (Get-Item -LiteralPath $folder)).ProfileName | Should -BeNullOrEmpty
  }

  It 'RestoreLast skips copies taken before a restore and empty copies' {
    New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
    New-TestBackup -Root $root -Name '2026-01-02_10-00-00_Media_Estandar' -Kind Set -Groups @{} | Out-Null
    New-TestBackup -Root $root -Name '2026-01-03_10-00-00_Media_Estandar' -Kind PreRestore -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 14 } } | Out-Null
    (Get-LatestApplyBackup -BackupsFolder $root).Name | Should -Be '2026-01-01_10-00-00_Media_Estandar'
  }

  It 'RestoreLast skips incomplete copies (the execution stopped before changing anything)' {
    New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
    $folder = New-TestBackup -Root $root -Name '2026-01-02_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 10 } }
    Save-BackupMetadata -FolderPath $folder -Metadata (New-BackupMetadata -Kind Set -ProfileName 'Media_Estandar')
    (Get-LatestApplyBackup -BackupsFolder $root).Name | Should -Be '2026-01-01_10-00-00_Media_Estandar'
  }

  It 'RestoreLast selects the newest copy even if its files are damaged, so that the integrity check stops the restore' {
    New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
    $folder = New-TestBackup -Root $root -Name '2026-01-02_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 10 } }
    [IO.File]::WriteAllText((Join-Path $folder 'OP_ACC_5.json'), '{ not json')
    $latest = Get-LatestApplyBackup -BackupsFolder $root
    $latest.Name | Should -Be '2026-01-02_10-00-00_Media_Estandar'
    (Test-BackupIntegrity -FolderPath $latest.FullName).Errors.Count | Should -BeGreaterThan 0
  }
  It 'RestoreLast selects the newest copy when a file is <Case>, and the integrity check reports it' -ForEach @(
    @{ Case = 'empty'; Content = '' }
    @{ Case = 'null'; Content = 'null' }
    @{ Case = 'locked'; Content = $null }
  ) {
    New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
    $folder = New-TestBackup -Root $root -Name '2026-01-02_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 10 } }
    $file = Join-Path $folder 'OP_ACC_5.json'
    $lock = $null
    if ($null -ne $Content) { [IO.File]::WriteAllText($file, $Content) }
    else { $lock = [IO.File]::Open($file, 'Open', 'Read', 'None') }
    try {
      $latest = Get-LatestApplyBackup -BackupsFolder $root
      $latest.Name | Should -Be '2026-01-02_10-00-00_Media_Estandar'
      (Test-BackupIntegrity -FolderPath $latest.FullName).Errors.Count | Should -BeGreaterThan 0
    }
    finally {
      if ($lock) { $lock.Dispose() }
    }
  }

  It 'RestoreLast accepts legacy backups' {
    New-TestBackup -Root $root -Name '2025-06-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
    (Get-LatestApplyBackup -BackupsFolder $root).Name | Should -Be '2025-06-01_10-00-00_Media_Estandar'
  }

  It 'lists the newest backups first' {
    New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ A = 1 } } | Out-Null
    New-TestBackup -Root $root -Name '2026-02-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ A = 1 } } | Out-Null
    (Get-BackupList -BackupsFolder $root)[0].Name | Should -Be '2026-02-01_10-00-00_Media_Estandar'
  }
}

Describe 'Get-RestorePlan' {
  BeforeEach {
    $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -Path $root -ItemType Directory | Out-Null
    $manifest = [PSCustomObject]@{
      Groups = @(
        [PSCustomObject]@{ Name = 'OP_EXP_2'; Policies = @('UserRights_DenyRDP', 'UserRights_AllowRDP') },
        [PSCustomObject]@{ Name = 'OP_ACC_5'; Policies = @('Pwd_History', 'Pwd_MinLength') }
      )
    }
  }

  It 'restores what the backup contains, in manifest order, not what the current profile defines' {
    $folder = New-TestBackup -Root $root -Name 'b' -Groups @{
      OP_ACC_5 = @{ Pwd_MinLength = 8; Pwd_Removed = 1 }
      OP_OLD   = @{ Old_Policy = 1 }
    }
    $plan = Get-RestorePlan -FolderPath $folder -Manifest $manifest
    $plan.Name | Should -Be @('OP_ACC_5', 'OP_OLD')
    # Policies in the manifest first, then policies that are no longer in the profile (reported later as not restorable)
    $plan[0].Policies | Should -Be @('Pwd_MinLength', 'Pwd_Removed')
    $plan[1].Policies | Should -Be @('Old_Policy')
  }

  It 'uses the group order recorded in the metadata' {
    $folder = New-TestBackup -Root $root -Name 'b' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 }; OP_EXP_2 = @{ UserRights_DenyRDP = @() } }
    (Get-RestorePlan -FolderPath $folder -Manifest $null).Name | Should -Be @('OP_ACC_5', 'OP_EXP_2')
  }

  It 'ignores group files with unsafe names' {
    $folder = New-TestBackup -Root $root -Name 'b' -Groups @{ 'OP.ACC' = @{ X = 1 }; OP_ACC_5 = @{ Pwd_MinLength = 8 } }
    (Get-RestorePlan -FolderPath $folder -Manifest $manifest).Name | Should -Be @('OP_ACC_5')
  }

  It 'returns an empty plan for an empty backup' {
    $folder = New-TestBackup -Root $root -Name 'b' -Groups @{}
    @(Get-RestorePlan -FolderPath $folder -Manifest $manifest).Count | Should -Be 0
  }
}

Describe 'Pending restart marker' {
  BeforeEach {
    $path = Join-Path $TestDrive "marker-$([guid]::NewGuid().ToString('N')).json"
  }

  It 'is returned while the computer has not restarted' {
    Set-PendingRestartMarker -Path $path -ProfileName 'Media_Estandar' -Action 'Set'
    $marker = Get-PendingRestartMarker -Path $path -LastBootTimeUtc ([DateTime]::UtcNow.AddHours(-1))
    $marker.ProfileName | Should -Be 'Media_Estandar'
    $marker.Action | Should -Be 'Set'
    $marker.TimeUtc | Should -BeOfType [DateTime]
    ([DateTime]::UtcNow - $marker.TimeUtc).TotalMinutes | Should -BeLessThan 5
  }

  It 'is removed after a restart' {
    Set-PendingRestartMarker -Path $path -ProfileName 'Media_Estandar' -Action 'Set'
    Get-PendingRestartMarker -Path $path -LastBootTimeUtc ([DateTime]::UtcNow.AddMinutes(5)) | Should -BeNullOrEmpty
    Test-Path -LiteralPath $path | Should -BeFalse
  }

  It 'removes an invalid marker' {
    [IO.File]::WriteAllText($path, '{ broken')
    Get-PendingRestartMarker -Path $path -LastBootTimeUtc $null | Should -BeNullOrEmpty
    Test-Path -LiteralPath $path | Should -BeFalse
  }

  It 'returns nothing when there is no marker' {
    Get-PendingRestartMarker -Path $path -LastBootTimeUtc $null | Should -BeNullOrEmpty
  }
}
