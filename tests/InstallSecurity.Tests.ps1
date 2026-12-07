###############################################################################
# InstallSecurity.Tests.ps1
# Pester 5+ tests for the install location permission checks.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\InstallSecurity.ps1')

  $Script:UsersSid = 'S-1-5-32-545'
  $Script:EveryoneSid = 'S-1-1-0'

  # Reads and writes only the DACL (Get-Acl/Set-Acl also touch the SACL, which needs SeSecurityPrivilege)
  function Get-TestAcl {
    param([string]$Path)
    $item = Get-Item -LiteralPath $Path -Force
    if ($PSVersionTable.PSVersion.Major -le 5) { return $item.GetAccessControl('Access') }
    return [IO.FileSystemAclExtensions]::GetAccessControl($item, [Security.AccessControl.AccessControlSections]::Access)
  }

  function Set-TestAcl {
    param([string]$Path, $Acl)
    $item = Get-Item -LiteralPath $Path -Force
    if ($PSVersionTable.PSVersion.Major -le 5) { $item.SetAccessControl($Acl) }
    elseif ($item -is [IO.DirectoryInfo]) { [IO.FileSystemAclExtensions]::SetAccessControl([IO.DirectoryInfo]$item, [Security.AccessControl.DirectorySecurity]$Acl) }
    else { [IO.FileSystemAclExtensions]::SetAccessControl([IO.FileInfo]$item, [Security.AccessControl.FileSecurity]$Acl) }
  }

  # Creates a folder that only SYSTEM, Administrators and the current user can modify
  function New-ProtectedTestFolder {
    param([string]$Name)
    $path = Join-Path $TestDrive $Name
    New-Item -Path $path -ItemType Directory -Force | Out-Null
    # A new security object replaces the whole DACL and disables inheritance from the parent
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    foreach ($sid in @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)) {
      $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
            (New-Object Security.Principal.SecurityIdentifier($sid)), 'FullControl', $inherit, 'None', 'Allow')))
    }
    $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
          (New-Object Security.Principal.SecurityIdentifier($Script:UsersSid)), 'ReadAndExecute', $inherit, 'None', 'Allow')))
    Set-TestAcl -Path $path -Acl $acl
    New-Item -Path (Join-Path $path 'Modules') -ItemType Directory | Out-Null
    Set-Content -LiteralPath (Join-Path $path 'Modules\Module.ps1') -Value '# test'
    return $path
  }

  # Adds an explicit Allow rule for a SID on a file or folder
  function Add-TestAccessRule {
    param([string]$Path, [string]$Sid, [string]$Rights, [switch]$Inherit)
    $acl = Get-TestAcl -Path $Path
    $flags = if ($Inherit) { [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit' } else { [Security.AccessControl.InheritanceFlags]::None }
    $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
          (New-Object Security.Principal.SecurityIdentifier($Sid)), $Rights, $flags, 'None', 'Allow')))
    Set-TestAcl -Path $Path -Acl $acl
  }
}

Describe 'Get-TrustedSids' {
  It 'includes SYSTEM, Administrators, TrustedInstaller and the given user' {
    $sids = Get-TrustedSids -CurrentUserSid 'S-1-5-21-1-2-3-1001'
    $sids | Should -Contain 'S-1-5-18'
    $sids | Should -Contain 'S-1-5-32-544'
    $sids | Should -Contain 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
    $sids | Should -Contain 'S-1-5-21-1-2-3-1001'
  }

  It 'does not include Users, Authenticated Users or Everyone' {
    $sids = Get-TrustedSids
    $sids | Should -Not -Contain 'S-1-5-32-545'
    $sids | Should -Not -Contain 'S-1-5-11'
    $sids | Should -Not -Contain 'S-1-1-0'
  }
}

