###############################################################################
# Profiles.Tests.ps1
# Pester 5+ tests that check the shipped policies against the engine's validators,
# so that a policy cannot be impossible to apply or to validate.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\PolicyExecutor.ps1')
  . (Join-Path $PSScriptRoot '..\Modules\BackupStore.ps1')

  # Loads the $PolicyMeta of every policy file in a child scope
  $Script:Policies = foreach ($file in Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Profiles') -Recurse -Filter '*.ps1') {
    $meta = & { param($Path) . $Path; $PolicyMeta } $file.FullName
    if ($meta) {
      [PSCustomObject]@{ File = $file.FullName.Substring($file.FullName.IndexOf('Profiles')); Meta = $meta }
    }
  }

  $Script:SupportedAreas = @('Privilege Rights', 'System Access', 'Event Audit', 'Registry Values', 'Kerberos Policy', 'System Log', 'Security Log', 'Application Log')
}

Describe 'Shipped policies' {
  It 'loads the policies' {
    $Script:Policies.Count | Should -BeGreaterThan 100
  }

  It 'use security areas supported by Invoke-SecurityTemplate' {
    $failures = $Script:Policies | Where-Object { $_.Meta.Type -eq 'Security' -and $_.Meta.Area -notin $Script:SupportedAreas } |
      ForEach-Object { "$($_.File): '$($_.Meta.Area)'" }
    $failures | Should -BeNullOrEmpty
  }

  It 'have security properties and expected values that can be written to a template' {
    $failures = $Script:Policies | Where-Object { $_.Meta.Type -eq 'Security' } | ForEach-Object {
      $expected = $_.Meta.ExpectedValue
      if (-not (Test-SecurityTemplateEntry -Property $_.Meta.Property -Value $expected)) { "$($_.File): '$($_.Meta.Property)' = '$expected'" }
    }
    $failures | Should -BeNullOrEmpty
  }

  It 'have numeric expected values within their bounds' {
    $failures = $Script:Policies | Where-Object { $_.Meta.Type -in @('Registry', 'Security') -and $_.Meta.ComparisonMethod -in @('LessOrEqual', 'GreaterOrEqual') } | ForEach-Object {
      $meta = $_.Meta
      if ($null -eq (ConvertTo-PolicyNumber $meta.ExpectedValue)) { "$($_.File): ExpectedValue '$($meta.ExpectedValue)' is not an integer" }
      elseif (-not (Test-PolicyNumericValue -Current $meta.ExpectedValue -Expected $meta.ExpectedValue -Method $meta.ComparisonMethod -MinimumValue $meta.MinimumValue -MaximumValue $meta.MaximumValue)) {
        "$($_.File): ExpectedValue '$($meta.ExpectedValue)' is outside its bounds"
      }
    }
    $failures | Should -BeNullOrEmpty
  }

  It 'have expected values among their allowed values' {
    $failures = $Script:Policies | Where-Object { $_.Meta.Type -in @('Registry', 'Security') -and $_.Meta.ComparisonMethod -eq 'AllowedValues' } |
      Where-Object { $_.Meta.AllowedValues -notcontains $_.Meta.ExpectedValue } |
      ForEach-Object { "$($_.File): '$($_.Meta.ExpectedValue)' not in AllowedValues" }
    $failures | Should -BeNullOrEmpty
  }

  It 'have valid service start types' {
    $failures = $Script:Policies | Where-Object { $_.Meta.Type -eq 'Service' -and $null -eq (ConvertTo-ServiceStartValue $_.Meta.ExpectedValue) } |
      ForEach-Object { "$($_.File): '$($_.Meta.ExpectedValue)'" }
    $failures | Should -BeNullOrEmpty
  }

  It 'have group and policy names that backups accept' {
    $failures = Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Profiles') -Recurse -Filter '*.ps1' |
      Where-Object { -not (Test-SafeName $_.BaseName) -or -not (Test-SafeName $_.Directory.Name) -or -not (Test-SafeName $_.Directory.Parent.Name) } |
      ForEach-Object { $_.FullName }
    $failures | Should -BeNullOrEmpty
  }

  It 'tag the policies that can cut off Remote Desktop or the integration with the hypervisor' {
    $rdpServices = @('TermService', 'SessionEnv', 'UmRdpService')
    $vmServices = @('HvHost', 'vmicguestinterface', 'vmicheartbeat', 'vmickvpexchange', 'vmicrdv', 'vmicshutdown', 'vmictimesync', 'vmicvmsession', 'vmicvss')
    $failures = $Script:Policies | ForEach-Object {
      $meta = $_.Meta
      $expected = $null
      if ($meta.Type -eq 'Service' -and $meta.ServiceName -in $rdpServices -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'RemoteDesktop' }
      elseif ($meta.Type -eq 'Service' -and ($meta.ServiceName -in $vmServices -or $meta.ServiceName -like 'vmic*') -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'VirtualMachine' }
      elseif ($meta.Type -eq 'Security' -and $meta.Property -eq 'SeDenyRemoteInteractiveLogonRight' -and @($meta.ExpectedValue).Count -gt 0) { $expected = 'RemoteDesktop' }
      elseif ($meta.Type -eq 'Security' -and $meta.Property -eq 'SeRemoteInteractiveLogonRight' -and @($meta.ExpectedValue).Count -eq 0) { $expected = 'RemoteDesktop' }
      elseif ($meta.Type -eq 'Registry' -and $meta.Property -eq 'LimitBlankPasswordUse' -and $meta.ExpectedValue -eq 1) { $expected = 'RemoteDesktop' }
      if ($expected -and $meta.AccessRisk -ne $expected) { "$($_.File): AccessRisk should be '$expected'" }
      if ($meta.AccessRisk -and $meta.AccessRisk -notin @('RemoteDesktop', 'VirtualMachine')) { "$($_.File): unknown AccessRisk '$($meta.AccessRisk)'" }
    }
    $failures | Should -BeNullOrEmpty
  }

  It 'name the measure of Annex II of the ENS (RD 311/2022) that each policy implements' {
    $measures = @('op.acc.1', 'op.acc.2', 'op.acc.3', 'op.acc.4', 'op.acc.5', 'op.acc.6', 'op.exp.1', 'op.exp.2', 'op.exp.3', 'op.exp.4', 'op.exp.5', 'op.exp.6', 'op.exp.7', 'op.exp.8', 'op.exp.9', 'op.exp.10', 'mp.eq.1', 'mp.eq.2', 'mp.eq.3', 'mp.eq.4', 'mp.com.1', 'mp.com.2', 'mp.com.3', 'mp.com.4', 'mp.info.6')
    $failures = $Script:Policies | Where-Object { $_.Meta.EnsMeasure -notin $measures } | ForEach-Object { "$($_.File): '$($_.Meta.EnsMeasure)'" }
    $failures | Should -BeNullOrEmpty
  }

  It 'give a policy the same ENS measure in every profile' {
    $failures = $Script:Policies | Group-Object { $_.Meta.Name } | Where-Object { @($_.Group.Meta.EnsMeasure | Select-Object -Unique).Count -gt 1 } |
      ForEach-Object { "$($_.Name): $(@($_.Group.Meta.EnsMeasure | Select-Object -Unique) -join ', ')" }
    $failures | Should -BeNullOrEmpty
  }

  It 'state the guide, category and information each profile follows' {
    $failures = foreach ($dir in Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Profiles') -Directory) {
      $manifest = Get-Content -LiteralPath (Join-Path $dir.FullName 'profile.manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
      if (-not $manifest.Baseline -or $manifest.Baseline.Guide -notmatch '\ACCN-STIC-' -or $manifest.Baseline.Category -notin @('MEDIA', 'ALTA') -or -not $manifest.Baseline.Information) { $dir.Name }
      elseif (-not $dir.Name.StartsWith($manifest.Baseline.Category, [System.StringComparison]::OrdinalIgnoreCase)) { "$($dir.Name): category $($manifest.Baseline.Category)" }
    }
    $failures | Should -BeNullOrEmpty
  }
}
