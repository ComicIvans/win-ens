###############################################################################
# Evidence.ps1
# Evidence report of a profile check (Test): a JSON file with the tool and
# profile used, the reference guide, the computer, the operator, the date and
# the result of every policy with the ENS measure it implements, plus a file
# with its SHA-256 hash. The hash detects accidental changes; it is not a
# signature (the permissions of the Logs folder protect the reports).
###############################################################################

# The fingerprint covers the scripts of the shared catalog that the profile uses
. "$PSScriptRoot\Catalog.ps1"
. "$PSScriptRoot\Version.ps1"

# Returns the commit of the tool when it runs from a git clone, or $null. git does not need to be installed
function Get-WinEnsCommit {
  param(
    [Parameter()]
    [string]$RootPath = (Join-Path $PSScriptRoot '..')
  )
  try {
    $gitPath = Join-Path $RootPath '.git'
    $headPath = Join-Path $gitPath 'HEAD'
    if (-not (Test-Path -LiteralPath $headPath -PathType Leaf)) { return $null }
    $head = ([System.IO.File]::ReadAllText($headPath)).Trim()
    if ($head -match '\A[0-9a-f]{40}\z') { return $head }
    if ($head -notmatch '\Aref: (refs/[\w./-]+)\z') { return $null }
    $ref = $Matches[1]
    $refPath = Join-Path $gitPath ($ref -replace '/', '\')
    if (Test-Path -LiteralPath $refPath -PathType Leaf) {
      $hash = ([System.IO.File]::ReadAllText($refPath)).Trim()
      if ($hash -match '\A[0-9a-f]{40}\z') { return $hash }
      return $null
    }
    $packedPath = Join-Path $gitPath 'packed-refs'
    if (Test-Path -LiteralPath $packedPath -PathType Leaf) {
      foreach ($line in [System.IO.File]::ReadAllLines($packedPath)) {
        if ($line -match '\A([0-9a-f]{40}) (\S+)\z' -and $Matches[2] -eq $ref) { return $Matches[1] }
      }
    }
  }
  catch {
    # Without a readable clone the report records no commit
    Write-Verbose "No se ha podido leer el commit de la herramienta: $_"
  }
  return $null
}

# SHA-256 of a text, in uppercase hexadecimal
function Get-TextSha256 {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Text
  )
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    return ([System.BitConverter]::ToString($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-', '')
  }
  finally {
    $sha.Dispose()
  }
}

# SHA-256 that identifies the exact set of policies of a profile: the content of every policy file and the order and
# reference guide of the manifest. It does not depend on the encoding or the line endings of the files, nor on the
# format in which each version of PowerShell rewrites the manifest
function Get-ProfileFingerprint {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    # Shared catalog of policies; by default, the Policies folder next to the Profiles folder
    [Parameter()]
    [string]$CatalogPath
  )
  $root = (Resolve-Path -LiteralPath $ProfilePath).Path.TrimEnd('\')
  if (-not $CatalogPath) { $CatalogPath = Join-Path (Split-Path -Path (Split-Path -Path $root -Parent) -Parent) 'Policies' }
  $list = Get-ProfilePolicyList -ProfilePath $root -CatalogPath $CatalogPath
  # Script of each executed policy, from the profile or from the catalog
  [string[]]$fileLines = @($list.Scripts | ForEach-Object {
      $text = [System.IO.File]::ReadAllText($_.Path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF).Replace("`r`n", "`n")
      "$("$($_.Group)/$($_.Policy)".ToLowerInvariant()) $($_.Source.ToLowerInvariant()) $(Get-TextSha256 -Text $text)"
    })
  # Ordinal sort: the order must not depend on the regional settings nor on the version of PowerShell
  [System.Array]::Sort($fileLines, [System.StringComparer]::Ordinal)
  $lines = @($fileLines)

  $manifestPath = Join-Path $root 'profile.manifest.json'
  if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
    $manifest = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($manifest.Baseline) {
      $lines += "baseline $($manifest.Baseline.Guide)|$($manifest.Baseline.Category)|$($manifest.Baseline.Information)"
    }
    foreach ($group in @($manifest.Groups)) {
      $lines += "group $($group.Name): $(@($group.Policies) -join ',')"
    }
  }
  return Get-TextSha256 -Text ($lines -join "`n")
}

# Converts a policy value into something that can be written to the report: $null, a string or a list of strings
function ConvertTo-EvidenceValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value) { return $null }
  if ($Value -is [string]) { return $Value }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [System.Collections.IDictionary]) {
    return , @($Value | ForEach-Object { if ($null -eq $_) { $null } else { "$_" } })
  }
  return "$Value"
}

