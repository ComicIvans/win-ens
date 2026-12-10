###############################################################################
# InstallSecurity.ps1
# Comprobación y corrección de los permisos de la carpeta de la herramienta.
#
# La herramienta se ejecuta como Administrador y carga código (*.ps1) y datos
# (config.json, manifests y copias de seguridad) desde su propia carpeta. Si un
# usuario sin privilegios puede modificar esa carpeta, puede conseguir que su
# código o sus valores se ejecuten o apliquen con privilegios de Administrador.
# Este módulo no depende del resto de módulos para poder ejecutarse antes de
# cargarlos.
###############################################################################

# Derechos que permiten modificar, sustituir o borrar un objeto o tomar su control
$Script:WriteRightsMask = [int64](
  0x00000002 -bor # WriteData / CreateFiles
  0x00000004 -bor # AppendData / CreateDirectories
  0x00000010 -bor # WriteExtendedAttributes
  0x00000040 -bor # DeleteSubdirectoriesAndFiles
  0x00000100 -bor # WriteAttributes
  0x00010000 -bor # Delete
  0x00040000 -bor # ChangePermissions (WRITE_DAC)
  0x00080000 -bor # TakeOwnership (WRITE_OWNER)
  0x10000000 -bor # GENERIC_ALL
  0x40000000      # GENERIC_WRITE
)

# Derechos sobre una carpeta antecesora que permiten renombrarla o sustituirla
$Script:AncestorRightsMask = [int64](
  0x00010000 -bor # Delete
  0x00040000 -bor # ChangePermissions
  0x00080000 -bor # TakeOwnership
  0x10000000      # GENERIC_ALL
)

# Derechos sobre el padre que permiten borrar o renombrar sus hijos
$Script:DeleteChildRightsMask = [int64](0x00000040 -bor 0x10000000)

# Devuelve los SID considerados de confianza: SYSTEM, Administradores,
# TrustedInstaller, CREATOR OWNER, OWNER RIGHTS y el usuario que ejecuta la herramienta
function Get-TrustedSids {
  param(
    [Parameter()]
    [string]$CurrentUserSid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  )

  return @(
    'S-1-5-18',
    'S-1-5-32-544',
    'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464',
    'S-1-3-0',
    'S-1-3-4',
    $CurrentUserSid
  ) | Where-Object { $_ } | Select-Object -Unique
}

# Traduce un SID a nombre legible, si es posible
function ConvertTo-AccountName {
  param([Parameter(Mandatory = $true)][string]$Sid)
  try {
    return (New-Object Security.Principal.SecurityIdentifier($Sid)).Translate([Security.Principal.NTAccount]).Value
  }
  catch {
    return $Sid
  }
}

# Lee el propietario y la DACL de un fichero o carpeta (más rápido que Get-Acl)
function Get-ObjectSecurity {
  param([Parameter(Mandatory = $true)][IO.FileSystemInfo]$Item)

  $sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
  if ($PSVersionTable.PSVersion.Major -le 5) {
    return $Item.GetAccessControl($sections)
  }
  return [IO.FileSystemAclExtensions]::GetAccessControl($Item, $sections)
}

