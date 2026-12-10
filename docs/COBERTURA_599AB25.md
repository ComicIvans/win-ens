# Cobertura del paquete CCN-STIC-599AB25 (perfil ENS_599AB25)

Este documento relaciona cada ajuste del paquete de scripts de la guía CCN-STIC-599AB25 para un **cliente independiente** de nivel ENS con la política de la herramienta que lo comprueba y lo aplica en el perfil `ENS_599AB25`. Se mantiene a mano: el paquete del CCN (licencia CC BY-NC-ND) no se incluye en el repositorio, así que este documento no se puede regenerar con una herramienta. De él solo se transcriben nombres y valores de ajustes; aquí figuran los nombres y las decisiones, y los valores están en las propias políticas.

Acciones:

- **Nueva**: política nueva del catálogo compartido (`Policies/<grupo>/<política>.psd1`), con `Reference = 'CCN-STIC-599AB25 <apartado>'` y `Source = 'Guía'`.
- **Reutilizada**: política que ya existía en el catálogo y exige el mismo valor que el paquete.
- **Sustituida**: política del catálogo cuyo valor no coincide con el del paquete; el perfil usa su propia copia (`Profiles/ENS_599AB25/<grupo>/<política>.psd1`) y los perfiles heredados no cambian.
- **Descartada**: ajuste que no se implementa, con el motivo.

## Resumen por anexo

| Anexo / apartado | Sección de la guía | Ajustes del paquete | Nuevas | Reutilizadas | Sustituidas | Descartadas |
|---|---|---:|---:|---:|---:|---:|
| Anexo A: configuración base (plantillas administrativas, `registry.pol`) | 7.1.3 | 41 | 33 | 1 | 0 | 7 |
| Anexo B: seguridad, auditoría y eventos (plantilla de seguridad) | 7.2.2 | 203 | 85 | 115 | 2 | 1 |
| Anexo B: servicios (plantilla de servicios) | 7.2.2 | 50 | 29 | 21 | 0 | 0 |
| Anexo C: políticas de cuenta y contraseña | 7.3.3 | 11 | 2 | 9 | 0 | 0 |
| Anexo D: red y firewall (`.wfw`) | 7.4.2 | 22 | 0 | 0 | 0 | 22 |
| Anexo E: control de dispositivos | 7.5.2 | 14 | 14 | 0 | 0 | 0 |
| Anexo F: BitLocker y criptografía | 7.6.2 | 70 | 69 | 0 | 1 | 0 |
| Actualizaciones (archivos «ANEXO H» del paquete) | 7.7.2 | 21 | 19 | 1 | 1 | 0 |
| Protección frente a código dañino (archivos «ANEXO G» del paquete) | 7.8.2 | 50 | 47 | 0 | 0 | 3 |
| **Total** | | **482** | **298** | **147** | **4** | **33** |

Los ajustes reutilizados corresponden a 146 políticas distintas: `AccountLockoutDurationResetTime` cubre a la vez `ResetLockoutCount` y `LockoutDuration` del Anexo C. Los archivos del paquete llamados «ANEXO G» contienen la configuración de Microsoft Defender y los llamados «ANEXO H», la de Windows Update: la referencia de cada política sigue el contenido (7.8.2 y 7.7.2).

La referencia de cada política nueva sigue, en general, el apartado del archivo del que sale el ajuste. Hay dos excepciones: los valores del firewall del `registry.pol` del Anexo A llevan la referencia del Anexo D (7.4.2), que es el que trata el firewall, y los valores de SCHANNEL (TLS 1.0/1.1, SSL 2.0/3.0) llevan la del Anexo B (7.2.2), porque están en su plantilla de seguridad, aunque se agrupan con la criptografía en `MP_COM_2`.

### Listas del paquete que no son ajustes de configuración

| Lista (script del paquete) | Sección | Elementos | Políticas | Tipo |
|---|---|---:|---:|---|
| Subcategorías de auditoría avanzada (Anexo B) | 7.2.2 | 23 | 23 | AuditSubcategory (`OP_EXP_8`) |
| Patrones de aplicaciones Appx que se eliminan (Anexo A) | 7.1.3 | 37 | 37 | WindowsComponent, AppxPackage (`OP_EXP_2`) |
| Patrones de capacidades que se eliminan (Anexo A) | 7.1.3 | 3 | 3 | WindowsComponent, Capability (`OP_EXP_2`) |
| Características opcionales que se mantienen (Anexo A) | 7.1.3 | 14 | 1 | WindowsComponent, OptionalFeature (`OptionalFeatures_Minimal`) |

### Políticas del perfil que no salen de un ajuste del paquete

| Política | Grupo | Origen |
|---|---|---|
| `BitLocker_OSVolume` | `MP_SI_2` | Guía (7.6.2): cifrado del volumen del sistema que el Anexo F exige con TPM+PIN |
| `NetBIOS_Disabled` | `MP_COM_1` | Extensión: NetBIOS sobre TCP/IP deshabilitado |
| `LLMNR_Disabled` | `MP_COM_1` | Extensión: resolución LLMNR deshabilitada |
| `PowerShell_ScriptBlockLogging` | `OP_EXP_8` | Extensión: registro de bloques de script de PowerShell |
| `PowerShell_ModuleLogging` | `OP_EXP_8` | Extensión: registro de módulos de PowerShell |
| `PowerShell_ModuleLoggingNames` | `OP_EXP_8` | Extensión: módulos de PowerShell que se registran |
| `LAPS_Configured` | `OP_ACC_5` | Extensión: comprobación de Windows LAPS (solo equipos de dominio o de Microsoft Entra ID) |
| `Accounts_RenameAdministrator` | `OP_ACC_5` | Guía (7.2.2): `NewAdministratorName`; el nombre se toma de config.json |
| `Accounts_RenameGuest` | `OP_ACC_5` | Guía (7.2.2): `NewGuestName`; el nombre se toma de config.json |

`Accounts_RenameAdministrator` y `Accounts_RenameGuest` también figuran como reutilizadas en el resumen, porque cubren dos ajustes del Anexo B.

## Sustituciones en el perfil

| Política | Ajuste del paquete | Motivo |
|---|---|---|
| `SVCS/Service_UsoSvc` | Servicio `UsoSvc` | el paquete deja el servicio en inicio manual; el catálogo, automático |
| `OP_EXP_10/EventLog_Sec_MaxSize` | [Security Log] `MaximumLogSize` | el paquete exige como mínimo 16 384 KB (16 777 216 bytes); el catálogo, 163 840 KB (valor de CLARA) |
| `OP_EXP_2/UserRights_AddWorkstationsToDomain` | [Privilege Rights] `SeMachineAccountPrivilege` | el paquete no asigna el derecho a nadie; el catálogo, solo a los administradores |
| `SVCS/Service_ShellHWDetection` | Servicio `shellhwdetection` | el paquete deja el servicio en inicio automático; el catálogo lo deshabilita |

## Ajustes descartados

