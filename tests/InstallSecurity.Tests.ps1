###############################################################################
# InstallSecurity.Tests.ps1
# Pester 5+ tests for the install location permission checks.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Module-scope variables (the tests run inside the module)
    $script:UsersSid = 'S-1-5-32-545'
    $script:EveryoneSid = 'S-1-1-0'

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
            (New-Object Security.Principal.SecurityIdentifier($script:UsersSid)), 'ReadAndExecute', $inherit, 'None', 'Allow')))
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

  AfterAll {
    Reset-WinEnsState
    Remove-Variable -Name UsersSid, EveryoneSid, checks, LinkRoot, TestUserSid -Scope Script -ErrorAction SilentlyContinue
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
      Add-TestAccessRule -Path $root -Sid $script:UsersSid -Rights 'Modify' -Inherit
      $result = Test-InstallLocationSecurity -Root $root
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain $root
    }

    It 'flags an explicit write rule on a file' {
      $root = New-ProtectedTestFolder -Name 'file-writable'
      $file = Join-Path $root 'Modules\Module.ps1'
      Add-TestAccessRule -Path $file -Sid $script:EveryoneSid -Rights 'Write'
      $result = Test-InstallLocationSecurity -Root $root
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain $file
    }

    It 'flags the right to change permissions' {
      $root = New-ProtectedTestFolder -Name 'change-permissions'
      $folder = Join-Path $root 'Modules'
      Add-TestAccessRule -Path $folder -Sid $script:UsersSid -Rights 'ChangePermissions'
      (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeFalse
    }

    It 'does not flag read access' {
      $root = New-ProtectedTestFolder -Name 'read-only'
      Add-TestAccessRule -Path (Join-Path $root 'Modules\Module.ps1') -Sid $script:EveryoneSid -Rights 'Read'
      (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
    }

    It 'ignores excluded folders' {
      # '.git' is no longer excluded by default (only part of it is checked), so an explicitly excluded folder is used
      $root = New-ProtectedTestFolder -Name 'excluded'
      $vendor = Join-Path $root 'vendor'
      New-Item -Path $vendor -ItemType Directory | Out-Null
      Add-TestAccessRule -Path $vendor -Sid $script:UsersSid -Rights 'Modify'
      (Test-InstallLocationSecurity -Root $root -ExcludeDirectories @('vendor')).IsSecure | Should -BeTrue
      (Test-InstallLocationSecurity -Root $root -ExcludeDirectories @()).IsSecure | Should -BeFalse
    }

    It 'flags a .git folder that other users can modify' {
      $root = New-ProtectedTestFolder -Name 'git-writable'
      $git = Join-Path $root '.git'
      New-Item -Path $git -ItemType Directory | Out-Null
      Add-TestAccessRule -Path $git -Sid $script:UsersSid -Rights 'Modify'
      $result = Test-InstallLocationSecurity -Root $root
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain $git
    }

    It 'flags the sensitive files of .git (<Entry>)' -ForEach @(
      @{ Entry = 'config'; IsFolder = $false }
      @{ Entry = 'HEAD'; IsFolder = $false }
      @{ Entry = 'hooks'; IsFolder = $true }
      @{ Entry = 'refs\heads\master'; IsFolder = $false }
    ) {
      $root = New-ProtectedTestFolder -Name "git-entry-$($Entry -replace '\\', '-')"
      $git = Join-Path $root '.git'
      New-Item -Path $git -ItemType Directory | Out-Null
      $path = Join-Path $git $Entry
      if ($IsFolder) { New-Item -Path $path -ItemType Directory -Force | Out-Null }
      else {
        New-Item -Path (Split-Path -Path $path -Parent) -ItemType Directory -Force | Out-Null
        Set-Content -LiteralPath $path -Value 'x'
      }
      Add-TestAccessRule -Path $path -Sid $script:EveryoneSid -Rights 'Write'
      $result = Test-InstallLocationSecurity -Root $root
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain $path
    }

    It 'does not scan the object database of .git' {
      $root = New-ProtectedTestFolder -Name 'git-objects'
      $objects = Join-Path $root '.git\objects\ab'
      New-Item -Path $objects -ItemType Directory -Force | Out-Null
      $object = Join-Path $objects 'cdef'
      Set-Content -LiteralPath $object -Value 'x'
      Add-TestAccessRule -Path $object -Sid $script:EveryoneSid -Rights 'Write'
      (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
    }

    It 'flags a root folder that is a junction' {
      $target = New-ProtectedTestFolder -Name 'root-junction-target'
      $link = Join-Path $TestDrive 'root-junction'
      New-Item -ItemType Junction -Path $link -Target $target | Out-Null
      $result = Test-InstallLocationSecurity -Root $link
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain $link
    }

    It 'flags symbolic links to files, not only to folders' {
      $root = New-ProtectedTestFolder -Name 'file-link'
      $script:LinkRoot = $root
      # A file symbolic link needs a privilege: an object with the attributes of one is enough for the check
      Mock Get-ChildItem {
        [PSCustomObject]@{ Name = 'config.json'; FullName = (Join-Path $script:LinkRoot 'config.json'); PSIsContainer = $false; Attributes = [IO.FileAttributes]'Archive, ReparsePoint' }
      } -ParameterFilter { $LiteralPath -eq $script:LinkRoot }
      $result = Test-InstallLocationSecurity -Root $root
      $result.IsSecure | Should -BeFalse
      $result.TreeIssues.Path | Should -Contain (Join-Path $root 'config.json')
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
      Add-TestAccessRule -Path $root -Sid $script:UsersSid -Rights 'Modify' -Inherit
      Mock Write-Host {}
      Mock Repair-InstallLocationPermissions {}
      Assert-InstallLocationSecurity -Root $root -NonInteractive | Should -BeFalse
      Should -Invoke Repair-InstallLocationPermissions -Times 0 -Exactly
    }

    It 'repairs the folder when asked to' {
      $root = New-ProtectedTestFolder -Name 'assert-repair'
      Add-TestAccessRule -Path $root -Sid $script:UsersSid -Rights 'Modify' -Inherit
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

    It 'never repairs a folder that contains a symbolic link or a junction, even with -RepairPermissions' {
      $root = New-ProtectedTestFolder -Name 'assert-junction'
      Add-TestAccessRule -Path $root -Sid $script:UsersSid -Rights 'Modify' -Inherit
      $target = New-Item -Path (Join-Path $TestDrive 'assert-junction-target') -ItemType Directory -Force
      New-Item -ItemType Junction -Path (Join-Path $root 'Link') -Target $target.FullName | Out-Null
      Mock Write-Host {}
      Mock Repair-InstallLocationPermissions {}
      Assert-InstallLocationSecurity -Root $root -Repair -NonInteractive | Should -BeFalse
      Should -Invoke Repair-InstallLocationPermissions -Times 0 -Exactly
    }

    It 'stops in non-interactive mode when other users can replace a parent folder, unless -Force is used' {
      Mock Write-Host {}
      Mock Read-Host { 'S' }
      Mock Test-InstallLocationSecurity {
        [PSCustomObject]@{ Root = $Root; TreeIssues = @(); AncestorIssues = @([PSCustomObject]@{ Path = 'C:\Parent'; Identity = 'Users'; Problem = 'test' }); IsSecure = $true }
      }
      Assert-InstallLocationSecurity -Root $TestDrive -NonInteractive | Should -BeFalse
      Assert-InstallLocationSecurity -Root $TestDrive -NonInteractive -Force | Should -BeTrue
      Should -Invoke Read-Host -Times 0 -Exactly
    }

    It 'asks in interactive mode when other users can replace a parent folder' {
      Mock Write-Host {}
      Mock Read-Host { 'N' }
      Mock Test-InstallLocationSecurity {
        [PSCustomObject]@{ Root = $Root; TreeIssues = @(); AncestorIssues = @([PSCustomObject]@{ Path = 'C:\Parent'; Identity = 'Users'; Problem = 'test' }); IsSecure = $true }
      }
      Assert-InstallLocationSecurity -Root $TestDrive | Should -BeFalse
      Should -Invoke Read-Host -Times 1 -Exactly
    }
  }

  Describe 'Repair-InstallLocationPermissions' {
    It 'stops before icacls when the folder contains a junction, and leaves its target untouched' {
      $root = New-ProtectedTestFolder -Name 'repair-junction'
      $target = New-Item -Path (Join-Path $TestDrive 'repair-junction-target') -ItemType Directory -Force
      $before = (Get-ObjectSecurity -Item $target).GetSecurityDescriptorSddlForm('All')
      New-Item -ItemType Junction -Path (Join-Path $root 'Modules\Link') -Target $target.FullName | Out-Null
      { Repair-InstallLocationPermissions -Root $root } | Should -Throw '*enlaces simbólicos, uniones*'
      (Get-ObjectSecurity -Item (Get-Item -LiteralPath $target.FullName)).GetSecurityDescriptorSddlForm('All') | Should -Be $before
    }

    It 'leaves the folder secure' {
      $root = New-ProtectedTestFolder -Name 'repair'
      Add-TestAccessRule -Path $root -Sid $script:UsersSid -Rights 'Modify' -Inherit
      Add-TestAccessRule -Path (Join-Path $root 'Modules\Module.ps1') -Sid $script:EveryoneSid -Rights 'Write'
      Repair-InstallLocationPermissions -Root $root
      (Test-InstallLocationSecurity -Root $root).IsSecure | Should -BeTrue
      $owner = (Get-ObjectSecurity -Item (Get-Item -LiteralPath $root)).GetOwner([Security.Principal.SecurityIdentifier]).Value
      $owner | Should -Be ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    }

    It 'locks a subfolder that another user owns or can modify before any recursive step' {
      $root = New-ProtectedTestFolder -Name 'repair-sub'
      Add-TestAccessRule -Path (Join-Path $root 'Modules') -Sid $script:UsersSid -Rights 'Modify' -Inherit
      Mock Invoke-InstallIcacls {}
      Repair-InstallLocationPermissions -Root $root
      Should -Invoke Invoke-InstallIcacls -Times 1 -Exactly -ParameterFilter { $Arguments[0] -eq (Join-Path $root 'Modules') -and $Arguments[1] -eq '/setowner' -and $Arguments -notcontains '/T' }
      Should -Invoke Invoke-InstallIcacls -Times 1 -Exactly -ParameterFilter { $Arguments[0] -eq (Join-Path $root 'Modules') -and $Arguments[1] -eq '/reset' -and $Arguments -notcontains '/T' }
    }

    It 'refuses to repair a folder with a hard-linked file' {
      $root = New-ProtectedTestFolder -Name 'repair-hardlink'
      $outside = Join-Path $TestDrive 'repair-hardlink-target.txt'
      Set-Content -LiteralPath $outside -Value 'x'
      New-Item -ItemType HardLink -Path (Join-Path $root 'Modules\Link.txt') -Target $outside | Out-Null
      Mock Invoke-InstallIcacls {}
      { Repair-InstallLocationPermissions -Root $root } | Should -Throw '*vínculos físicos*'
      Should -Invoke Invoke-InstallIcacls -Times 0 -Exactly
    }

    It 'gives the data folders their protected permissions again after the reset' {
      $root = New-ProtectedTestFolder -Name 'repair-data'
      New-Item -Path (Join-Path $root 'Logs') -ItemType Directory | Out-Null
      New-Item -Path (Join-Path $root 'Backups') -ItemType Directory | Out-Null
      Mock Set-DataFolderAcl {}
      Repair-InstallLocationPermissions -Root $root
      Should -Invoke Set-DataFolderAcl -Times 1 -Exactly -ParameterFilter { $Path -eq (Join-Path $root 'Logs') }
      Should -Invoke Set-DataFolderAcl -Times 1 -Exactly -ParameterFilter { $Path -eq (Join-Path $root 'Backups') }
      Should -Invoke Set-DataFolderAcl -Times 2 -Exactly
    }
  }

  Describe 'Data folder permissions' {
    BeforeAll {
      $script:TestUserSid = 'S-1-5-21-1-2-3-1001'
      # Builds a DACL in memory: protected or not, with full control (inherited by the content) for the given SIDs
      function New-TestDataAcl {
        param([string[]]$Sids, [bool]$Protected = $true, [string]$ReadSid)
        $acl = New-Object Security.AccessControl.DirectorySecurity
        $acl.SetAccessRuleProtection($Protected, $false)
        $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
        foreach ($sid in $Sids) {
          $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
                (New-Object Security.Principal.SecurityIdentifier($sid)), 'FullControl', $inherit, 'None', 'Allow')))
        }
        if ($ReadSid) {
          $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
                (New-Object Security.Principal.SecurityIdentifier($ReadSid)), 'ReadAndExecute', $inherit, 'None', 'Allow')))
        }
        return $acl
      }
    }

    It 'accepts protected permissions for SYSTEM, Administrators and the current user' {
      Test-DataFolderAcl -Acl (New-TestDataAcl -Sids @('S-1-5-18', 'S-1-5-32-544', $script:TestUserSid)) -CurrentUserSid $script:TestUserSid | Should -BeTrue
      Test-DataFolderAcl -Acl (New-TestDataAcl -Sids @('S-1-5-18', 'S-1-5-32-544')) -CurrentUserSid $script:TestUserSid | Should -BeTrue
    }

    It 'rejects <Case>' -ForEach @(
      @{ Case = 'permissions inherited from the tool folder'; Sids = @('S-1-5-18', 'S-1-5-32-544'); Protected = $false; ReadSid = $null }
      @{ Case = 'read access for Users'; Sids = @('S-1-5-18', 'S-1-5-32-544'); Protected = $true; ReadSid = 'S-1-5-32-545' }
      @{ Case = 'access for another account'; Sids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-21-9-9-9-1002'); Protected = $true; ReadSid = $null }
      @{ Case = 'no full control for Administrators'; Sids = @('S-1-5-18'); Protected = $true; ReadSid = $null }
    ) {
      $acl = New-TestDataAcl -Sids $Sids -Protected $Protected -ReadSid $ReadSid
      Test-DataFolderAcl -Acl $acl -CurrentUserSid $script:TestUserSid | Should -BeFalse
    }

    It 'protects a folder and its existing content' {
      $folder = Join-Path (New-ProtectedTestFolder -Name 'data-acl') 'Logs'
      New-Item -Path $folder -ItemType Directory | Out-Null
      $file = Join-Path $folder 'run.log'
      Set-Content -LiteralPath $file -Value 'x'
      Set-DataFolderAcl -Path $folder
      Test-DataFolderAcl -Acl (Get-ObjectSecurity -Item (Get-Item -LiteralPath $folder)) | Should -BeTrue
      # The file no longer inherits the read access of Users from the tool folder
      $fileSids = @((Get-ObjectSecurity -Item (Get-Item -LiteralPath $file)).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value })
      $fileSids | Should -Not -Contain $script:UsersSid
    }

    It 'refuses to change a junction' {
      $target = New-Item -Path (Join-Path $TestDrive 'data-junction-target') -ItemType Directory -Force
      $link = Join-Path $TestDrive 'data-junction'
      New-Item -ItemType Junction -Path $link -Target $target.FullName | Out-Null
      { Set-DataFolderAcl -Path $link } | Should -Throw
    }
  }

  Describe 'ConvertTo-CommandLineArgument' {
    It 'quotes <Value>' -ForEach @(
      @{ Value = 'Test'; Expected = '"Test"' }
      @{ Value = 'Media Estandar'; Expected = '"Media Estandar"' }
      @{ Value = 'C:\Program Files\WIN-ENS\'; Expected = '"C:\Program Files\WIN-ENS\\"' }
      @{ Value = 'a"b'; Expected = '"a\"b"' }
      @{ Value = 'a\"b'; Expected = '"a\\\"b"' }
      @{ Value = ''; Expected = '""' }
    ) {
      ConvertTo-CommandLineArgument -Value $Value | Should -BeExactly $Expected
    }
  }

  Describe 'Resolve-ToolRelativePath' {
    It 'accepts a relative path inside the folder (<Path>)' -ForEach @(
      @{ Path = 'config.json' }
      @{ Path = 'Config\other.json' }
      @{ Path = '.\config.json' }
      @{ Path = 'Config\..\config.json' }
    ) {
      $root = Join-Path $TestDrive 'tool'
      Resolve-ToolRelativePath -Root $root -Path $Path | Should -BeLike "$root\*"
    }

    It 'rejects <Case>' -ForEach @(
      @{ Case = 'an absolute path'; Path = 'C:\cfg\config.json' }
      @{ Case = 'a path relative to the root of the drive'; Path = '\cfg\config.json' }
      @{ Case = 'a path relative to another drive'; Path = 'C:config.json' }
      @{ Case = 'a network path'; Path = '\\server\share\config.json' }
      @{ Case = 'a path that leaves the folder'; Path = '..\config.json' }
      @{ Case = 'a path that leaves the folder through a subfolder'; Path = 'Profiles\..\..\config.json' }
      @{ Case = 'an alternate data stream'; Path = 'config.json:stream' }
      @{ Case = 'an empty path'; Path = ' ' }
    ) {
      { Resolve-ToolRelativePath -Root (Join-Path $TestDrive 'tool') -Path $Path } | Should -Throw
    }
  }
}