# Devuelve los problemas de permisos de un objeto (fichero o carpeta) concreto.
# Con -ExplicitOnly solo se evalúan las entradas no heredadas: las heredadas ya se han
# evaluado en la carpeta de la que proceden.
function Get-AclIssues {
  param(
    [Parameter(Mandatory = $true)]
    [IO.FileSystemInfo]$Item,
    [Parameter(Mandatory = $true)]
    [string[]]$TrustedSids,
    [Parameter()]
    [int64]$RightsMask = $Script:WriteRightsMask,
    [Parameter()]
    [switch]$IncludeInheritOnly,
    [Parameter()]
    [switch]$ExplicitOnly
  )

  $issues = @()
  $Path = $Item.FullName
  $acl = Get-ObjectSecurity -Item $Item

  $owner = $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
  if ($owner -notin $TrustedSids) {
    $issues += [PSCustomObject]@{ Path = $Path; Identity = (ConvertTo-AccountName $owner); Problem = 'es propietario' }
  }

  foreach ($rule in $acl.GetAccessRules($true, -not $ExplicitOnly, [Security.Principal.SecurityIdentifier])) {
    if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
    $inheritOnly = ($rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0
    if ($inheritOnly -and -not $IncludeInheritOnly) { continue }
    $sid = $rule.IdentityReference.Value
    if ($sid -in $TrustedSids) { continue }
    if (([int64]$rule.FileSystemRights -band $RightsMask) -ne 0) {
      $issues += [PSCustomObject]@{ Path = $Path; Identity = (ConvertTo-AccountName $sid); Problem = "puede modificar ($($rule.FileSystemRights))" }
    }
  }

  return $issues
}

# Entries of a folder that is not scanned entirely (ShallowDirectories, by default '.git') whose permissions are checked
# anyway: git runs code configured in them (config, hooks) and the evidence report reads the commit from HEAD and refs.
# The object database is not scanned, because it holds thousands of files and git does not run code from it
$Script:ShallowDirectoryEntries = @('config', 'config.worktree', 'commondir', 'HEAD', 'packed-refs', 'refs', 'hooks', 'info')

# Problem of an object that is a symbolic link, junction or other reparse point: the tool must never follow one
function New-ReparsePointIssue {
  param([Parameter(Mandatory = $true)][string]$Path)
  return [PSCustomObject]@{ Path = $Path; Identity = '-'; Problem = 'es un enlace simbólico o una unión' }
}

# Returns the permission problems of everything below a folder (not of the folder itself). Reparse points (folders and
# files) are problems and are never followed. Folders in ExcludeDirectories are skipped; in ShallowDirectories only
# the folder and its ShallowDirectoryEntries are checked
function Get-InstallTreeIssues {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Directory,
    [Parameter(Mandatory = $true)]
    [string[]]$TrustedSids,
    [Parameter()]
    [string[]]$ExcludeDirectories = @(),
    [Parameter()]
    [string[]]$ShallowDirectories = @()
  )

  $issues = @()
  $stack = New-Object System.Collections.Generic.Stack[string]
  $stack.Push($Directory)
  while ($stack.Count -gt 0) {
    $dir = $stack.Pop()
    foreach ($item in Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop) {
      # No seguir enlaces ni uniones: un enlace a otra carpeta o a otro fichero es en sí mismo un problema
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $issues += New-ReparsePointIssue -Path $item.FullName
        continue
      }
      if ($item.PSIsContainer) {
        if ($item.Name -in $ExcludeDirectories) { continue }
        $issues += Get-AclIssues -Item $item -TrustedSids $TrustedSids -IncludeInheritOnly -ExplicitOnly
        if ($item.Name -in $ShallowDirectories) {
          foreach ($entryName in $Script:ShallowDirectoryEntries) {
            $entryPath = Join-Path $item.FullName $entryName
            if (-not (Test-Path -LiteralPath $entryPath)) { continue }
            $entry = Get-Item -LiteralPath $entryPath -Force
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) {
              $issues += New-ReparsePointIssue -Path $entry.FullName
            }
            elseif ($entry.PSIsContainer) {
              $issues += Get-AclIssues -Item $entry -TrustedSids $TrustedSids -IncludeInheritOnly -ExplicitOnly
              $issues += Get-InstallTreeIssues -Directory $entry.FullName -TrustedSids $TrustedSids
            }
            else {
              $issues += Get-AclIssues -Item $entry -TrustedSids $TrustedSids -ExplicitOnly
            }
          }
          continue
        }
        $stack.Push($item.FullName)
      }
      else {
        $issues += Get-AclIssues -Item $item -TrustedSids $TrustedSids -ExplicitOnly
      }
    }
  }
  return $issues
}