# Builds the evidence report of the profile that has just been checked
function New-EvidenceReport {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Join-Path $PSScriptRoot '..\Profiles') $ProfileName)
  )

  $policies = @()
  $skippedGroups = @()
  foreach ($groupName in @($Global:GroupMetaStore.Keys)) {
    $groupInfo = $Global:GroupMetaStore[$groupName].GroupInfo
    $groupPolicies = @($groupInfo.Policies | Where-Object { $_ })
    # A group that is not in the configuration is not loaded, so its policies are unknown here
    if ($groupPolicies.Count -eq 0 -and "$($groupInfo.Status)" -eq 'Skipped') {
      $skippedGroups += $groupName
      continue
    }
    foreach ($info in $groupPolicies) {
      $policyName = "$($info.Name)"
      $meta = $null
      if ($Global:PolicyMetaStore.Contains($groupName) -and $Global:PolicyMetaStore[$groupName].Contains($policyName)) {
        $meta = $Global:PolicyMetaStore[$groupName][$policyName]
      }
      $manual = @($Global:Info.ManualActions | Where-Object { $_ -and $_.Group -eq $groupName -and $_.Policy -eq $policyName })[0]
      # The values shown in the results table are the ones compared, also for custom policies that do not keep them
      $expected = if ($meta -and $meta.PSObject.Properties['ReportedExpected']) { $meta.ReportedExpected } elseif ($meta) { $meta.ExpectedValue } else { $null }
      $current = if ($meta -and $meta.PSObject.Properties['ReportedCurrent']) { $meta.ReportedCurrent } elseif ($meta) { $meta.CurrentValue } else { $null }
      $policies += [ordered]@{
        Group        = $groupName
        Policy       = $policyName
        Description  = $(if ($meta) { "$($meta.Description)" } else { $null })
        EnsMeasure   = $(if ($meta -and $meta.EnsMeasure) { "$($meta.EnsMeasure)" } else { $null })
        Expected     = ConvertTo-EvidenceValue $expected
        Current      = ConvertTo-EvidenceValue $current
        # $null when the policy was not checked: disabled in the configuration, or its check failed
        Compliant    = $(if ($meta -and $meta.Initialized) { [bool]$meta.IsValid } else { $null })
        Status       = "$($info.Status)"
        # A check does not register manual actions: the reason comes from the policy when it requires one
        ManualAction = $(if ($manual) { "$($manual.Reason)" }
          elseif ($meta -and $meta.Initialized -and -not $meta.IsValid -and $meta.RequiresManualAction -and $meta.ManualActionReason) { "$($meta.ManualActionReason)" }
          else { $null })
      }
    }
  }

  $checked = @($policies | Where-Object { $null -ne $_.Compliant })
  $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
  $system = $Global:Info.System
  $baseline = $(if ($Global:Info.Profile -and $Global:Info.Profile.Baseline) { $Global:Info.Profile.Baseline } else { $null })

  return [ordered]@{
    Format        = 1
    Tool          = [ordered]@{
      Name               = 'WIN-ENS'
      Version            = Get-WinEnsVersion
      Commit             = Get-WinEnsCommit
      ProfileFingerprint = $(try { Get-ProfileFingerprint -ProfilePath $ProfilePath } catch { $null })
    }
    Action        = "$($Global:Info.Action)"
    Date          = (Get-Date).ToString('o')
    Profile       = $ProfileName
    Baseline      = $baseline
    Computer      = [ordered]@{
      Name       = $env:COMPUTERNAME
      MachineId  = "$($Global:Info.MachineId)"
      Windows    = $(if ($system) { $system.Version } else { $null })
      Support    = $(if ($system -and $system.Support) {
          [ordered]@{
            Status  = "$($system.Support.Status)"
            Release = $system.Support.Release
            EndDate = $(if ($system.Support.EndDate) { $system.Support.EndDate.ToString('yyyy-MM-dd') } else { $null })
            Message = $system.Support.Message
          }
        }
        else { $null })
      Management = $(if ($system) { $system.Management } else { $null })
    }
    Operator      = [ordered]@{
      Name = $identity.Name
      Sid  = $identity.User.Value
    }
    Summary       = [ordered]@{
      Policies      = $policies.Count
      Checked       = $checked.Count
      Compliant     = @($checked | Where-Object { $_.Compliant }).Count
      NonCompliant  = @($checked | Where-Object { -not $_.Compliant }).Count
      NotChecked    = $policies.Count - $checked.Count
      SkippedGroups = $skippedGroups.Count
      ManualActions = @($Global:Info.ManualActions | Where-Object { $_ }).Count
      Errors        = @($Global:Info.Error | Where-Object { $_ }).Count
    }
    Policies      = $policies
    SkippedGroups = @($skippedGroups)
    ManualActions = @($Global:Info.ManualActions | Where-Object { $_ } | ForEach-Object { [ordered]@{ Group = $_.Group; Policy = $_.Policy; Reason = $_.Reason } })
    Errors        = @($Global:Info.Error | Where-Object { $_ } | ForEach-Object { "$_" })
  }
}

# Writes the evidence report and the file with its SHA-256 hash (in the format of sha256sum). Returns the report path
function Save-EvidenceReport {
  param(
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Report,
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $json = $Report | ConvertTo-Json -Depth 8
  [System.IO.File]::WriteAllText($Path, $json, [System.Text.UTF8Encoding]::new($false))
  $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
  [System.IO.File]::WriteAllText("$Path.sha256", "$hash  $(Split-Path -Path $Path -Leaf)`n", [System.Text.UTF8Encoding]::new($false))
  return $Path
}
