###############################################################################
# FileSecurityPolicy.Tests.ps1
# Pester 5+ tests for the file and folder permission policies
# (Policy.FileSecurity.ps1): semantic comparison of DACLs (order of the ACEs,
# generic rights, protection flag, inherited ACEs, inheritance flags on files
# and folders), missing objects, the backup entry and its JSON round trip, the
# restore of the owner, a backup taken for another path, the validation loop,
# and the secedit and icacls helpers.
# Nothing is read from or changed on the computer: Get-Acl, Test-Path,
# secedit.exe and icacls.exe are mocked.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
Describe 'FileSecurity policies' {
  BeforeAll {
    Reset-WinEnsState

    # Stand-ins for the module functions that write to the console, save files or end the execution
    Mock Show-Info { }
    Mock Show-Success { }
    Mock Show-Warning { $script:FsTestWarnings.Add($Message) }
    Mock Exit-WithError { $script:FsTestErrors.Add($Message) }
    Mock Save-GlobalInfo { }
    Mock Save-Backup { }
    Mock Show-TableRow { }

    # SID of NT SERVICE\TrustedInstaller, owner of the system binaries
    $fsTiSid = 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
    # Descriptor of %SystemRoot%\System32\clip.exe on a clean Windows 11, and the DACL of the guide for it
    $fsClipSddl = "O:$($fsTiSid)G:$($fsTiSid)D:P(A;;0x1200a9;;;SY)(A;;0x1200a9;;;BA)(A;;0x1200a9;;;BU)(A;;FA;;;$fsTiSid)(A;;0x1200a9;;;AC)(A;;0x1200a9;;;S-1-15-2-2)"
    $fsPackageSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
    $fsClipPath = [System.Environment]::ExpandEnvironmentVariables('%SystemRoot%\System32\clip.exe')
    $fsPolicyInfo = [PSCustomObject]@{ Name = 'FileAcl_Clip' }

    # Metadata of a FileSecurity policy as the engine loads it (with the runtime properties of every policy)
    function New-FsTestMeta {
      param(
        [string]$Expected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)',
        [hashtable]$Extra = @{}
      )
      $meta = [PSCustomObject]@{
        Name = 'FileAcl_Clip'; Description = 'Permisos de clip.exe'; Type = 'FileSecurity'; EnsMeasure = 'op.acc.4'
        Path = '%SystemRoot%\System32\clip.exe'; Mode = 0; ExpectedValue = $Expected; ComparisonMethod = 'SecurityDescriptor'
        AccessRisk = 'SystemFileAcl'; Exception = $null; NotApplicable = $null; RequiresRestart = $false; PendingReboot = $false
        CurrentValue = $null; IsValid = $false; Initialized = $false
      }
      foreach ($key in $Extra.Keys) { $meta | Add-Member -NotePropertyName $key -NotePropertyValue $Extra[$key] -Force }
      return $meta
    }

    function Invoke-FsTestAction {
      param(
        [PSCustomObject]$PolicyMeta,
        [string]$Action,
        [System.Collections.IDictionary]$Backup = @{}
      )
      Invoke-FileSecurityPolicy -GroupName 'OP_ACC_4' -PolicyInfo $fsPolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action
    }

    # Backup entry as it is read from the backup file (JSON round trip, then hashtables, as Invoke-Group loads it)
    function ConvertTo-FsTestLoadedEntry {
      param([System.Collections.IDictionary]$Entry)
      return (ConvertTo-HashtableRecursive (@{ FileAcl_Clip = $Entry } | ConvertTo-Json -Depth 10 | ConvertFrom-Json))
    }
  }

  BeforeEach {
    Reset-WinEnsState
    $script:Info = [PSCustomObject]@{ Action = 'Set'; AppliedChanges = 0; ManualActions = @() }
    $script:Config = [PSCustomObject]@{ StopOnProfileError = $false; EnforceMinimumPolicyValues = $false }
    $script:FsTestWarnings = New-Object System.Collections.Generic.List[string]
    $script:FsTestErrors = New-Object System.Collections.Generic.List[string]
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Test-FileSecurityDaclMatch' {
    It 'compares <Case>' -ForEach @(
      @{ Case = 'the same ACEs in a different order'; SddlCurrent = 'D:PAI(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $true; Equal = $true }
      @{ Case = 'FA and the explicit file rights 0x1f01ff'; SddlCurrent = 'D:P(A;;0x1f01ff;;;SY)(A;;0x1f01ff;;;BA)'; SddlExpected = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)'; Folder = $false; Equal = $true }
      @{ Case = 'GA and FA'; SddlCurrent = 'D:P(A;;GA;;;BA)'; SddlExpected = 'D:P(A;;FA;;;BA)'; Folder = $false; Equal = $true }
      @{ Case = 'GRGX and 0x1200a9'; SddlCurrent = 'D:P(A;;GRGX;;;BU)'; SddlExpected = 'D:P(A;;0x1200a9;;;BU)'; Folder = $false; Equal = $true }
      @{ Case = 'an inheritable ACE split by Windows on a folder'; SddlCurrent = 'D:PAI(A;;FA;;;SY)(A;OICIIO;GA;;;SY)(A;;FA;;;BA)(A;OICIIO;GA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $true; Equal = $true }
      @{ Case = 'inheritance flags on a file (no effect)'; SddlCurrent = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $false; Equal = $true }
      @{ Case = 'missing inheritance on a folder'; SddlCurrent = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $true; Equal = $false }
      @{ Case = 'a different protection flag'; SddlCurrent = 'D:AI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $true; Equal = $false }
      @{ Case = 'inherited ACEs next to a protected DACL'; SddlCurrent = 'D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICIID;0x1200a9;;;BU)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $true; Equal = $true }
      @{ Case = 'inherited ACEs of an unprotected DACL'; SddlCurrent = 'D:AI(A;OICI;FA;;;BA)(A;OICIID;FA;;;SY)'; SddlExpected = 'D:(A;OICI;FA;;;BA)'; Folder = $true; Equal = $true }
      @{ Case = 'an extra ACE'; SddlCurrent = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;0x1200a9;;;BU)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $false; Equal = $false }
      @{ Case = 'a smaller access mask'; SddlCurrent = 'D:P(A;;0x1200a9;;;SY)(A;;FA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $false; Equal = $false }
      @{ Case = 'a deny ACE instead of an allow ACE'; SddlCurrent = 'D:P(D;;FA;;;SY)(A;;FA;;;BA)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $false; Equal = $false }
      @{ Case = 'the real descriptor of clip.exe and the DACL of the guide'; SddlCurrent = 'O:S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464G:S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464D:P(A;;0x1200a9;;;SY)(A;;0x1200a9;;;BA)(A;;0x1200a9;;;BU)(A;;FA;;;S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464)(A;;0x1200a9;;;AC)(A;;0x1200a9;;;S-1-15-2-2)'; SddlExpected = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'; Folder = $false; Equal = $false }
    ) {
      Test-FileSecurityDaclMatch -Current $SddlCurrent -Expected $SddlExpected -IsContainer $Folder | Should -Be $Equal
    }

    It 'ignores the owner and the group' {
      Test-FileSecurityDaclMatch -Current "O:BAG:SYD:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)" -Expected $fsPackageSddl -IsContainer $true | Should -BeTrue
    }

    It 'throws on an SDDL that is not valid' {
      { Test-FileSecurityDaclMatch -Current 'D:P(A;;XX;;;ZZ)' -Expected $fsPackageSddl } | Should -Throw '*no válido*'
    }

    It 'maps the generic rights to the file rights' {
      ConvertTo-FileSpecificAccessMask -Mask ([int]-1610612736) | Should -Be 1179817   # GENERIC_READ|GENERIC_EXECUTE -> 0x1200A9
      ConvertTo-FileSpecificAccessMask -Mask 268435456 | Should -Be 2032127            # GENERIC_ALL -> 0x1F01FF
      ConvertTo-FileSpecificAccessMask -Mask 1073741824 | Should -Be 1179926           # GENERIC_WRITE -> 0x120116
      ConvertTo-FileSpecificAccessMask -Mask 1179817 | Should -Be 1179817              # specific rights stay as they are
    }
  }

  Describe 'Invoke-FileSecurityPolicy' {
    BeforeAll {
      # Windows PowerShell 5.1 does not autoload Get-Acl for Pester: Mock needs the command to exist
      Import-Module Microsoft.PowerShell.Security -ErrorAction Stop
      # The object of the policy: whether it exists, whether it is a folder and its descriptor
      Mock Test-Path {
        if (-not $script:FsTestState.Exists) { return $false }
        if ("$PathType" -eq 'Container') { return [bool]$script:FsTestState.IsContainer }
        return $true
      } -ParameterFilter { "$LiteralPath" -ieq $script:FsTestState.Path }
      Mock Get-Acl {
        if ($script:FsTestState.ReadFails) { throw 'Acceso denegado.' }
        [PSCustomObject]@{ Sddl = $script:FsTestState.Sddl }
      } -ParameterFilter { "$LiteralPath" -ieq $script:FsTestState.Path }

      # secedit is never run: the template is recorded and its DACL is applied to the fake object. By default the owner
      # and the group are kept (it is not known whether secedit applies them)
      Mock Invoke-FileSecurityTemplate {
        $script:FsTestCalls.Add([PSCustomObject]@{ Path = $Path; Mode = $Mode; Sddl = $Sddl })
        if ($script:FsTestState.SeceditApplies) {
          $old = New-Object System.Security.AccessControl.RawSecurityDescriptor($script:FsTestState.Sddl)
          $new = New-Object System.Security.AccessControl.RawSecurityDescriptor($Sddl)
          if ($script:FsTestState.SeceditSetsOwner -and $null -ne $new.Owner) { $old.Owner = $new.Owner }
          $old.DiscretionaryAcl = $new.DiscretionaryAcl
          $old.SetFlags($new.ControlFlags)
          $script:FsTestState.Sddl = $old.GetSddlForm([System.Security.AccessControl.AccessControlSections]'Owner, Group, Access')
        }
        if ($script:FsTestState.SeceditExitCode -ne 0) { throw "secedit /configure ha terminado con el código $($script:FsTestState.SeceditExitCode)." }
      }
      Mock Set-FileSecurityOwner {
        $script:FsTestOwnerCalls.Add([PSCustomObject]@{ Path = $Path; Sid = $Sid })
        $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor($script:FsTestState.Sddl)
        $raw.Owner = New-Object System.Security.Principal.SecurityIdentifier($Sid)
        $script:FsTestState.Sddl = $raw.GetSddlForm([System.Security.AccessControl.AccessControlSections]'Owner, Group, Access')
      }
    }

    BeforeEach {
      $script:FsTestCalls = New-Object System.Collections.Generic.List[object]
      $script:FsTestOwnerCalls = New-Object System.Collections.Generic.List[object]
      $script:FsTestState = @{
        Path = $fsClipPath; Exists = $true; IsContainer = $false; ReadFails = $false; Sddl = $fsClipSddl
        SeceditApplies = $true; SeceditSetsOwner = $false; SeceditExitCode = 0
      }
    }

    It 'does not run an action on a policy that was not initialised' {
      $meta = New-FsTestMeta
      Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
      Should -Invoke Invoke-FileSecurityTemplate -Times 0 -Exactly
      $script:FsTestWarnings | Where-Object { $_ -like '*no ha sido inicializada*' } | Should -Not -BeNullOrEmpty
    }

    Context 'Initialize and Test' {
      It 'reads the descriptor of an object that exists' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.Initialized | Should -BeTrue
        $meta.ExpandedPath | Should -Be $fsClipPath
        $meta.IsValid | Should -BeFalse
        $meta.CurrentValue | Should -BeLike 'D:P(*'
        $meta.CurrentValue | Should -Not -BeLike '*O:*'
        $meta.RawCurrentValue | Should -BeLike "O:$fsTiSid*D:P(*"
        $meta.CurrentOwner | Should -Be $fsTiSid
        $meta.NotApplicable | Should -BeNullOrEmpty
        $meta.ObjectMissing | Should -BeFalse
      }

      It 'is compliant when only the order of the ACEs differs' {
        $script:FsTestState.Sddl = "O:$($fsTiSid)G:$($fsTiSid)D:PAI(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)"
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
      }

      It 'marks a missing object as not applicable' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.Initialized | Should -BeTrue
        $meta.NotApplicable | Should -Be "No existe $fsClipPath"
        $meta.IsValid | Should -BeTrue
        $meta.CurrentValue | Should -Be 'No existe'
        $meta.ObjectMissing | Should -BeTrue
        Should -Invoke Get-Acl -Times 0 -Exactly
        $script:FsTestErrors.Count | Should -Be 0
      }

      It 'keeps a not-applicable reason set when the policy was loaded' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta -Extra @{ NotApplicable = 'Solo en controladores de dominio' }
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.NotApplicable | Should -Be 'Solo en controladores de dominio'
      }

      It 'reports an error and leaves the policy uninitialised when the descriptor cannot be read' {
        $script:FsTestState.ReadFails = $true
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        $script:FsTestErrors.Count | Should -Be 1
        $script:FsTestErrors[0] | Should -BeLike '*Acceso denegado*'
      }

      It 'shows the expected and the current DACL' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ExpectedValue -eq 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' -and "$CurrentValue" -like 'D:P(*' -and -not $ValidValue }
      }
    }

    Context 'Set' {
      It 'applies the expected DACL through secedit and checks it' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        $script:FsTestCalls.Count | Should -Be 1
        $script:FsTestCalls[0].Path | Should -Be $fsClipPath
        $script:FsTestCalls[0].Mode | Should -Be 0
        $script:FsTestCalls[0].Sddl | Should -Be $fsPackageSddl
        $meta.IsValid | Should -BeTrue
        $script:FsTestErrors.Count | Should -Be 0
        Should -Invoke Show-Success -Times 1 -Exactly
      }

      It 'does nothing when the policy already complies' {
        $script:FsTestState.Sddl = "O:$($fsTiSid)G:$($fsTiSid)D:P(A;;FA;;;SY)(A;;FA;;;BA)"
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        Should -Invoke Invoke-FileSecurityTemplate -Times 0 -Exactly
      }

      It 'does nothing when the object does not exist' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        $meta.IsValid = $false
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        Should -Invoke Invoke-FileSecurityTemplate -Times 0 -Exactly
      }

      It 'continues with a warning when secedit ends with a code but the DACL was applied' {
        $script:FsTestState.SeceditExitCode = 3
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        $meta.IsValid | Should -BeTrue
        $script:FsTestErrors.Count | Should -Be 0
        $script:FsTestWarnings | Where-Object { $_ -like '*código 3*' } | Should -Not -BeNullOrEmpty
      }

      It 'reports an error when secedit fails and the DACL was not applied' {
        $script:FsTestState.SeceditExitCode = 1
        $script:FsTestState.SeceditApplies = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        $meta.IsValid | Should -BeFalse
        $script:FsTestErrors.Count | Should -Be 1
        $script:FsTestErrors[0] | Should -BeLike '*código 1*'
      }

      It 'warns, without an error, when secedit succeeds but the DACL does not match (the validation loop retries)' {
        $script:FsTestState.SeceditApplies = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Set'
        $meta.IsValid | Should -BeFalse
        $script:FsTestErrors.Count | Should -Be 0
        $script:FsTestWarnings | Where-Object { $_ -like '*no coinciden*' } | Should -Not -BeNullOrEmpty
      }
    }

    Context 'Backup' {
      It 'saves the full descriptor and survives a JSON round trip' {
        $meta = New-FsTestMeta
        $backup = @{}
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Backup' -Backup $backup
        Should -Invoke Save-Backup -Times 1 -Exactly
        $entry = $backup['FileAcl_Clip']
        $entry.WinEnsBackupEntry | Should -Be 3
        $entry.Path | Should -Be $fsClipPath
        $entry.Exists | Should -BeTrue
        $entry.Value | Should -Be $fsClipSddl

        $loaded = ConvertTo-FsTestLoadedEntry -Entry $entry
        $problemList = Get-BackupEntryProblems -Entry $loaded['FileAcl_Clip']
        @($problemList).Count | Should -Be 0
        $read = ConvertFrom-FileSecurityBackupEntry -Entry $loaded['FileAcl_Clip']
        $read.Path | Should -Be $fsClipPath
        $read.Exists | Should -BeTrue
        $read.Value | Should -Be $fsClipSddl
        $read.Owner | Should -Be $fsTiSid
      }

      It 'records a missing object without a descriptor' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta
        $backup = @{}
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Backup' -Backup $backup
        $loaded = ConvertTo-FsTestLoadedEntry -Entry $backup['FileAcl_Clip']
        $read = ConvertFrom-FileSecurityBackupEntry -Entry $loaded['FileAcl_Clip']
        $read.Exists | Should -BeFalse
        $read.Value | Should -BeNullOrEmpty
        $read.Owner | Should -BeNullOrEmpty
      }

      It 'rejects an entry <Case>' -ForEach @(
        @{ Case = 'of another format'; BadEntry = @{ WinEnsBackupEntry = 2; Path = 'C:\Windows\System32\clip.exe'; Exists = $true; Value = 'O:BAG:SYD:P(A;;FA;;;BA)' } }
        @{ Case = 'without a path'; BadEntry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 'O:BAG:SYD:P(A;;FA;;;BA)' } }
        @{ Case = 'that existed without a descriptor'; BadEntry = @{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\clip.exe'; Exists = $true; Value = $null } }
        @{ Case = 'with a descriptor that is not valid'; BadEntry = @{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\clip.exe'; Exists = $true; Value = 'D:P(A;;XX;;;ZZ)' } }
        @{ Case = 'with a line break in the descriptor'; BadEntry = @{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\clip.exe'; Exists = $true; Value = "O:BAG:SYD:P(A;;FA;;;BA)`r`n[Registry Values]" } }
        @{ Case = 'that did not exist with a descriptor'; BadEntry = @{ WinEnsBackupEntry = 3; Path = 'C:\Windows\System32\clip.exe'; Exists = $false; Value = 'O:BAG:SYD:P(A;;FA;;;BA)' } }
      ) {
        { ConvertFrom-FileSecurityBackupEntry -Entry $BadEntry } | Should -Throw
      }
    }

    Context 'Restore and RestorePending' {
      BeforeEach {
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; AppliedChanges = 0; ManualActions = @() }
        # The guide's DACL was applied and the owner was changed (for example, by takeown)
        $script:FsTestState.Sddl = "O:BAG:$($fsTiSid)D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"
        $script:FsTestBackup = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = $fsClipPath; Exists = $true; Value = $fsClipSddl })
      }

      It 'plans the restore when the descriptor differs from the backup' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $script:FsTestBackup
        $meta.RestorePending | Should -BeTrue
        $meta.RestoreUnavailable | Should -BeFalse
      }

      It 'writes back the saved descriptor and then the owner when secedit does not apply it' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $script:FsTestBackup
        $script:FsTestCalls.Count | Should -Be 1
        $script:FsTestCalls[0].Path | Should -Be $fsClipPath
        $script:FsTestCalls[0].Sddl | Should -BeLike "O:$($fsTiSid)G:$($fsTiSid)D:P(*"
        $script:FsTestOwnerCalls.Count | Should -Be 1
        $script:FsTestOwnerCalls[0].Path | Should -Be $fsClipPath
        $script:FsTestOwnerCalls[0].Sid | Should -Be $fsTiSid
        $meta.CurrentOwner | Should -Be $fsTiSid
        Test-FileSecurityDaclMatch -Current $script:FsTestState.Sddl -Expected $fsClipSddl | Should -BeTrue
        $script:FsTestErrors.Count | Should -Be 0
        $script:Info.AppliedChanges | Should -Be 1
        Should -Invoke Show-Success -Times 1 -Exactly
      }

      It 'does not call icacls when secedit restores the owner' {
        $script:FsTestState.SeceditSetsOwner = $true
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $script:FsTestBackup
        $script:FsTestCalls.Count | Should -Be 1
        $script:FsTestOwnerCalls.Count | Should -Be 0
        $meta.CurrentOwner | Should -Be $fsTiSid
      }

      It 'does nothing when the object already has the saved descriptor' {
        $script:FsTestState.Sddl = $fsClipSddl
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $script:FsTestBackup
        $meta.RestorePending | Should -BeFalse
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $script:FsTestBackup
        $script:FsTestCalls.Count | Should -Be 0
        $script:FsTestOwnerCalls.Count | Should -Be 0
      }

      It 'restores the owner even when only the owner differs' {
        $script:FsTestState.Sddl = "O:BAG:$($fsTiSid)D:P(A;;0x1200a9;;;SY)(A;;0x1200a9;;;BA)(A;;0x1200a9;;;BU)(A;;FA;;;$fsTiSid)(A;;0x1200a9;;;AC)(A;;0x1200a9;;;S-1-15-2-2)"
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $script:FsTestBackup
        $meta.RestorePending | Should -BeTrue
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $script:FsTestBackup
        $script:FsTestOwnerCalls.Count | Should -Be 1
        $meta.CurrentOwner | Should -Be $fsTiSid
      }

      It 'does not restore a backup taken for another path' {
        $other = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = 'C:\Windows\SysWOW64\clip.exe'; Exists = $true; Value = $fsClipSddl })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $other
        $script:FsTestCalls.Count | Should -Be 0
        $script:FsTestOwnerCalls.Count | Should -Be 0
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'FileAcl_Clip' -and $_.Reason -like '*ha cambiado*' }).Count | Should -Be 1
      }

      It 'marks a backup taken for another path as not restorable when planning' {
        $other = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = 'C:\Windows\SysWOW64\clip.exe'; Exists = $true; Value = $fsClipSddl })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $other
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'FileAcl_Clip' }).Count | Should -Be 1
      }

      It 'accepts another spelling of the same path' {
        $spelled = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = "$($fsClipPath.ToUpperInvariant())"; Exists = $true; Value = $fsClipSddl })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $spelled
        $script:FsTestCalls.Count | Should -Be 1
      }

      It 'does nothing when the object did not exist when the backup was taken' {
        $absent = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = $fsClipPath; Exists = $false; Value = $null })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $absent
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $absent
        $script:FsTestCalls.Count | Should -Be 0
        $script:FsTestErrors.Count | Should -Be 0
      }

      It 'asks for a manual action when the object no longer exists' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $script:FsTestBackup
        $meta.RestoreUnavailable | Should -BeTrue
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $script:FsTestBackup
        $script:FsTestCalls.Count | Should -Be 0
        @($script:Info.ManualActions | Where-Object { $_.Reason -like '*No existe*' }).Count | Should -Be 1
      }

      It 'reports a backup entry that is not valid' {
        $bad = @{ FileAcl_Clip = @{ WinEnsBackupEntry = 3; Path = $fsClipPath; Exists = $true; Value = 'D:P(A;;XX;;;ZZ)' } }
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'RestorePending' -Backup $bad
        $meta.RestorePending | Should -BeTrue
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Restore' -Backup $bad
        $script:FsTestCalls.Count | Should -Be 0
        $script:FsTestErrors.Count | Should -Be 1
      }

      It 'removes the inherited ACEs of an unprotected DACL before writing it back' {
        $sddl = Get-FileSecurityRestoreSddl -Sddl 'O:BAG:SYD:AI(A;OICI;FA;;;BA)(A;OICIID;FA;;;SY)'
        $sddl | Should -Be 'O:BAG:SYD:AI(A;OICI;FA;;;BA)'
      }
    }

    Context 'Assert' {
      It 'retries Set when the DACL still does not match' {
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Assert'
        $script:FsTestCalls.Count | Should -Be 1
        $script:AnyPolicyNotValidated | Should -BeTrue
        $meta.IsValid | Should -BeTrue
      }

      It 'does not retry Set when the DACL matches' {
        $script:FsTestState.Sddl = "O:$($fsTiSid)G:$($fsTiSid)D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Assert'
        $script:FsTestCalls.Count | Should -Be 0
        $script:AnyPolicyNotValidated | Should -BeFalse
      }

      It 'does not retry Set when the object does not exist' {
        $script:FsTestState.Exists = $false
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Assert'
        $script:FsTestCalls.Count | Should -Be 0
        $script:AnyPolicyNotValidated | Should -BeFalse
      }

      It 'retries the restore when the descriptor still differs from the backup' {
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; AppliedChanges = 0; ManualActions = @() }
        $script:FsTestState.Sddl = "O:$($fsTiSid)G:$($fsTiSid)D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"
        $backup = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = $fsClipPath; Exists = $true; Value = $fsClipSddl })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Assert' -Backup $backup
        $script:FsTestCalls.Count | Should -Be 1
        $script:AnyPolicyNotValidated | Should -BeTrue
      }

      It 'does not retry the restore of a backup taken for another path' {
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; AppliedChanges = 0; ManualActions = @() }
        $other = ConvertTo-FsTestLoadedEntry -Entry ([ordered]@{ WinEnsBackupEntry = 3; Path = 'C:\Windows\SysWOW64\clip.exe'; Exists = $true; Value = $fsClipSddl })
        $meta = New-FsTestMeta
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Initialize'
        Invoke-FsTestAction -PolicyMeta $meta -Action 'Assert' -Backup $other
        $script:FsTestCalls.Count | Should -Be 0
        $script:AnyPolicyNotValidated | Should -BeFalse
      }
    }
  }

  Describe 'Invoke-FileSecurityTemplate' {
    BeforeEach {
      # The shared BeforeEach resets the module state, including the temporary folder
      $script:TempFolder = Join-Path $TestDrive 'FsTemp'
      New-Item -Path $script:TempFolder -ItemType Directory -Force | Out-Null
      $script:FsTestSecedit = @{ Template = $null; Arguments = $null; ExitCode = 0; WriteBlocked = $null }
      Mock secedit.exe {
        $script:FsTestSecedit.Arguments = @($args)
        $cfgIndex = [array]::IndexOf(@($args), '/cfg')
        $cfgPath = $args[$cfgIndex + 1]
        $script:FsTestSecedit.Template = Get-Content -LiteralPath $cfgPath -Encoding Unicode
        # Nobody can modify the template while secedit runs
        try {
          $stream = [System.IO.File]::Open($cfgPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
          $stream.Dispose()
          $script:FsTestSecedit.WriteBlocked = $false
        }
        catch {
          $script:FsTestSecedit.WriteBlocked = $true
        }
        # $LASTEXITCODE is global; Set-Variable avoids a $global: reference (PSAvoidGlobalVars)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:FsTestSecedit.ExitCode
      }
    }

    AfterAll {
      $script:TempFolder = $null
    }

    It 'writes a [File Security] template, keeps it locked while secedit runs and removes it afterwards' {
      Invoke-FileSecurityTemplate -Path 'C:\Windows\System32\clip.exe' -Mode 0 -Sddl $fsPackageSddl
      $script:FsTestSecedit.Template | Should -Be @(
        '[Unicode]'
        'Unicode=yes'
        '[Version]'
        'signature="$CHICAGO$"'
        'Revision=1'
        '[File Security]'
        '"C:\Windows\System32\clip.exe",0,"D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"'
      )
      $script:FsTestSecedit.WriteBlocked | Should -BeTrue
      $script:FsTestSecedit.Arguments | Should -Contain '/configure'
      $script:FsTestSecedit.Arguments[[array]::IndexOf($script:FsTestSecedit.Arguments, '/areas') + 1] | Should -Be 'FILESTORE'
      $script:FsTestSecedit.Arguments | Should -Contain '/quiet'
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'keeps the owner and the group of a restored descriptor' {
      Invoke-FileSecurityTemplate -Path 'C:\Windows\System32\clip.exe' -Mode 0 -Sddl $fsClipSddl
      $script:FsTestSecedit.Template[-1] | Should -BeLike "`"C:\Windows\System32\clip.exe`",0,`"O:$($fsTiSid)G:$($fsTiSid)D:P(*"
    }

    It 'throws when secedit ends with an error code and removes the temporary files' {
      $script:FsTestSecedit.ExitCode = 1
      { Invoke-FileSecurityTemplate -Path 'C:\Windows\System32\clip.exe' -Mode 0 -Sddl $fsPackageSddl } | Should -Throw '*código 1*'
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'never runs secedit with <Case>' -ForEach @(
      @{ Case = 'a quote in the path'; TargetPath = 'C:\Windows\System32\clip.exe",0,"D:P'; TargetMode = 0; TargetSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' }
      @{ Case = 'a line break in the path'; TargetPath = "C:\Windows\clip.exe`r`n[Registry Values]"; TargetMode = 0; TargetSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' }
      @{ Case = 'a relative path'; TargetPath = 'System32\clip.exe'; TargetMode = 0; TargetSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' }
      @{ Case = 'a mode that is not valid'; TargetPath = 'C:\Windows\System32\clip.exe'; TargetMode = 3; TargetSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' }
      @{ Case = 'an SDDL that is not valid'; TargetPath = 'C:\Windows\System32\clip.exe'; TargetMode = 0; TargetSddl = 'D:P(A;;XX;;;ZZ)' }
      @{ Case = 'an SDDL without a DACL'; TargetPath = 'C:\Windows\System32\clip.exe'; TargetMode = 0; TargetSddl = 'O:BAG:SY' }
    ) {
      { Invoke-FileSecurityTemplate -Path $TargetPath -Mode $TargetMode -Sddl $TargetSddl } | Should -Throw
      Should -Invoke secedit.exe -Times 0 -Exactly
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }
  }

  Describe 'Set-FileSecurityOwner' {
    BeforeEach {
      $script:FsTestIcacls = @{ Arguments = $null; ExitCode = 0 }
      Mock icacls.exe {
        $script:FsTestIcacls.Arguments = @($args)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:FsTestIcacls.ExitCode
      }
    }

    It 'sets the owner of the object itself with icacls' {
      Set-FileSecurityOwner -Path 'C:\Windows\System32\clip.exe' -Sid $fsTiSid
      Should -Invoke icacls.exe -Times 1 -Exactly
      $script:FsTestIcacls.Arguments | Should -Be @('C:\Windows\System32\clip.exe', '/setowner', "*$fsTiSid", '/Q')
    }

    It 'throws when icacls fails' {
      $script:FsTestIcacls.ExitCode = 5
      { Set-FileSecurityOwner -Path 'C:\Windows\System32\clip.exe' -Sid $fsTiSid } | Should -Throw '*código 5*'
    }

    It 'never runs icacls with a SID that is not valid' {
      { Set-FileSecurityOwner -Path 'C:\Windows\System32\clip.exe' -Sid 'NT SERVICE\TrustedInstaller' } | Should -Throw
      { Set-FileSecurityOwner -Path 'C:\Windows\System32\clip.exe' -Sid 'S-1-5-18 /T' } | Should -Throw
      Should -Invoke icacls.exe -Times 0 -Exactly
    }
  }
}
}