# Comprueba los permisos de la carpeta de instalación, de todo su contenido y de sus carpetas antecesoras.
# ExcludeDirectories: folders that are not checked at all. ShallowDirectories: folders of which only the folder itself
# and its sensitive entries are checked (by default '.git')
function Test-InstallLocationSecurity {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter()]
    [string[]]$TrustedSids = (Get-TrustedSids),
    [Parameter()]
    [string[]]$ExcludeDirectories = @(),
    [Parameter()]
    [string[]]$ShallowDirectories = @('.git')
  )

  $Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')
  $treeIssues = @()
  $ancestorIssues = @()

  # Carpeta raíz: también importan las entradas heredables, porque las aplicarán los ficheros que cree la herramienta.
  # A root that is itself a junction or a symbolic link could be redirected to another folder after this check
  $rootItem = Get-Item -LiteralPath $Root -Force
  if ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    $treeIssues += New-ReparsePointIssue -Path $Root
  }
  $treeIssues += Get-AclIssues -Item $rootItem -TrustedSids $TrustedSids -IncludeInheritOnly

  # Todo el contenido, salvo las carpetas excluidas
  $treeIssues += Get-InstallTreeIssues -Directory $Root -TrustedSids $TrustedSids -ExcludeDirectories $ExcludeDirectories -ShallowDirectories $ShallowDirectories

  # Carpetas antecesoras: si alguien puede renombrarlas o tomar su control, puede sustituir la herramienta entera
  $child = $Root
  $parent = Split-Path -Path $Root -Parent
  while ($parent) {
    $ancestorIssues += Get-AclIssues -Item (Get-Item -LiteralPath $parent -Force) -TrustedSids $TrustedSids -RightsMask $Script:DeleteChildRightsMask |
      ForEach-Object { $_.Problem = "puede renombrar o borrar '$child'"; $_ }
    $grandParent = Split-Path -Path $parent -Parent
    if ($grandParent) {
      # Las raíces de unidad no se pueden renombrar; solo se comprueban las carpetas intermedias
      $ancestorIssues += Get-AclIssues -Item (Get-Item -LiteralPath $parent -Force) -TrustedSids $TrustedSids -RightsMask $Script:AncestorRightsMask
    }
    $child = $parent
    $parent = $grandParent
  }

  return [PSCustomObject]@{
    Root           = $Root
    TreeIssues     = @($treeIssues)
    AncestorIssues = @($ancestorIssues | Sort-Object Path, Identity, Problem -Unique)
    IsSecure       = ($treeIssues.Count -eq 0)
  }
}

# Returns the reparse points (symbolic links, junctions) and the files with hard links of a folder and everything below
# it, without following any and without skipping any folder (.git included): icacls follows links and changes every name
# of a hard-linked file, so the permissions are never repaired while one exists
function Get-InstallReparsePoints {
  param([Parameter(Mandatory = $true)][string]$Root)
  $found = New-Object System.Collections.Generic.List[string]
  $rootItem = Get-Item -LiteralPath $Root -Force -ErrorAction Stop
  if ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    $found.Add($rootItem.FullName)
    return , $found
  }
  $stack = New-Object System.Collections.Generic.Stack[string]
  $stack.Push($rootItem.FullName)
  while ($stack.Count -gt 0) {
    $dir = $stack.Pop()
    foreach ($item in Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop) {
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $found.Add($item.FullName); continue }
      if ($item.PSIsContainer) { $stack.Push($item.FullName); continue }
      if ("$($item.LinkType)" -eq 'HardLink') { $found.Add($item.FullName) }
    }
  }
  return , $found
}

# Runs icacls with the given arguments. Throws if it fails
function Invoke-InstallIcacls {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Description,
    [Parameter(Mandatory = $true)]
    [string[]]$Arguments
  )
  $output = & icacls.exe @Arguments 2>&1
  if ($LASTEXITCODE -ne 0) {
    throw "No se ha podido ajustar $Description con icacls (código $LASTEXITCODE): $($output -join ' ')"
  }
}

# Gives the owner to the current user and resets the permissions (to the inherited ones) of each object below Root that
# another user owns or can modify, from the top down and one by one, without /T: afterwards no other user can create a
# link or change anything in the tree. Reparse points are never followed nor changed
function Lock-InstallTreeObjects {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [string]$CurrentUserSid
  )
  $trusted = Get-TrustedSids -CurrentUserSid $CurrentUserSid
  $queue = New-Object System.Collections.Generic.Queue[string]
  $queue.Enqueue($Root)
  while ($queue.Count -gt 0) {
    $dir = $queue.Dequeue()
    foreach ($item in Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop) {
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
      if (@(Get-AclIssues -Item $item -TrustedSids $trusted -IncludeInheritOnly -ExplicitOnly).Count -gt 0) {
        Invoke-InstallIcacls -Description "el propietario de '$($item.FullName)'" -Arguments @($item.FullName, '/setowner', "*$CurrentUserSid", '/Q')
        Invoke-InstallIcacls -Description "los permisos de '$($item.FullName)'" -Arguments @($item.FullName, '/reset', '/Q')
      }
      if ($item.PSIsContainer) { $queue.Enqueue($item.FullName) }
    }
  }
}

