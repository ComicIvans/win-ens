###############################################################################
# Evidence.ps1
# Evidence report of a profile check (Test): a JSON file with the tool and
# profile used, the reference guide, the scope of the check, the computer, the
# operator, the date, the pending restart, and the result of every policy with
# the ENS measure it implements, whether it is enabled, its justified exception
# and a summary by measure, plus a file with its SHA-256 hash. The hash
# detects accidental changes; it is not a signature (the permissions of the
# Logs folder protect the reports).
###############################################################################

# Returns the commit of the tool when it runs from a git clone, or $null. git does not need to be installed
function Get-WinEnsCommit {
  param(
    [Parameter()]
    [string]$RootPath = (Get-WinEnsRoot)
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
    $baseline = Get-PropertyValue $manifest 'Baseline'
    if ($baseline) {
      $baselineLine = "baseline $(Get-PropertyValue $baseline 'Guide')|$(Get-PropertyValue $baseline 'Category')|$(Get-PropertyValue $baseline 'Information')"
      # The edition of the guide is only added when the manifest has it, so that the fingerprint of a manifest without
      # it does not change
      $edition = Get-PropertyValue $baseline 'Edition'
      if ($null -ne $edition -and "$edition" -ne '') { $baselineLine += "|$edition" }
      $lines += $baselineLine
    }
    # The values are assigned before @(): @() around Get-PropertyValue would not unroll an array. As in 2.0.0, a
    # manifest without groups still adds one empty 'group' line
    $groups = Get-PropertyValue $manifest 'Groups'
    foreach ($group in @($groups)) {
      $groupPolicies = Get-PropertyValue $group 'Policies'
      $lines += "group $(Get-PropertyValue $group 'Name'): $(@($groupPolicies) -join ',')"
    }
  }
  return Get-TextSha256 -Text ($lines -join "`n")
}

# Converts a policy value into something that can be written to the report: $null, a string or a list of strings.
# Dates are written in ISO 8601 (ConvertTo-Json of Windows PowerShell would write them as \/Date(...)\/)
function ConvertTo-EvidenceValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value) { return $null }
  if ($Value -is [string]) { return $Value }
  if ($Value -is [DateTime] -or $Value -is [DateTimeOffset]) { return $Value.ToString('o') }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [System.Collections.IDictionary]) {
    return , @($Value | ForEach-Object { if ($null -eq $_) { $null } else { "$_" } })
  }
  return "$Value"
}

# Date of an exception as written in the configuration (YYYY-MM-DD). PowerShell 7 may have read it as a date
function ConvertTo-EvidenceDate {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value) { return $null }
  if ($Value -is [DateTime]) { return $Value.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture) }
  return "$Value"
}

# Metadata of a policy that was not loaded (disabled in the configuration, or in a group that was skipped), read from
# its file without running it, so that the report still shows its description and ENS measure. $null if it cannot
# be read
function Get-EvidencePolicyDefinition {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter(Mandatory = $true)]
    [string]$CatalogPath,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  try {
    $resolved = Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyName -ProfilePath $ProfilePath -CatalogPath $CatalogPath
    if (-not $resolved) { return $null }
    return (Import-PolicyDefinition -Path $resolved.Path -Config $script:Config)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Verbose "No se han podido leer los metadatos de la política '$GroupName/$PolicyName': $_"
    return $null
  }
}

# Text of the scope of the report: what it checks and what it does not prove
function Get-EvidenceScope {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [AllowNull()]
    [object]$Baseline
  )
  $guide = "$(Get-PropertyValue $Baseline 'Guide')"
  $edition = "$(Get-PropertyValue $Baseline 'Edition')"
  $source = if ($guide) {
    $editionText = if ($edition) { " (edición $edition)" } else { '' }
    "el subconjunto de la guía $guide$editionText que recoge el perfil '$ProfileName'"
  }
  else {
    "los valores del perfil '$ProfileName'"
  }
  return "Comprobación técnica de la configuración de seguridad de este equipo frente a $source. " +
  "No acredita la conformidad con el Esquema Nacional de Seguridad: la conformidad se determina por sistema de " +
  "información, con la auditoría o la autoevaluación que corresponda a su categoría (art. 38 del Real Decreto 311/2022), " +
  "y abarca medidas organizativas y técnicas que esta herramienta no comprueba."
}

