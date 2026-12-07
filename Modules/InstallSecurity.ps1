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

# Comprueba los permisos de la carpeta de instalación, de todo su contenido y de sus carpetas antecesoras
function Test-InstallLocationSecurity {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter()]
    [string[]]$TrustedSids = (Get-TrustedSids),
    [Parameter()]
    [string[]]$ExcludeDirectories = @('.git')
  )

  $Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')
  $treeIssues = @()
  $ancestorIssues = @()

  # Carpeta raíz: también importan las entradas heredables, porque las aplicarán los ficheros que cree la herramienta
  $treeIssues += Get-AclIssues -Item (Get-Item -LiteralPath $Root -Force) -TrustedSids $TrustedSids -IncludeInheritOnly

  # Todo el contenido, salvo las carpetas excluidas
  $stack = New-Object System.Collections.Generic.Stack[string]
  $stack.Push($Root)
  while ($stack.Count -gt 0) {
    $dir = $stack.Pop()
    foreach ($item in Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop) {
      if ($item.PSIsContainer) {
        if ($item.Name -in $ExcludeDirectories) { continue }
        # No seguir enlaces ni uniones: un enlace a otra carpeta es en sí mismo un problema
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
          $treeIssues += [PSCustomObject]@{ Path = $item.FullName; Identity = '-'; Problem = 'es un enlace simbólico o una unión' }
          continue
        }
        $treeIssues += Get-AclIssues -Item $item -TrustedSids $TrustedSids -IncludeInheritOnly -ExplicitOnly
        $stack.Push($item.FullName)
      }
      else {
        $treeIssues += Get-AclIssues -Item $item -TrustedSids $TrustedSids -ExplicitOnly
      }
    }
  }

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

# Restringe los permisos de la carpeta de instalación: el propietario pasa a ser el usuario que ejecuta la herramienta
# (un administrador, ya que se ejecuta elevada; si fuera el grupo Administradores, git sin elevar rechazaría el
# repositorio por 'dubious ownership'). Control total para SYSTEM, Administradores
# y el usuario actual; lectura y ejecución para Usuarios. Todo el contenido hereda esos permisos.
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

  $steps = @(
    @{ Description = 'propietario'; Arguments = @($Root, '/setowner', "*$CurrentUserSid", '/T', '/C', '/Q') },
    @{ Description = 'permisos de la carpeta raíz'; Arguments = @($Root, '/inheritance:r', '/grant:r') + $grants + @('/Q') },
    @{ Description = 'herencia del contenido'; Arguments = @("$Root\*", '/reset', '/T', '/C', '/Q') }
  )

  foreach ($step in $steps) {
    $output = & icacls.exe @($step.Arguments) 2>&1
    if ($LASTEXITCODE -ne 0) {
      throw "No se ha podido ajustar $($step.Description) con icacls (código $LASTEXITCODE): $($output -join ' ')"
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
    [switch]$NonInteractive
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
    Write-Host "(por ejemplo, con 'git status' o descargando de nuevo la herramienta) antes de continuar." -ForegroundColor Yellow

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
    if (-not $NonInteractive) {
      $answer = Read-Host -Prompt "¿Continuar de todos modos? (S/N)"
      if ($answer -notmatch '^\s*[sSyY]') {
        return $false
      }
    }
  }

  return $true
}
