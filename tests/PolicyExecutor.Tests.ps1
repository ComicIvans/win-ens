###############################################################################
# PolicyExecutor.Tests.ps1
# Pester 5+ tests for the policy comparison and secedit helpers.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest

  # Registry policies of the catalog and of the profiles (data files only: Custom policies are scripts)
  $registryPolicies = @(Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles') -Recurse -File -Filter '*.psd1' | ForEach-Object {
      $data = Import-PowerShellDataFile -Path $_.FullName
      if ($data.Type -eq 'Registry') {
        @{ Name = $_.BaseName; Path = "$($data.Path)"; ValueKind = "$($data.ValueKind)"; File = $_.FullName }
      }
    })
}

InModuleScope WinEns -Parameters @{ RegistryPolicies = $registryPolicies } {
  BeforeAll {
    Reset-WinEnsState
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'ConvertTo-PolicyNumber' {
    It 'converts <Value> to <Expected>' -ForEach @(
      @{ Value = 5; Expected = 5 }
      @{ Value = '-1'; Expected = -1 }
      @{ Value = ' 15 '; Expected = 15 }
      @{ Value = '4294967295'; Expected = 4294967295 }
    ) {
      ConvertTo-PolicyNumber $Value | Should -Be $Expected
    }

    It 'returns $null for non-integer values (<Value>)' -ForEach @(
      @{ Value = $null }
      @{ Value = '' }
      @{ Value = '5a' }
      @{ Value = '1.5' }
      @{ Value = $true }
      @{ Value = @(1) }
    ) {
      ConvertTo-PolicyNumber $Value | Should -BeNullOrEmpty
    }
  }

  Describe 'Test-PolicyNumericValue' {
    Context 'LessOrEqual with MinimumValue (e.g. account lockout threshold <= 5, at least 1)' {
      It 'accepts <Current>' -ForEach @(
        @{ Current = 1 }
        @{ Current = 3 }
        @{ Current = 5 }
        @{ Current = '5' }
      ) {
        Test-PolicyNumericValue -Current $Current -Expected 5 -Method LessOrEqual -MinimumValue 1 | Should -BeTrue
      }

      It 'rejects <Current>' -ForEach @(
        @{ Current = 0 }
        @{ Current = -1 }
        @{ Current = '-1' }
        @{ Current = 6 }
        @{ Current = $null }
        @{ Current = 'abc' }
        @{ Current = @(3) }
      ) {
        Test-PolicyNumericValue -Current $Current -Expected 5 -Method LessOrEqual -MinimumValue 1 | Should -BeFalse
      }
    }

    It 'keeps accepting 0 when no MinimumValue is given' {
      Test-PolicyNumericValue -Current 0 -Expected 5 -Method LessOrEqual | Should -BeTrue
    }

    It 'rejects -1 as a string, which used to compare as text' {
      # "-1" -le 60 is $true in PowerShell; the value must be converted before comparing
      Test-PolicyNumericValue -Current '-1' -Expected 60 -Method LessOrEqual -MinimumValue 1 | Should -BeFalse
    }

    Context 'GreaterOrEqual with MaximumValue' {
      It 'accepts values in range' {
        Test-PolicyNumericValue -Current 20 -Expected 15 -Method GreaterOrEqual -MaximumValue 99 | Should -BeTrue
      }
      It 'rejects values below the expected value' {
        Test-PolicyNumericValue -Current 14 -Expected 15 -Method GreaterOrEqual | Should -BeFalse
      }
      It 'rejects values above MaximumValue' {
        Test-PolicyNumericValue -Current 100 -Expected 15 -Method GreaterOrEqual -MaximumValue 99 | Should -BeFalse
      }
    }

    Context 'EnforceExpectedValue' {
      It 'rejects a stricter value' {
        Test-PolicyNumericValue -Current 3 -Expected 5 -Method LessOrEqual -MinimumValue 1 -EnforceExpectedValue | Should -BeFalse
      }
      It 'accepts the exact value' {
        Test-PolicyNumericValue -Current 5 -Expected 5 -Method LessOrEqual -MinimumValue 1 -EnforceExpectedValue | Should -BeTrue
      }
    }
  }

  Describe 'Test-PolicyValueEqual' {
    It 'returns <Expected> for <Name>' -ForEach @(
      @{ Name = 'two nulls'; A = $null; B = $null; Expected = $true }
      @{ Name = 'null and 0'; A = $null; B = 0; Expected = $false }
      @{ Name = '0 and null'; A = 0; B = $null; Expected = $false }
      @{ Name = 'equal numbers'; A = 4; B = 4; Expected = $true }
      @{ Name = 'int and long'; A = [int]4; B = [long]4; Expected = $true }
      @{ Name = 'different numbers'; A = 4; B = 3; Expected = $false }
      @{ Name = 'equal strings'; A = 'abc'; B = 'abc'; Expected = $true }
      @{ Name = 'equal lists'; A = @('a', 'b'); B = @('a', 'b'); Expected = $true }
      @{ Name = 'lists in different order'; A = @('a', 'b'); B = @('b', 'a'); Expected = $false }
      @{ Name = 'lists of different length'; A = @('a', 'b'); B = @('a'); Expected = $false }
      @{ Name = 'list and one of its elements'; A = @('a', 'b'); B = 'a'; Expected = $false }
      @{ Name = 'empty lists'; A = @(); B = @(); Expected = $true }
    ) {
      Test-PolicyValueEqual -Current $A -Expected $B | Should -Be $Expected
    }
  }

  Describe 'Get-SecurityPolicyLineValue' {
    BeforeAll {
      $lines = @(
        '[System Access]',
        'MinimumPasswordAge = 1',
        'MaximumPasswordAge = -1',
        'LockoutBadCountExtra = 9',
        'lockoutbadcount = 0',
        'NewAdministratorName = "Admin"',
        '[Privilege Rights]',
        'SeDenyNetworkLogonRight = *S-1-5-32-546,*S-1-5-113'
      )
    }

    It 'converts negative integers' {
      Get-SecurityPolicyLineValue -Lines $lines -Property 'MaximumPasswordAge' | Should -Be -1
      Get-SecurityPolicyLineValue -Lines $lines -Property 'MaximumPasswordAge' | Should -BeOfType [int]
    }

    It 'matches the property name exactly and case-insensitively' {
      Get-SecurityPolicyLineValue -Lines $lines -Property 'LockoutBadCount' | Should -Be 0
    }

    It 'returns text values as they are' {
      Get-SecurityPolicyLineValue -Lines $lines -Property 'SeDenyNetworkLogonRight' | Should -Be '*S-1-5-32-546,*S-1-5-113'
      Get-SecurityPolicyLineValue -Lines $lines -Property 'NewAdministratorName' | Should -Be '"Admin"'
    }

    It 'returns $null for missing properties' {
      Get-SecurityPolicyLineValue -Lines $lines -Property 'ResetLockoutCount' | Should -BeNullOrEmpty
    }
  }

  Describe 'Test-SecurityTemplateEntry' {
    It 'accepts <Name>' -ForEach @(
      @{ Name = 'a number'; Property = 'LockoutBadCount'; Value = 5 }
      @{ Name = 'a SID list'; Property = 'SeDenyNetworkLogonRight'; Value = '*S-1-5-32-546,*S-1-5-113' }
      @{ Name = 'an array of SIDs'; Property = 'SeDenyNetworkLogonRight'; Value = @('*S-1-5-32-546', '*S-1-5-113') }
      @{ Name = 'an empty value'; Property = 'SeTcbPrivilege'; Value = $null }
      @{ Name = 'a registry value path'; Property = 'MACHINE\System\CurrentControlSet\Control\Lsa\LimitBlankPasswordUse'; Value = '4,1' }
    ) {
      Test-SecurityTemplateEntry -Property $Property -Value $Value | Should -BeTrue
    }

    It 'rejects <Name>' -ForEach @(
      @{ Name = 'a value with a line break'; Property = 'LockoutBadCount'; Value = "5`r`n[Privilege Rights]" }
      @{ Name = 'a value with a section header'; Property = 'LockoutBadCount'; Value = '5 [Privilege Rights]' }
      @{ Name = 'a property with an equals sign'; Property = 'LockoutBadCount = 0'; Value = 5 }
      @{ Name = 'a property with a line break'; Property = "A`nB"; Value = 5 }
      @{ Name = 'a dictionary'; Property = 'LockoutBadCount'; Value = @{ a = 1 } }
      @{ Name = 'a very long value'; Property = 'LockoutBadCount'; Value = ('a' * 9000) }
    ) {
      Test-SecurityTemplateEntry -Property $Property -Value $Value | Should -BeFalse
    }
  }

  Describe 'Invoke-SecurityTemplate' {
    BeforeAll {
      $script:TempFolder = Join-Path $TestDrive 'Temp'
      New-Item -Path $script:TempFolder -ItemType Directory -Force | Out-Null
    }

    AfterAll {
      $script:TempFolder = $null
    }

    BeforeEach {
      $script:WinEnsTestSecedit = @{ Arguments = $null; Template = $null; ExitCode = 0 }
      Mock secedit.exe {
        $script:WinEnsTestSecedit.Arguments = @($args)
        $cfgIndex = [array]::IndexOf(@($args), '/cfg')
        $script:WinEnsTestSecedit.Template = Get-Content -LiteralPath $args[$cfgIndex + 1] -Encoding Unicode
        # $LASTEXITCODE is global; Set-Variable avoids a $global: reference (PSAvoidGlobalVars)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:WinEnsTestSecedit.ExitCode
      }
    }

    It 'writes a minimal template with only the given setting' {
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      $script:WinEnsTestSecedit.Template | Should -Be @(
        '[Unicode]',
        'Unicode=yes',
        '[System Access]',
        'LockoutBadCount = 5',
        '[Version]',
        'signature="$CHICAGO$"',
        'Revision=1'
      )
    }

    It 'uses a temporary database and the area of the setting' {
      Invoke-SecurityTemplate -Area 'Privilege Rights' -Settings ([ordered]@{ SeTcbPrivilege = $null })
      $arguments = $script:WinEnsTestSecedit.Arguments
      $arguments[[array]::IndexOf($arguments, '/areas') + 1] | Should -Be 'USER_RIGHTS'
      $database = $arguments[[array]::IndexOf($arguments, '/db') + 1]
      $database | Should -BeLike "$($script:TempFolder)*"
      $database | Should -Not -BeLike '*local.sdb'
      $script:WinEnsTestSecedit.Template | Should -Contain 'SeTcbPrivilege ='
    }

    It 'maps System Access to SECURITYPOLICY' {
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      $arguments = $script:WinEnsTestSecedit.Arguments
      $arguments[[array]::IndexOf($arguments, '/areas') + 1] | Should -Be 'SECURITYPOLICY'
    }

    It 'removes its temporary files' {
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'clears the cached export' {
      $script:SecpolLines = @('cached')
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      $script:SecpolLines | Should -BeNullOrEmpty
    }

    It 'clears the cached audit subcategories only after an Event Audit template' {
      $script:AuditPolicyLines = @('cached')
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      $script:AuditPolicyLines | Should -Be @('cached')
      Invoke-SecurityTemplate -Area 'Event Audit' -Settings ([ordered]@{ AuditPolicyChange = 3 })
      $script:AuditPolicyLines | Should -BeNullOrEmpty
      $script:AuditPolicyLines = $null
    }

    It 'throws when secedit fails' {
      $script:WinEnsTestSecedit.ExitCode = 1
      { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'refuses values that would inject other settings' {
      { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = "5`r`n[Privilege Rights]`r`nSeDebugPrivilege = *S-1-1-0" }) } | Should -Throw
      Should -Invoke secedit.exe -Times 0 -Exactly
    }

    It 'refuses unsupported areas' {
      { Invoke-SecurityTemplate -Area 'File Security' -Settings ([ordered]@{ A = 1 }) } | Should -Throw
      Should -Invoke secedit.exe -Times 0 -Exactly
    }
  }

  Describe 'ConvertTo-ServiceStartValue' {
    It 'converts <Value> to <Expected>' -ForEach @(
      @{ Value = 'Automatic'; Expected = 2 }
      @{ Value = 'Manual'; Expected = 3 }
      @{ Value = 'Disabled'; Expected = 4 }
      @{ Value = 4; Expected = 4 }
      @{ Value = '0'; Expected = 0 }
    ) {
      ConvertTo-ServiceStartValue $Value | Should -Be $Expected
    }

    It 'converts the start type returned by Get-Service' {
      $service = Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.StartType -eq 'Disabled' } | Select-Object -First 1
      if (-not $service) { Set-ItResult -Skipped -Because 'there is no disabled service on this computer' }
      ConvertTo-ServiceStartValue $service.StartType | Should -Be 4
    }

    It 'returns $null for invalid values (<Value>)' -ForEach @(
      @{ Value = $null }
      @{ Value = 5 }
      @{ Value = -1 }
      @{ Value = 'Disabled; Remove-Item C:\' }
    ) {
      ConvertTo-ServiceStartValue $Value | Should -BeNullOrEmpty
    }
  }

  Describe 'Test-RegistryBackupValue' {
    It 'returns <Expected> for <Name>' -ForEach @(
      @{ Name = 'a null value'; Value = $null; Kind = 'DWord'; Expected = $true }
      @{ Name = 'a DWord number'; Value = 5; Kind = 'DWord'; Expected = $true }
      @{ Name = 'a DWord text'; Value = 'abc'; Kind = 'DWord'; Expected = $false }
      @{ Name = 'a string'; Value = 'abc'; Kind = 'String'; Expected = $true }
      @{ Name = 'a string given as dictionary'; Value = @{ a = 1 }; Kind = 'String'; Expected = $false }
      @{ Name = 'a MultiString list'; Value = @('a', 'b'); Kind = 'MultiString'; Expected = $true }
      @{ Name = 'a MultiString list with a number'; Value = @('a', 1); Kind = 'MultiString'; Expected = $false }
      @{ Name = 'an unknown kind'; Value = 1; Kind = 'Binary'; Expected = $false }
    ) {
      Test-RegistryBackupValue -Value $Value -ValueKind $Kind | Should -Be $Expected
    }

    It 'returns <Expected> for <Name>' -ForEach @(
      @{ Name = 'a list of bytes'; Value = @(0, 255, 16); Kind = 'Binary'; Expected = $true }
      @{ Name = 'a byte out of range'; Value = @(0, 256); Kind = 'Binary'; Expected = $false }
      @{ Name = 'a text for a binary value'; Value = 'ab'; Kind = 'Binary'; Expected = $false }
      @{ Name = 'a QWord number'; Value = 5; Kind = 'QWord'; Expected = $true }
      @{ Name = 'a number for a String (backups of 2.0.0)'; Value = 1; Kind = 'String'; Expected = $true }
      @{ Name = 'a dictionary for a MultiString'; Value = @{ a = 'b' }; Kind = 'MultiString'; Expected = $false }
      @{ Name = 'a kind that cannot be restored'; Value = 1; Kind = 'None'; Expected = $false }
    ) {
      Test-RegistryBackupValue -Value $Value -ValueKind $Kind | Should -Be $Expected
    }
  }

  Describe 'Test-PolicyCompliance' {
    BeforeAll {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
      function New-ComplianceMeta {
        param([string]$Method, [object]$Expected, [object]$Allowed, [object]$Minimum, [object]$Maximum)
        $meta = [PSCustomObject]@{ Name = 'P'; Type = 'Registry'; ComparisonMethod = $Method; ExpectedValue = $Expected }
        if ($PSBoundParameters.ContainsKey('Allowed')) { $meta | Add-Member -NotePropertyName AllowedValues -NotePropertyValue $Allowed }
        if ($PSBoundParameters.ContainsKey('Minimum')) { $meta | Add-Member -NotePropertyName MinimumValue -NotePropertyValue $Minimum }
        if ($PSBoundParameters.ContainsKey('Maximum')) { $meta | Add-Member -NotePropertyName MaximumValue -NotePropertyValue $Maximum }
        return $meta
      }
    }

    AfterAll {
      $script:Config = $null
    }

    It 'accepts any allowed value, and only the expected one with EnforceMinimumPolicyValues' {
      $meta = New-ComplianceMeta -Method 'AllowedValues' -Expected '1' -Allowed @('1', '2', '3')
      Test-PolicyCompliance -PolicyMeta $meta -Value '2' | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $meta -Value '0' | Should -BeFalse
      Test-PolicyCompliance -PolicyMeta $meta -Value $null | Should -BeFalse
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $true }
      try {
        Test-PolicyCompliance -PolicyMeta $meta -Value '2' | Should -BeFalse
        Test-PolicyCompliance -PolicyMeta $meta -Value '1' | Should -BeTrue
      }
      finally {
        $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
      }
    }

    It 'throws when an AllowedValues policy has no allowed values (also for security policies)' {
      $meta = [PSCustomObject]@{ Name = 'P'; Type = 'Security'; ComparisonMethod = 'AllowedValues'; ExpectedValue = 1 }
      { Test-PolicyCompliance -PolicyMeta $meta -Value 1 } | Should -Throw
    }

    It 'throws for a method that the shared comparison does not handle (PrivilegeSet stays in the security type)' {
      $meta = New-ComplianceMeta -Method 'PrivilegeSet' -Expected '*S-1-5-32-544'
      { Test-PolicyCompliance -PolicyMeta $meta -Value '*S-1-5-32-544' } | Should -Throw
    }

    It 'evaluates the numeric methods with their bounds' {
      $meta = New-ComplianceMeta -Method 'GreaterOrEqual' -Expected 33554432 -Maximum 4294901760
      Test-PolicyCompliance -PolicyMeta $meta -Value 33554432 | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $meta -Value 4294901760 | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $meta -Value 4294967295 | Should -BeFalse
      Test-PolicyCompliance -PolicyMeta $meta -Value 16777216 | Should -BeFalse
    }

    It 'keeps a missing ExactSet value different from an empty list (<Case>)' -ForEach @(
      @{ Case = 'missing value'; Value = $null; Expected = $false }
      @{ Case = 'empty list'; Value = @(); Expected = $true }
      @{ Case = 'one element'; Value = @('x'); Expected = $false }
    ) {
      $meta = New-ComplianceMeta -Method 'ExactSet' -Expected @()
      Test-PolicyCompliance -PolicyMeta $meta -Value $Value | Should -Be $Expected
    }

    It 'does not split a REG_MULTI_SZ element that contains a comma' {
      $meta = New-ComplianceMeta -Method 'ExactSet' -Expected @('a,b')
      Test-PolicyCompliance -PolicyMeta $meta -Value ([string[]]@('a,b')) | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $meta -Value ([string[]]@('a', 'b')) | Should -BeFalse
    }

    It 'compares ExactSet lists as case-insensitive sets' {
      $meta = New-ComplianceMeta -Method 'ExactSet' -Expected @('System\A', 'Software\B')
      Test-PolicyCompliance -PolicyMeta $meta -Value @('software\b', 'SYSTEM\A') | Should -BeTrue
    }

    It 'returns <Expected> for the Subset method with <Case>' -ForEach @(
      @{ Case = 'a subset in another case'; Value = @('software\b'); Expected = $true }
      @{ Case = 'the whole list'; Value = @('System\A', 'Software\B'); Expected = $true }
      @{ Case = 'an empty list'; Value = @(); Expected = $true }
      @{ Case = 'an element that is not allowed'; Value = @('System\A', 'System\C'); Expected = $false }
      @{ Case = 'a missing value'; Value = $null; Expected = $false }
    ) {
      $meta = New-ComplianceMeta -Method 'Subset' -Expected @('System\A', 'Software\B')
      Test-PolicyCompliance -PolicyMeta $meta -Value $Value | Should -Be $Expected
    }

    It 'checks NotEmpty values, lists included' {
      $meta = New-ComplianceMeta -Method 'NotEmpty' -Expected 'Aviso'
      Test-PolicyCompliance -PolicyMeta $meta -Value 'Texto' | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $meta -Value '  ' | Should -BeFalse
      Test-PolicyCompliance -PolicyMeta $meta -Value $null | Should -BeFalse
      Test-PolicyCompliance -PolicyMeta $meta -Value ([string[]]@()) | Should -BeFalse
      Test-PolicyCompliance -PolicyMeta $meta -Value ([string[]]@('Linea 1', 'Linea 2')) | Should -BeTrue
    }

    It 'gives the same result through the registry name kept for compatibility' {
      $meta = New-ComplianceMeta -Method 'AllowedValues' -Expected 1 -Allowed @(1)
      Test-RegistryPolicyCompliance -PolicyMeta $meta -Value 1 | Should -BeTrue
      Test-RegistryPolicyCompliance -PolicyMeta $meta -Value 0 | Should -BeFalse
    }
  }

  Describe 'Get-PolicyValueToken and ConvertTo-RegistryNormalizedSet' {
    It 'splits a string on commas and trims the elements' {
      $tokens = Get-PolicyValueToken -Source ' a, b ,,c '
      $tokens | Should -Be @('a', 'b', 'c')
    }

    It 'keeps each element of a list whole' {
      $tokens = Get-PolicyValueToken -Source ([string[]]@('a,b'))
      @($tokens).Count | Should -Be 1
      $tokens[0] | Should -Be 'a,b'
    }

    It 'returns an empty list for $null' {
      $tokens = Get-PolicyValueToken -Source $null
      @($tokens).Count | Should -Be 0
    }

    It 'normalizes into a sorted set of unique elements' {
      $set = ConvertTo-RegistryNormalizedSet -Source @('b', 'a', 'B')
      @($set).Count | Should -Be 2
      $set[0] | Should -Be 'a'
    }
  }

  Describe 'Get-RegistryPolicyTargetValue' {
    It 'writes the expected value for the methods other than Subset' {
      $meta = [PSCustomObject]@{ ComparisonMethod = 'ExactSet'; ExpectedValue = @('a', 'b') }
      $value = Get-RegistryPolicyTargetValue -PolicyMeta $meta -CurrentValue @('c')
      $value | Should -Be @('a', 'b')
    }

    It 'keeps only the allowed elements of the current list for Subset' {
      $meta = [PSCustomObject]@{ ComparisonMethod = 'Subset'; ExpectedValue = @('System\A', 'Software\B') }
      $value = Get-RegistryPolicyTargetValue -PolicyMeta $meta -CurrentValue @('system\a', 'System\C', 'SYSTEM\A')
      @($value).Count | Should -Be 1
      $value[0] | Should -Be 'system\a'
    }

    It 'writes the whole expected list for Subset when the value does not exist' {
      $meta = [PSCustomObject]@{ ComparisonMethod = 'Subset'; ExpectedValue = @('System\A', 'Software\B') }
      $value = Get-RegistryPolicyTargetValue -PolicyMeta $meta -CurrentValue $null
      $value | Should -Be @('System\A', 'Software\B')
    }
  }

  Describe 'Registry data conversion' {
    It 'reads a REG_DWORD above 2 GiB as its unsigned value' {
      ConvertFrom-RegistryData -Data ([int]-65536) -Kind 'DWord' | Should -Be 4294901760
    }

    It 'keeps a REG_MULTI_SZ with one element as a list' {
      $value = ConvertFrom-RegistryData -Data ([string[]]@('a,b')) -Kind 'MultiString'
      , $value | Should -BeOfType [string[]]
      @($value).Count | Should -Be 1
    }

    It 'writes a DWORD above Int32.MaxValue with the same bits' {
      ConvertTo-RegistryData -Value 4294901760 -ValueKind 'DWord' | Should -Be -65536
      ConvertTo-RegistryData -Value '5' -ValueKind 'DWord' | Should -BeOfType [int]
    }

    It 'converts lists for REG_MULTI_SZ and REG_BINARY' {
      $multi = ConvertTo-RegistryData -Value @('a') -ValueKind 'MultiString'
      , $multi | Should -BeOfType [string[]]
      $binary = ConvertTo-RegistryData -Value @(1, 255) -ValueKind 'Binary'
      , $binary | Should -BeOfType [byte[]]
    }

    It 'throws for a value that does not fit the kind (<Kind>)' -ForEach @(
      @{ Kind = 'DWord'; Value = 'abc' }
      @{ Kind = 'DWord'; Value = 4294967296 }
      @{ Kind = 'QWord'; Value = '1.5' }
      @{ Kind = 'Binary'; Value = @(300) }
      @{ Kind = 'None'; Value = 1 }
    ) {
      { ConvertTo-RegistryData -Value $Value -ValueKind $Kind } | Should -Throw
    }
  }

  Describe 'Registry policies of the catalog' {
    BeforeAll {
      # Value type of each registry policy under HKLM in the security templates of Windows
      # (HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SeCEdit\Reg Values, from sceregvl.inf): 1 = REG_SZ,
      # 4 = REG_DWORD, 7 = REG_MULTI_SZ. The policies that do not appear there (event logs, last logon information)
      # and the HKCU policies are not listed
      $sceTypes = @{
        DomainMember_RequireSignOrSeal = 4; DomainMember_RequireStrongKey = 4; DomainMember_SealWhenPossible = 4
        DomainMember_SignWhenPossible = 4; NetClient_SendPlaintextTo3rdPartySMB = 4; NetClient_SignAlways = 4
        NetClient_SignIfServerAgrees = 4; NetSec_LDAPClientSigning = 4; NetSec_LMCompatibilityLevel = 4
        NetSec_MinClientSessionSecurity = 4; NetSec_MinServerSessionSecurity = 4; NetSec_RestrictNTLM_AuditIncoming = 4
        NetSec_RestrictNTLM_AuditInDomain = 4; NetSec_RestrictNTLM_AuthInDomain = 4; NetSec_RestrictNTLM_Incoming = 4
        NetServer_ForceLogoff = 4; NetServer_SignIfClientAgrees = 4; NetServer_SMB_SignAlways = 4
        NetServer_SPNTargetNameValidation = 4; Logon_DisableCAD = 4; Logon_DontDisplayLastUserName = 4
        Logon_DontDisplayLockedUserId = 4; Logon_InactivityTimeoutSecs = 4; Logon_LegalNoticeCaption = 1
        Logon_LegalNoticeText = 7; DC_AllowServerOperatorsScheduleTasks = 4; DC_RefuseMachinePwdChange = 4
        UAC_AdminApprovalModeBuiltinAdmin = 4; UAC_AdminPromptBehavior = 4; UAC_EnableInstallerDetection = 4
        UAC_EnableLUA = 4; UAC_EnableVirtualization = 4; UAC_SecureDesktopPrompt = 4; UAC_UIAccessDesktop = 4
        UAC_UserPromptBehavior = 4; Accounts_LimitBlankPwdToConsole = 4; Crypto_ForceStrongKeyProtection = 4
        DC_LDAPServerSigningRequirements = 4; Devices_AllowUndockWithoutLogon = 4; Devices_PreventPrinterDriverInstall = 4
        Logon_SmartCardRemovalBehavior = 1; NetSec_AllowLocalSystemNullSessionFallback = 4
        NetSec_AllowPKU2UInternetIdentities = 4; NetSec_LocalSystemUseComputerIdentityForNTLM = 4; NetSec_NoLMHash = 4
        NetServer_AutoDisconnect = 4; Audit_ShutdownOnAuditFail = 4; Devices_AllowFormatAndEject = 1
        Devices_RestrictCDROM = 1; Devices_RestrictFloppy = 1; DomainMember_DisablePasswordChange = 4
        DomainMember_MaximumMachineAccountPwdAge = 4; Logon_CachedLogonsCount = 1; Logon_PasswordExpiryWarning = 4
        Logon_RequireDCAuthToUnlock = 4; Memory_ClearPageFileAtShutdown = 4; Network_AccessibleSharesAnonymous = 7
        Network_AnonNamedPipes = 7; Network_DontAllowAnonEnumSam = 4; Network_DontAllowAnonEnumSamAndShares = 4
        Network_DontAllowStoredCredsForNetworkAuth = 4; Network_EveryoneIncludesAnonymous = 4
        Network_RemoteRegPaths = 7; Network_RemoteRegPathsAndSubpaths = 7; Network_RestrictAnonPipesAndShares = 4
        Network_SharingSecurityModel = 4; RecoveryConsole_AdminAutoLogon = 4; RecoveryConsole_AllowFloppyAndAllDrives = 4
        Shutdown_AllowWithoutLogon = 4; System_OptionalSubsystems = 7; System_StrengthenDefaultSystemObjects = 4
      }
      $kindNames = @{ 1 = 'String'; 4 = 'DWord'; 7 = 'MultiString' }
      # The legal notice text is REG_MULTI_SZ in the template, but the policy writes a REG_SZ (any text kind is
      # accepted, see Test-RegistryValueKindMatch); it is reviewed separately because its value is configurable
      $knownDeviations = @('Logon_LegalNoticeText')
    }

    It '<Name> has a registry path without repeated backslashes' -ForEach $RegistryPolicies {
      $Path | Should -Not -Match '\\\\'
      $Path | Should -Match '^HK(LM|CU):\\[^\\]'
    }

    It '<Name> declares the value type of the security templates' -ForEach $RegistryPolicies {
      if (-not $sceTypes.ContainsKey($Name)) { Set-ItResult -Skipped -Because 'the policy is not in the security templates of Windows' ; return }
      if ($knownDeviations -contains $Name) { Set-ItResult -Skipped -Because 'known deviation, reviewed separately' ; return }
      $ValueKind | Should -Be $kindNames[$sceTypes[$Name]]
    }
  }

  Describe 'Registry policies that need their key (RequireExistingKey)' {
    BeforeAll {
      function New-RequiredKeyMeta {
        param([object]$NotApplicable = $null)
        [PSCustomObject]@{
          Name               = 'Svc_Template'
          Description        = 'Plantilla de un servicio por usuario'
          Type               = 'Registry'
          Path               = 'HKLM:\SYSTEM\CurrentControlSet\Services\WinEnsTestSvc'
          Property           = 'Start'
          ExpectedValue      = 4
          ValueKind          = 'DWord'
          ComparisonMethod   = 'AllowedValues'
          AllowedValues      = @(4)
          RequireExistingKey = $true
          CurrentValue       = $null
          IsValid            = $null
          Initialized        = $false
          NotApplicable      = $NotApplicable
        }
      }
    }

    BeforeEach {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
      $script:Info = [PSCustomObject]@{ Action = 'Set'; AppliedChanges = 0; ManualActions = @() }
      $script:KeyWarnings = New-Object System.Collections.Generic.List[string]
      $script:KeyMissing = @('HKLM:\SYSTEM\CurrentControlSet\Services\WinEnsTestSvc')
      Mock Show-Info { }
      Mock Show-Success { }
      Mock Show-Warning { $script:KeyWarnings.Add("$Message") }
      Mock Save-Backup { }
      Mock Exit-WithError { throw "EXIT: $Message" }
      Mock Get-RegistryValueInfo { [PSCustomObject]@{ Exists = $false; Value = $null; Kind = $null; MissingKeys = $script:KeyMissing } }
      Mock Set-RegistryPolicyValue { }
      $script:KeyPolicyInfo = [PSCustomObject]@{ Name = 'Svc_Template' }
    }

    It 'is not applicable when the key does not exist, and never creates it' {
      $meta = New-RequiredKeyMeta
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Initialize
      $meta.NotApplicable | Should -Be 'No existe la clave HKLM:\SYSTEM\CurrentControlSet\Services\WinEnsTestSvc'
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Set
      Should -Invoke Set-RegistryPolicyValue -Times 0 -Exactly
      ($script:KeyWarnings -join ' ') | Should -Match 'no la crea'
    }

    It 'keeps a reason that the policy already had' {
      $meta = New-RequiredKeyMeta -NotApplicable 'Solo en equipos de un dominio'
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Initialize
      $meta.NotApplicable | Should -Be 'Solo en equipos de un dominio'
    }

    It 'is applied as usual when the key exists' {
      $script:KeyMissing = @()
      Mock Get-RegistryValueInfo { [PSCustomObject]@{ Exists = $true; Value = 3; Kind = 'DWord'; MissingKeys = @() } }
      $meta = New-RequiredKeyMeta
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Initialize
      $meta.NotApplicable | Should -BeNullOrEmpty
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Set
      Should -Invoke Set-RegistryPolicyValue -Times 1 -Exactly -ParameterFilter { $Value -eq 4 }
    }

    It 'does not write a value of the backup back when the key no longer exists' {
      $script:Info.Action = 'Restore'
      $meta = New-RequiredKeyMeta
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup @{} -Action Initialize
      $backup = @{ Svc_Template = [ordered]@{ WinEnsBackupEntry = 3; Value = 3; Exists = $true; Path = $meta.Path; Property = 'Start'; Kind = 'DWord'; CreatedKeys = @() } }
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup $backup -Action RestorePending
      $meta.RestorePending | Should -BeFalse
      # Reported as skipped, not as restored. The branch of the missing key was taken, not the one of a backup taken for
      # another definition (which adds a manual action)
      $meta.RestoreUnavailable | Should -BeTrue
      @($script:Info.ManualActions | Where-Object { $_ }).Count | Should -Be 0
      Invoke-RegistryPolicy -GroupName 'SVCS' -PolicyInfo $script:KeyPolicyInfo -PolicyMeta $meta -Backup $backup -Action Restore
      Should -Invoke Set-RegistryPolicyValue -Times 0 -Exactly
    }
  }
}
