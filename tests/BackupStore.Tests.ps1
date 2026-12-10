###############################################################################
# BackupStore.Tests.ps1
# Pester 5+ tests for backup metadata, integrity checks, restore plans and the
# pending restart marker. Backups are built in TestDrive, including copies in
# the format used before metadata existed.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Read by New-BackupMetadata and Test-BackupIntegrity
    $script:Info = [PSCustomObject]@{ Timestamp = '2026-01-01_10-00-00'; MachineId = 'machine-a' }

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
    Reset-WinEnsState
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
      $script:Info.MachineId = 'machine-b'
      try {
        (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Not -BeNullOrEmpty
      }
      finally {
        $script:Info.MachineId = 'machine-a'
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

  Describe 'Backups of format 3' {
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
    }

    It 'accepts every kind of entry the policies write, after a round trip through JSON' {
      $folder = Join-Path $root '2026-06-01_10-00-00_Media_Estandar'
      New-Item -Path $folder -ItemType Directory | Out-Null
      # One entry of each shape: registry (no created key, one created key, a list value), security, service and per user
      $entries = [ordered]@{
        RegEmpty = [ordered]@{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; Path = 'HKLM:\SOFTWARE\X'; Property = 'A'; Kind = 'DWord'; CreatedKeys = @() }
        RegOne   = [ordered]@{ WinEnsBackupEntry = 3; Value = $null; Exists = $false; Path = 'HKLM:\SOFTWARE\X'; Property = 'B'; Kind = $null; CreatedKeys = @('HKLM:\SOFTWARE\X') }
        RegMulti = [ordered]@{ WinEnsBackupEntry = 3; Value = @('a,b'); Exists = $true; Path = 'HKLM:\SOFTWARE\X'; Property = 'C'; Kind = 'MultiString'; CreatedKeys = $null }
        Sec      = [ordered]@{ WinEnsBackupEntry = 3; Value = '*S-1-5-32-544'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeDenyNetworkLogonRight'; Raw = '*S-1-5-32-544' }
        Svc      = [ordered]@{ WinEnsBackupEntry = 3; Value = 'Automatic'; Exists = $true; ServiceName = 'Spooler'; StartType = 'Automatic'; Delayed = $true }
        PerUser  = [ordered]@{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = 'HKCU:\X'; Property = 'D'; Profiles = [ordered]@{
            Default               = [ordered]@{ Value = '1'; Exists = $true; Kind = 'String'; CreatedKeys = @() }
            'S-1-5-21-1-2-3-1001' = [ordered]@{ Value = $null; Exists = $false; Kind = $null; CreatedKeys = @('HKCU:\X') }
          }
        }
      }
      $path = Join-Path $folder 'G.json'
      [IO.File]::WriteAllText($path, ($entries | ConvertTo-Json -Depth 10))
      $metadata = [ordered]@{
        FormatVersion = 3; ToolVersion = '3.0.0'; Kind = 'Set'; ProfileName = 'Media_Estandar'; Timestamp = '2026-06-01_10-00-00'
        MachineId = 'machine-a'; SourceBackup = $null; Complete = $true
        Groups = @([ordered]@{ Name = 'G'; Policies = @($entries.Keys); Sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash })
      }
      [IO.File]::WriteAllText((Join-Path $folder '_metadata.json'), ($metadata | ConvertTo-Json -Depth 5))

      $integrity = Test-BackupIntegrity -FolderPath $folder
      $integrity.Errors | Should -BeNullOrEmpty
      $integrity.Warnings | Should -BeNullOrEmpty
    }

    It 'reports CreatedKeys that is not a list of registry paths (<Case>)' -ForEach @(
      @{ Case = 'a dictionary'; Keys = @{ A = 1 } }
      @{ Case = 'a number'; Keys = 5 }
      @{ Case = 'an empty path'; Keys = @('') }
      @{ Case = 'a list of numbers'; Keys = @(3) }
    ) {
      $problems = Get-BackupEntryProblems -Entry ([ordered]@{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; CreatedKeys = $Keys })
      @($problems) | Should -Contain "el campo 'CreatedKeys' debe ser una lista de rutas del registro"
    }
  }

  Describe 'Backups of version 2.0.0' {
    # Version 2.0.0 wrote plain values in the group files and metadata with FormatVersion 2, without ComputerName or
    # Operator. Each policy restores those plain values (RestorePlan, RegistryBackup, SecurityPolicy and ServicePolicy
    # tests); the backup as a whole must still pass the integrity check and be planned and selected
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
    }

    It 'accepts, plans and selects a complete backup of 2.0.0' {
      $name = '2025-06-01_10-00-00_Media_Estandar'
      $folder = Join-Path $root $name
      New-Item -Path $folder -ItemType Directory | Out-Null
      # Group files as 2.0.0 wrote them: numbers, texts, lists and the per-user format of 2.x
      $groupFiles = [ordered]@{
        OP_ACC_5 = '{ "Pwd_MinimumPasswordLength": 8, "UserRights_DenyNetworkAccess": "*S-1-5-32-546", "Logon_SmartCardRemovalBehavior": 1 }'
        OP_EXP_2 = '{ "Network_RemoteRegPaths": [ "System\\CurrentControlSet\\Control\\ProductOptions" ], "Screensaver_Enable": { "Format": "PerUser", "Profiles": { "Default": "1" } } }'
        SVCS     = '{ "Service_Spooler": 4 }'
      }
      $groups = @(foreach ($group in $groupFiles.Keys) {
          $path = Join-Path $folder "$group.json"
          [IO.File]::WriteAllText($path, $groupFiles[$group])
          [ordered]@{ Name = $group; Policies = @(($groupFiles[$group] | ConvertFrom-Json).PSObject.Properties.Name); Sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
        })
      # The fields of New-BackupMetadata of 2.0.0, in its order
      $metadata = [ordered]@{
        FormatVersion = 2
        ToolVersion   = '2.0.0'
        Kind          = 'Set'
        ProfileName   = 'Media_Estandar'
        Timestamp     = '2025-06-01_10-00-00'
        MachineId     = 'machine-a'
        SourceBackup  = $null
        Complete      = $true
        Groups        = $groups
      }
      [IO.File]::WriteAllText((Join-Path $folder '_metadata.json'), ($metadata | ConvertTo-Json -Depth 5))

      $integrity = Test-BackupIntegrity -FolderPath $folder
      $integrity.Errors | Should -BeNullOrEmpty
      $integrity.Warnings | Should -BeNullOrEmpty
      (Get-RestorePlan -FolderPath $folder -Manifest $null).Name | Should -Be @('OP_ACC_5', 'OP_EXP_2', 'SVCS')
      $selected = Get-LatestApplyBackup -BackupsFolder $root
      $selected.Name | Should -Be $name
      $selected.FormatVersion | Should -Be 2
      $selected.ComputerName | Should -BeNullOrEmpty
      # Plain values are returned as they are
      $content = Read-BackupGroupFile -Path (Join-Path $folder 'OP_ACC_5.json')
      Get-BackupEntryValue $content.Pwd_MinimumPasswordLength | Should -Be 8
      Get-BackupEntryValue $content.UserRights_DenyNetworkAccess | Should -Be '*S-1-5-32-546'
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

  Describe 'Backup format 3' {
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
    }

    It 'records the format version, the computer name and the operator in the metadata' {
      $metadata = New-BackupMetadata -Kind Set -ProfileName 'Media_Estandar'
      $metadata.FormatVersion | Should -Be 3
      $metadata.ComputerName | Should -Be $env:COMPUTERNAME
      $metadata.Operator.Sid | Should -Match '\AS-1-'
      $metadata.Operator.Name | Should -Not -BeNullOrEmpty
    }

    It 'takes the computer name and the operator from the run information when it has them' {
      $saved = $script:Info
      try {
        $script:Info = [PSCustomObject]@{ Timestamp = '2026-01-01_10-00-00'; MachineId = 'machine-a'; ComputerName = 'PC-01'; Operator = [PSCustomObject]@{ Name = 'DOM\op'; Sid = 'S-1-5-21-1-2-3-1001' } }
        $metadata = New-BackupMetadata -Kind PreRestore -ProfileName 'Media_Estandar'
        $metadata.ComputerName | Should -Be 'PC-01'
        $metadata.Operator.Name | Should -Be 'DOM\op'
        $metadata.Operator.Sid | Should -Be 'S-1-5-21-1-2-3-1001'
      }
      finally {
        $script:Info = $saved
      }
    }

    It 'accepts self-describing entries of every type and plain values' {
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{
        OP_ACC_5 = @{
          Plain    = 8
          Registry = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; Path = 'HKLM:\SOFTWARE\X'; Property = 'P'; Kind = 'DWord'; CreatedKeys = @('HKLM:\SOFTWARE\X') }
          Missing  = @{ WinEnsBackupEntry = 3; Value = $null; Exists = $false; Path = 'HKLM:\SOFTWARE\X'; Property = 'Q'; Kind = 'String'; CreatedKeys = @() }
          Security = @{ WinEnsBackupEntry = 3; Value = @('*S-1-5-32-544'); Exists = $true; Area = 'Privilege Rights'; Property = 'SeDebugPrivilege'; Raw = '*S-1-5-32-544' }
          Service  = @{ WinEnsBackupEntry = 3; Value = 'Manual'; Exists = $true; ServiceName = 'Spooler'; StartType = 'Manual'; Delayed = $false }
          PerUser  = @{ Format = 'PerUser'; Profiles = @{ Default = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; Path = 'HKCU:\X'; Property = 'P'; Kind = 'DWord' }; 'S-1-5-21-1-2-3-1001' = 0 } }
        }
      }
      $result = Test-BackupIntegrity -FolderPath $folder
      $result.Errors | Should -BeNullOrEmpty
      $result.Warnings | Should -BeNullOrEmpty
    }

    It 'reports a self-describing entry that is not valid (<Case>)' -ForEach @(
      @{ Case = 'unknown version'; Entry = @{ WinEnsBackupEntry = 4; Value = 1; Exists = $true } }
      @{ Case = 'Exists is not a boolean'; Entry = @{ WinEnsBackupEntry = 3; Value = 1; Exists = 'yes' } }
      @{ Case = 'no Value'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true } }
      @{ Case = 'unknown registry kind'; Entry = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; Path = 'HKLM:\X'; Property = 'P'; Kind = 'Bogus' } }
      @{ Case = 'unknown start type'; Entry = @{ WinEnsBackupEntry = 3; Value = 'Bogus'; Exists = $true; ServiceName = 'S'; StartType = 'Bogus' } }
      @{ Case = 'Delayed is not a boolean'; Entry = @{ WinEnsBackupEntry = 3; Value = 'Automatic'; Exists = $true; ServiceName = 'S'; StartType = 'Automatic'; Delayed = 1 } }
      @{ Case = 'a path that is not a text'; Entry = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; Path = @{ a = 1 }; Property = 'P' } }
      @{ Case = 'CreatedKeys is not a list of paths'; Entry = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true; CreatedKeys = @(1, 2) } }
      @{ Case = 'an invalid entry of a user profile'; Entry = @{ Format = 'PerUser'; Profiles = @{ Default = @{ WinEnsBackupEntry = 3; Value = 1 } } } }
    ) {
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pol = $Entry } }
      $errors = @((Test-BackupIntegrity -FolderPath $folder).Errors)
      $errors.Count | Should -Be 1
      $errors[0] | Should -Match "OP_ACC_5.*'Pol'"
    }

    It 'accepts the per-user registry entries written by Policy.UserRegistry, which have no Value of their own' {
      $entry = [ordered]@{
        WinEnsBackupEntry = 3
        Format            = 'PerUser'
        Path              = 'HKCU:\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
        Property          = 'ScreenSaveActive'
        Profiles          = [ordered]@{
          'S-1-5-21-1-2-3-1001' = [ordered]@{ Value = '1'; Exists = $true; Kind = 'String'; CreatedKeys = [string[]]@() }
          Default               = [ordered]@{ Value = $null; Exists = $false; Kind = 'String'; CreatedKeys = [string[]]@('HKCU:\Software\Policies\Microsoft\Windows\Control Panel\Desktop') }
        }
      }
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ MP_EQ_2 = @{ Screensaver_Enable = $entry } }
      $result = Test-BackupIntegrity -FolderPath $folder
      $result.Errors | Should -BeNullOrEmpty
    }

    It 'reports a per-user registry entry whose profile entry is not valid (<Case>)' -ForEach @(
      @{ Case = 'Exists is not a boolean'; ProfileEntry = @{ Value = '1'; Exists = 'yes'; Kind = 'String' } }
      @{ Case = 'unknown kind'; ProfileEntry = @{ Value = '1'; Exists = $true; Kind = 'Bogus' } }
      @{ Case = 'not an object'; ProfileEntry = '1' }
    ) {
      $entry = @{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = 'HKCU:\X'; Property = 'P'; Profiles = @{ Default = $ProfileEntry } }
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pol = $entry } }
      $errors = @((Test-BackupIntegrity -FolderPath $folder).Errors)
      $errors.Count | Should -Be 1
      $errors[0] | Should -Match "'Pol'.*perfil 'Default'"
    }

    It 'returns the value of a self-describing entry and keeps plain values' {
      Get-BackupEntryValue @{ WinEnsBackupEntry = 3; Value = 5; Exists = $true } | Should -Be 5
      # A list of one element is kept as a list
      $list = Get-BackupEntryValue ([PSCustomObject]@{ WinEnsBackupEntry = 3; Value = @('a'); Exists = $true })
      $list -is [System.Array] | Should -BeTrue
      $list[0] | Should -Be 'a'
      Get-BackupEntryValue 7 | Should -Be 7
      Get-BackupEntryValue $null | Should -BeNullOrEmpty
      Test-BackupEntryWrapper @{ Format = 'PerUser' } | Should -BeFalse
    }

    It 'reports a backup in a format newer than the tool' {
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
      $metadata = Read-BackupMetadata -FolderPath $folder
      $metadata.FormatVersion = 4
      Save-BackupMetadata -FolderPath $folder -Metadata $metadata
      (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Match 'formato \(4\)'
    }

    It 'reports metadata that do not say which computer the backup belongs to' {
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
      $metadata = Read-BackupMetadata -FolderPath $folder
      $metadata.MachineId = $null
      Save-BackupMetadata -FolderPath $folder -Metadata $metadata
      (Test-BackupIntegrity -FolderPath $folder).Errors | Should -Match 'no indican el equipo'
    }

    It 'warns, without stopping the restore, when the backup was taken on a computer with another name' {
      $folder = New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
      $metadata = Read-BackupMetadata -FolderPath $folder
      $metadata.ComputerName = 'OTHER-PC-NAME'
      Save-BackupMetadata -FolderPath $folder -Metadata $metadata
      $result = Test-BackupIntegrity -FolderPath $folder
      $result.Errors | Should -BeNullOrEmpty
      $result.Warnings | Should -Match 'OTHER-PC-NAME'
      (Get-BackupSummary -Folder (Get-Item -LiteralPath $folder)).ComputerName | Should -Be 'OTHER-PC-NAME'
    }
  }

  Describe 'Backup order and dates' {
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
      $savedTimestamp = $script:Info.Timestamp
    }

    AfterEach {
      $script:Info.Timestamp = $savedTimestamp
    }

    It 'sorts the backups by the time recorded in their metadata, not by folder name' {
      $script:Info.Timestamp = '2026-03-01_10-00-00'
      New-TestBackup -Root $root -Name 'zz_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ A = 1 } } | Out-Null
      $script:Info.Timestamp = '2026-01-01_10-00-00'
      New-TestBackup -Root $root -Name 'aa_Media_Estandar' -Kind Set -Groups @{ OP_ACC_5 = @{ A = 1 } } | Out-Null
      New-TestBackup -Root $root -Name '2026-02-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ A = 1 } } | Out-Null
      $list = Get-BackupList -BackupsFolder $root
      $list.Name | Should -Be @('zz_Media_Estandar', '2026-02-01_10-00-00_Media_Estandar', 'aa_Media_Estandar')
      $list[0].Time | Should -Be ([DateTime]::new(2026, 3, 1, 10, 0, 0))
    }

    It 'RestoreLast skips copies dated in the future' {
      New-TestBackup -Root $root -Name '2026-01-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
      New-TestBackup -Root $root -Name '2099-01-01_10-00-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 1 } } | Out-Null
      (Get-LatestApplyBackup -BackupsFolder $root -Now ([DateTime]::new(2026, 6, 1))).Name | Should -Be '2026-01-01_10-00-00_Media_Estandar'
    }

    It 'RestoreLast accepts a copy a little later than now (the hour that goes back when daylight saving time ends)' {
      New-TestBackup -Root $root -Name '2026-10-25_02-30-00_Media_Estandar' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } } | Out-Null
      (Get-LatestApplyBackup -BackupsFolder $root -Now ([DateTime]::new(2026, 10, 25, 2, 0, 0))).Name | Should -Be '2026-10-25_02-30-00_Media_Estandar'
    }
  }

  Describe 'Get-RestorePlan with a group file that cannot be read' {
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
      $savedInfo = $script:Info
      $script:Info = [PSCustomObject]@{ Timestamp = '2026-01-01_10-00-00'; MachineId = 'machine-a'; ManualActions = @() }
      Mock Save-GlobalInfo { }
      Mock Show-Warning { }
    }

    AfterEach {
      $script:Info = $savedInfo
    }

    It 'restores the other groups and reports the policies of the unreadable group as manual actions' {
      $folder = New-TestBackup -Root $root -Name 'b' -Kind Set -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8; Pwd_History = 5 }; OP_EXP_2 = @{ UserRights_DenyRDP = @() } }
      [IO.File]::WriteAllText((Join-Path $folder 'OP_ACC_5.json'), '{ not json')
      $plan = @(Get-RestorePlan -FolderPath $folder -Manifest $null)
      $plan.Name | Should -Be @('OP_EXP_2')
      $actions = @($script:Info.ManualActions)
      $actions.Count | Should -Be 2
      @($actions | ForEach-Object { $_.Group } | Sort-Object -Unique) | Should -Be @('OP_ACC_5')
      @($actions | ForEach-Object { $_.Policy } | Sort-Object) | Should -Be @('Pwd_History', 'Pwd_MinLength')
      $actions[0].Reason | Should -Match 'No se ha podido leer el archivo del grupo'
      Should -Invoke Show-Warning -Times 1 -Exactly
    }

    It 'reports the whole group when the metadata do not list its policies' {
      $folder = New-TestBackup -Root $root -Name 'b' -Groups @{ OP_ACC_5 = @{ Pwd_MinLength = 8 } }
      [IO.File]::WriteAllText((Join-Path $folder 'OP_ACC_5.json'), '')
      @(Get-RestorePlan -FolderPath $folder -Manifest $null).Count | Should -Be 0
      @($script:Info.ManualActions).Count | Should -Be 1
      $script:Info.ManualActions[0].Policy | Should -Be '(todas)'
    }
  }

  Describe 'Backup entries of the policy types added in 3.0.0' {
    BeforeEach {
      $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
      New-Item -Path $root -ItemType Directory | Out-Null
    }

    AfterEach {
      Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'accepts the entry of a <Case> after a round trip through JSON' -ForEach @(
      @{ Case = 'file ACL'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\at.exe'; Exists = $true; Value = 'O:S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464G:S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464D:PAI(A;;FA;;;S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464)(A;;0x1200a9;;;BA)' } }
      @{ Case = 'file that does not exist'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\nada.exe'; Exists = $false; Value = $null } }
      @{ Case = 'list of Windows components'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Exists = $true; Value = @([ordered]@{ Scope = 'Provisioned'; Name = 'Microsoft.BingNews'; FullName = 'Microsoft.BingNews_4.1.0.0_neutral_~_8wekyb3d8bbwe' }, [ordered]@{ Scope = 'Installed'; Name = 'Microsoft.BingNews'; FullName = 'Microsoft.BingNews_4.1.0.0_x64__8wekyb3d8bbwe' }) } }
      @{ Case = 'single Windows component'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Exists = $true; Value = @([ordered]@{ Scope = 'Feature'; Name = 'SMB1Protocol'; FullName = 'SMB1Protocol' }) } }
      @{ Case = 'set of components that were absent'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Exists = $false; Value = @() } }
      @{ Case = 'audit subcategory'; Entry = [ordered]@{ WinEnsBackupEntry = 3; Exists = $true; Value = 3; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}' } }
    ) {
      $folder = Join-Path $root '2026-06-01_10-00-00_ENS_599AB25'
      New-Item -Path $folder -ItemType Directory | Out-Null
      $path = Join-Path $folder 'G.json'
      [IO.File]::WriteAllText($path, ([ordered]@{ Policy = $Entry } | ConvertTo-Json -Depth 10))
      $metadata = [ordered]@{
        FormatVersion = 3; ToolVersion = '3.0.0'; Kind = 'Set'; ProfileName = 'ENS_599AB25'; Timestamp = '2026-06-01_10-00-00'
        MachineId = 'machine-a'; SourceBackup = $null; Complete = $true
        Groups = @([ordered]@{ Name = 'G'; Policies = @('Policy'); Sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash })
      }
      [IO.File]::WriteAllText((Join-Path $folder '_metadata.json'), ($metadata | ConvertTo-Json -Depth 5))

      $integrity = Test-BackupIntegrity -FolderPath $folder
      $integrity.Errors | Should -BeNullOrEmpty
      $integrity.Warnings | Should -BeNullOrEmpty
      # The entry read back keeps the fields that the restore needs
      $readBack = (Read-BackupGroupFile -Path $path).Policy
      $readBackProblems = Get-BackupEntryProblems -Entry $readBack
      @($readBackProblems) | Should -BeNullOrEmpty
      $readBack.WinEnsBackupEntry | Should -Be 3
    }

    It 'reports an entry of a new type that is not valid (<Case>)' -ForEach @(
      @{ Case = 'subcategory GUID without braces'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 1; SubcategoryGuid = '0CCE9215-69AE-11D9-BED3-505054503030' }; Problem = 'SubcategoryGuid' }
      @{ Case = 'audit value out of range'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 7; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}' }; Problem = 'del 0 al 3' }
      @{ Case = 'audit value as text'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 'Success'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}' }; Problem = 'del 0 al 3' }
      @{ Case = 'unknown component scope'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Driver'; Name = 'X'; FullName = 'X' }, @{ Scope = 'Feature'; Name = 'Y'; FullName = 'Y' }) }; Problem = 'ámbito' }
      @{ Case = 'component without name'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Capability'; Name = ''; FullName = 'X' }, @{ Scope = 'Feature'; Name = 'Y'; FullName = 'Y' }) }; Problem = 'nombre' }
      @{ Case = 'file path that is not a text'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 'D:(A;;FA;;;SY)'; Path = 5 }; Problem = 'Path' }
    ) {
      $problemList = Get-BackupEntryProblems -Entry $Entry
      (@($problemList) -join ' ') | Should -Match $Problem
    }
  }
}
