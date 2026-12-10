###############################################################################
# Templates.ps1
# Templates for the policy metadata. They are variables of the module scope:
# Invoke-Group finds the template of a policy by name ("<Type>PolicyMetaTemplate")
# with Get-Variable. Policies are validated with -AllowAdditionalProperties, so
# optional fields (EnsMeasure, AllowedValues, SetNotice, ConfigValueKey...) are
# accepted without being listed here; only the listed ones are required.
# The keys of config.json are defined in ConfigSchema.ps1 (Get-ConfigSchema,
# Get-ConfigDefault and Get-ConfigTemplate)
###############################################################################

# Template for CustomPolicyMeta
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$CustomPolicyMetaTemplate = [PSCustomObject]@{
  Name        = ''
  Description = ''
  Type        = 'Custom'
  IsValid     = $null
}

# Template for RegistryPolicyMeta
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$RegistryPolicyMetaTemplate = [PSCustomObject]@{
  Name             = ''
  Description      = ''
  Type             = 'Registry'
  Path             = ''
  Property         = ''
  ExpectedValue    = $null
  ValueKind        = ''
  ComparisonMethod = ''
}

# Template for SecurityPolicyMeta
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$SecurityPolicyMetaTemplate = [PSCustomObject]@{
  Name             = ''
  Description      = ''
  Type             = 'Security'
  Area             = ''
  Property         = ''
  ExpectedValue    = $null
  ComparisonMethod = ''
}

# Template for ServicePolicyMeta
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$ServicePolicyMetaTemplate = [PSCustomObject]@{
  Name          = ''
  Description   = ''
  Type          = 'Service'
  ServiceName   = ''
  ExpectedValue = ''
}