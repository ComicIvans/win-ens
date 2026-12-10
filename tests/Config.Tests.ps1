###############################################################################
# Config.Tests.ps1
# Pester 5+ tests for config.json: it is only written when its content changes,
# as UTF-8 with BOM, keeping the previous file as config.json.bak, and unknown
# keys are kept. The keys, their defaults and their validation come from the
# schema of ConfigSchema.ps1. Show-Config parses the menu answer as a number.
# The root folder of the tool
# (Get-WinEnsRoot, used for config.json, and Get-CatalogRootPath, used for the
# Profiles and Policies folders) is mocked to a folder of the Pester TestDrive
# with a fake profile and catalog, so the real config.json is never touched.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState
    $root = Join-Path $TestDrive 'tool'
    New-Item -ItemType Directory -Path (Join-Path $root 'Policies\G1'), (Join-Path $root 'Profiles\Media_T') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $root 'Policies\G1\A.ps1') -Value '#'
    Set-Content -LiteralPath (Join-Path $root 'Profiles\Media_T\profile.manifest.json') -Value '{"Name":"Media_T","Groups":[{"Name":"G1","Policies":["A"]}]}'

    # Module-scope variables, so that the bodies of the mocks can read them
    $script:ConfigTestRoot = $root
    $script:Warnings = New-Object System.Collections.Generic.List[string]

    $configPath = Join-Path $root 'config.json'
  }

  AfterAll {
    Reset-WinEnsState
    Remove-Variable -Name ConfigTestRoot, Warnings, HostLines, MenuAnswer -Scope Script -ErrorAction SilentlyContinue
  }

  Describe 'Save-Config' {
    BeforeAll {
      Mock Get-WinEnsRoot { $script:ConfigTestRoot }
      Mock Get-CatalogRootPath { $script:ConfigTestRoot }
      Mock Show-Info {}
      Mock Show-Success {}
      Mock Show-Warning { $script:Warnings.Add($Message) }
      Mock Exit-WithError { throw $Message }
    }

    BeforeEach {
      Remove-Item -LiteralPath $configPath, "$configPath.bak" -ErrorAction SilentlyContinue
      $script:Config = [ordered]@{ A = 1; Text = 'Título'; ScriptsEnabled = [ordered]@{} }
    }

    It 'creates the file as UTF-8 with BOM' {
      Save-Config -ConfigFile 'config.json'
      $bytes = [System.IO.File]::ReadAllBytes($configPath)
      ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeTrue
      (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).Text | Should -Be 'Título'
    }

    It 'does not rewrite a file with the same content in another format' {
      $custom = '{"A":1,"Text":"Título","ScriptsEnabled":{}}'
      [System.IO.File]::WriteAllText($configPath, $custom, [System.Text.UTF8Encoding]::new($false))
      Save-Config -ConfigFile 'config.json'
      [System.IO.File]::ReadAllText($configPath) | Should -Be $custom
    }

    It 'rewrites the file when a value changes, keeping its unknown keys' {
      [System.IO.File]::WriteAllText($configPath, '{"A":1,"Text":"Título","ScriptsEnabled":{},"Typo":"keep me"}', [System.Text.UTF8Encoding]::new($false))
      $script:Config.A = 2
      Save-Config -ConfigFile 'config.json'
      $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
      $saved.A | Should -Be 2
      $saved.Typo | Should -Be 'keep me'
    }

    It 'keeps the previous file, byte by byte, as config.json.bak when the content changes' {
      $previous = '{"A":1,"Text":"Título","ScriptsEnabled":{}}'
      [System.IO.File]::WriteAllText($configPath, $previous, [System.Text.UTF8Encoding]::new($false))
      $script:Config.A = 2
      Save-Config -ConfigFile 'config.json'
      [System.IO.File]::ReadAllText("$configPath.bak") | Should -BeExactly $previous
      (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).A | Should -Be 2
    }

    It 'does not create config.json.bak when the content does not change' {
      [System.IO.File]::WriteAllText($configPath, '{"A":1,"Text":"Título","ScriptsEnabled":{}}', [System.Text.UTF8Encoding]::new($false))
      Save-Config -ConfigFile 'config.json'
      Test-Path -LiteralPath "$configPath.bak" | Should -BeFalse
    }

    It 'does not create config.json.bak when it creates the file' {
      Save-Config -ConfigFile 'config.json'
      Test-Path -LiteralPath $configPath | Should -BeTrue
      Test-Path -LiteralPath "$configPath.bak" | Should -BeFalse
    }
  }

  Describe 'Initialize-Configuration' {
    BeforeAll {
      Mock Get-WinEnsRoot { $script:ConfigTestRoot }
      Mock Get-CatalogRootPath { $script:ConfigTestRoot }
      Mock Show-Info {}
      Mock Show-Success {}
      Mock Show-Warning { $script:Warnings.Add($Message) }
      Mock Exit-WithError { throw $Message }
    }

    BeforeEach {
      Remove-Item -LiteralPath $configPath, "$configPath.bak" -ErrorAction SilentlyContinue
      $script:Warnings.Clear()
    }

    It 'creates config.json with the policies of the manifest, taken from the catalog' {
      Initialize-Configuration -ConfigFile 'config.json'
      $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
      $saved.ScriptsEnabled.Media_T.G1.A | Should -BeTrue
    }

    It 'does not modify config.json when it loads it again, even if another version of PowerShell formatted it' {
      Initialize-Configuration -ConfigFile 'config.json'
      # Same content in another format (compressed, without BOM): it must not be rewritten
      $compact = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json | ConvertTo-Json -Depth 10 -Compress
      [System.IO.File]::WriteAllText($configPath, $compact, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      [System.IO.File]::ReadAllText($configPath) | Should -BeExactly $compact
      $script:Config.MaxValidationIterations | Should -BeOfType [int]
    }

    It 'warns about unknown keys and keeps them in the file' {
      Initialize-Configuration -ConfigFile 'config.json'
      $json = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
      $json | Add-Member -NotePropertyName LegalNoticeCaptio -NotePropertyValue 'Aviso' -Force
      [System.IO.File]::WriteAllText($configPath, ($json | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($true))
      Initialize-Configuration -ConfigFile 'config.json'
      @($script:Warnings | Where-Object { $_ -match 'LegalNoticeCaptio' }).Count | Should -Be 1
      (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).LegalNoticeCaptio | Should -Be 'Aviso'
      $script:Config.Contains('LegalNoticeCaptio') | Should -BeFalse
    }

    It 'adds the new keys with their defaults to an existing config.json and keeps the previous file as config.json.bak' {
      $previous = '{"MaxValidationIterations":5,"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}}}'
      [System.IO.File]::WriteAllText($configPath, $previous, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
      $saved.UpdateMaxDays | Should -Be 30
      $saved.LogRetentionDays | Should -Be 0
      $saved.CsvDelimiter | Should -Be 'auto'
      $saved.AsciiOutput | Should -Be 'auto'
      $saved.VirtualMachineExceptions | Should -BeTrue
      $saved.StopDisabledServices | Should -BeFalse
      @($saved.PasswordNeverExpiresExclusions).Count | Should -Be 0
      @($saved.PolicyExceptions.PSObject.Properties).Count | Should -Be 0
      [System.IO.File]::ReadAllText("$configPath.bak") | Should -BeExactly $previous
    }

    It 'keeps a whole profile or group set to true or false when it sorts ScriptsEnabled' {
      $previous = '{"ScriptsEnabled":{"Media_T":{"G2":false,"G1":{"B":true,"A":false}}}}'
      [System.IO.File]::WriteAllText($configPath, $previous, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      $script:Config['ScriptsEnabled']['Media_T']['G2'] | Should -BeExactly $false
      @($script:Config['ScriptsEnabled']['Media_T']['G1'].Keys) | Should -Be @('A', 'B')
      $previous = '{"ScriptsEnabled":{"Media_T":true}}'
      [System.IO.File]::WriteAllText($configPath, $previous, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      $script:Config['ScriptsEnabled']['Media_T'] | Should -BeExactly $true
    }

    It 'finds no difference with the policies on disk for a whole profile or group set to true or false' {
      $local = @{ ScriptsEnabled = [ordered]@{ Media_T = [ordered]@{ G1 = [ordered]@{ A = $true; B = $true }; G2 = [ordered]@{ C = $true } } } }
      $script:Config = @{ ScriptsEnabled = [ordered]@{ Media_T = [ordered]@{ G1 = $true; G2 = [ordered]@{ C = $false } } } }
      Compare-ScriptsEnabled $local | Should -BeTrue
      $script:Config = @{ ScriptsEnabled = [ordered]@{ Media_T = $false } }
      Compare-ScriptsEnabled $local | Should -BeTrue
      $script:Config = @{ ScriptsEnabled = [ordered]@{ Media_T = [ordered]@{ G1 = $true } } }
      Compare-ScriptsEnabled $local | Should -BeFalse
    }

    It 'stops with a clear error when MaxValidationIterations is 0, without rewriting the file' {
      $previous = '{"MaxValidationIterations":0,"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}}}'
      [System.IO.File]::WriteAllText($configPath, $previous, [System.Text.UTF8Encoding]::new($false))
      { Initialize-Configuration -ConfigFile 'config.json' } | Should -Throw '*MaxValidationIterations*'
      [System.IO.File]::ReadAllText($configPath) | Should -BeExactly $previous
    }

    It 'stops with a clear error when an exception has no justification' {
      $json = '{"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}},"PolicyExceptions":{"Media_T":{"A":{"ApprovedBy":"CISO","Date":"2025-06-30"}}}}'
      [System.IO.File]::WriteAllText($configPath, $json, [System.Text.UTF8Encoding]::new($false))
      { Initialize-Configuration -ConfigFile 'config.json' } | Should -Throw '*Justification*'
    }

    It 'stops with a clear error when the type of a new key is not valid' {
      $json = '{"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}},"AsciiOutput":"si","PasswordNeverExpiresExclusions":"svc"}'
      [System.IO.File]::WriteAllText($configPath, $json, [System.Text.UTF8Encoding]::new($false))
      { Initialize-Configuration -ConfigFile 'config.json' } | Should -Throw '*PasswordNeverExpiresExclusions*AsciiOutput*'
    }

    It 'loads PolicyExceptions with Int32 values and warns about an exception for a policy that does not exist' {
      $json = '{"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}},"PolicyExceptions":{"Media_T":{"A":{"Justification":"Aplicación heredada","ApprovedBy":"CISO","Date":"2025-06-30","Value":3},"Nope":{"Justification":"x","Date":"2025-06-30"}}}}'
      [System.IO.File]::WriteAllText($configPath, $json, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      $script:Config.PolicyExceptions['Media_T']['A']['Justification'] | Should -Be 'Aplicación heredada'
      $script:Config.PolicyExceptions['Media_T']['A']['Value'] | Should -BeOfType [int]
      $script:Config.PolicyExceptions['Media_T']['Nope'].Contains('Value') | Should -BeFalse
      @($script:Warnings | Where-Object { $_ -match "'Nope'" }).Count | Should -Be 1
      @($script:Warnings | Where-Object { $_ -match "'A'" }).Count | Should -Be 0
    }

    It 'accepts PasswordNeverExpiresExclusions with one account and keeps it as a list' {
      $json = '{"ScriptsEnabled":{"Media_T":{"G1":{"A":true}}},"PasswordNeverExpiresExclusions":["svc_backup"]}'
      [System.IO.File]::WriteAllText($configPath, $json, [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      ($script:Config.PasswordNeverExpiresExclusions -is [System.Array]) | Should -BeTrue
      @($script:Config.PasswordNeverExpiresExclusions) | Should -Be @('svc_backup')
    }
  }

  Describe 'Configuration schema' {
    BeforeAll {
      Mock Get-CatalogRootPath { $script:ConfigTestRoot }
      Mock Show-Warning {}
    }

    It 'builds the defaults of Get-LocalConfig and the template from the schema, in the same order' {
      $names = @(Get-ConfigSchema | ForEach-Object { $_.Name })
      @((Get-LocalConfig).Keys) | Should -Be $names
      @((Get-ConfigTemplate).PSObject.Properties.Name) | Should -Be $names
      $names[-1] | Should -Be 'ScriptsEnabled'
    }

    It 'declares the keys of this version with their defaults' {
      $defaults = Get-ConfigDefault
      $defaults.VirtualMachineExceptions | Should -BeTrue
      $defaults.StopDisabledServices | Should -BeFalse
      ($defaults.PasswordNeverExpiresExclusions -is [System.Array]) | Should -BeTrue
      @($defaults.PasswordNeverExpiresExclusions).Count | Should -Be 0
      $defaults.UpdateMaxDays | Should -Be 30
      $defaults.LogRetentionDays | Should -Be 0
      $defaults.AsciiOutput | Should -Be 'auto'
      $defaults.CsvDelimiter | Should -Be 'auto'
      ($defaults.PolicyExceptions -is [System.Collections.IDictionary]) | Should -BeTrue
      $defaults.PolicyExceptions.Count | Should -Be 0
      $defaults.MaxValidationIterations | Should -BeOfType [int]
    }

    It 'returns new dictionaries and arrays on every call' {
      $first = Get-LocalConfig
      $second = Get-LocalConfig
      $first.PolicyExceptions['X'] = 1
      $second.PolicyExceptions.Contains('X') | Should -BeFalse
      [object]::ReferenceEquals($first.ScriptsEnabled, $second.ScriptsEnabled) | Should -BeFalse
      [object]::ReferenceEquals($first.PasswordNeverExpiresExclusions, $second.PasswordNeverExpiresExclusions) | Should -BeFalse
      (Get-ConfigDefault).PolicyExceptions.Contains('X') | Should -BeFalse
    }

    It 'accepts the defaults' {
      @(Test-ConfigSchema -Config (Get-ConfigDefault)).Count | Should -Be 0
    }

    It 'rejects <Name> = <Value>' -ForEach @(
      @{ Name = 'MaxValidationIterations'; Value = 0 }
      @{ Name = 'MaxValidationIterations'; Value = 1.5 }
      @{ Name = 'UpdateMaxDays'; Value = 0 }
      @{ Name = 'LogRetentionDays'; Value = -1 }
      @{ Name = 'AsciiOutput'; Value = 'sí' }
      @{ Name = 'CsvDelimiter'; Value = ';;' }
      @{ Name = 'CsvDelimiter'; Value = '"' }
      @{ Name = 'CsvDelimiter'; Value = '' }
      @{ Name = 'PasswordNeverExpiresExclusions'; Value = 'Administrador' }
      @{ Name = 'PasswordNeverExpiresExclusions'; Value = @('Administrador', '') }
      @{ Name = 'VirtualMachineExceptions'; Value = 'true' }
      @{ Name = 'StopDisabledServices'; Value = 1 }
      @{ Name = 'LegalNoticeText'; Value = 5 }
      @{ Name = 'PolicyExceptions'; Value = @() }
      @{ Name = 'ScriptsEnabled'; Value = 'todas' }
    ) {
      $config = Get-ConfigDefault
      $config[$Name] = $Value
      $problems = @(Test-ConfigSchema -Config $config)
      $problems.Count | Should -Be 1
      $problems[0] | Should -Match $Name
    }

    It 'rejects a missing key' {
      $config = Get-ConfigDefault
      $config.Remove('UpdateMaxDays')
      @(Test-ConfigSchema -Config $config) | Should -Match 'UpdateMaxDays'
    }

    It 'accepts <Name> = <Value>' -ForEach @(
      @{ Name = 'AsciiOutput'; Value = $true }
      @{ Name = 'AsciiOutput'; Value = $false }
      @{ Name = 'AsciiOutput'; Value = 'auto' }
      @{ Name = 'CsvDelimiter'; Value = ';' }
      @{ Name = 'CsvDelimiter'; Value = "`t" }
      @{ Name = 'PasswordNeverExpiresExclusions'; Value = @('svc_backup', 'S-1-5-21-1-2-3-1001') }
      @{ Name = 'LogRetentionDays'; Value = 90 }
      @{ Name = 'MaxValidationIterations'; Value = 1 }
      @{ Name = 'UpdateMaxDays'; Value = [long]45 }
    ) {
      $config = Get-ConfigDefault
      $config[$Name] = $Value
      @(Test-ConfigSchema -Config $config).Count | Should -Be 0
    }

    It 'accepts a justified exception and an exception with an alternative value' {
      $config = Get-ConfigDefault
      $config.PolicyExceptions = [ordered]@{
        Media_T = [ordered]@{
          A = [ordered]@{ Justification = 'Aplicación heredada'; ApprovedBy = 'Responsable de Seguridad'; Date = '2025-06-30' }
          B = [ordered]@{ Justification = 'Valor de la organización'; ApprovedBy = ''; Date = '2025-06-30'; Value = @(1, 2) }
          C = [ordered]@{ Justification = 'Sin aprobador'; Date = '2025-06-30'; Value = 0 }
        }
      }
      @(Test-ConfigSchema -Config $config).Count | Should -Be 0
    }

    It 'rejects an exception <Case>' -ForEach @(
      @{ Case = 'without Justification'; Exception = @{ Date = '2025-06-30' }; Pattern = 'Justification' }
      @{ Case = 'with a blank Justification'; Exception = @{ Justification = '  '; Date = '2025-06-30' }; Pattern = 'Justification' }
      @{ Case = 'without Date'; Exception = @{ Justification = 'x' }; Pattern = 'Date' }
      @{ Case = 'with a Date in another format'; Exception = @{ Justification = 'x'; Date = '30/06/2025' }; Pattern = 'Date' }
      @{ Case = 'with a day that does not exist'; Exception = @{ Justification = 'x'; Date = '2025-02-30' }; Pattern = 'Date' }
      @{ Case = 'with a misspelt field'; Exception = @{ Justification = 'x'; Date = '2025-06-30'; Vaue = 1 }; Pattern = 'Vaue' }
      @{ Case = 'with a null Value'; Exception = @{ Justification = 'x'; Date = '2025-06-30'; Value = $null }; Pattern = 'Value' }
      @{ Case = 'with an ApprovedBy that is not a text'; Exception = @{ Justification = 'x'; Date = '2025-06-30'; ApprovedBy = 1 }; Pattern = 'ApprovedBy' }
      @{ Case = 'that is not an object'; Exception = 'x'; Pattern = 'Media_T > A' }
    ) {
      $config = Get-ConfigDefault
      $config.PolicyExceptions = [ordered]@{ Media_T = [ordered]@{ A = $Exception } }
      $problems = @(Test-ConfigSchema -Config $config)
      $problems.Count | Should -Be 1
      $problems[0] | Should -Match ([regex]::Escape($Pattern))
    }

    It 'rejects a profile of PolicyExceptions that is not an object' {
      $config = Get-ConfigDefault
      $config.PolicyExceptions = [ordered]@{ Media_T = 'x' }
      @(Test-ConfigSchema -Config $config) | Should -Match 'Media_T'
    }

    It 'removes the Markdown marks of the descriptions for the console' {
      ConvertTo-ConfigPlainText -Text 'Guarda en `Logs` el informe (ver [Informe de evidencias](#informe-de-evidencias)).' |
        Should -BeExactly 'Guarda en Logs el informe (ver Informe de evidencias).'
    }

    It 'formats the default values of the README table' {
      $schema = @(Get-ConfigSchema)
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'EnforceMinimumPolicyValues') | Should -BeExactly '`false`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'MaxValidationIterations') | Should -BeExactly '`5`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'LegalNoticeText') | Should -BeExactly '`""`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'CsvDelimiter') | Should -BeExactly '`"auto"`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'PasswordNeverExpiresExclusions') | Should -BeExactly '`[]`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'PolicyExceptions') | Should -BeExactly '`{}`'
      Format-ConfigDefaultText -Entry ($schema | Where-Object Name -EQ 'ScriptsEnabled') | Should -BeExactly 'Todas habilitadas'
    }
  }

  Describe 'PolicyExceptions helpers' {
    It 'warns about exceptions for a profile or a policy that does not exist' {
      $local = [ordered]@{ ScriptsEnabled = [ordered]@{ Media_T = [ordered]@{ G1 = [ordered]@{ A = $true } } } }
      $exceptions = [ordered]@{
        Media_T = [ordered]@{ A = [ordered]@{ Justification = 'x'; Date = '2025-06-30' }; Z = [ordered]@{ Justification = 'x'; Date = '2025-06-30' } }
        Media_X = [ordered]@{ A = [ordered]@{ Justification = 'x'; Date = '2025-06-30' } }
      }
      $warnings = @(Get-PolicyExceptionTargetWarning -PolicyExceptions $exceptions -LocalConfig $local)
      $warnings.Count | Should -Be 2
      @($warnings | Where-Object { $_ -match "'Z'" -and $_ -match "'Media_T'" }).Count | Should -Be 1
      @($warnings | Where-Object { $_ -match "'Media_X'" }).Count | Should -Be 1
    }

    It 'does not warn when there are no exceptions' {
      $local = [ordered]@{ ScriptsEnabled = [ordered]@{ Media_T = [ordered]@{ G1 = [ordered]@{ A = $true } } } }
      @(Get-PolicyExceptionTargetWarning -PolicyExceptions ([ordered]@{}) -LocalConfig $local).Count | Should -Be 0
    }

    It 'converts the Int64 values of the exceptions to Int32, also inside a list' {
      $exceptions = [ordered]@{
        Media_T = [ordered]@{
          A = [ordered]@{ Justification = 'x'; Date = '2025-06-30'; Value = [long]3 }
          B = [ordered]@{ Justification = 'x'; Date = '2025-06-30'; Value = @([long]1, 'texto') }
          C = [ordered]@{ Justification = 'x'; Date = '2025-06-30'; Value = [long]5000000000 }
          D = [ordered]@{ Justification = 'x'; Date = '2025-06-30' }
        }
      }
      $normalized = ConvertTo-PolicyExceptionsNormalized -PolicyExceptions $exceptions
      $normalized['Media_T']['A']['Value'] | Should -BeOfType [int]
      $normalized['Media_T']['B']['Value'][0] | Should -BeOfType [int]
      $normalized['Media_T']['B']['Value'][1] | Should -BeExactly 'texto'
      $normalized['Media_T']['C']['Value'] | Should -BeOfType [long]
      $normalized['Media_T']['D'].Contains('Value') | Should -BeFalse
    }
  }

  Describe 'Show-Config' {
    BeforeAll {
      Mock Get-CatalogRootPath { $script:ConfigTestRoot }
      Mock Show-Header3Lines {}
      Mock Show-Header1Line {}
      Mock Show-Warning {}
      Mock Save-Config {}
      Mock Write-Host { $script:HostLines.Add([string]$Object) }
      Mock Read-Host { $script:MenuAnswer }
    }

    BeforeEach {
      $script:HostLines = New-Object System.Collections.Generic.List[string]
      $script:MenuAnswer = ''
      $script:Config = Get-LocalConfig
    }

    It 'rejects the answer "<Answer>" with one profile instead of comparing it as text' -ForEach @(
      @{ Answer = '10' }
      @{ Answer = 'abc' }
      @{ Answer = '2a' }
      @{ Answer = '-1' }
      @{ Answer = '3' }
      @{ Answer = '' }
    ) {
      $script:MenuAnswer = $Answer
      Show-Config -ConfigFile 'config.json'
      $script:HostLines | Should -Contain 'Selección no válida.'
      @($script:HostLines | Where-Object { $_ -like 'Perfil: *' }).Count | Should -Be 0
    }

    It 'goes back with the number after the last profile' {
      $script:MenuAnswer = '2'
      Show-Config -ConfigFile 'config.json'
      $script:HostLines | Should -Contain 'Volviendo al menú principal...'
      $script:HostLines | Should -Not -Contain 'Selección no válida.'
    }

    It 'shows the profile chosen by number, also with spaces around it' -ForEach @(
      @{ Answer = '1' }
      @{ Answer = ' 1 ' }
      @{ Answer = '0' }
    ) {
      $script:MenuAnswer = $Answer
      Show-Config -ConfigFile 'config.json'
      $script:HostLines | Should -Contain 'Perfil: Media_T'
      $script:HostLines | Should -Not -Contain 'Selección no válida.'
    }

    It 'shows the descriptions of the schema without Markdown marks and the values of the new keys' {
      $script:MenuAnswer = '2'
      $script:Config.PolicyExceptions = [ordered]@{ Media_T = [ordered]@{ A = [ordered]@{ Justification = 'x'; Date = '2025-06-30' } } }
      Show-Config -ConfigFile 'config.json'
      @($script:HostLines | Where-Object { $_ -like '*ver Informe de evidencias)*' }).Count | Should -Be 1
      @($script:HostLines | Where-Object { $_.Contains('`') -or $_.Contains('](#') }).Count | Should -Be 0
      $script:HostLines | Should -Contain 'Media_T (1): A'
      $script:HostLines | Should -Contain '(ninguna)'
    }

    It 'shows a whole group or profile set to true or false, without reporting its policies as missing' {
      $script:MenuAnswer = '1'
      $groupName = @($script:Config.ScriptsEnabled.Media_T.Keys)[0]
      $script:Config.ScriptsEnabled.Media_T[$groupName] = $true
      Show-Config -ConfigFile 'config.json'
      $script:HostLines | Should -Contain '    Todas las políticas del grupo están habilitadas (vale true en la configuración).'
      @($script:HostLines | Where-Object { $_ -like '*no se contemplaba*' }).Count | Should -Be 0
      Should -Invoke Save-Config -Times 0 -Exactly

      $script:HostLines.Clear()
      $script:Config.ScriptsEnabled.Media_T = $false
      Show-Config -ConfigFile 'config.json'
      $script:HostLines | Should -Contain ' Todas las políticas del perfil están deshabilitadas (vale false en la configuración).'
      @($script:HostLines | Where-Object { $_ -like '*no se contemplaba*' }).Count | Should -Be 0
      Should -Invoke Save-Config -Times 0 -Exactly
    }
  }

  Describe 'Menu and display helpers' {
    It 'parses "<Text>" as <Expected>' -ForEach @(
      @{ Text = '0'; Expected = 0 }
      @{ Text = '2'; Expected = 2 }
      @{ Text = ' 2 '; Expected = 2 }
      @{ Text = '10'; Expected = $null }
      @{ Text = 'abc'; Expected = $null }
      @{ Text = '2a'; Expected = $null }
      @{ Text = '+1'; Expected = $null }
      @{ Text = '-1'; Expected = $null }
      @{ Text = ''; Expected = $null }
    ) {
      $result = ConvertTo-MenuNumber -Text $Text -Maximum 3
      if ($null -eq $Expected) { $result | Should -BeNullOrEmpty }
      else { $result | Should -Be $Expected; $result | Should -BeOfType [int] }
    }

    It 'formats the values shown by Show-Config' {
      Format-ConfigDisplayValue -Name 'X' -Value $true | Should -BeExactly 'Habilitado'
      Format-ConfigDisplayValue -Name 'X' -Value $false | Should -BeExactly 'Deshabilitado'
      Format-ConfigDisplayValue -Name 'X' -Value '' | Should -BeExactly '(vacío)'
      Format-ConfigDisplayValue -Name 'X' -Value 'auto' | Should -BeExactly 'auto'
      Format-ConfigDisplayValue -Name 'X' -Value 5 | Should -BeExactly '5'
      Format-ConfigDisplayValue -Name 'X' -Value @() | Should -BeExactly '(ninguna)'
      Format-ConfigDisplayValue -Name 'X' -Value @('a', 'b') | Should -BeExactly 'a, b'
      Format-ConfigDisplayValue -Name 'PolicyExceptions' -Value ([ordered]@{}) | Should -BeExactly '(ninguna)'
      Format-ConfigDisplayValue -Name 'PolicyExceptions' -Value ([ordered]@{ P = [ordered]@{ A = @{}; B = @{} } }) | Should -BeExactly 'P (2): A, B'
    }
  }

  Describe 'Keys and profiles added in 3.0.0' {
    BeforeAll {
      Mock Get-WinEnsRoot { $script:ConfigTestRoot }
      Mock Get-CatalogRootPath { $script:ConfigTestRoot }
      Mock Show-Success {}
      Mock Show-Warning { $script:Warnings.Add($Message) }
      Mock Exit-WithError { throw $Message }
    }

    BeforeEach {
      Remove-Item -LiteralPath $configPath, "$configPath.bak" -ErrorAction SilentlyContinue
      $script:ConfigInfoLines = New-Object System.Collections.Generic.List[string]
      Mock Show-Info { $script:ConfigInfoLines.Add("$Message") }
    }

    It 'declares the keys of the accounts and of BitLocker with their defaults' {
      $defaults = Get-ConfigDefault
      $defaults.AdministratorAccountName | Should -BeExactly ''
      $defaults.GuestAccountName | Should -BeExactly ''
      $defaults.BitLockerUsedSpaceOnly | Should -BeFalse
      $defaults.BitLockerRecoveryFolder | Should -BeExactly ''
      $names = @(Get-ConfigSchema | ForEach-Object { $_.Name })
      [array]::IndexOf($names, 'BitLockerRecoveryFolder') | Should -BeLessThan ([array]::IndexOf($names, 'PolicyExceptions'))
    }

    It 'rejects a value of the wrong type for <Key>' -ForEach @(
      @{ Key = 'AdministratorAccountName'; Value = 5 }
      @{ Key = 'BitLockerUsedSpaceOnly'; Value = 'sí' }
    ) {
      $candidate = Get-LocalConfig
      $candidate[$Key] = $Value
      $problemList = Test-ConfigSchema -Config $candidate
      (@($problemList) -join ' ') | Should -Match $Key
    }

    It 'adds a profile that config.json does not have yet, without changing the profiles it has' {
      $newProfile = Join-Path $script:ConfigTestRoot 'Profiles\ENS_T'
      New-Item -ItemType Directory -Path $newProfile -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $newProfile 'profile.manifest.json') -Value '{"Name":"ENS_T","Groups":[{"Name":"G1","Policies":["A"]}]}'
      try {
        [System.IO.File]::WriteAllText($configPath, '{"ScriptsEnabled":{"Media_T":{"G1":{"A":false}}}}', [System.Text.UTF8Encoding]::new($false))
        Initialize-Configuration -ConfigFile 'config.json'
        $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $saved.ScriptsEnabled.Media_T.G1.A | Should -BeFalse
        $saved.ScriptsEnabled.ENS_T.G1.A | Should -BeTrue
        @($script:ConfigInfoLines | Where-Object { $_ -match 'nuevos perfiles.*ENS_T' }).Count | Should -Be 1
      }
      finally {
        Remove-Item -LiteralPath $newProfile -Recurse -Force
      }
    }

    It 'does not add groups or policies to a profile that config.json already has' {
      [System.IO.File]::WriteAllText($configPath, '{"ScriptsEnabled":{"Media_T":{}}}', [System.Text.UTF8Encoding]::new($false))
      Initialize-Configuration -ConfigFile 'config.json'
      $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
      @($saved.ScriptsEnabled.Media_T.PSObject.Properties).Count | Should -Be 0
    }
  }
}
