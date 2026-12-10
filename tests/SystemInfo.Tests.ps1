###############################################################################
# SystemInfo.Tests.ps1
# Pester 5+ tests for the support lifecycle of Windows, the detection of
# managed computers, the identifier of the computer and the operator. Nothing
# is read from the computer except the account that runs the tests.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    function New-Version {
      param([int]$Build, [int]$Sku = 48, [int]$ProductType = 1)
      [PSCustomObject]@{ Caption = 'Microsoft Windows'; Build = $Build; Revision = 1; DisplayVersion = ''; EditionId = ''; Sku = $Sku; ProductType = $ProductType }
    }
    $today = [datetime]'2026-12-08'
  }

  # The tests keep the values read by the bodies of the mocks in module-scope variables
  AfterAll {
    Reset-WinEnsState
    Remove-Variable -Name Warnings, Build, EnrollmentProps, MachineGuidValue -Scope Script -ErrorAction SilentlyContinue
  }

  Describe 'Get-WindowsSupportStatus' {
    It 'returns <Status> for <Case>' -ForEach @(
      @{ Case = 'Windows 11 25H2 Pro'; Build = 26200; Sku = 48; Status = 'Supported'; End = '2027-10-12' }
      @{ Case = 'Windows 11 26H2 Pro'; Build = 26300; Sku = 48; Status = 'Supported'; End = '2028-10-10' }
      @{ Case = 'Windows 11 24H2 Pro (ended on 2026-10-13)'; Build = 26100; Sku = 48; Status = 'Unsupported'; End = '2026-10-13' }
      @{ Case = 'Windows 11 24H2 Enterprise'; Build = 26100; Sku = 4; Status = 'Supported'; End = '2027-10-12' }
      @{ Case = 'Windows 11 Enterprise LTSC 2024'; Build = 26100; Sku = 125; Status = 'Supported'; End = '2029-10-09' }
      @{ Case = 'Windows 11 IoT Enterprise LTSC 2024'; Build = 26100; Sku = 191; Status = 'Supported'; End = '2034-10-10' }
      @{ Case = 'Windows 11 23H2 Enterprise (ended on 2026-11-10)'; Build = 22631; Sku = 4; Status = 'Unsupported'; End = '2026-11-10' }
      @{ Case = 'Windows 10 22H2 Pro'; Build = 19045; Sku = 48; Status = 'Esu'; End = '2025-10-14' }
      @{ Case = 'Windows 10 22H2 Enterprise'; Build = 19045; Sku = 4; Status = 'Esu'; End = '2025-10-14' }
      @{ Case = 'Windows 10 22H2 Home, which commercial ESU does not cover'; Build = 19045; Sku = 101; Status = 'Unsupported'; End = '2025-10-14' }
      @{ Case = 'Windows 10 Enterprise LTSC 2021 (ends in less than 90 days)'; Build = 19044; Sku = 125; Status = 'Ending'; End = '2027-01-12' }
      @{ Case = 'Windows 10 21H2 Enterprise'; Build = 19044; Sku = 4; Status = 'Unsupported'; End = '2024-06-11' }
      @{ Case = 'Windows 10 Enterprise LTSC 2019'; Build = 17763; Sku = 125; Status = 'Supported'; End = '2029-01-09' }
      @{ Case = 'Windows 10 Enterprise LTSB 2016'; Build = 14393; Sku = 125; Status = 'Esu'; End = '2026-10-13' }
    ) {
      $result = Get-WindowsSupportStatus -VersionInfo (New-Version -Build $Build -Sku $Sku) -Date $today
      $result.Status | Should -Be $Status
      $result.EndDate | Should -Be ([datetime]$End)
      $result.Message | Should -Not -BeNullOrEmpty
    }

    It 'only accepts ESU until its last year ends (<Case>)' -ForEach @(
      @{ Case = 'Windows 10 22H2 Pro on the last day of ESU'; Build = 19045; Sku = 48; Date = '2028-10-10'; Status = 'Esu' }
      @{ Case = 'Windows 10 22H2 Pro after ESU'; Build = 19045; Sku = 48; Date = '2028-10-11'; Status = 'Unsupported' }
      @{ Case = 'Windows 10 Enterprise LTSC 2021 after its support'; Build = 19044; Sku = 125; Date = '2027-02-01'; Status = 'Esu' }
      @{ Case = 'Windows 10 Enterprise LTSC 2021 after ESU'; Build = 19044; Sku = 125; Date = '2030-01-09'; Status = 'Unsupported' }
      @{ Case = 'Windows 10 IoT Enterprise LTSC 2021, which is still supported'; Build = 19044; Sku = 191; Date = '2027-02-01'; Status = 'Supported' }
      @{ Case = 'Windows 10 Enterprise LTSB 2016 after ESU'; Build = 14393; Sku = 125; Date = '2029-10-10'; Status = 'Unsupported' }
    ) {
      (Get-WindowsSupportStatus -VersionInfo (New-Version -Build $Build -Sku $Sku) -Date ([datetime]$Date)).Status | Should -Be $Status
    }

    It 'mentions ESU only where it applies' {
      (Get-WindowsSupportStatus -VersionInfo (New-Version -Build 19045) -Date $today).Message | Should -Match 'ESU.*10/10/2028'
      (Get-WindowsSupportStatus -VersionInfo (New-Version -Build 19045 -Sku 101) -Date $today).Message | Should -Match 'Home'
      (Get-WindowsSupportStatus -VersionInfo (New-Version -Build 19044 -Sku 4) -Date $today).Message | Should -Not -Match 'ESU'
    }

    It 'does not guess the lifecycle of <Case>' -ForEach @(
      @{ Case = 'an unknown build'; Build = 99999; Sku = 48; ProductType = 1 }
      @{ Case = 'an unknown edition'; Build = 26200; Sku = 9999; ProductType = 1 }
      @{ Case = 'Windows Server'; Build = 26100; Sku = 7; ProductType = 3 }
      @{ Case = 'an LTSC build with a Pro edition'; Build = 17763; Sku = 48; ProductType = 1 }
    ) {
      (Get-WindowsSupportStatus -VersionInfo (New-Version -Build $Build -Sku $Sku -ProductType $ProductType) -Date $today).Status | Should -Be 'Unknown'
    }

    It 'returns Unknown when the version cannot be read' {
      (Get-WindowsSupportStatus -VersionInfo $null -Date $today).Status | Should -Be 'Unknown'
    }

    It 'only lists end dates that fall on a Tuesday (Patch Tuesday)' {
      # Each entry only has some of the families (StrictMode: read them with Get-PropertyValue)
      $dates = foreach ($entry in $script:WinEnsLifecycle) {
        foreach ($name in @('HomePro', 'Enterprise', 'Ltsc', 'IoTLtsc')) {
          $date = Get-PropertyValue $entry $name
          if ($date) { $date }
        }
        $esuEnd = Get-PropertyValue $entry 'EsuEnd'
        if ($esuEnd) { $esuEnd.Values }
      }
      @($dates).Count | Should -BeGreaterThan 20
      $dates | Where-Object { ([datetime]$_).DayOfWeek -ne 'Tuesday' } | Should -BeNullOrEmpty
    }
  }

  Describe 'Get-ComputerManagement' {
    BeforeEach {
      Mock Get-CimInstance { [PSCustomObject]@{ PartOfDomain = $false; Domain = 'WORKGROUP' } }
      Mock Test-Path { $false }
    }

    It 'reports a standalone computer as not managed' {
      $result = Get-ComputerManagement
      $result.Domain | Should -BeNullOrEmpty
      $result.EntraJoined | Should -BeFalse
      $result.Mdm | Should -BeFalse
    }

    It 'reports the domain of a computer joined to a domain' {
      Mock Get-CimInstance { [PSCustomObject]@{ PartOfDomain = $true; Domain = 'corp.example' } }
      (Get-ComputerManagement).Domain | Should -Be 'corp.example'
    }

    It 'detects a computer joined to Microsoft Entra ID' {
      Mock Test-Path { $LiteralPath -like '*CloudDomainJoin*' }
      Mock Get-ChildItem { [PSCustomObject]@{ PSPath = 'join' } } -ParameterFilter { $LiteralPath -like '*CloudDomainJoin*' }
      (Get-ComputerManagement).EntraJoined | Should -BeTrue
    }

    It 'detects only active MDM enrollments (<Case>)' -ForEach @(
      @{ Case = 'active enrollment with a user'; Props = @{ ProviderID = 'MS DM Server'; UPN = 'u'; EnrollmentState = 1 }; Expected = $true }
      @{ Case = 'active enrollment with a discovery server'; Props = @{ ProviderID = 'MS DM Server'; DiscoveryServiceFullURL = 'https://x'; EnrollmentState = 1 }; Expected = $true }
      @{ Case = 'removed enrollment'; Props = @{ ProviderID = 'MS DM Server'; UPN = 'u'; EnrollmentState = 6 }; Expected = $false }
      @{ Case = 'local enrollment of Windows without a user or server'; Props = @{ ProviderID = 'Local Authority'; EnrollmentState = 1 }; Expected = $false }
      @{ Case = 'entry without a provider'; Props = @{ UPN = 'u' }; Expected = $false }
    ) {
      $script:EnrollmentProps = [PSCustomObject]$Props
      Mock Test-Path { $LiteralPath -like '*Enrollments' }
      Mock Get-ChildItem { [PSCustomObject]@{ PSPath = 'enrollment' } } -ParameterFilter { $LiteralPath -like '*Enrollments' }
      Mock Get-ItemProperty { $script:EnrollmentProps } -ParameterFilter { $LiteralPath -eq 'enrollment' }
      (Get-ComputerManagement).Mdm | Should -Be $Expected
    }
  }

  Describe 'Get-WinEnsMachineId' {
    It 'returns a valid identifier (<Case>)' -ForEach @(
      @{ Case = 'GUID'; Value = '6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21'; Expected = '6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21' }
      @{ Case = 'GUID with braces and spaces'; Value = ' {6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21} '; Expected = '{6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21}' }
    ) {
      $script:MachineGuidValue = $Value
      Mock Read-MachineGuidValue { $script:MachineGuidValue }
      Get-WinEnsMachineId | Should -Be $Expected
    }

    It 'returns $null for <Case>, because the identifier names folders' -ForEach @(
      @{ Case = 'a missing value'; Value = $null }
      @{ Case = 'an empty value'; Value = '' }
      @{ Case = 'a value with a path separator'; Value = '..\..\Windows' }
      @{ Case = 'a value with a colon'; Value = 'C:x' }
    ) {
      $script:MachineGuidValue = $Value
      Mock Read-MachineGuidValue { $script:MachineGuidValue }
      Get-WinEnsMachineId | Should -BeNullOrEmpty
    }
  }

  Describe 'Get-WinEnsOperator' {
    It 'returns the name and SID of the account that runs the tool' {
      $operator = Get-WinEnsOperator
      $operator.Name | Should -Be ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
      $operator.Sid | Should -Match '^S-1-'
    }
  }

  Describe 'Get-WindowsSupportText' {
    It 'describes <Status> for the CSV file' -ForEach @(
      @{ Status = 'Supported'; Pattern = 'Windows 11 25H2, con soporte hasta el 12/10/2027' }
      @{ Status = 'Esu'; Pattern = 'ESU' }
      @{ Status = 'Unsupported'; Pattern = 'sin soporte desde el 12/10/2027' }
    ) {
      $support = [PSCustomObject]@{ Status = $Status; Release = 'Windows 11 25H2'; EndDate = [datetime]'2027-10-12'; Message = 'x' }
      Get-WindowsSupportText -Support $support | Should -Match ([regex]::Escape($Pattern))
    }

    It 'does not fail when the support is unknown' {
      Get-WindowsSupportText -Support ([PSCustomObject]@{ Status = 'Unknown'; Release = $null; EndDate = $null; Message = 'x' }) | Should -Match 'desconocido'
      Get-WindowsSupportText -Support $null | Should -Match 'desconocido'
    }
  }

  Describe 'Invoke-SystemChecks' {
    BeforeEach {
      $script:Warnings = New-Object System.Collections.Generic.List[string]
      Mock Show-Info {}
      Mock Show-Warning { $script:Warnings.Add($Message) }
      Mock Get-ComputerManagement { [PSCustomObject]@{ Domain = $null; EntraJoined = $false; Mdm = $false } }
    }

    It 'warns about a version of Windows <Case> and returns its status for the reports' -ForEach @(
      @{ Case = 'without support'; Build = 22631; Status = 'Unsupported' }
      @{ Case = 'that depends on ESU'; Build = 19045; Status = 'Esu' }
      @{ Case = 'that is not recognized'; Build = 99999; Status = 'Unknown' }
    ) {
      $script:Build = $Build
      Mock Get-WindowsVersionInfo { New-Version -Build $script:Build -Sku 48 }
      $result = Invoke-SystemChecks
      $result.Support.Status | Should -Be $Status
      $result.Version.Build | Should -Be $Build
      $script:Warnings.Count | Should -Be 1
    }

    It 'does not warn about a supported version' {
      Mock Get-WindowsVersionInfo { New-Version -Build 28000 -Sku 48 }
      Mock Get-WindowsSupportStatus { [PSCustomObject]@{ Status = 'Supported'; Release = 'x'; EndDate = $null; Message = 'ok' } }
      Invoke-SystemChecks | Out-Null
      $script:Warnings | Should -BeNullOrEmpty
    }

    It 'warns when the computer is managed by a domain, Microsoft Entra ID or an MDM' {
      Mock Get-WindowsVersionInfo { $null }
      Mock Get-ComputerManagement { [PSCustomObject]@{ Domain = 'corp.example'; EntraJoined = $true; Mdm = $true } }
      Invoke-SystemChecks | Out-Null
      $script:Warnings | Where-Object { $_ -match 'corp.example' -and $_ -match 'Entra' -and $_ -match 'MDM' } | Should -Not -BeNullOrEmpty
    }
  }
}