# Restringe los permisos de la carpeta de instalación: el propietario pasa a ser el usuario que ejecuta la herramienta
# (un administrador, ya que se ejecuta elevada; si fuera el grupo Administradores, git sin elevar rechazaría el
# repositorio por 'dubious ownership'). Control total para SYSTEM, Administradores
# y el usuario actual; lectura y ejecución para Usuarios. Todo el contenido hereda esos permisos.
# icacls /T follows symbolic links and junctions: with one inside, an unprivileged user could make the elevated repair
# change the owner and permissions of any folder of the system. So the repair stops if there is a link, then locks the
# root and, one by one, every object that another user owns or can modify; once nobody else can create anything, it
# checks again that there is no link and only then runs the recursive steps
function Repair-InstallLocationPermissions {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter()]
    [string]$CurrentUserSid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  )

  $Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')

  $grants = @(
    '*S-1-5-18:(OI)(CI)F',
    '*S-1-5-32-544:(OI)(CI)F',
    "*${CurrentUserSid}:(OI)(CI)F",
    '*S-1-5-32-545:(OI)(CI)RX'
  )

  $links = Get-InstallReparsePoints -Root $Root
  if ($links.Count -gt 0) {
    throw "La carpeta contiene enlaces simbólicos, uniones o vínculos físicos; elimínalos antes de corregir los permisos: $(@($links) -join ', ')"
  }

  # The root, without /T: owner and protected permissions, so that no other user can change it or create entries in it
  Invoke-InstallIcacls -Description 'el propietario de la carpeta raíz' -Arguments @($Root, '/setowner', "*$CurrentUserSid", '/Q')
  Invoke-InstallIcacls -Description 'los permisos de la carpeta raíz' -Arguments (@($Root, '/inheritance:r', '/grant:r') + $grants + @('/Q'))
  # Every object below it that another user owns or can modify, one by one
  Lock-InstallTreeObjects -Root $Root -CurrentUserSid $CurrentUserSid
  # Nobody else can create anything now: if there is no link, the recursive steps cannot follow one
  $links = Get-InstallReparsePoints -Root $Root
  if ($links.Count -gt 0) {
    throw "Ha aparecido un enlace mientras se corregían los permisos; elimínalo y vuelve a intentarlo: $(@($links) -join ', ')"
  }
  Invoke-InstallIcacls -Description 'el propietario' -Arguments @($Root, '/setowner', "*$CurrentUserSid", '/T', '/C', '/Q')
  Invoke-InstallIcacls -Description 'la herencia del contenido' -Arguments @("$Root\*", '/reset', '/T', '/C', '/Q')

  # The reset above gives the data folders the permissions of the root again (Users can read them): they hold names and
  # SIDs of accounts, so their own protected permissions are applied again
  foreach ($name in $Script:DataFolderNames) {
    $dataFolder = Join-Path $Root $name
    if (Test-Path -LiteralPath $dataFolder -PathType Container) {
      Set-DataFolderAcl -Path $dataFolder -CurrentUserSid $CurrentUserSid
    }
  }
}