| Anexo | Ajuste | Motivo |
|---|---|---|
| Defender (7.8.2) | Servicio `WinDefend` | servicio protegido por Windows: su tipo de inicio no se puede cambiar y el inicio manual del paquete dejaría sin arranque automático el antivirus; se mantiene el valor de Windows |
| Defender (7.8.2) | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access\AllowedApplications` (nombre en blanco) | marcador de lista vacía (nombre y valor en blanco); no es un ajuste |
| Defender (7.8.2) | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access\ProtectedFolders` (nombre en blanco) | marcador de lista vacía (nombre y valor en blanco); no es un ajuste |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall` `PolicyVersion` | marcador de versión del almacén de directivas del firewall, no es una configuración de seguridad |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\AuthorizedApplications` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\GloballyOpenPorts` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\AuthorizedApplications` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\GloballyOpenPorts` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\AuthorizedApplications` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| A (7.1.3) | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\GloballyOpenPorts` (clave sin valores) | clave vacía sin valores (marcador del registry.pol), no es una configuración |
| B (7.2.2) | `MACHINE\System\CurrentControlSet\Control\Lsa` `FullPrivilegeAuditing` | Valor REG_BINARY (FullPrivilegeAuditing): las políticas de tipo Registry no admiten ese tipo de valor; se podría aplicar mediante el área Registry Values de la plantilla de seguridad |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}` `PolicyVersion` | versión del formato de la directiva del firewall, no es un ajuste (el registry.pol trae el mismo valor) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `EnableFirewall` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile EnableFirewall |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `DefaultOutboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile DefaultOutboundAction |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `DefaultInboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile DefaultInboundAction |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogDroppedPackets` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile\Logging LogDroppedPackets |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogSuccessfulConnections` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile\Logging LogSuccessfulConnections |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogFileSize` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile\Logging LogFileSize |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogFilePath` | duplicado del registry.pol (mismo valor): WindowsFirewall\DomainProfile\Logging LogFilePath |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `EnableFirewall` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile EnableFirewall |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `DefaultOutboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile DefaultOutboundAction |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `DefaultInboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile DefaultInboundAction |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogDroppedPackets` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile\Logging LogDroppedPackets |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogSuccessfulConnections` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile\Logging LogSuccessfulConnections |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogFileSize` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile\Logging LogFileSize |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogFilePath` | duplicado del registry.pol (mismo valor): WindowsFirewall\PublicProfile\Logging LogFilePath |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `EnableFirewall` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile EnableFirewall (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `DefaultOutboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile DefaultOutboundAction (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `DefaultInboundAction` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile DefaultInboundAction (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogDroppedPackets` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile\Logging LogDroppedPackets (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogSuccessfulConnections` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile\Logging LogSuccessfulConnections (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogFileSize` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile\Logging LogFileSize (StandardProfile del .wfw = PrivateProfile) |
| D (7.4.2) | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogFilePath` | duplicado del registry.pol (mismo valor): WindowsFirewall\PrivateProfile\Logging LogFilePath (StandardProfile del .wfw = PrivateProfile) |

## Desviaciones respecto al paquete

- **Nombre de una característica opcional.** La lista de características que se mantienen escribe `MSRDC-Infraestructure`; la característica real de Windows es `MSRDC-Infrastructure`, que es la que usa `OptionalFeatures_Minimal`.
- **Windows PowerShell 2.0.** Se mantiene en la lista, como en la guía (`MicrosoftWindowsPowerShellV2Root` y `MicrosoftWindowsPowerShellV2`). PowerShell 2.0 permite eludir el registro de bloques de script: el aviso de la política lo indica y una excepción con `Value` en `PolicyExceptions` puede sustituir la lista para quitarlo.
- **Nombres de las cuentas integradas.** El paquete publica nombres fijos para el Administrador y el Invitado. No se copian: `Accounts_RenameAdministrator` y `Accounts_RenameGuest` toman el nombre de `AdministratorAccountName` y `GuestAccountName` en config.json y, si no se indica, solo exigen que no se use el nombre predeterminado.
- **Mensaje legal de inicio de sesión.** El texto y el título del paquete no se transcriben: `Logon_LegalNoticeText` y `Logon_LegalNoticeCaption` usan el texto de config.json (`LegalNoticeText` y `LegalNoticeCaption`).
- **Firewall.** El archivo `.wfw` del Anexo D repite los valores del almacén de directivas que ya trae el `registry.pol` del Anexo A (su `StandardProfile` es el perfil privado). Se implementan una sola vez, como políticas de registro `Firewall_<Perfil>_<Valor>` (`MP_COM_1`, 7.4.2), en lugar de importar el `.wfw` con `netsh advfirewall import`.
- **`FullPrivilegeAuditing`.** Es un valor `REG_BINARY` y las políticas de registro no admiten ese tipo: queda descartado (ver la tabla anterior).
- **Servicio `WinDefend`.** El paquete lo deja en inicio manual, pero Windows protege el servicio y no deja cambiar su tipo de inicio, y el inicio manual dejaría el antivirus sin arranque automático: el ajuste queda descartado y se mantiene el valor de Windows.
- **Tamaño mínimo del registro de seguridad.** En este perfil se exige el mínimo del paquete (16 384 KB), inferior al de los perfiles heredados; cualquier tamaño mayor sigue cumpliendo.

## Detalle por ajuste

### Anexo A: configuración base (plantillas administrativas, `registry.pol`) (7.1.3)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 71 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\CredUI` `EnumerateAdministrators` | Nueva | `OP_ACC_4/CredUI_EnumerateAdministrators` |
| 72 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` `ReportControllerMissing` | Nueva | `OP_ACC_6/Logon_ReportControllerMissing` |
| 73 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` `DisableAutomaticRestartSignOn` | Nueva | `OP_ACC_6/Logon_DisableAutomaticRestartSignOn` |
| 74 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` `DisplayLastLogonInfo` | Reutilizada | `OP_ACC_6/Logon_DisplayLastLogonInfo` |
| 75 | `HKLM\SOFTWARE\Policies\Microsoft\Biometrics` `Enabled` | Nueva | `OP_ACC_5/Biometrics_Enabled` |
| 76 | `HKLM\SOFTWARE\Policies\Microsoft\Biometrics\Credential Provider` `Domain Accounts` | Nueva | `OP_ACC_5/Biometrics_DomainAccounts` |
| 77 | `HKLM\SOFTWARE\Policies\Microsoft\Biometrics\Credential Provider` `Enabled` | Nueva | `OP_ACC_5/Biometrics_CredentialProviderEnabled` |
| 78 | `HKLM\SOFTWARE\Policies\Microsoft\Biometrics\FacialFeatures` `EnhancedAntiSpoofing` | Nueva | `OP_ACC_5/Biometrics_EnhancedAntiSpoofing` |
| 79 | `HKLM\SOFTWARE\Policies\Microsoft\Netlogon\Parameters` `AllowNT4Crypto` | Nueva | `MP_COM_3/DC_AllowNT4Crypto` |
| 80 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\HomeGroup` `DisableHomeGroup` | Nueva | `OP_EXP_2/AdminTpl_DisableHomeGroup` |
| 81 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` `EnumerateLocalUsers` | Nueva | `OP_ACC_6/Logon_EnumerateLocalUsers` |
| 82 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` `BlockUserFromShowingAccountDetailsOnSignin` | Nueva | `OP_ACC_6/Logon_BlockUserAccountDetails` |
| 83 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` `DontEnumerateConnectedUsers` | Nueva | `OP_ACC_6/Logon_DontEnumerateConnectedUsers` |
| 84 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall` `PolicyVersion` | Descartada | - |
| 85 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile` `EnableFirewall` | Nueva | `MP_COM_1/Firewall_Domain_EnableFirewall` |
| 86 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile` `DefaultOutboundAction` | Nueva | `MP_COM_1/Firewall_Domain_DefaultOutboundAction` |
| 87 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile` `DefaultInboundAction` | Nueva | `MP_COM_1/Firewall_Domain_DefaultInboundAction` |
| 88 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\AuthorizedApplications` (clave sin valores) | Descartada | - |
| 89 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\GloballyOpenPorts` (clave sin valores) | Descartada | - |
| 90 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging` `LogDroppedPackets` | Nueva | `MP_COM_1/Firewall_Domain_LogDroppedPackets` |
| 91 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging` `LogSuccessfulConnections` | Nueva | `MP_COM_1/Firewall_Domain_LogSuccessfulConnections` |
| 92 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging` `LogFileSize` | Nueva | `MP_COM_1/Firewall_Domain_LogFileSize` |
| 93 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging` `LogFilePath` | Nueva | `MP_COM_1/Firewall_Domain_LogFilePath` |
| 94 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile` `EnableFirewall` | Nueva | `MP_COM_1/Firewall_Private_EnableFirewall` |
| 95 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile` `DefaultOutboundAction` | Nueva | `MP_COM_1/Firewall_Private_DefaultOutboundAction` |
| 96 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile` `DefaultInboundAction` | Nueva | `MP_COM_1/Firewall_Private_DefaultInboundAction` |
| 97 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\AuthorizedApplications` (clave sin valores) | Descartada | - |
| 98 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\GloballyOpenPorts` (clave sin valores) | Descartada | - |
| 99 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging` `LogDroppedPackets` | Nueva | `MP_COM_1/Firewall_Private_LogDroppedPackets` |
| 100 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging` `LogSuccessfulConnections` | Nueva | `MP_COM_1/Firewall_Private_LogSuccessfulConnections` |
| 101 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging` `LogFileSize` | Nueva | `MP_COM_1/Firewall_Private_LogFileSize` |
| 102 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging` `LogFilePath` | Nueva | `MP_COM_1/Firewall_Private_LogFilePath` |
| 103 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile` `EnableFirewall` | Nueva | `MP_COM_1/Firewall_Public_EnableFirewall` |
| 104 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile` `DefaultOutboundAction` | Nueva | `MP_COM_1/Firewall_Public_DefaultOutboundAction` |
| 105 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile` `DefaultInboundAction` | Nueva | `MP_COM_1/Firewall_Public_DefaultInboundAction` |
| 106 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\AuthorizedApplications` (clave sin valores) | Descartada | - |
| 107 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\GloballyOpenPorts` (clave sin valores) | Descartada | - |
| 108 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\Logging` `LogDroppedPackets` | Nueva | `MP_COM_1/Firewall_Public_LogDroppedPackets` |
| 109 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\Logging` `LogSuccessfulConnections` | Nueva | `MP_COM_1/Firewall_Public_LogSuccessfulConnections` |
| 110 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\Logging` `LogFileSize` | Nueva | `MP_COM_1/Firewall_Public_LogFileSize` |
| 111 | `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile\Logging` `LogFilePath` | Nueva | `MP_COM_1/Firewall_Public_LogFilePath` |

### Anexo B: seguridad, auditoría y eventos (plantilla de seguridad) (7.2.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 112 | [System Access] `NewAdministratorName` | Reutilizada | `OP_ACC_5/Accounts_RenameAdministrator` |
| 113 | [System Access] `NewGuestName` | Reutilizada | `OP_ACC_5/Accounts_RenameGuest` |
| 114 | [System Access] `LSAAnonymousNameLookup` | Reutilizada | `OP_EXP_2/Network_AllowAnonymousSidNameTranslation` |
| 115 | [System Access] `EnableAdminAccount` | Nueva | `OP_ACC_5/Accounts_AdminAccountStatus` |
| 116 | [System Access] `EnableGuestAccount` | Reutilizada | `OP_ACC_5/Accounts_GuestAccountStatus` |
| 117 | [System Log] `MaximumLogSize` | Reutilizada | `OP_EXP_10/EventLog_Sys_MaxSize` |
| 118 | [System Log] `AuditLogRetentionPeriod` | Reutilizada | `OP_EXP_10/EventLog_Sys_RetentionMethod` |
| 119 | [System Log] `RestrictGuestAccess` | Reutilizada | `OP_EXP_10/EventLog_Sys_RestrictGuest` |
| 120 | [Security Log] `MaximumLogSize` | Sustituida | `OP_EXP_10/EventLog_Sec_MaxSize` |
| 121 | [Security Log] `AuditLogRetentionPeriod` | Reutilizada | `OP_EXP_10/EventLog_Sec_RetentionMethod` |
| 122 | [Security Log] `RestrictGuestAccess` | Reutilizada | `OP_EXP_10/EventLog_Sec_RestrictGuest` |
| 123 | [Application Log] `MaximumLogSize` | Reutilizada | `OP_EXP_10/EventLog_App_MaxSize` |
| 124 | [Application Log] `AuditLogRetentionPeriod` | Reutilizada | `OP_EXP_10/EventLog_App_RetentionMethod` |
| 125 | [Application Log] `RestrictGuestAccess` | Reutilizada | `OP_EXP_10/EventLog_App_RestrictGuest` |
| 126 | Permisos de `%SystemRoot%\System32\clip.exe` | Nueva | `OP_ACC_4/FileAcl_clip` |
| 127 | Permisos de `%SystemRoot%\System32\ChatApis.dll` | Nueva | `OP_ACC_4/FileAcl_ChatApis` |
| 128 | Permisos de `%SystemRoot%\System32\cacls.exe` | Nueva | `OP_ACC_4/FileAcl_cacls` |
| 129 | Permisos de `%SystemRoot%\security` | Nueva | `OP_ACC_4/FileAcl_WindowsSecurity` |
| 130 | Permisos de `%SystemRoot%\Registration` | Nueva | `OP_ACC_4/FileAcl_Registration` |
| 131 | Permisos de `%SystemRoot%\regedit.exe` | Nueva | `OP_ACC_4/FileAcl_regedit` |
| 132 | Permisos de `%SystemDrive%\Users\Default` | Nueva | `OP_ACC_4/FileAcl_UsersDefault` |
| 133 | Permisos de `%SystemDrive%\Users\Public` | Nueva | `OP_ACC_4/FileAcl_UsersPublic` |
| 134 | Permisos de `%SystemRoot%\System32\ftp.exe` | Nueva | `OP_ACC_4/FileAcl_ftp` |
| 135 | Permisos de `%SystemRoot%\system32\gamepanel.exe` | Nueva | `OP_ACC_4/FileAcl_gamepanel` |
| 136 | Permisos de `%SystemRoot%\System32\icacls.exe` | Nueva | `OP_ACC_4/FileAcl_icacls` |
| 137 | Permisos de `%SystemRoot%\System32\nbtstat.exe` | Nueva | `OP_ACC_4/FileAcl_nbtstat` |
| 138 | Permisos de `%SystemRoot%\System32\PhoneCallHistoryApis.dll` | Nueva | `OP_ACC_4/FileAcl_PhoneCallHistoryApis` |
| 139 | Permisos de `%SystemRoot%\System32\ras` | Nueva | `OP_ACC_4/FileAcl_ras` |
| 140 | Permisos de `%SystemRoot%\System32\rasadhlp.dll` | Nueva | `OP_ACC_4/FileAcl_rasadhlp` |
| 141 | Permisos de `%SystemRoot%\System32\rasauto.dll` | Nueva | `OP_ACC_4/FileAcl_rasauto` |
| 142 | Permisos de `%SystemRoot%\System32\rasautou.exe` | Nueva | `OP_ACC_4/FileAcl_rasautou` |
| 143 | Permisos de `%SystemRoot%\System32\raschap.dll` | Nueva | `OP_ACC_4/FileAcl_raschap` |
| 144 | Permisos de `%SystemRoot%\System32\rasctrnm.h` | Nueva | `OP_ACC_4/FileAcl_rasctrnm` |
| 145 | Permisos de `%SystemRoot%\System32\rasctrs.dll` | Nueva | `OP_ACC_4/FileAcl_rasctrs` |
| 146 | Permisos de `%SystemRoot%\System32\rasdial.exe` | Nueva | `OP_ACC_4/FileAcl_rasdial` |
| 147 | Permisos de `%SystemRoot%\System32\rasman.dll` | Nueva | `OP_ACC_4/FileAcl_rasman` |
| 148 | Permisos de `%SystemRoot%\System32\rasmans.dll` | Nueva | `OP_ACC_4/FileAcl_rasmans` |
| 149 | Permisos de `%SystemRoot%\System32\rasmontr.dll` | Nueva | `OP_ACC_4/FileAcl_rasmontr` |
| 150 | Permisos de `%SystemRoot%\System32\rasphone.exe` | Nueva | `OP_ACC_4/FileAcl_rasphone` |
| 151 | Permisos de `%SystemRoot%\System32\rasppp.dll` | Nueva | `OP_ACC_4/FileAcl_rasppp` |
| 152 | Permisos de `%SystemRoot%\System32\rastapi.dll` | Nueva | `OP_ACC_4/FileAcl_rastapi` |
| 153 | Permisos de `%SystemRoot%\System32\rastls.dll` | Nueva | `OP_ACC_4/FileAcl_rastls` |
| 154 | Permisos de `%SystemRoot%\System32\runonce.exe` | Nueva | `OP_ACC_4/FileAcl_runonce` |
| 155 | Permisos de `%SystemRoot%\System32\SecEdit.exe` | Nueva | `OP_ACC_4/FileAcl_SecEdit` |
| 156 | Permisos de `%SystemRoot%\System32\TRACERT.EXE` | Nueva | `OP_ACC_4/FileAcl_tracert` |
| 157 | Permisos de `%SystemRoot%\system32\xblGameSave.dll` | Nueva | `OP_ACC_4/FileAcl_xblGameSave` |
| 158 | Permisos de `%SystemRoot%\SysWOW64\cacls.exe` | Nueva | `OP_ACC_4/FileAcl_cacls_WOW64` |
| 159 | Permisos de `%SystemRoot%\SysWOW64\ChatApis.dll` | Nueva | `OP_ACC_4/FileAcl_ChatApis_WOW64` |
| 160 | Permisos de `%SystemRoot%\SysWOW64\clip.exe` | Nueva | `OP_ACC_4/FileAcl_clip_WOW64` |
| 161 | Permisos de `%SystemRoot%\SysWOW64\ftp.exe` | Nueva | `OP_ACC_4/FileAcl_ftp_WOW64` |
| 162 | Permisos de `%SystemRoot%\syswow64\gamepanel.exe` | Nueva | `OP_ACC_4/FileAcl_gamepanel_WOW64` |
| 163 | Permisos de `%SystemRoot%\SysWOW64\icacls.exe` | Nueva | `OP_ACC_4/FileAcl_icacls_WOW64` |
| 164 | Permisos de `%SystemRoot%\SysWOW64\PhoneCallHistoryApis.dll` | Nueva | `OP_ACC_4/FileAcl_PhoneCallHistoryApis_WOW64` |
| 165 | Permisos de `%SystemRoot%\SysWOW64\ras` | Nueva | `OP_ACC_4/FileAcl_ras_WOW64` |
| 166 | Permisos de `%SystemRoot%\SysWOW64\rasadhlp.dll` | Nueva | `OP_ACC_4/FileAcl_rasadhlp_WOW64` |
| 167 | Permisos de `%SystemRoot%\syswow64\rasauto.dll` | Nueva | `OP_ACC_4/FileAcl_rasauto_WOW64` |
| 168 | Permisos de `%SystemRoot%\SysWOW64\rasautou.exe` | Nueva | `OP_ACC_4/FileAcl_rasautou_WOW64` |
| 169 | Permisos de `%SystemRoot%\SysWOW64\raschap.dll` | Nueva | `OP_ACC_4/FileAcl_raschap_WOW64` |
| 170 | Permisos de `%SystemRoot%\SysWOW64\rasctrnm.h` | Nueva | `OP_ACC_4/FileAcl_rasctrnm_WOW64` |
| 171 | Permisos de `%SystemRoot%\SysWOW64\rasctrs.dll` | Nueva | `OP_ACC_4/FileAcl_rasctrs_WOW64` |
| 172 | Permisos de `%SystemRoot%\SysWOW64\rasdial.exe` | Nueva | `OP_ACC_4/FileAcl_rasdial_WOW64` |
| 173 | Permisos de `%SystemRoot%\SysWOW64\rasman.dll` | Nueva | `OP_ACC_4/FileAcl_rasman_WOW64` |
| 174 | Permisos de `%SystemRoot%\syswow64\rasmans.dll` | Nueva | `OP_ACC_4/FileAcl_rasmans_WOW64` |
| 175 | Permisos de `%SystemRoot%\SysWOW64\rasmontr.dll` | Nueva | `OP_ACC_4/FileAcl_rasmontr_WOW64` |
| 176 | Permisos de `%SystemRoot%\SysWOW64\rasphone.exe` | Nueva | `OP_ACC_4/FileAcl_rasphone_WOW64` |
| 177 | Permisos de `%SystemRoot%\SysWOW64\rasppp.dll` | Nueva | `OP_ACC_4/FileAcl_rasppp_WOW64` |
| 178 | Permisos de `%SystemRoot%\SysWOW64\rastapi.dll` | Nueva | `OP_ACC_4/FileAcl_rastapi_WOW64` |
| 179 | Permisos de `%SystemRoot%\SysWOW64\rastls.dll` | Nueva | `OP_ACC_4/FileAcl_rastls_WOW64` |
| 180 | Permisos de `%SystemRoot%\SysWOW64\regedit.exe` | Nueva | `OP_ACC_4/FileAcl_regedit_WOW64` |
| 181 | Permisos de `%SystemRoot%\SysWOW64\runonce.exe` | Nueva | `OP_ACC_4/FileAcl_runonce_WOW64` |
| 182 | Permisos de `%SystemRoot%\SysWOW64\SecEdit.exe` | Nueva | `OP_ACC_4/FileAcl_SecEdit_WOW64` |
| 183 | Permisos de `%SystemRoot%\SysWOW64\TRACERT.EXE` | Nueva | `OP_ACC_4/FileAcl_tracert_WOW64` |
| 184 | Permisos de `%SystemRoot%\Logs` | Nueva | `OP_ACC_4/FileAcl_WindowsLogs` |
| 185 | Permisos de `%SystemRoot%\system32\winevt\Logs` | Nueva | `OP_ACC_4/FileAcl_WinevtLogs` |
| 186 | [Privilege Rights] `SeTakeOwnershipPrivilege` | Reutilizada | `OP_EXP_2/UserRights_TakeOwnership` |
| 187 | [Privilege Rights] `SeNetworkLogonRight` | Reutilizada | `OP_EXP_2/UserRights_AccessFromNetwork` |
| 188 | [Privilege Rights] `SeImpersonatePrivilege` | Reutilizada | `OP_EXP_2/UserRights_Impersonate` |
| 189 | [Privilege Rights] `SeSyncAgentPrivilege` | Reutilizada | `OP_EXP_2/UserRights_SyncDirectoryServiceData` |
| 190 | [Privilege Rights] `SeRestorePrivilege` | Reutilizada | `OP_EXP_2/UserRights_RestoreFilesAndDirs` |
| 191 | [Privilege Rights] `SeAssignPrimaryTokenPrivilege` | Reutilizada | `OP_EXP_2/UserRights_AssignPrimaryToken` |
| 192 | [Privilege Rights] `SeManageVolumePrivilege` | Reutilizada | `OP_EXP_2/UserRights_ManageVolume` |
| 193 | [Privilege Rights] `SeUndockPrivilege` | Reutilizada | `OP_EXP_2/UserRights_Undock` |
| 194 | [Privilege Rights] `SeChangeNotifyPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ChangeNotify` |
| 195 | [Privilege Rights] `SeTrustedCredManAccessPrivilege` | Reutilizada | `OP_EXP_2/UserRights_TrustedCredManAccess` |
| 196 | [Privilege Rights] `SeDelegateSessionUserImpersonatePrivilege` | Nueva | `OP_EXP_2/UserRights_DelegateSessionUserImpersonate` |
| 197 | [Privilege Rights] `SeSystemEnvironmentPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ModifyFirmwareEnv` |
| 198 | [Privilege Rights] `SeRelabelPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ModifyObjectLabel` |
| 199 | [Privilege Rights] `SeBackupPrivilege` | Reutilizada | `OP_EXP_2/UserRights_BackupFilesAndDirs` |
| 200 | [Privilege Rights] `SeEnableDelegationPrivilege` | Reutilizada | `OP_EXP_2/UserRights_EnableDelegation` |
| 201 | [Privilege Rights] `SeSystemProfilePrivilege` | Reutilizada | `OP_EXP_2/UserRights_ProfileSystemPerformance` |
| 202 | [Privilege Rights] `SeProfileSingleProcessPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ProfileSingleProcess` |
| 203 | [Privilege Rights] `SeAuditPrivilege` | Reutilizada | `OP_EXP_2/UserRights_GenerateSecurityAudits` |
| 204 | [Privilege Rights] `SeRemoteShutdownPrivilege` | Reutilizada | `OP_EXP_2/UserRights_RemoteShutdown` |
| 205 | [Privilege Rights] `SeDebugPrivilege` | Reutilizada | `OP_EXP_2/UserRights_DebugPrograms` |
| 206 | [Privilege Rights] `SeDenyRemoteInteractiveLogonRight` | Reutilizada | `OP_EXP_2/UserRights_DenyRDP` |
| 207 | [Privilege Rights] `SeDenyInteractiveLogonRight` | Reutilizada | `OP_EXP_2/UserRights_DenyLocalLogon` |
| 208 | [Privilege Rights] `SeDenyBatchLogonRight` | Reutilizada | `OP_EXP_2/UserRights_DenyBatch` |
| 209 | [Privilege Rights] `SeDenyServiceLogonRight` | Reutilizada | `OP_EXP_2/UserRights_DenyService` |
| 210 | [Privilege Rights] `SeDenyNetworkLogonRight` | Reutilizada | `OP_EXP_2/UserRights_DenyFromNetwork` |
| 211 | [Privilege Rights] `SeCreateSymbolicLinkPrivilege` | Reutilizada | `OP_EXP_2/UserRights_CreateSymlinks` |
| 212 | [Privilege Rights] `SeCreateTokenPrivilege` | Reutilizada | `OP_EXP_2/UserRights_CreateToken` |
| 213 | [Privilege Rights] `SeCreatePagefilePrivilege` | Reutilizada | `OP_EXP_2/UserRights_CreatePagefile` |
| 214 | [Privilege Rights] `SeCreateGlobalPrivilege` | Reutilizada | `OP_EXP_2/UserRights_CreateGlobal` |
| 215 | [Privilege Rights] `SeCreatePermanentPrivilege` | Reutilizada | `OP_EXP_2/UserRights_CreatePermanentObjects` |
| 216 | [Privilege Rights] `SeLoadDriverPrivilege` | Reutilizada | `OP_EXP_2/UserRights_LoadUnloadDrivers` |
| 217 | [Privilege Rights] `SeTimeZonePrivilege` | Reutilizada | `OP_EXP_2/UserRights_ChangeTimeZone` |
| 218 | [Privilege Rights] `SeSystemtimePrivilege` | Reutilizada | `OP_EXP_2/UserRights_ChangeSystemTime` |
| 219 | [Privilege Rights] `SeLockMemoryPrivilege` | Reutilizada | `OP_EXP_2/UserRights_LockPages` |
| 220 | [Privilege Rights] `SeIncreaseBasePriorityPrivilege` | Reutilizada | `OP_EXP_2/UserRights_IncreaseBasePriority` |
| 221 | [Privilege Rights] `SeIncreaseWorkingSetPrivilege` | Reutilizada | `OP_EXP_2/UserRights_IncreaseWorkingSet` |
| 222 | [Privilege Rights] `SeShutdownPrivilege` | Reutilizada | `OP_EXP_2/UserRights_Shutdown` |
| 223 | [Privilege Rights] `SeIncreaseQuotaPrivilege` | Reutilizada | `OP_EXP_2/UserRights_IncreaseQuota` |
| 224 | [Privilege Rights] `SeMachineAccountPrivilege` | Sustituida | `OP_EXP_2/UserRights_AddWorkstationsToDomain` |
| 225 | [Privilege Rights] `SeSecurityPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ManageAuditSecurityLog` |
| 226 | [Privilege Rights] `SeTcbPrivilege` | Reutilizada | `OP_EXP_2/UserRights_ActAsPartOfOS` |
| 227 | `MACHINE\System\CurrentControlSet\Services\NTDS\Parameters` `LDAPServerIntegrity` | Reutilizada | `OP_ACC_5/DC_LDAPServerSigningRequirements` |
| 228 | `MACHINE\System\CurrentControlSet\Services\NTDS\Parameters` `LdapEnforceChannelBinding` | Nueva | `MP_COM_3/DC_LDAPEnforceChannelBinding` |
| 229 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `VulnerableChannelAllowList` | Nueva | `MP_COM_3/DC_NetlogonVulnerableChannelAllowList` |
| 230 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `SignSecureChannel` | Reutilizada | `MP_COM_3/DomainMember_SignWhenPossible` |
| 231 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `SealSecureChannel` | Reutilizada | `MP_COM_3/DomainMember_SealWhenPossible` |
| 232 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `RestrictNTLMInDomain` | Reutilizada | `MP_COM_3/NetSec_RestrictNTLM_AuthInDomain` |
| 233 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `RequireStrongKey` | Reutilizada | `MP_COM_3/DomainMember_RequireStrongKey` |
| 234 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `RequireSignOrSeal` | Reutilizada | `MP_COM_3/DomainMember_RequireSignOrSeal` |
| 235 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `RefusePasswordChange` | Reutilizada | `OP_ACC_4/DC_RefuseMachinePwdChange` |
| 236 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `MaximumPasswordAge` | Reutilizada | `OP_EXP_2/DomainMember_MaximumMachineAccountPwdAge` |
| 237 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `DisablePasswordChange` | Reutilizada | `OP_EXP_2/DomainMember_DisablePasswordChange` |
| 238 | `MACHINE\System\CurrentControlSet\Services\Netlogon\Parameters` `AuditNTLMInDomain` | Reutilizada | `MP_COM_3/NetSec_RestrictNTLM_AuditInDomain` |
| 239 | `MACHINE\System\CurrentControlSet\Services\LDAP` `LDAPClientIntegrity` | Reutilizada | `MP_COM_3/NetSec_LDAPClientSigning` |
| 240 | `MACHINE\System\CurrentControlSet\Services\LanmanWorkstation\Parameters` `RequireSecuritySignature` | Reutilizada | `MP_COM_3/NetClient_SignAlways` |
| 241 | `MACHINE\System\CurrentControlSet\Services\LanmanWorkstation\Parameters` `EnableSecuritySignature` | Reutilizada | `MP_COM_3/NetClient_SignIfServerAgrees` |
| 242 | `MACHINE\System\CurrentControlSet\Services\LanmanWorkstation\Parameters` `EnablePlainTextPassword` | Reutilizada | `MP_COM_3/NetClient_SendPlaintextTo3rdPartySMB` |
| 243 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `SmbServerNameHardeningLevel` | Reutilizada | `MP_COM_3/NetServer_SPNTargetNameValidation` |
| 244 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `RestrictNullSessAccess` | Reutilizada | `OP_EXP_2/Network_RestrictAnonPipesAndShares` |
| 245 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `RequireSecuritySignature` | Reutilizada | `MP_COM_3/NetServer_SMB_SignAlways` |
| 246 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `NullSessionShares` | Reutilizada | `OP_EXP_2/Network_AccessibleSharesAnonymous` |
| 247 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `NullSessionPipes` | Reutilizada | `OP_EXP_2/Network_AnonNamedPipes` |
| 248 | `MACHINE\System\CurrentControlSet\Services\LanManServer\Parameters` `EnableSecuritySignature` | Reutilizada | `MP_COM_3/NetServer_SignIfClientAgrees` |
| 249 | `MACHINE\System\CurrentControlSet\Control\Session Manager\SubSystems` `optional` | Reutilizada | `OP_EXP_2/System_OptionalSubsystems` |
| 250 | `MACHINE\System\CurrentControlSet\Control\Session Manager` `ProtectionMode` | Reutilizada | `OP_EXP_2/System_StrengthenDefaultSystemObjects` |
| 251 | `MACHINE\System\CurrentControlSet\Control\Session Manager\Memory Management` `ClearPageFileAtShutdown` | Reutilizada | `OP_EXP_2/Memory_ClearPageFileAtShutdown` |
| 252 | `MACHINE\System\CurrentControlSet\Control\Print\Providers\LanMan Print Services\Servers` `AddPrinterDrivers` | Reutilizada | `OP_ACC_5/Devices_PreventPrinterDriverInstall` |
| 253 | `MACHINE\System\CurrentControlSet\Control\Lsa` `UseMachineId` | Reutilizada | `OP_ACC_5/NetSec_LocalSystemUseComputerIdentityForNTLM` |
| 254 | `MACHINE\System\CurrentControlSet\Control\Lsa` `SCENoApplyLegacyAuditPolicy` | Nueva | `OP_EXP_8/Audit_ForceSubcategoryOverride` |
| 255 | `MACHINE\System\CurrentControlSet\Control\Lsa` `RestrictAnonymousSAM` | Reutilizada | `OP_EXP_2/Network_DontAllowAnonEnumSam` |
| 256 | `MACHINE\System\CurrentControlSet\Control\Lsa` `RestrictAnonymous` | Reutilizada | `OP_EXP_2/Network_DontAllowAnonEnumSamAndShares` |
| 257 | `MACHINE\System\CurrentControlSet\Control\Lsa\pku2u` `AllowOnlineID` | Reutilizada | `OP_ACC_5/NetSec_AllowPKU2UInternetIdentities` |
| 258 | `MACHINE\System\CurrentControlSet\Control\Lsa` `NoLMHash` | Reutilizada | `OP_ACC_5/NetSec_NoLMHash` |
| 259 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `RestrictSendingNTLMTraffic` | Nueva | `MP_COM_3/NetSec_RestrictNTLM_Outgoing` |
| 260 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `RestrictReceivingNTLMTraffic` | Reutilizada | `MP_COM_3/NetSec_RestrictNTLM_Incoming` |
| 261 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `NTLMMinServerSec` | Reutilizada | `MP_COM_3/NetSec_MinServerSessionSecurity` |
| 262 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `NTLMMinClientSec` | Reutilizada | `MP_COM_3/NetSec_MinClientSessionSecurity` |
| 263 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `AuditReceivingNTLMTraffic` | Reutilizada | `MP_COM_3/NetSec_RestrictNTLM_AuditIncoming` |
| 264 | `MACHINE\System\CurrentControlSet\Control\Lsa\MSV1_0` `allownullsessionfallback` | Reutilizada | `OP_ACC_5/NetSec_AllowLocalSystemNullSessionFallback` |
| 265 | `MACHINE\System\CurrentControlSet\Control\Lsa` `LmCompatibilityLevel` | Reutilizada | `MP_COM_3/NetSec_LMCompatibilityLevel` |
| 266 | `MACHINE\System\CurrentControlSet\Control\Lsa` `LimitBlankPasswordUse` | Reutilizada | `OP_ACC_5/Accounts_LimitBlankPwdToConsole` |
| 267 | `MACHINE\System\CurrentControlSet\Control\Lsa` `FullPrivilegeAuditing` | Descartada | - |
| 268 | `MACHINE\System\CurrentControlSet\Control\Lsa` `ForceGuest` | Reutilizada | `OP_EXP_2/Network_SharingSecurityModel` |
| 269 | `MACHINE\System\CurrentControlSet\Control\Lsa` `EveryoneIncludesAnonymous` | Reutilizada | `OP_EXP_2/Network_EveryoneIncludesAnonymous` |
| 270 | `MACHINE\System\CurrentControlSet\Control\Lsa` `DisableDomainCreds` | Reutilizada | `OP_EXP_2/Network_DontAllowStoredCredsForNetworkAuth` |
| 271 | `MACHINE\System\CurrentControlSet\Control\Lsa` `CrashOnAuditFail` | Reutilizada | `OP_EXP_10/Audit_ShutdownOnAuditFail` |
| 272 | `MACHINE\System\CurrentControlSet\Control\Lsa` `AuditBaseObjects` | Nueva | `OP_EXP_8/Audit_GlobalSystemObjects` |
| 273 | `MACHINE\Software\Policies\Microsoft\Cryptography` `ForceKeyProtection` | Reutilizada | `OP_ACC_5/Crypto_ForceStrongKeyProtection` |
| 274 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `UndockWithoutLogon` | Reutilizada | `OP_ACC_5/Devices_AllowUndockWithoutLogon` |
| 275 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `ShutdownWithoutLogon` | Reutilizada | `OP_EXP_2/Shutdown_AllowWithoutLogon` |
| 276 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `PromptOnSecureDesktop` | Reutilizada | `OP_ACC_4/UAC_SecureDesktopPrompt` |
| 277 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `LegalNoticeText` | Reutilizada | `MP_EQ_2/Logon_LegalNoticeText` |
| 278 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `LegalNoticeCaption` | Reutilizada | `MP_EQ_2/Logon_LegalNoticeCaption` |
| 279 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `InactivityTimeoutSecs` | Reutilizada | `MP_EQ_2/Logon_InactivityTimeoutSecs` |
| 280 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `FilterAdministratorToken` | Reutilizada | `OP_ACC_4/UAC_AdminApprovalModeBuiltinAdmin` |
| 281 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `EnableVirtualization` | Reutilizada | `OP_ACC_4/UAC_EnableVirtualization` |
| 282 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `EnableUIADesktopToggle` | Reutilizada | `OP_ACC_4/UAC_UIAccessDesktop` |
| 283 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `EnableLUA` | Reutilizada | `OP_ACC_4/UAC_EnableLUA` |
| 284 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `EnableInstallerDetection` | Reutilizada | `OP_ACC_4/UAC_EnableInstallerDetection` |
| 285 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `DontDisplayUserName` | Nueva | `MP_EQ_2/Logon_DontDisplayUserName` |
| 286 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `DontDisplayLockedUserId` | Reutilizada | `MP_EQ_2/Logon_DontDisplayLockedUserId` |
| 287 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `DontDisplayLastUserName` | Reutilizada | `MP_EQ_2/Logon_DontDisplayLastUserName` |
| 288 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `DisableCAD` | Reutilizada | `MP_EQ_2/Logon_DisableCAD` |
| 289 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `ConsentPromptBehaviorUser` | Reutilizada | `OP_ACC_4/UAC_UserPromptBehavior` |
| 290 | `MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System` `ConsentPromptBehaviorAdmin` | Reutilizada | `OP_ACC_4/UAC_AdminPromptBehavior` |
| 291 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon` `ScRemoveOption` | Reutilizada | `OP_ACC_5/Logon_SmartCardRemovalBehavior` |
| 292 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon` `ForceUnlockLogon` | Reutilizada | `OP_EXP_2/Logon_RequireDCAuthToUnlock` |
| 293 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon` `CachedLogonsCount` | Reutilizada | `OP_EXP_2/Logon_CachedLogonsCount` |
| 294 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon` `AllocateFloppies` | Reutilizada | `OP_EXP_2/Devices_RestrictFloppy` |
| 295 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon` `AllocateCDRoms` | Reutilizada | `OP_EXP_2/Devices_RestrictCDROM` |
| 296 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Setup\RecoveryConsole` `SetCommand` | Reutilizada | `OP_EXP_2/RecoveryConsole_AllowFloppyAndAllDrives` |
| 297 | `MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Setup\RecoveryConsole` `SecurityLevel` | Reutilizada | `OP_EXP_2/RecoveryConsole_AdminAutoLogon` |
| 298 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Server` `Enabled` | Nueva | `MP_COM_2/Schannel_TLS10_Server_Enabled` |
| 299 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Server` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_TLS10_Server_DisabledByDefault` |
| 300 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Client` `Enabled` | Nueva | `MP_COM_2/Schannel_TLS10_Client_Enabled` |
| 301 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Client` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_TLS10_Client_DisabledByDefault` |
| 302 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Server` `Enabled` | Nueva | `MP_COM_2/Schannel_TLS11_Server_Enabled` |
| 303 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Server` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_TLS11_Server_DisabledByDefault` |
| 304 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Client` `Enabled` | Nueva | `MP_COM_2/Schannel_TLS11_Client_Enabled` |
| 305 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Client` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_TLS11_Client_DisabledByDefault` |
| 306 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 2.0\Server` `Enabled` | Nueva | `MP_COM_2/Schannel_SSL20_Server_Enabled` |
| 307 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 2.0\Server` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_SSL20_Server_DisabledByDefault` |
| 308 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 2.0\Client` `Enabled` | Nueva | `MP_COM_2/Schannel_SSL20_Client_Enabled` |
| 309 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 2.0\Client` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_SSL20_Client_DisabledByDefault` |
| 310 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Server` `Enabled` | Nueva | `MP_COM_2/Schannel_SSL30_Server_Enabled` |
| 311 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Server` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_SSL30_Server_DisabledByDefault` |
| 312 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Client` `Enabled` | Nueva | `MP_COM_2/Schannel_SSL30_Client_Enabled` |
| 313 | `MACHINE\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Client` `DisabledByDefault` | Nueva | `MP_COM_2/Schannel_SSL30_Client_DisabledByDefault` |
| 314 | `MACHINE\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters` `SMB1` | Nueva | `MP_COM_1/SMB1Server_Disabled` |

### Anexo B: servicios (plantilla de servicios) (7.2.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 315 | `MACHINE\System\CurrentControlSet\Services\BcastDVRUserService` `Start` | Nueva | `SVCS/Service_BcastDVRUserService_Template` |
| 316 | `MACHINE\System\CurrentControlSet\Services\BluetoothUserService` `Start` | Nueva | `SVCS/Service_BluetoothUserService_Template` |
| 317 | `MACHINE\System\CurrentControlSet\Services\CaptureService` `Start` | Nueva | `SVCS/Service_CaptureService_Template` |
| 318 | `MACHINE\System\CurrentControlSet\Services\cbdhsvc` `Start` | Nueva | `SVCS/Service_cbdhsvc_Template` |
| 319 | `MACHINE\System\CurrentControlSet\Services\CDPUserSvc` `Start` | Nueva | `SVCS/Service_CDPUserSvc_Template` |
| 320 | `MACHINE\System\CurrentControlSet\Services\ConsentUxUserSvc` `Start` | Nueva | `SVCS/Service_ConsentUxUserSvc_Template` |
| 321 | `MACHINE\System\CurrentControlSet\Services\DevicePickerUserSvc` `Start` | Nueva | `SVCS/Service_DevicePickerUserSvc_Template` |
| 322 | `MACHINE\System\CurrentControlSet\Services\DevicesFlowUserSvc` `Start` | Nueva | `SVCS/Service_DevicesFlowUserSvc_Template` |
| 323 | `MACHINE\System\CurrentControlSet\Services\MessagingService` `Start` | Nueva | `SVCS/Service_MessagingService_Template` |
| 324 | `MACHINE\System\CurrentControlSet\Services\OneSyncSvc` `Start` | Nueva | `SVCS/Service_OneSyncSvc_Template` |
| 325 | `MACHINE\System\CurrentControlSet\Services\PimIndexMaintenanceSvc` `Start` | Nueva | `SVCS/Service_PimIndexMaintenanceSvc_Template` |
| 326 | `MACHINE\System\CurrentControlSet\Services\PrintWorkflowUserSvc` `Start` | Nueva | `SVCS/Service_PrintWorkflowUserSvc_Template` |
| 327 | `MACHINE\System\CurrentControlSet\Services\UnistoreSvc` `Start` | Nueva | `SVCS/Service_UnistoreSvc_Template` |
| 328 | `MACHINE\System\CurrentControlSet\Services\UserDataSvc` `Start` | Nueva | `SVCS/Service_UserDataSvc_Template` |
| 329 | `MACHINE\System\CurrentControlSet\Services\WpnUserService` `Start` | Nueva | `SVCS/Service_WpnUserService_Template` |
| 330 | `MACHINE\System\CurrentControlSet\Services\AarSvc` `Start` | Nueva | `SVCS/Service_AarSvc_Template` |
| 331 | `MACHINE\System\CurrentControlSet\Services\CredentialEnrollmentManagerUserSvc` `Start` | Nueva | `SVCS/Service_CredentialEnrollmentManagerUserSvc_Template` |
| 332 | `MACHINE\System\CurrentControlSet\Services\DeviceAssociationBrokerSvc` `Start` | Nueva | `SVCS/Service_DeviceAssociationBrokerSvc_Template` |
| 333 | `MACHINE\System\CurrentControlSet\Services\UdkUserSvc` `Start` | Nueva | `SVCS/Service_UdkUserSvc_Template` |
| 334 | `MACHINE\System\CurrentControlSet\Services\NPSMSvc` `Start` | Nueva | `SVCS/Service_NPSMSvc_Template` |
| 335 | `MACHINE\System\CurrentControlSet\Services\P9RdrService` `Start` | Nueva | `SVCS/Service_P9RdrService_Template` |
| 336 | `MACHINE\System\CurrentControlSet\Services\PenService` `Start` | Nueva | `SVCS/Service_PenService_Template` |
| 337 | `MACHINE\System\CurrentControlSet\Services\webthreatdefusersvc` `Start` | Nueva | `SVCS/Service_webthreatdefusersvc_Template` |
| 338 | Servicio `XblAuthManager` | Reutilizada | `SVCS/Service_XblAuthManager` |
| 339 | Servicio `MapsBroker` | Reutilizada | `SVCS/Service_MapsBroker` |
| 340 | Servicio `SEMgrSvc` | Reutilizada | `SVCS/Service_SEMgrSvc` |
| 341 | Servicio `SNMPTRAP` | Reutilizada | `SVCS/Service_SNMPTrap` |
| 342 | Servicio `workfolderssvc` | Reutilizada | `SVCS/Service_workfolderssvc` |
| 343 | Servicio `SharedAccess` | Reutilizada | `SVCS/Service_SharedAccess` |
| 344 | Servicio `SessionEnv` | Reutilizada | `SVCS/Service_SessionEnv` |
| 345 | Servicio `RemoteAccess` | Nueva | `SVCS/Service_RemoteAccess` |
| 346 | Servicio `QWAVE` | Reutilizada | `SVCS/Service_QWAVE` |
| 347 | Servicio `autotimesvc` | Reutilizada | `SVCS/Service_autotimesvc` |
| 348 | Servicio `ssh-agent` | Reutilizada | `SVCS/Service_ssh-agent` |
| 349 | Servicio `XblGameSave` | Reutilizada | `SVCS/Service_XblGameSave` |
| 350 | Servicio `UmRdpService` | Reutilizada | `SVCS/Service_UmRdpService` |
| 351 | Servicio `wcncsvc` | Reutilizada | `SVCS/Service_wcncsvc` |
| 352 | Servicio `RemoteRegistry` | Nueva | `SVCS/Service_RemoteRegistry` |
| 353 | Servicio `lfsvc` | Nueva | `SVCS/Service_lfsvc` |
| 354 | Servicio `cloudidsvc` | Reutilizada | `SVCS/Service_cloudidsvc` |
| 355 | Servicio `RetailDemo` | Reutilizada | `SVCS/Service_RetailDemo` |
| 356 | Servicio `XboxNetApiSvc` | Reutilizada | `SVCS/Service_XboxNetApiSvc` |
| 357 | Servicio `NetTcpPortSharing` | Nueva | `SVCS/Service_NetTcpPortSharing` |
| 358 | Servicio `WMPNetworkSvc` | Reutilizada | `SVCS/Service_WMPNetworkSvc` |
| 359 | Servicio `UevAgentService` | Nueva | `SVCS/Service_UevAgentService` |
| 360 | Servicio `icssvc` | Reutilizada | `SVCS/Service_icssvc` |
| 361 | Servicio `PhoneSvc` | Reutilizada | `SVCS/Service_PhoneSvc` |
| 362 | Servicio `TermService` | Reutilizada | `SVCS/Service_TermService` |
| 363 | Servicio `shpamsvc` | Nueva | `SVCS/Service_shpamsvc` |
| 364 | Servicio `XboxGipSvc` | Reutilizada | `SVCS/Service_XboxGipSvc` |

### Anexo C: políticas de cuenta y contraseña (7.3.3)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 365 | [System Access] `MinimumPasswordAge` | Reutilizada | `OP_ACC_5/Pwd_MinimumPasswordAge` |
| 366 | [System Access] `MaximumPasswordAge` | Reutilizada | `OP_ACC_5/Pwd_MaximumPasswordAge` |
| 367 | [System Access] `MinimumPasswordLength` | Reutilizada | `OP_ACC_5/Pwd_MinimumPasswordLength` |
| 368 | [System Access] `PasswordComplexity` | Reutilizada | `OP_ACC_5/Pwd_PasswordComplexity` |
| 369 | [System Access] `PasswordHistorySize` | Reutilizada | `OP_ACC_5/Pwd_PasswordHistorySize` |
| 370 | [System Access] `LockoutBadCount` | Reutilizada | `OP_ACC_6/AccountLockoutThreshold` |
| 371 | [System Access] `ResetLockoutCount` | Reutilizada | `OP_ACC_6/AccountLockoutDurationResetTime` |
| 372 | [System Access] `LockoutDuration` | Reutilizada | `OP_ACC_6/AccountLockoutDurationResetTime` |
| 373 | [System Access] `AllowAdministratorLockout` | Nueva | `OP_ACC_6/Accounts_AllowAdministratorLockout` |
| 374 | [System Access] `RequireLogonToChangePassword` | Nueva | `OP_ACC_5/Pwd_RequireLogonToChangePassword` |
| 375 | [System Access] `ClearTextPassword` | Reutilizada | `OP_ACC_5/Pwd_ReversibleEncryption` |

### Anexo D: red y firewall (`.wfw`) (7.4.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 376 | `{BFEEC777-6262-40FE-8587-0C052B350772}` `PolicyVersion` | Descartada | - |
| 377 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `EnableFirewall` | Descartada | - |
| 378 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `DefaultOutboundAction` | Descartada | - |
| 379 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile` `DefaultInboundAction` | Descartada | - |
| 380 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogDroppedPackets` | Descartada | - |
| 381 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogSuccessfulConnections` | Descartada | - |
| 382 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogFileSize` | Descartada | - |
| 383 | `{BFEEC777-6262-40FE-8587-0C052B350772}\DomainProfile\Logging` `LogFilePath` | Descartada | - |
| 384 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `EnableFirewall` | Descartada | - |
| 385 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `DefaultOutboundAction` | Descartada | - |
| 386 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile` `DefaultInboundAction` | Descartada | - |
| 387 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogDroppedPackets` | Descartada | - |
| 388 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogSuccessfulConnections` | Descartada | - |
| 389 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogFileSize` | Descartada | - |
| 390 | `{BFEEC777-6262-40FE-8587-0C052B350772}\PublicProfile\Logging` `LogFilePath` | Descartada | - |
| 391 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `EnableFirewall` | Descartada | - |
| 392 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `DefaultOutboundAction` | Descartada | - |
| 393 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile` `DefaultInboundAction` | Descartada | - |
| 394 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogDroppedPackets` | Descartada | - |
| 395 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogSuccessfulConnections` | Descartada | - |
| 396 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogFileSize` | Descartada | - |
| 397 | `{BFEEC777-6262-40FE-8587-0C052B350772}\StandardProfile\Logging` `LogFilePath` | Descartada | - |

### Anexo E: control de dispositivos (7.5.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 398 | Servicio `WPDBusEnum` | Nueva | `SVCS/Service_WPDBusEnum` |
| 399 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\RemovableStorageDevices` `Deny_All` | Nueva | `OP_EXP_2/Devices_RemovableStorageDenyAll` |
| 400 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Settings` `AllowRemoteRPC` | Nueva | `OP_EXP_2/Devices_InstallAllowRemoteRPC` |
| 401 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions` `DenyUnspecified` | Nueva | `OP_EXP_2/Devices_InstallDenyUnspecified` |
| 402 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions` `AllowDeviceIDs` | Nueva | `OP_EXP_2/Devices_InstallAllowDeviceIDs` |
| 403 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions` `AllowInstanceIDs` | Nueva | `OP_EXP_2/Devices_InstallAllowInstanceIDs` |
| 404 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions` `AllowAdminInstall` | Nueva | `OP_EXP_2/Devices_InstallAllowAdminInstall` |
| 405 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `1` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_1` |
| 406 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `2` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_2` |
| 407 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `3` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_3` |
| 408 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `4` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_4` |
| 409 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `5` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_5` |
| 410 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs` `6` | Nueva | `OP_EXP_2/Devices_AllowDeviceIDs_6` |
| 411 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowInstanceIDs` `1` | Nueva | `OP_EXP_2/Devices_AllowInstanceIDs_1` |

### Anexo F: BitLocker y criptografía (7.6.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 412 | Servicio `bdesvc` | Nueva | `SVCS/Service_BDESVC` |
| 413 | Servicio `shellhwdetection` | Sustituida | `SVCS/Service_ShellHWDetection` |
| 414 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `EncryptionMethodWithXtsOs` | Nueva | `MP_SI_2/FVE_EncryptionMethodOs` |
| 415 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `EncryptionMethodWithXtsFdv` | Nueva | `MP_SI_2/FVE_EncryptionMethodFdv` |
| 416 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `EncryptionMethodWithXtsRdv` | Nueva | `MP_SI_2/FVE_EncryptionMethodRdv` |
| 417 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `EncryptionMethodNoDiffuser` | Nueva | `MP_SI_2/FVE_EncryptionMethodNoDiffuser` |
| 418 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `MorBehavior` | Nueva | `MP_SI_2/FVE_MorBehavior` |
| 419 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `RDVConfigureBDE` | Nueva | `MP_SI_2/FVE_RdvConfigureBDE` |
| 420 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `RDVAllowBDE` | Nueva | `MP_SI_2/FVE_RdvAllowBDE` |
| 421 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `RDVDisableBDE` | Nueva | `MP_SI_2/FVE_RdvDisableBDE` |
| 422 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `RDVDenyCrossOrg` | Nueva | `MP_SI_2/FVE_RdvDenyCrossOrg` |
| 423 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `MinimumPIN` | Nueva | `MP_SI_2/FVE_MinimumPIN` |
| 424 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseEnhancedPin` | Nueva | `MP_SI_2/FVE_UseEnhancedPin` |
| 425 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseAdvancedStartup` | Nueva | `MP_SI_2/FVE_UseAdvancedStartup` |
| 426 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `EnableBDEWithNoTPM` | Nueva | `MP_SI_2/FVE_EnableBDEWithNoTPM` |
| 427 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseTPM` | Nueva | `MP_SI_2/FVE_UseTPM` |
| 428 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseTPMPIN` | Nueva | `MP_SI_2/FVE_UseTPMPIN` |
| 429 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseTPMKey` | Nueva | `MP_SI_2/FVE_UseTPMKey` |
| 430 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE` `UseTPMKeyPIN` | Nueva | `MP_SI_2/FVE_UseTPMKeyPIN` |
| 431 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `Enabled` | Nueva | `MP_SI_2/FVE_PlatformValidation_Enabled` |
| 432 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `0` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR00` |
| 433 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `1` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR01` |
| 434 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `2` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR02` |
| 435 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `3` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR03` |
| 436 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `4` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR04` |
| 437 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `5` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR05` |
| 438 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `6` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR06` |
| 439 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `7` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR07` |
| 440 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `8` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR08` |
| 441 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `9` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR09` |
| 442 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `10` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR10` |
| 443 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `11` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR11` |
| 444 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `12` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR12` |
| 445 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `13` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR13` |
| 446 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `14` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR14` |
| 447 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `15` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR15` |
| 448 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `16` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR16` |
| 449 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `17` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR17` |
| 450 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `18` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR18` |
| 451 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `19` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR19` |
| 452 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `20` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR20` |
| 453 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `21` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR21` |
| 454 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `22` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR22` |
| 455 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\PlatformValidation` `23` | Nueva | `MP_SI_2/FVE_PlatformValidation_PCR23` |
| 456 | `HKEY_LOCAL_MACHINE\System\CurrentControlSet\Policies\Microsoft\FVE` `RDVDenyWriteAccess` | Nueva | `MP_SI_2/FVE_RdvDenyWriteAccess` |
| 457 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `Enabled` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_Enabled` |
| 458 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `0` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR00` |
| 459 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `1` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR01` |
| 460 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `2` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR02` |
| 461 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `3` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR03` |
| 462 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `4` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR04` |
| 463 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `5` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR05` |
| 464 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `6` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR06` |
| 465 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `7` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR07` |
| 466 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `8` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR08` |
| 467 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `9` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR09` |
| 468 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `10` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR10` |
| 469 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `11` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR11` |
| 470 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `12` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR12` |
| 471 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `13` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR13` |
| 472 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `14` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR14` |
| 473 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `15` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR15` |
| 474 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `16` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR16` |
| 475 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `17` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR17` |
| 476 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `18` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR18` |
| 477 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `19` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR19` |
| 478 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `20` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR20` |
| 479 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `21` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR21` |
| 480 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `22` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR22` |
| 481 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS` `23` | Nueva | `MP_SI_2/FVE_OSPlatformValidationBIOS_PCR23` |

### Actualizaciones (archivos «ANEXO H» del paquete) (7.7.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 0 | Servicio `AppReadiness` | Nueva | `SVCS/Service_AppReadiness` |
| 1 | Servicio `BITS` | Reutilizada | `SVCS/Service_BITS` |
| 2 | Servicio `NetSetupSvc` | Nueva | `SVCS/Service_NetSetupSvc` |
| 3 | Servicio `UsoSvc` | Sustituida | `SVCS/Service_UsoSvc` |
| 4 | Servicio `wuauserv` | Nueva | `SVCS/Service_wuauserv` |
| 5 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `IncludeRecommendedUpdates` | Nueva | `OP_EXP_5/WU_AU_IncludeRecommendedUpdates` |
| 6 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `NoAutoUpdate` | Nueva | `OP_EXP_5/WU_AU_NoAutoUpdate` |
| 7 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `AUOptions` | Nueva | `OP_EXP_5/WU_AU_AUOptions` |
| 8 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `AutomaticMaintenanceEnabled` | Nueva | `OP_EXP_5/WU_AU_AutomaticMaintenanceEnabled` |
| 9 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `ScheduledInstallDay` | Nueva | `OP_EXP_5/WU_AU_ScheduledInstallDay` |
| 10 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `ScheduledInstallTime` | Nueva | `OP_EXP_5/WU_AU_ScheduledInstallTime` |
| 11 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `ScheduledInstallSecondWeek` | Nueva | `OP_EXP_5/WU_AU_ScheduledInstallSecondWeek` |
| 12 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `AllowMUUpdateService` | Nueva | `OP_EXP_5/WU_AU_AllowMUUpdateService` |
| 13 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `NoAutoRebootWithLoggedOnUsers` | Nueva | `OP_EXP_5/WU_AU_NoAutoRebootWithLoggedOnUsers` |
| 14 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate\AU` `AutoInstallMinorUpdates` | Nueva | `OP_EXP_5/WU_AU_AutoInstallMinorUpdates` |
| 15 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `SetDisableUXWUAccess` | Nueva | `OP_EXP_5/WU_SetDisableUXWUAccess` |
| 16 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `ManagePreviewBuildsPolicyValue` | Nueva | `OP_EXP_5/WU_ManagePreviewBuilds` |
| 17 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `DeferQualityUpdates` | Nueva | `OP_EXP_5/WU_DeferQualityUpdates` |
| 18 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `DeferQualityUpdatesPeriodInDays` | Nueva | `OP_EXP_5/WU_DeferQualityUpdatesPeriodInDays` |
| 19 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `DeferFeatureUpdates` | Nueva | `OP_EXP_5/WU_DeferFeatureUpdates` |
| 20 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\Windowsupdate` `DeferFeatureUpdatesPeriodInDays` | Nueva | `OP_EXP_5/WU_DeferFeatureUpdatesPeriodInDays` |

### Protección frente a código dañino (archivos «ANEXO G» del paquete) (7.8.2)

| Nº | Ajuste | Acción | Política |
|---:|---|---|---|
| 21 | Servicio `SecurityHealthService` | Nueva | `SVCS/Service_SecurityHealthService` |
| 22 | Servicio `WinDefend` | Descartada | - |
| 23 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender` `PUAProtection` | Nueva | `OP_EXP_6/Defender_PUAProtection` |
| 24 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender` `DisableAntiSpyware` | Nueva | `OP_EXP_6/Defender_DisableAntiSpyware` |
| 25 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender` `DisableRoutinelyTakingAction` | Nueva | `OP_EXP_6/Defender_DisableRoutinelyTakingAction` |
| 26 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender` `ServiceKeepAlive` | Nueva | `OP_EXP_6/Defender_ServiceKeepAlive` |
| 27 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender` `RandomizeScheduleTaskTimes` | Nueva | `OP_EXP_6/Defender_RandomizeScheduleTaskTimes` |
| 28 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `DisableScanOnUpdate` | Nueva | `OP_EXP_6/Defender_Sig_DisableScanOnUpdate` |
| 29 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `UpdateOnStartUp` | Nueva | `OP_EXP_6/Defender_Sig_UpdateOnStartUp` |
| 30 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `ASSignatureDue` | Nueva | `OP_EXP_6/Defender_Sig_ASSignatureDue` |
| 31 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `AVSignatureDue` | Nueva | `OP_EXP_6/Defender_Sig_AVSignatureDue` |
| 32 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `SignatureUpdateCatchupInterval` | Nueva | `OP_EXP_6/Defender_Sig_UpdateCatchupInterval` |
| 33 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `ScheduleDay` | Nueva | `OP_EXP_6/Defender_Sig_ScheduleDay` |
| 34 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Signature Updates` `SignatureUpdateInterval` | Nueva | `OP_EXP_6/Defender_Sig_UpdateInterval` |
| 35 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `DisableHeuristics` | Nueva | `OP_EXP_6/Defender_Scan_DisableHeuristics` |
| 36 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `CheckForSignaturesBeforeRunningScan` | Nueva | `OP_EXP_6/Defender_Scan_CheckSignaturesBeforeScan` |
| 37 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `ScheduleDay` | Nueva | `OP_EXP_6/Defender_Scan_ScheduleDay` |
| 38 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `QuickScanInterval` | Nueva | `OP_EXP_6/Defender_Scan_QuickScanInterval` |
| 39 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `ScanParameters` | Nueva | `OP_EXP_6/Defender_Scan_ScanParameters` |
| 40 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `ScheduleQuickScanTime` | Nueva | `OP_EXP_6/Defender_Scan_ScheduleQuickScanTime` |
| 41 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `ScheduleTime` | Nueva | `OP_EXP_6/Defender_Scan_ScheduleTime` |
| 42 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `DisableScanningMappedNetworkDrivesForFullScan` | Nueva | `OP_EXP_6/Defender_Scan_MappedNetworkDrives` |
| 43 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `DisableArchiveScanning` | Nueva | `OP_EXP_6/Defender_Scan_DisableArchiveScanning` |
| 44 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `DisablePackedExeScanning` | Nueva | `OP_EXP_6/Defender_Scan_DisablePackedExeScanning` |
| 45 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `DisableRemovableDriveScanning` | Nueva | `OP_EXP_6/Defender_Scan_DisableRemovableDriveScanning` |
| 46 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Scan` `AllowPause` | Nueva | `OP_EXP_6/Defender_Scan_AllowPause` |
| 47 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Exclusions` `DisableAutoExclusions` | Nueva | `OP_EXP_6/Defender_DisableAutoExclusions` |
| 48 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Network Protection` `EnableNetworkProtection` | Nueva | `OP_EXP_6/Defender_NetworkProtection` |
| 49 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableScanOnRealtimeEnable` | Nueva | `OP_EXP_6/Defender_RTP_DisableScanOnRealtimeEnable` |
| 50 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableScriptScanning` | Nueva | `OP_EXP_6/Defender_RTP_DisableScriptScanning` |
| 51 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableRawWriteNotification` | Nueva | `OP_EXP_6/Defender_RTP_DisableRawWriteNotification` |
| 52 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableBehaviorMonitoring` | Nueva | `OP_EXP_6/Defender_RTP_DisableBehaviorMonitoring` |
| 53 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `RealtimeScanDirection` | Nueva | `OP_EXP_6/Defender_RTP_RealtimeScanDirection` |
| 54 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `IOAVMaxSize` | Nueva | `OP_EXP_6/Defender_RTP_IOAVMaxSize` |
| 55 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `LocalSettingOverrideDisableRealtimeMonitoring` | Nueva | `OP_EXP_6/Defender_RTP_LocalOverrideRealtimeMonitoring` |
| 56 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `LocalSettingOverrideDisableBehaviorMonitoring` | Nueva | `OP_EXP_6/Defender_RTP_LocalOverrideBehaviorMonitoring` |
| 57 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `LocalSettingOverrideDisableIOAVProtection` | Nueva | `OP_EXP_6/Defender_RTP_LocalOverrideIOAVProtection` |
| 58 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `LocalSettingOverrideRealtimeScanDirection` | Nueva | `OP_EXP_6/Defender_RTP_LocalOverrideScanDirection` |
| 59 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `LocalSettingOverrideDisableOnAccessProtection` | Nueva | `OP_EXP_6/Defender_RTP_LocalOverrideOnAccessProtection` |
| 60 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableRealtimeMonitoring` | Nueva | `OP_EXP_6/Defender_RTP_DisableRealtimeMonitoring` |
| 61 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableIOAVProtection` | Nueva | `OP_EXP_6/Defender_RTP_DisableIOAVProtection` |
| 62 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Real-Time Protection` `DisableOnAccessProtection` | Nueva | `OP_EXP_6/Defender_RTP_DisableOnAccessProtection` |
| 63 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\NIS` `DisableProtocolRecognition` | Nueva | `OP_EXP_6/Defender_NIS_DisableProtocolRecognition` |
| 64 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\NIS` `DisableDatagramProcessing` | Nueva | `OP_EXP_6/Defender_NIS_DisableDatagramProcessing` |
| 65 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\NIS\Consumers\IPS` `DisableSignatureRetirement` | Nueva | `OP_EXP_6/Defender_NIS_DisableSignatureRetirement` |
| 66 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access` `EnableControlledFolderAccess` | Nueva | `OP_EXP_6/Defender_CFA_Enable` |
| 67 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access` `ExploitGuard_ControlledFolderAccess_AllowedApplications` | Nueva | `OP_EXP_6/Defender_CFA_AllowedApplicationsList` |
| 68 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access` `ExploitGuard_ControlledFolderAccess_ProtectedFolders` | Nueva | `OP_EXP_6/Defender_CFA_ProtectedFoldersList` |
| 69 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access\AllowedApplications` (nombre en blanco) | Descartada | - |
| 70 | `HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access\ProtectedFolders` (nombre en blanco) | Descartada | - |

El número de cada ajuste es su posición en el inventario del paquete que se usó para preparar el perfil (ese inventario no está en el repositorio); solo sirve para referirse al ajuste en este documento.
