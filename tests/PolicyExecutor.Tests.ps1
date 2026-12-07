###############################################################################
# PolicyExecutor.Tests.ps1
# Pester 5+ tests for the policy comparison and secedit helpers.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\PolicyExecutor.ps1')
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
    $Global:TempFolder = Join-Path $TestDrive 'Temp'
    New-Item -Path $Global:TempFolder -ItemType Directory -Force | Out-Null
  }

  AfterAll {
    Remove-Variable -Name TempFolder -Scope Global -ErrorAction SilentlyContinue
  }

  BeforeEach {
    $Global:WinEnsTestSecedit = @{ Arguments = $null; Template = $null; ExitCode = 0 }
    Mock secedit.exe {
      $Global:WinEnsTestSecedit.Arguments = @($args)
      $cfgIndex = [array]::IndexOf(@($args), '/cfg')
      $Global:WinEnsTestSecedit.Template = Get-Content -LiteralPath $args[$cfgIndex + 1] -Encoding Unicode
      $global:LASTEXITCODE = $Global:WinEnsTestSecedit.ExitCode
    }
  }

  It 'writes a minimal template with only the given setting' {
    Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
    $Global:WinEnsTestSecedit.Template | Should -Be @(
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
    $arguments = $Global:WinEnsTestSecedit.Arguments
    $arguments[[array]::IndexOf($arguments, '/areas') + 1] | Should -Be 'USER_RIGHTS'
    $database = $arguments[[array]::IndexOf($arguments, '/db') + 1]
    $database | Should -BeLike "$($Global:TempFolder)*"
    $database | Should -Not -BeLike '*local.sdb'
    $Global:WinEnsTestSecedit.Template | Should -Contain 'SeTcbPrivilege ='
  }

  It 'maps System Access to SECURITYPOLICY' {
    Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
    $arguments = $Global:WinEnsTestSecedit.Arguments
    $arguments[[array]::IndexOf($arguments, '/areas') + 1] | Should -Be 'SECURITYPOLICY'
  }

  It 'removes its temporary files' {
    Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
    Get-ChildItem -LiteralPath $Global:TempFolder | Should -BeNullOrEmpty
  }

  It 'clears the cached export' {
    $Global:SecpolLines = @('cached')
    Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
    $Global:SecpolLines | Should -BeNullOrEmpty
  }

  It 'throws when secedit fails' {
    $Global:WinEnsTestSecedit.ExitCode = 1
    { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw
    Get-ChildItem -LiteralPath $Global:TempFolder | Should -BeNullOrEmpty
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
}