# Comprueba la ubicación, muestra los problemas y, si procede, ofrece corregirlos.
# Devuelve $true si la herramienta puede continuar.
function Assert-InstallLocationSecurity {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter()]
    [switch]$Repair,
    [Parameter()]
    [switch]$NonInteractive,
    # Continue in a non-interactive execution even if other users can rename or replace a folder that contains the tool
    [Parameter()]
    [switch]$Force
  )

  $result = Test-InstallLocationSecurity -Root $Root

  if (-not $result.IsSecure) {
    Write-Host ""
    Write-Host "PROBLEMA DE SEGURIDAD: usuarios sin privilegios pueden modificar la carpeta de la herramienta." -ForegroundColor Red
    Write-Host "La herramienta se ejecuta como Administrador y carga código y copias de seguridad de esta carpeta:" -ForegroundColor Red
    Write-Host "cualquiera de esos usuarios podría ejecutar código como Administrador o alterar una restauración." -ForegroundColor Red
    Write-Host ""
    $result.TreeIssues | Select-Object -First 10 | ForEach-Object {
      Write-Host ("  - {0}: '{1}' {2}" -f $_.Path, $_.Identity, $_.Problem) -ForegroundColor Yellow
    }
    if ($result.TreeIssues.Count -gt 10) {
      Write-Host ("  ... y {0} más." -f ($result.TreeIssues.Count - 10)) -ForegroundColor Yellow
    }
    Write-Host ""
    Write-Host "Si otros usuarios han tenido acceso de escritura, comprueba que los ficheros no se han modificado" -ForegroundColor Yellow
    Write-Host "(por ejemplo, descargando de nuevo la herramienta y comprobando su hash) antes de continuar. No uses git" -ForegroundColor Yellow
    Write-Host "en esta carpeta hasta corregir los permisos: la configuración de git que haya en ella puede ejecutar código." -ForegroundColor Yellow

    # The repair would follow the links (see Repair-InstallLocationPermissions): they must be removed by hand first
    $reparseIssues = @($result.TreeIssues | Where-Object { $_.Problem -eq (New-ReparsePointIssue -Path '-').Problem })
    if ($reparseIssues.Count -gt 0) {
      Write-Host ""
      Write-Host "La carpeta contiene enlaces simbólicos o uniones. No se corregirán los permisos mientras existan: elimínalos" -ForegroundColor Red
      Write-Host "(o descarga de nuevo la herramienta en una carpeta nueva) y vuelve a ejecutarla." -ForegroundColor Red
      return $false
    }

    $doRepair = $Repair
    if (-not $doRepair -and -not $NonInteractive) {
      $answer = Read-Host -Prompt "¿Quieres restringir ahora los permisos de '$($result.Root)' (Administradores, SYSTEM y tu usuario)? (S/N)"
      $doRepair = $answer -match '^\s*[sSyY]'
    }

    if (-not $doRepair) {
      Write-Host ""
      Write-Host "Ejecución cancelada. Corrige los permisos o vuelve a ejecutar con el parámetro -RepairPermissions." -ForegroundColor Red
      return $false
    }

    try {
      Repair-InstallLocationPermissions -Root $result.Root
    }
    catch {
      Write-Host "No se han podido corregir los permisos: $_" -ForegroundColor Red
      return $false
    }

    $result = Test-InstallLocationSecurity -Root $Root
    if (-not $result.IsSecure) {
      Write-Host "Los permisos siguen sin ser seguros tras intentar corregirlos:" -ForegroundColor Red
      $result.TreeIssues | Select-Object -First 10 | ForEach-Object {
        Write-Host ("  - {0}: '{1}' {2}" -f $_.Path, $_.Identity, $_.Problem) -ForegroundColor Yellow
      }
      return $false
    }
    Write-Host "Permisos de la carpeta de la herramienta corregidos." -ForegroundColor Green
  }

  if ($result.AncestorIssues.Count -gt 0) {
    Write-Host ""
    Write-Host "AVISO: usuarios sin privilegios pueden renombrar o sustituir alguna carpeta que contiene la herramienta," -ForegroundColor Yellow
    Write-Host "por lo que podrían reemplazarla por otra en futuras ejecuciones:" -ForegroundColor Yellow
    $result.AncestorIssues | Select-Object -First 5 | ForEach-Object {
      Write-Host ("  - {0}: '{1}' {2}" -f $_.Path, $_.Identity, $_.Problem) -ForegroundColor Yellow
    }
    Write-Host "Se recomienda instalar la herramienta en una ubicación protegida, como '$env:ProgramFiles\WIN-ENS'." -ForegroundColor Yellow
    if ($NonInteractive) {
      # Nobody can confirm it: the folder could be replaced between this check and the loading of the policies
      if (-not $Force) {
        Write-Host ""
        Write-Host "Ejecución cancelada. En una ejecución no interactiva, instala la herramienta en una ubicación protegida o usa el parámetro -Force para continuar asumiendo el riesgo." -ForegroundColor Red
        return $false
      }
      Write-Host "Se continúa porque se ha indicado -Force." -ForegroundColor Yellow
    }
    else {
      $answer = Read-Host -Prompt "¿Continuar de todos modos? (S/N)"
      if ($answer -notmatch '^\s*[sSyY]') {
        return $false
      }
    }
  }

  return $true
}

###############################################################################
# Data folders (Logs, Backups and Temp)
###############################################################################

# Folders of the tool that hold the data of its executions: logs, results and evidence reports (account names and
# SIDs), backups and temporary exports of the security policy
$Script:DataFolderNames = @('Logs', 'Backups', 'Temp')

# SIDs that may access the data folders: SYSTEM, Administrators and the account that runs the tool
function Get-DataFolderSids {
  param(
    [Parameter()]
    [string]$CurrentUserSid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  )
  return @('S-1-5-18', 'S-1-5-32-544', $CurrentUserSid) | Where-Object { $_ } | Select-Object -Unique
}

