###############################################################################
# Service_ssh-agent.psd1
# OpenSSH Authentication Agent (ssh-agent)
###############################################################################

@{
  Name          = 'Service_ssh-agent'
  Description   = 'OpenSSH Authentication Agent (ssh-agent)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'ssh-agent'
  ExpectedValue = 'Disabled'
}