Describe 'Test-InstallLocationSecurity' {
  It 'accepts a folder that only trusted accounts can modify' {
    $root = New-ProtectedTestFolder -Name 'secure'
    $result = Test-InstallLocationSecurity -Root $root
    $result.TreeIssues | Should -BeNullOrEmpty
    $result.IsSecure | Should -BeTrue
  }

  It 'flags write access for Users on the root folder' {
    $root = New-ProtectedTestFolder -Name 'root-writable'
    Add-TestAccessRule -Path $root -Sid $Script:UsersSid -Rights 'Modify' -Inherit
    $result = Test-InstallLocationSecurity -Root $root
    $result.IsSecure | Should -BeFalse
    $result.TreeIssues.Path | Should -Contain $root
  }

  It 'flags an explicit write rule on a file' {
    $root = New-ProtectedTestFolder -Name 'file-writable'
    $file = Join-Path $root 'Modules\Module.ps1'
    Add-TestAccessRule -Path $file -Sid $Script:EveryoneSid -Rights 'Write'
    $result = Test-InstallLocationSecurity -Root $root
    $result.IsSecure | Should -BeFalse
    $result.TreeIssues.Path | Should -Contain $file
  }

  It 'flags the right to change permissions' {
    $root = New-ProtectedTestFolder -Name 'change-permissions'
    $folder = Join-Path $root 'Modules'
    Add-TestAccessRule -Path $folder -Sid $Script:UsersSid -Rights 'ChangePermissions'
    (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeFalse
  }

  It 'does not flag read access' {
    $root = New-ProtectedTestFolder -Name 'read-only'
    Add-TestAccessRule -Path (Join-Path $root 'Modules\Module.ps1') -Sid $Script:EveryoneSid -Rights 'Read'
    (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
  }

  It 'ignores excluded folders' {
    $root = New-ProtectedTestFolder -Name 'excluded'
    $git = Join-Path $root '.git'
    New-Item -Path $git -ItemType Directory | Out-Null
    Add-TestAccessRule -Path $git -Sid $Script:UsersSid -Rights 'Modify'
    (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
    (Test-InstallLocationSecurity -Root $root -ExcludeDirectories @()).IsSecure | Should -BeFalse
  }

  It 'flags junctions inside the folder' {
    $root = New-ProtectedTestFolder -Name 'junction'
    $target = New-Item -Path (Join-Path $TestDrive 'junction-target') -ItemType Directory -Force
    New-Item -ItemType Junction -Path (Join-Path $root 'Link') -Target $target.FullName | Out-Null
    $result = Test-InstallLocationSecurity -Root $root
    $result.IsSecure | Should -BeFalse
    $result.TreeIssues.Path | Should -Contain (Join-Path $root 'Link')
  }
}

Describe 'Assert-InstallLocationSecurity' {
  It 'stops in non-interactive mode when the folder is not secure' {
    $root = New-ProtectedTestFolder -Name 'assert-insecure'
    Add-TestAccessRule -Path $root -Sid $Script:UsersSid -Rights 'Modify' -Inherit
    Mock Write-Host {}
    Mock Repair-InstallLocationPermissions {}
    Assert-InstallLocationSecurity -Root $root -NonInteractive | Should -BeFalse
    Should -Invoke Repair-InstallLocationPermissions -Times 0 -Exactly
  }

  It 'repairs the folder when asked to' {
    $root = New-ProtectedTestFolder -Name 'assert-repair'
    Add-TestAccessRule -Path $root -Sid $Script:UsersSid -Rights 'Modify' -Inherit
    Mock Write-Host {}
    Mock Repair-InstallLocationPermissions {}
    # The first check fails and the second one (after the repair) succeeds
    $script:checks = 0
    Mock Test-InstallLocationSecurity {
      $script:checks++
      if ($script:checks -eq 1) {
        return [PSCustomObject]@{ Root = $Root; TreeIssues = @([PSCustomObject]@{ Path = $Root; Identity = 'Users'; Problem = 'test' }); AncestorIssues = @(); IsSecure = $false }
      }
      return [PSCustomObject]@{ Root = $Root; TreeIssues = @(); AncestorIssues = @(); IsSecure = $true }
    }
    Assert-InstallLocationSecurity -Root $root -Repair -NonInteractive | Should -BeTrue
    Should -Invoke Repair-InstallLocationPermissions -Times 1 -Exactly
  }
}

Describe 'Repair-InstallLocationPermissions' {
  It 'leaves the folder secure' {
    $root = New-ProtectedTestFolder -Name 'repair'
    Add-TestAccessRule -Path $root -Sid $Script:UsersSid -Rights 'Modify' -Inherit
    Add-TestAccessRule -Path (Join-Path $root 'Modules\Module.ps1') -Sid $Script:EveryoneSid -Rights 'Write'
    Repair-InstallLocationPermissions -Root $root
    (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
    $owner = (Get-ObjectSecurity -Item (Get-Item -LiteralPath $root)).GetOwner([Security.Principal.SecurityIdentifier]).Value
    $owner | Should -Be ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  }
}