# True if the permissions of a data folder are the protected ones: no inheritance from the tool folder (which gives
# Users read access), only allowed SIDs, and full control for Administrators on the folder and its content
function Test-DataFolderAcl {
  param(
    [Parameter(Mandatory = $true)]
    [System.Security.AccessControl.FileSystemSecurity]$Acl,
    [Parameter()]
    [string]$CurrentUserSid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  )
  if (-not $Acl.AreAccessRulesProtected) { return $false }
  $allowed = @(Get-DataFolderSids -CurrentUserSid $CurrentUserSid)
  $fullControl = [Security.AccessControl.FileSystemRights]::FullControl
  $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
  $adminsFull = $false
  foreach ($rule in $Acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
    if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
    $sid = $rule.IdentityReference.Value
    if ($sid -notin $allowed) { return $false }
    if ($sid -eq 'S-1-5-32-544' -and ($rule.FileSystemRights -band $fullControl) -eq $fullControl -and ($rule.InheritanceFlags -band $inherit) -eq $inherit) {
      $adminsFull = $true
    }
  }
  return $adminsFull
}

# Gives a data folder protected permissions: full control for SYSTEM, Administrators and the account that runs the
# tool, inherited by its content, and nothing else (Users lose the read access inherited from the tool folder). Only
# the DACL is written (the owner is kept, and the SACL would need SeSecurityPrivilege). Throws on failure
function Set-DataFolderAcl {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter()]
    [string]$CurrentUserSid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  )
  $item = Get-Item -LiteralPath $Path -Force
  if (-not $item.PSIsContainer) { throw "'$Path' no es una carpeta." }
  if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "'$Path' es un enlace simbólico o una unión." }

  $acl = New-Object Security.AccessControl.DirectorySecurity
  $acl.SetAccessRuleProtection($true, $false)
  $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
  foreach ($sid in @(Get-DataFolderSids -CurrentUserSid $CurrentUserSid)) {
    $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
          (New-Object Security.Principal.SecurityIdentifier($sid)), 'FullControl', $inherit, 'None', 'Allow')))
  }
  # Writing the DACL by name also updates the inherited entries of the existing content
  if ($PSVersionTable.PSVersion.Major -le 5) {
    $item.SetAccessControl($acl)
  }
  else {
    [IO.FileSystemAclExtensions]::SetAccessControl([IO.DirectoryInfo]$item, $acl)
  }
}

###############################################################################
# Launch helpers (used by Main.ps1 before the module is loaded)
###############################################################################

# Quotes a value for a Windows command line, following the rules of CommandLineToArgvW and the C runtime: the value is
# enclosed in double quotes, embedded quotes are escaped with a backslash and the backslashes that precede a quote
# (or the closing quote) are doubled
function ConvertTo-CommandLineArgument {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Value
  )
  $escaped = [regex]::Replace($Value, '(\\*)"', { param($m) ($m.Groups[1].Value * 2) + '\"' })
  $escaped = [regex]::Replace($escaped, '(\\+)\z', { param($m) $m.Groups[1].Value * 2 })
  return '"' + $escaped + '"'
}

# Resolves a path that must be inside the folder of the tool (for example, -ConfigFile). Only relative paths are
# accepted: a rooted path (C:\x, \x or C:x) or one that resolves outside the folder (..\x) throws, because a file
# outside the folder is not covered by its permission check and other users could modify it. Returns the full path
function Resolve-ToolRelativePath {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Path
  )
  if ([string]::IsNullOrWhiteSpace($Path)) {
    throw "La ruta está vacía."
  }
  # A colon is only valid after a drive letter (rooted or drive-relative) or in an alternate data stream
  if ([IO.Path]::IsPathRooted($Path) -or $Path.IndexOf(':') -ge 0) {
    throw "La ruta '$Path' no es relativa: debe ser una ruta relativa a la carpeta de la herramienta."
  }
  $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\')
  try {
    $full = [IO.Path]::GetFullPath((Join-Path $rootFull $Path))
  }
  catch {
    throw "La ruta '$Path' no es válida: $($_.Exception.Message)"
  }
  if (-not $full.StartsWith($rootFull + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "La ruta '$Path' queda fuera de la carpeta de la herramienta ('$rootFull')."
  }
  return $full
}