# Builds the evidence report of the profile that has just been checked. -PendingRestart is the pending restart marker
# (Get-PendingRestartMarker); by default, Info.PendingRestart or, if the run information does not have it, the marker
# of this execution
function New-EvidenceReport {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Join-Path (Get-WinEnsRoot) 'Profiles') $ProfileName),
    [Parameter()]
    [AllowNull()]
    [object]$PendingRestart
  )

  # Optional members are read with Get-PropertyValue (StrictMode). Values are assigned to a variable before they are
  # used with @(), because @() around Get-PropertyValue does not unroll an array
  $info = $script:Info
  $manualActionList = Get-PropertyValue $info 'ManualActions'
  $manualActions = @($manualActionList | Where-Object { $_ })
  $errorValue = Get-PropertyValue $info 'Error'
  $errorList = @($errorValue | Where-Object { $_ })
  $notConfiguredValue = Get-PropertyValue $info 'NotConfigured'
  $notConfigured = @($notConfiguredValue | Where-Object { $_ } | ForEach-Object { "$_" })
  $servicesPendingValue = Get-PropertyValue $info 'ServicesPendingRestart'
  $servicesPendingRestart = @($servicesPendingValue | Where-Object { $_ } | ForEach-Object { "$_" })

  if (-not $PSBoundParameters.ContainsKey('PendingRestart')) {
    # The marker recorded in the run information or, when it has none, the marker file of this execution (the
    # marker is discarded after a restart, so reading it again never reports an old restart)
    $PendingRestart = Get-PropertyValue $info 'PendingRestart'
    if ($null -eq $PendingRestart -and $script:PendingRestartPath) {
      try { $PendingRestart = Get-PendingRestartMarker -Path $script:PendingRestartPath }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Write-Verbose "No se ha podido leer el aviso de reinicio pendiente: $_"
      }
    }
  }

  # Policies of the profile from its files, for the groups that were skipped without loading their policies
  $catalogPath = Join-Path (Split-Path -Path (Split-Path -Path $ProfilePath -Parent) -Parent) 'Policies'
  $profileList = $null

  $policies = @()
  $skippedGroups = @()
  foreach ($groupName in @($script:GroupMetaStore.Keys)) {
    $groupInfo = Get-PropertyValue $script:GroupMetaStore[$groupName] 'GroupInfo'
    $groupPolicyList = Get-PropertyValue $groupInfo 'Policies'
    $groupPolicies = @($groupPolicyList | Where-Object { $_ })
    if ($groupPolicies.Count -eq 0 -and "$(Get-PropertyValue $groupInfo 'Status')" -eq 'Skipped') {
      $skippedGroups += $groupName
      # A group that is not in the configuration is not loaded: its policies are taken from the profile files
      if ($null -eq $profileList) {
        try { $profileList = Get-ProfilePolicyList -ProfilePath $ProfilePath -CatalogPath $catalogPath }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Write-Verbose "No se ha podido leer la lista de políticas del perfil: $_"
          $profileList = [PSCustomObject]@{ Groups = @() }
        }
      }
      $listedGroup = @($profileList.Groups) | Where-Object { $_ -and "$(Get-PropertyValue $_ 'Name')" -eq $groupName } | Select-Object -First 1
      $listedPolicies = Get-PropertyValue $listedGroup 'Policies'
      $groupPolicies = @(@($listedPolicies) | Where-Object { $_ } | ForEach-Object { [PSCustomObject]@{ Name = "$_"; Status = 'Skipped' } })
    }
    foreach ($policyInfo in $groupPolicies) {
      $policyName = "$(Get-PropertyValue $policyInfo 'Name')"
      $meta = $null
      $loaded = $false
      if ($script:PolicyMetaStore.Contains($groupName) -and $script:PolicyMetaStore[$groupName].Contains($policyName)) {
        $meta = $script:PolicyMetaStore[$groupName][$policyName]
        $loaded = $true
      }
      elseif ($policyName) {
        $meta = Get-EvidencePolicyDefinition -ProfileName $ProfileName -ProfilePath $ProfilePath -CatalogPath $catalogPath -GroupName $groupName -PolicyName $policyName
      }
      $manual = $manualActions | Where-Object { (Get-PropertyValue $_ 'Group') -eq $groupName -and (Get-PropertyValue $_ 'Policy') -eq $policyName } | Select-Object -First 1
      # The values shown in the results table are the ones compared, also for custom policies that do not keep them.
      # $() unrolls them as in 2.0.0 (a list of one value is reported as that value)
      $expectedName = if (Test-HasProperty $meta 'ReportedExpected') { 'ReportedExpected' } else { 'ExpectedValue' }
      $currentName = if (Test-HasProperty $meta 'ReportedCurrent') { 'ReportedCurrent' } else { 'CurrentValue' }
      $expectedValue = Get-PropertyValue $meta $expectedName
      if ($expectedName -eq 'ExpectedValue') { $expectedValue = Get-ReportedExpectedValue -PolicyMeta $meta -ExpectedValue $expectedValue }
      $currentValue = if ($loaded) { Get-PropertyValue $meta $currentName } else { $null }
      # The current value of the policy types added in 3.0.0 as the reports show it (the Spanish text of an audit
      # setting, the names of the Windows components that are present)
      $currentValue = ConvertTo-PolicySchemaDisplayValue -PolicyMeta $meta -Value $currentValue -Role Current
      $expected = $($expectedValue)
      $current = $($currentValue)
      $initialized = $loaded -and [bool](Get-PropertyValue $meta 'Initialized')
      $isValid = [bool](Get-PropertyValue $meta 'IsValid')
      $ensMeasure = Get-PropertyValue $meta 'EnsMeasure'
      $reference = Get-PropertyValue $meta 'Reference'
      $manualActionReason = Get-PropertyValue $meta 'ManualActionReason'
      $result = Get-PolicyResult -PolicyMeta $meta -Checked $initialized -IsValid $isValid
      $exception = $result.Exception
      $notApplicable = Get-PropertyValue $meta 'NotApplicable'
      $requiresRestart = [bool](Get-PropertyValue $meta 'RequiresRestart')
      $policies += [ordered]@{
        Group           = $groupName
        Policy          = $policyName
        Description     = $(if ($meta) { "$(Get-PropertyValue $meta 'Description')" } else { $null })
        EnsMeasure      = $(if ($ensMeasure) { "$ensMeasure" } else { $null })
        Reference       = $(if ($reference) { "$reference" } else { $null })
        Expected        = ConvertTo-EvidenceValue $expected
        Current         = ConvertTo-EvidenceValue $current
        # $null when the policy was not checked: disabled in the configuration, or its check failed
        Compliant       = $(if ($initialized) { $isValid } else { $null })
        Status          = "$(Get-PropertyValue $policyInfo 'Status')"
        # Result for the report (see Get-PolicyResult): Compliant, NonCompliant, Exception, NotApplicable or NotChecked
        Result          = $result.Code
        ResultLabel     = $result.Label
        # Whether the organisation enables the policy in ScriptsEnabled ($null: the configuration does not have it)
        Enabled         = Get-PolicyEnabledState -ProfileName $ProfileName -GroupName $groupName -PolicyName $policyName
        Exception       = $(if ($null -ne $exception) {
            [ordered]@{
              Kind          = $result.ExceptionKind
              Justification = "$(Get-PropertyValue $exception 'Justification')"
              ApprovedBy    = "$(Get-PropertyValue $exception 'ApprovedBy')"
              Date          = ConvertTo-EvidenceDate (Get-PropertyValue $exception 'Date')
              Value         = $(if ([bool](Get-PropertyValue $exception 'HasValue')) { ConvertTo-EvidenceValue (Get-PropertyValue $exception 'Value') } else { $null })
            }
          }
          else { $null })
        NotApplicable   = $(if ($result.Code -eq 'NotApplicable') { $(if ($result.Reason) { $result.Reason } else { "$notApplicable" }) } else { $null })
        RequiresRestart = $requiresRestart
        # The value may not be in effect yet: the computer has not restarted since the last application or restore
        PendingRestart  = Test-PolicyPendingRestart -PolicyMeta $meta -PendingRestart $PendingRestart
        # A check does not register manual actions: the reason comes from the policy when it requires one
        ManualAction    = $(if ($manual) { "$(Get-PropertyValue $manual 'Reason')" }
          elseif ($initialized -and -not $isValid -and $result.Code -eq 'NonCompliant' -and (Get-PropertyValue $meta 'RequiresManualAction') -and $manualActionReason) { "$manualActionReason" }
          else { $null })
      }
    }
  }

  # Mutually exclusive counts: Compliant + NonCompliant + Exceptions + NotApplicable + NotChecked = Policies
  $countOf = { param($list, $code) @($list | Where-Object { $_['Result'] -eq $code }).Count }
  $byMeasure = [ordered]@{}
  [string[]]$measures = @($policies | ForEach-Object { if ($_['EnsMeasure']) { $_['EnsMeasure'] } else { '(sin medida)' } } | Select-Object -Unique)
  [System.Array]::Sort($measures, [System.StringComparer]::Ordinal)
  foreach ($measure in $measures) {
    $measurePolicies = @($policies | Where-Object { $(if ($_['EnsMeasure']) { $_['EnsMeasure'] } else { '(sin medida)' }) -eq $measure })
    $byMeasure[$measure] = [ordered]@{
      Policies      = $measurePolicies.Count
      Compliant     = & $countOf $measurePolicies 'Compliant'
      NonCompliant  = & $countOf $measurePolicies 'NonCompliant'
      Exceptions    = & $countOf $measurePolicies 'Exception'
      NotApplicable = & $countOf $measurePolicies 'NotApplicable'
      NotChecked    = & $countOf $measurePolicies 'NotChecked'
    }
  }
  $compliantCount = & $countOf $policies 'Compliant'
  $nonCompliantCount = & $countOf $policies 'NonCompliant'

  $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
  $operator = Get-PropertyValue $info 'Operator'
  $computerName = Get-PropertyValue $info 'ComputerName'
  $startTime = Get-PropertyValue $info 'StartTime'
  $system = Get-PropertyValue $info 'System'
  $profileInfo = Get-PropertyValue $info 'Profile'
  $baseline = Get-PropertyValue $profileInfo 'Baseline'
  if (-not $baseline) { $baseline = $null }
  $support = Get-PropertyValue $system 'Support'
  $supportEndDate = Get-PropertyValue $support 'EndDate'
  $pendingTime = Get-PropertyValue $PendingRestart 'TimeUtc'

  return [ordered]@{
    Format         = 2
    Tool           = [ordered]@{
      Name               = 'WIN-ENS'
      Version            = Get-WinEnsVersion
      Commit             = Get-WinEnsCommit
      ProfileFingerprint = $(try { Get-ProfileFingerprint -ProfilePath $ProfilePath } catch { if (Test-WinEnsExit $_) { throw }; $null })
    }
    Action         = "$(Get-PropertyValue $info 'Action')"
    Date           = (Get-Date).ToString('o')
    StartTime      = ConvertTo-EvidenceValue $startTime
    Profile        = $ProfileName
    Baseline       = $baseline
    # What the report checks and what it does not prove
    Scope          = Get-EvidenceScope -ProfileName $ProfileName -Baseline $baseline
    Computer       = [ordered]@{
      Name       = $(if ($computerName) { "$computerName" } else { $env:COMPUTERNAME })
      MachineId  = "$(Get-PropertyValue $info 'MachineId')"
      Windows    = $(if ($system) { Get-PropertyValue $system 'Version' } else { $null })
      Support    = $(if ($support) {
          [ordered]@{
            Status  = "$(Get-PropertyValue $support 'Status')"
            Release = Get-PropertyValue $support 'Release'
            EndDate = $(if ($supportEndDate -is [DateTime]) { $supportEndDate.ToString('yyyy-MM-dd') } elseif ($supportEndDate) { "$supportEndDate" } else { $null })
            Message = Get-PropertyValue $support 'Message'
          }
        }
        else { $null })
      Management = $(if ($system) { Get-PropertyValue $system 'Management' } else { $null })
    }
    Operator       = [ordered]@{
      Name = $(if (Get-PropertyValue $operator 'Name') { "$(Get-PropertyValue $operator 'Name')" } else { $identity.Name })
      Sid  = $(if (Get-PropertyValue $operator 'Sid') { "$(Get-PropertyValue $operator 'Sid')" } else { $identity.User.Value })
    }
    # The computer has not restarted since a profile was applied or restored: some values may not be in effect yet
    PendingRestart = $(if ($null -ne $PendingRestart) {
        [ordered]@{
          TimeUtc     = ConvertTo-EvidenceValue $pendingTime
          ProfileName = "$(Get-PropertyValue $PendingRestart 'ProfileName')"
          Action      = "$(Get-PropertyValue $PendingRestart 'Action')"
        }
      }
      else { $null })
    # Services disabled by the last application that keep running until the computer restarts
    ServicesPendingRestart = @($servicesPendingRestart)
    Summary        = [ordered]@{
      Policies       = $policies.Count
      Checked        = $compliantCount + $nonCompliantCount
      Compliant      = $compliantCount
      NonCompliant   = $nonCompliantCount
      NotChecked     = & $countOf $policies 'NotChecked'
      Exceptions     = & $countOf $policies 'Exception'
      AlternativeValues = @($policies | Where-Object { $null -ne $_['Exception'] -and $_['Exception']['Kind'] -eq 'AlternativeValue' }).Count
      NotApplicable  = & $countOf $policies 'NotApplicable'
      Disabled       = @($policies | Where-Object { $_['Enabled'] -eq $false }).Count
      NotConfigured  = $notConfigured.Count
      PendingRestart = @($policies | Where-Object { $_['PendingRestart'] }).Count
      SkippedGroups  = $skippedGroups.Count
      ManualActions  = $manualActions.Count
      Errors         = $errorList.Count
      ByMeasure      = $byMeasure
    }
    Policies       = $policies
    SkippedGroups  = @($skippedGroups)
    # Policies or groups of the profile that are missing from the configuration and were not executed
    NotConfigured  = @($notConfigured)
    ManualActions  = @($manualActions | ForEach-Object { [ordered]@{ Group = (Get-PropertyValue $_ 'Group'); Policy = (Get-PropertyValue $_ 'Policy'); Reason = (Get-PropertyValue $_ 'Reason') } })
    Errors         = @($errorList | ForEach-Object { "$_" })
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
