# Políticas por perfil

> Documento generado con `tools/Update-PolicyTable.ps1` a partir del catálogo (`Policies/`) y de los perfiles (`Profiles/`). No lo edites a mano: los tests comprueban que está al día.

Cada política se define una vez en el catálogo. La columna de cada perfil indica si la aplica. El valor esperado es el del catálogo; si un perfil lo sustituye por su propio archivo, se indica debajo de la tabla del grupo. Las carpetas siguen la numeración heredada de CLARA, y la medida del ENS es la del anexo II del RD 311/2022 (ver [Medidas del ENS](../README.md#medidas-del-ens)).

| Perfil | Guía | Categoría | Información | Políticas |
|---|---|---|---|---:|
| Alta_UsoOficial | CCN-STIC-599AB23 (heredado) | ALTA | Uso Oficial | 243 |
| ENS_599AB25 | CCN-STIC-599AB25 | BÁSICA, MEDIA y ALTA | ENS | 519 |
| Media_Estandar | CCN-STIC-599AB23 (heredado) | MEDIA | Estándar | 216 |
| Media_UsoOficial | CCN-STIC-599AB23 (heredado) | MEDIA | Uso Oficial | 231 |

## MP_COM_1

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Firewall_Domain_DefaultInboundAction` | Firewall, perfil de dominio: acción predeterminada para las conexiones entrantes | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Domain_DefaultOutboundAction` | Firewall, perfil de dominio: acción predeterminada para las conexiones salientes | mp.com.1 | `0` |  | Sí |  |  |
| `Firewall_Domain_EnableFirewall` | Firewall, perfil de dominio: activar el Firewall de Windows | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Domain_LogDroppedPackets` | Firewall, perfil de dominio: registrar los paquetes descartados | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Domain_LogFilePath` | Firewall, perfil de dominio: ruta del archivo de registro | mp.com.1 | `%systemroot%\system32\logfiles\firewall\pfirewall.log` |  | Sí |  |  |
| `Firewall_Domain_LogFileSize` | Firewall, perfil de dominio: tamaño mínimo del archivo de registro (KB) | mp.com.1 | `4096` o más |  | Sí |  |  |
| `Firewall_Domain_LogSuccessfulConnections` | Firewall, perfil de dominio: registrar las conexiones correctas | mp.com.1 | `0` |  | Sí |  |  |
| `Firewall_Private_DefaultInboundAction` | Firewall, perfil privado: acción predeterminada para las conexiones entrantes | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Private_DefaultOutboundAction` | Firewall, perfil privado: acción predeterminada para las conexiones salientes | mp.com.1 | `0` |  | Sí |  |  |
| `Firewall_Private_EnableFirewall` | Firewall, perfil privado: activar el Firewall de Windows | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Private_LogDroppedPackets` | Firewall, perfil privado: registrar los paquetes descartados | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Private_LogFilePath` | Firewall, perfil privado: ruta del archivo de registro | mp.com.1 | `%systemroot%\system32\logfiles\firewall\pfirewall.log` |  | Sí |  |  |
| `Firewall_Private_LogFileSize` | Firewall, perfil privado: tamaño mínimo del archivo de registro (KB) | mp.com.1 | `4096` o más |  | Sí |  |  |
| `Firewall_Private_LogSuccessfulConnections` | Firewall, perfil privado: registrar las conexiones correctas | mp.com.1 | `0` |  | Sí |  |  |
| `Firewall_Public_DefaultInboundAction` | Firewall, perfil público: acción predeterminada para las conexiones entrantes | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Public_DefaultOutboundAction` | Firewall, perfil público: acción predeterminada para las conexiones salientes | mp.com.1 | `0` |  | Sí |  |  |
| `Firewall_Public_EnableFirewall` | Firewall, perfil público: activar el Firewall de Windows | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Public_LogDroppedPackets` | Firewall, perfil público: registrar los paquetes descartados | mp.com.1 | `1` |  | Sí |  |  |
| `Firewall_Public_LogFilePath` | Firewall, perfil público: ruta del archivo de registro | mp.com.1 | `%systemroot%\system32\logfiles\firewall\pfirewall.log` |  | Sí |  |  |
| `Firewall_Public_LogFileSize` | Firewall, perfil público: tamaño mínimo del archivo de registro (KB) | mp.com.1 | `4096` o más |  | Sí |  |  |
| `Firewall_Public_LogSuccessfulConnections` | Firewall, perfil público: registrar las conexiones correctas | mp.com.1 | `0` |  | Sí |  |  |
| `LLMNR_Disabled` | Cliente DNS: desactivar la resolución de nombres de multidifusión (LLMNR) | mp.com.1 | `0` |  | Sí |  |  |
| `NetBIOS_Disabled` | NetBIOS sobre TCP/IP desactivado en todas las interfaces de red | mp.com.1 | Comprobación propia (ver el archivo) |  | Sí |  |  |
| `SMB1Server_Disabled` | Servidor SMB: protocolo SMBv1 deshabilitado | mp.com.1 | `0` |  | Sí |  |  |

## MP_COM_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Schannel_SSL20_Client_DisabledByDefault` | SCHANNEL: SSL 2.0 no se ofrece por defecto como cliente | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_SSL20_Client_Enabled` | SCHANNEL: SSL 2.0 deshabilitado como cliente | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_SSL20_Server_DisabledByDefault` | SCHANNEL: SSL 2.0 no se ofrece por defecto como servidor | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_SSL20_Server_Enabled` | SCHANNEL: SSL 2.0 deshabilitado como servidor | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_SSL30_Client_DisabledByDefault` | SCHANNEL: SSL 3.0 no se ofrece por defecto como cliente | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_SSL30_Client_Enabled` | SCHANNEL: SSL 3.0 deshabilitado como cliente | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_SSL30_Server_DisabledByDefault` | SCHANNEL: SSL 3.0 no se ofrece por defecto como servidor | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_SSL30_Server_Enabled` | SCHANNEL: SSL 3.0 deshabilitado como servidor | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_TLS10_Client_DisabledByDefault` | SCHANNEL: TLS 1.0 no se ofrece por defecto como cliente | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_TLS10_Client_Enabled` | SCHANNEL: TLS 1.0 deshabilitado como cliente | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_TLS10_Server_DisabledByDefault` | SCHANNEL: TLS 1.0 no se ofrece por defecto como servidor | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_TLS10_Server_Enabled` | SCHANNEL: TLS 1.0 deshabilitado como servidor | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_TLS11_Client_DisabledByDefault` | SCHANNEL: TLS 1.1 no se ofrece por defecto como cliente | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_TLS11_Client_Enabled` | SCHANNEL: TLS 1.1 deshabilitado como cliente | mp.com.2 | `0` |  | Sí |  |  |
| `Schannel_TLS11_Server_DisabledByDefault` | SCHANNEL: TLS 1.1 no se ofrece por defecto como servidor | mp.com.2 | `1` |  | Sí |  |  |
| `Schannel_TLS11_Server_Enabled` | SCHANNEL: TLS 1.1 deshabilitado como servidor | mp.com.2 | `0` |  | Sí |  |  |

## MP_COM_3

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `DC_AllowNT4Crypto` | Netlogon (controlador de dominio): no admitir algoritmos criptográficos compatibles con Windows NT 4.0 | mp.com.3 | `0` |  | Sí |  |  |
| `DC_LDAPEnforceChannelBinding` | Controlador de dominio: exigir el enlace de canal (channel binding) en LDAP | mp.com.3 | `2` |  | Sí |  |  |
| `DC_NetlogonVulnerableChannelAllowList` | Controlador de dominio: ninguna cuenta queda exceptuada del canal seguro de Netlogon protegido (lista de excepciones vacía) | mp.com.3 | `` |  | Sí |  |  |
| `DomainMember_RequireSignOrSeal` | Miembro de dominio: cifrar o firmar digitalmente datos de un canal seguro (siempre) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `DomainMember_RequireStrongKey` | Miembro de dominio: requerir clave de sesión segura (Windows 2000 o posterior) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `DomainMember_SealWhenPossible` | Miembro de dominio: cifrar digitalmente datos de un canal seguro (cuando sea posible) | mp.com.2 | `1` | Sí | Sí | Sí | Sí |
| `DomainMember_SignWhenPossible` | Miembro de dominio: firmar digitalmente datos de un canal seguro (cuando sea posible) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `NetClient_SendPlaintextTo3rdPartySMB` | Cliente de redes de Microsoft: enviar contraseña sin cifrar a servidores SMB de terceros | mp.com.2 | `0` | Sí | Sí | Sí | Sí |
| `NetClient_SignAlways` | Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (siempre) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `NetClient_SignIfServerAgrees` | Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (si el servidor lo permite) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `NetSec_LDAPClientSigning` | Seguridad de red: requisitos de firma de cliente LDAP | mp.com.3 | `1` (se aceptan `1`, `2`) | Sí | Sí | Sí | Sí |
| `NetSec_LMCompatibilityLevel` | Seguridad de red: nivel de autenticación de LAN Manager | mp.com.3 | `5` | Sí | Sí | Sí | Sí |
| `NetSec_MinClientSessionSecurity` | Seguridad de red: seguridad de sesión mínima para clientes NTLM basados en SSP (incluida RPC segura) | mp.com.3 | `537395200` | Sí | Sí |  |  |
| `NetSec_MinServerSessionSecurity` | Seguridad de red: seguridad de sesión mínima para servidores NTLM basados en SSP (incluida RPC segura) | mp.com.3 | `537395200` | Sí | Sí |  |  |
| `NetSec_RestrictNTLM_AuditInDomain` | Seguridad de red: restringir NTLM: auditar la autenticación NTLM en este dominio | op.exp.8 | `7` | Sí | Sí | Sí | Sí |
| `NetSec_RestrictNTLM_AuditIncoming` | Seguridad de red: restringir NTLM: auditar el tráfico NTLM entrante | op.exp.8 | `2` | Sí | Sí | Sí | Sí |
| `NetSec_RestrictNTLM_AuthInDomain` | Seguridad de red: restringir NTLM: autenticación NTLM en este dominio | mp.com.3 | `1` (se aceptan `1`, `3`, `5`, `7`) | Sí | Sí |  |  |
| `NetSec_RestrictNTLM_Incoming` | Seguridad de red: restringir NTLM: tráfico NTLM entrante | mp.com.3 | `1` (se aceptan `1`, `2`) | Sí | Sí |  |  |
| `NetSec_RestrictNTLM_Outgoing` | Seguridad de red: restringir NTLM: tráfico NTLM saliente hacia servidores remotos (auditar) | mp.com.3 | `1` |  | Sí |  |  |
| `NetServer_ForceLogoff` | Servidor de red Microsoft: desconectar a los clientes cuando expire el tiempo de inicio de sesión | op.acc.4 | `1` | Sí |  |  | Sí |
| `NetServer_SMB_SignAlways` | Servidor de red Microsoft: firmar digitalmente las comunicaciones (siempre) | mp.com.3 | `1` | Sí | Sí |  |  |
| `NetServer_SPNTargetNameValidation` | Servidor de red Microsoft: nivel de validación de nombres de destino SPN del servidor | mp.com.3 | `2` | Sí | Sí | Sí | Sí |
| `NetServer_SignIfClientAgrees` | Servidor de red Microsoft: firmar digitalmente las comunicaciones (si el cliente lo permite) | mp.com.3 | `1` | Sí | Sí | Sí | Sí |

## MP_EQ_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Logon_DisableCAD` | Inicio de sesión interactivo: no requerir Ctrl+Alt+Supr | op.acc.6 | `0` | Sí | Sí | Sí | Sí |
| `Logon_DontDisplayLastUserName` | Inicio de sesión interactivo: no mostrar el último nombre de usuario | op.acc.6 | `1` | Sí | Sí | Sí | Sí |
| `Logon_DontDisplayLockedUserId` | Inicio de sesión interactivo: mostrar información de usuario cuando se bloquee la sesión | op.acc.6 | `3` | Sí | Sí | Sí | Sí |
| `Logon_DontDisplayUserName` | Inicio de sesión interactivo: no mostrar el nombre de usuario al iniciar sesión | op.acc.6 | `1` |  | Sí |  |  |
| `Logon_InactivityTimeoutSecs` | Inicio de sesión interactivo: límite de inactividad del equipo | mp.eq.2 | entre `1` y `600` | Sí | Sí | Sí | Sí |
| `Logon_LegalNoticeCaption` | Inicio de sesión interactivo: título del mensaje legal | op.acc.6 | Cualquier texto no vacío (si no hay ninguno, `AVISO LEGAL`) | Sí | Sí | Sí | Sí |
| `Logon_LegalNoticeText` | Inicio de sesión interactivo: texto del mensaje legal | op.acc.6 | Cualquier texto no vacío (si no hay ninguno, se escribe uno genérico) | Sí | Sí | Sí | Sí |
| `Screensaver_Enable` | Configuración de usuario/Panel de control/Personalización/Habilitar protector de pantalla | mp.eq.2 | `1` | Sí |  |  | Sí |
| `Screensaver_PasswordProtect` | Configuración de usuario/Panel de control/Personalización/Proteger el protector de pantalla mediante contraseña | mp.eq.2 | `1` | Sí |  |  | Sí |

## MP_SI_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `BitLocker_OSVolume` | BitLocker: cifrado de la unidad del sistema con XTS-AES 256 y PIN de arranque | mp.si.2 | Comprobación propia (ver el archivo) |  | Sí |  |  |
| `FVE_EnableBDEWithNoTPM` | BitLocker: permitir BitLocker sin un TPM compatible | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_EncryptionMethodFdv` | BitLocker: método de cifrado XTS-AES para las unidades de datos fijas | mp.si.2 | `7` |  | Sí |  |  |
| `FVE_EncryptionMethodNoDiffuser` | BitLocker: método de cifrado de la directiva para versiones anteriores de Windows | mp.si.2 | `4` |  | Sí |  |  |
| `FVE_EncryptionMethodOs` | BitLocker: método de cifrado XTS-AES para la unidad del sistema operativo | mp.si.2 | `7` |  | Sí |  |  |
| `FVE_EncryptionMethodRdv` | BitLocker: método de cifrado para las unidades de datos extraíbles | mp.si.2 | `4` |  | Sí |  |  |
| `FVE_MinimumPIN` | BitLocker: longitud mínima del PIN de inicio | mp.si.2 | `8` o más |  | Sí |  |  |
| `FVE_MorBehavior` | BitLocker: no impedir que se sobrescriba la memoria al reiniciar | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_Enabled` | BitLocker: activar el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR00` | BitLocker: PCR 0 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR01` | BitLocker: PCR 1 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR02` | BitLocker: PCR 2 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR03` | BitLocker: PCR 3 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR04` | BitLocker: PCR 4 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR05` | BitLocker: PCR 5 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR06` | BitLocker: PCR 6 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR07` | BitLocker: PCR 7 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR08` | BitLocker: PCR 8 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR09` | BitLocker: PCR 9 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR10` | BitLocker: PCR 10 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR11` | BitLocker: PCR 11 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR12` | BitLocker: PCR 12 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR13` | BitLocker: PCR 13 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR14` | BitLocker: PCR 14 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR15` | BitLocker: PCR 15 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR16` | BitLocker: PCR 16 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR17` | BitLocker: PCR 17 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR18` | BitLocker: PCR 18 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR19` | BitLocker: PCR 19 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR20` | BitLocker: PCR 20 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR21` | BitLocker: PCR 21 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR22` | BitLocker: PCR 22 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_OSPlatformValidationBIOS_PCR23` | BitLocker: PCR 23 en el perfil de validación de plataforma del TPM para firmware BIOS | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_Enabled` | BitLocker: activar el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR00` | BitLocker: PCR 0 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR01` | BitLocker: PCR 1 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR02` | BitLocker: PCR 2 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR03` | BitLocker: PCR 3 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR04` | BitLocker: PCR 4 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR05` | BitLocker: PCR 5 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR06` | BitLocker: PCR 6 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR07` | BitLocker: PCR 7 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR08` | BitLocker: PCR 8 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR09` | BitLocker: PCR 9 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR10` | BitLocker: PCR 10 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR11` | BitLocker: PCR 11 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR12` | BitLocker: PCR 12 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR13` | BitLocker: PCR 13 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR14` | BitLocker: PCR 14 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR15` | BitLocker: PCR 15 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR16` | BitLocker: PCR 16 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR17` | BitLocker: PCR 17 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR18` | BitLocker: PCR 18 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR19` | BitLocker: PCR 19 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR20` | BitLocker: PCR 20 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR21` | BitLocker: PCR 21 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR22` | BitLocker: PCR 22 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_PlatformValidation_PCR23` | BitLocker: PCR 23 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7) | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_RdvAllowBDE` | BitLocker: permitir que los usuarios cifren las unidades extraíbles | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_RdvConfigureBDE` | BitLocker: controlar el uso de BitLocker en las unidades extraíbles | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_RdvDenyCrossOrg` | BitLocker: denegar la escritura en unidades extraíbles cifradas por otra organización | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_RdvDenyWriteAccess` | BitLocker: denegar la escritura en unidades extraíbles no protegidas con BitLocker | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_RdvDisableBDE` | BitLocker: permitir que los usuarios suspendan o descifren las unidades extraíbles | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_UseAdvancedStartup` | BitLocker: requerir autenticación adicional al iniciar | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_UseEnhancedPin` | BitLocker: permitir PIN mejorados (letras y símbolos) en el inicio | mp.si.2 | `1` |  | Sí |  |  |
| `FVE_UseTPM` | BitLocker: no permitir el inicio solo con TPM | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_UseTPMKey` | BitLocker: no permitir la clave de inicio USB junto con el TPM | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_UseTPMKeyPIN` | BitLocker: no permitir la clave de inicio USB y PIN junto con el TPM | mp.si.2 | `0` |  | Sí |  |  |
| `FVE_UseTPMPIN` | BitLocker: requerir PIN de inicio junto con el TPM | mp.si.2 | `1` |  | Sí |  |  |

## OP_ACC_4

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `CredUI_EnumerateAdministrators` | Interfaz de credenciales: no enumerar las cuentas de administrador al solicitar elevación | op.acc.4 | `0` |  | Sí |  |  |
| `DC_AllowServerOperatorsScheduleTasks` | Controlador de dominio: permitir a los operadores de servidor programar tareas | op.acc.4 | `0` | Sí |  |  |  |
| `DC_RefuseMachinePwdChange` | Controlador de dominio: no permitir los cambios de contraseña de cuenta de equipo | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `FileAcl_ChatApis` | Permisos del archivo %SystemRoot%\System32\ChatApis.dll (API de mensajería SMS/MMS) | op.acc.4 | Permisos de `%SystemRoot%\System32\ChatApis.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_ChatApis_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\ChatApis.dll (API de mensajería SMS/MMS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\ChatApis.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_PhoneCallHistoryApis` | Permisos del archivo %SystemRoot%\System32\PhoneCallHistoryApis.dll (API del historial de llamadas) | op.acc.4 | Permisos de `%SystemRoot%\System32\PhoneCallHistoryApis.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_PhoneCallHistoryApis_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\PhoneCallHistoryApis.dll (API del historial de llamadas) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\PhoneCallHistoryApis.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_Registration` | Permisos de la carpeta %SystemRoot%\Registration (catálogo de registro de componentes COM+) | op.acc.4 | Permisos de `%SystemRoot%\Registration`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;BU)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_SecEdit` | Permisos del archivo %SystemRoot%\System32\SecEdit.exe (configuración y análisis de seguridad) | op.acc.4 | Permisos de `%SystemRoot%\System32\SecEdit.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_SecEdit_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\SecEdit.exe (configuración y análisis de seguridad) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\SecEdit.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_UsersDefault` | Permisos de la carpeta %SystemDrive%\Users\Default (perfil de usuario predeterminado) | op.acc.4 | Permisos de `%SystemDrive%\Users\Default`: `D:PAR(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_UsersPublic` | Permisos de la carpeta %SystemDrive%\Users\Public (perfil público compartido) | op.acc.4 | Permisos de `%SystemDrive%\Users\Public`: `D:PAR(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_WindowsLogs` | Permisos de la carpeta %SystemRoot%\Logs (registros de Windows) | op.acc.4 | Permisos de `%SystemRoot%\Logs`: `D:PARAI(A;CI;FA;;;S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;BU)(A;OICIIO;FA;;;CO)(A;OICI;0x1200a9;;;S-1-15-2-1)(A;OICI;0x1200a9;;;S-1-15-2-2)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_WindowsSecurity` | Permisos de la carpeta %SystemRoot%\security (base de datos y plantillas de seguridad) | op.acc.4 | Permisos de `%SystemRoot%\security`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_WinevtLogs` | Permisos de la carpeta %SystemRoot%\system32\winevt\Logs (registros de eventos) | op.acc.4 | Permisos de `%SystemRoot%\system32\winevt\Logs`: `D:PARAI(A;OICI;FA;;;S-1-5-80-880578595-1860270145-482643319-2788375705-1540778122)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_cacls` | Permisos del archivo %SystemRoot%\System32\cacls.exe (antigua herramienta de edición de permisos) | op.acc.4 | Permisos de `%SystemRoot%\System32\cacls.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_cacls_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\cacls.exe (antigua herramienta de edición de permisos) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\cacls.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_clip` | Permisos del archivo %SystemRoot%\System32\clip.exe (herramienta de portapapeles de la línea de comandos) | op.acc.4 | Permisos de `%SystemRoot%\System32\clip.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_clip_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\clip.exe (herramienta de portapapeles de la línea de comandos) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\clip.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_ftp` | Permisos del archivo %SystemRoot%\System32\ftp.exe (cliente FTP) | op.acc.4 | Permisos de `%SystemRoot%\System32\ftp.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_ftp_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\ftp.exe (cliente FTP) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\ftp.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_gamepanel` | Permisos del archivo %SystemRoot%\system32\gamepanel.exe (Xbox Game Bar) | op.acc.4 | Permisos de `%SystemRoot%\system32\gamepanel.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_gamepanel_WOW64` | Permisos del archivo %SystemRoot%\syswow64\gamepanel.exe (Xbox Game Bar) | op.acc.4 | Permisos de `%SystemRoot%\syswow64\gamepanel.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_icacls` | Permisos del archivo %SystemRoot%\System32\icacls.exe (herramienta de edición de permisos) | op.acc.4 | Permisos de `%SystemRoot%\System32\icacls.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_icacls_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\icacls.exe (herramienta de edición de permisos) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\icacls.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_nbtstat` | Permisos del archivo %SystemRoot%\System32\nbtstat.exe (diagnóstico de NetBIOS sobre TCP/IP) | op.acc.4 | Permisos de `%SystemRoot%\System32\nbtstat.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_ras` | Permisos de la carpeta %SystemRoot%\System32\ras (datos del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\ras`: `D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_ras_WOW64` | Permisos de la carpeta %SystemRoot%\SysWOW64\ras (datos del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\ras`: `D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasadhlp` | Permisos del archivo %SystemRoot%\System32\rasadhlp.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasadhlp.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasadhlp_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasadhlp.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasadhlp.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasauto` | Permisos del archivo %SystemRoot%\System32\rasauto.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasauto.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasauto_WOW64` | Permisos del archivo %SystemRoot%\syswow64\rasauto.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\syswow64\rasauto.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasautou` | Permisos del archivo %SystemRoot%\System32\rasautou.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasautou.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasautou_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasautou.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasautou.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_raschap` | Permisos del archivo %SystemRoot%\System32\raschap.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\raschap.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_raschap_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\raschap.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\raschap.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasctrnm` | Permisos del archivo %SystemRoot%\System32\rasctrnm.h (cabecera de contadores del Acceso remoto) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasctrnm.h`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasctrnm_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasctrnm.h (cabecera de contadores del Acceso remoto) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasctrnm.h`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasctrs` | Permisos del archivo %SystemRoot%\System32\rasctrs.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasctrs.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasctrs_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasctrs.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasctrs.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasdial` | Permisos del archivo %SystemRoot%\System32\rasdial.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasdial.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasdial_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasdial.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasdial.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasman` | Permisos del archivo %SystemRoot%\System32\rasman.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasman.dll`: `D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasman_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasman.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasman.dll`: `D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasmans` | Permisos del archivo %SystemRoot%\System32\rasmans.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasmans.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasmans_WOW64` | Permisos del archivo %SystemRoot%\syswow64\rasmans.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\syswow64\rasmans.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasmontr` | Permisos del archivo %SystemRoot%\System32\rasmontr.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasmontr.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasmontr_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasmontr.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasmontr.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasphone` | Permisos del archivo %SystemRoot%\System32\rasphone.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasphone.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasphone_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasphone.exe (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasphone.exe`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasppp` | Permisos del archivo %SystemRoot%\System32\rasppp.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rasppp.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rasppp_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rasppp.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rasppp.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rastapi` | Permisos del archivo %SystemRoot%\System32\rastapi.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rastapi.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rastapi_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rastapi.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rastapi.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rastls` | Permisos del archivo %SystemRoot%\System32\rastls.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\System32\rastls.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_rastls_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\rastls.dll (componente del Acceso remoto RAS) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\rastls.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_regedit` | Permisos del archivo %SystemRoot%\regedit.exe (Editor del Registro) | op.acc.4 | Permisos de `%SystemRoot%\regedit.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_regedit_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\regedit.exe (Editor del Registro) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\regedit.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_runonce` | Permisos del archivo %SystemRoot%\System32\runonce.exe (ejecución de tareas RunOnce) | op.acc.4 | Permisos de `%SystemRoot%\System32\runonce.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_runonce_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\runonce.exe (ejecución de tareas RunOnce) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\runonce.exe`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_tracert` | Permisos del archivo %SystemRoot%\System32\TRACERT.EXE (traza de rutas de red) | op.acc.4 | Permisos de `%SystemRoot%\System32\TRACERT.EXE`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_tracert_WOW64` | Permisos del archivo %SystemRoot%\SysWOW64\TRACERT.EXE (traza de rutas de red) | op.acc.4 | Permisos de `%SystemRoot%\SysWOW64\TRACERT.EXE`: `D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `FileAcl_xblGameSave` | Permisos del archivo %SystemRoot%\system32\xblGameSave.dll (partidas guardadas de Xbox Live) | op.acc.4 | Permisos de `%SystemRoot%\system32\xblGameSave.dll`: `D:PAR(A;OICI;FA;;;BA)` (se propaga a los elementos que contiene) |  | Sí |  |  |
| `UAC_AdminApprovalModeBuiltinAdmin` | Control de cuentas de usuario: Modo de aprobación de administrador para la cuenta predefinida Administrador | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `UAC_AdminPromptBehavior` | Control de cuentas de usuario: comportamiento de la petición de elevación para los administradores en Modo de aprobación de administrador | op.acc.4 | `2` (se aceptan `1`, `2`) | Sí | Sí | Sí | Sí |
| `UAC_EnableInstallerDetection` | Control de cuentas de usuario: detectar instalaciones de aplicaciones y pedir confirmación de elevación | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `UAC_EnableLUA` | Control de cuentas de usuario: ejecutar todos los administradores en Modo de aprobación de administrador | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `UAC_EnableVirtualization` | Control de cuentas de usuario: virtualizar los errores de escritura de archivo y de Registro en diferentes ubicaciones por usuario | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `UAC_SecureDesktopPrompt` | Control de cuentas de usuario: cambiar al escritorio seguro cuando se pida confirmación de elevación | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `UAC_UIAccessDesktop` | Control de cuentas de usuario: permitir que las aplicaciones UIAccess pidan confirmación de elevación sin usar el escritorio seguro | op.acc.4 | `0` | Sí | Sí | Sí | Sí |
| `UAC_UserPromptBehavior` | Control de cuentas de usuario: comportamiento de la petición de elevación para los usuarios estándar | op.acc.4 | `1` (se aceptan `0`, `1`) | Sí | Sí | Sí | Sí |

## OP_ACC_5

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Accounts_AdminAccountStatus` | Cuentas: estado de la cuenta Administrador integrada | op.exp.2 | `0` |  | Sí |  |  |
| `Accounts_GuestAccountStatus` | Cuentas: estado de la cuenta de invitado | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `Accounts_LimitBlankPwdToConsole` | Cuentas: limitar el uso de cuentas locales con contraseña en blanco sólo para iniciar sesión en la consola | op.acc.6 | `1` | Sí | Sí | Sí | Sí |
| `Accounts_RenameAdministrator` | Cuentas: cambiar el nombre de la cuenta de administrador | op.exp.2 | Comprobación propia (ver el archivo) |  | Sí |  |  |
| `Accounts_RenameGuest` | Cuentas: cambiar el nombre de la cuenta de invitado | op.exp.2 | Comprobación propia (ver el archivo) |  | Sí |  |  |
| `Biometrics_CredentialProviderEnabled` | Biometría: permitir el inicio de sesión con el proveedor de credenciales biométricas | op.acc.6 | `1` |  | Sí |  |  |
| `Biometrics_DomainAccounts` | Biometría: permitir que los usuarios del dominio inicien sesión con biometría | op.acc.6 | `1` |  | Sí |  |  |
| `Biometrics_Enabled` | Biometría: permitir el uso de la biometría de Windows | op.acc.6 | `1` |  | Sí |  |  |
| `Biometrics_EnhancedAntiSpoofing` | Biometría: exigir la protección mejorada contra suplantación del reconocimiento facial | op.acc.6 | `1` |  | Sí |  |  |
| `Crypto_ForceStrongKeyProtection` | Criptografía de sistema: forzar la protección con claves seguras para las claves de usuario almacenadas en el equipo | op.exp.10 | `2` | Sí | Sí | Sí | Sí |
| `DC_LDAPServerSigningRequirements` | Controlador de dominio: requisitos de firma de servidor LDAP | mp.com.3 | `2` | Sí | Sí |  |  |
| `Devices_AllowUndockWithoutLogon` | Dispositivos: permitir desacoplamiento sin tener que iniciar sesión | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `Devices_PreventPrinterDriverInstall` | Dispositivos: impedir que los usuarios instalen controladores de impresora | op.acc.4 | `1` | Sí | Sí | Sí | Sí |
| `LAPS_Configured` | Windows LAPS: copia de seguridad de la contraseña del administrador local configurada | op.acc.6 | Comprobación propia (ver el archivo) |  | Sí |  |  |
| `Logon_SmartCardRemovalBehavior` | Inicio de sesión interactivo: comportamiento de extracción de tarjeta inteligente | mp.eq.2 | `1` (se aceptan `1`, `2`, `3`) | Sí | Sí | Sí | Sí |
| `NetSec_AllowLocalSystemNullSessionFallback` | Seguridad de red: permitir retroceso a sesión NULL de LocalSystem | mp.com.3 | `0` | Sí | Sí | Sí | Sí |
| `NetSec_AllowPKU2UInternetIdentities` | Seguridad de red: permitir solicitudes de autenticación PKU2U a este equipo para usar identidades en Internet | op.acc.6 | `0` | Sí | Sí | Sí | Sí |
| `NetSec_LocalSystemUseComputerIdentityForNTLM` | Seguridad de red: permitir que LocalSystem use la identidad del equipo para NTLM | mp.com.3 | `1` | Sí | Sí | Sí | Sí |
| `NetSec_NoLMHash` | Seguridad de red: no almacenar valor de hash de LAN Manager en el próximo cambio de contraseña | op.acc.6 | `1` | Sí | Sí | Sí | Sí |
| `Pwd_ExpireEnabled` | Cuentas cuyas contraseñas nunca expiran | op.acc.6 | Comprobación propia (ver el archivo) | Sí |  | Sí | Sí |
| `Pwd_MaximumPasswordAge` | Vigencia máxima de la contraseña | op.acc.6 | entre `1` y `60` | Sí | Sí | Sí | Sí |
| `Pwd_MinimumPasswordAge` | Vigencia mínima de la contraseña | op.acc.6 | `2` o más | Sí | Sí | Sí | Sí |
| `Pwd_MinimumPasswordLength` | Longitud mínima de la contraseña | op.acc.6 | `10` o más | Sí | Sí | Sí | Sí |
| `Pwd_PasswordComplexity` | La contraseña debe cumplir los requisitos de complejidad | op.acc.6 | `1` | Sí | Sí | Sí | Sí |
| `Pwd_PasswordHistorySize` | Exigir historial de contraseñas | op.acc.6 | `24` o más | Sí | Sí | Sí | Sí |
| `Pwd_RequireLogonToChangePassword` | Exigir inicio de sesión para cambiar la contraseña (deshabilitado) | op.acc.6 | `0` |  | Sí |  |  |
| `Pwd_ReversibleEncryption` | Almacenar contraseñas con cifrado reversible | op.acc.6 | `0` | Sí | Sí | Sí | Sí |

## OP_ACC_6

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `AccountLockoutDurationResetTime` | Duración de bloqueo de cuenta y restablecimiento del contador | op.acc.6 | Comprobación propia (ver el archivo) | Sí | Sí | Sí | Sí |
| `AccountLockoutThreshold` | Umbral de bloqueo de cuenta | op.acc.6 | entre `1` y `5` | Sí | Sí | Sí | Sí |
| `Accounts_AllowAdministratorLockout` | Permitir el bloqueo de la cuenta Administrador integrada | op.acc.6 | `1` |  | Sí |  |  |
| `Logon_BlockUserAccountDetails` | Inicio de sesión: no mostrar los detalles de la cuenta (por ejemplo, el correo) en la pantalla de inicio | op.acc.6 | `1` |  | Sí |  |  |
| `Logon_DisableAutomaticRestartSignOn` | Inicio de sesión: no iniciar sesión automáticamente con el último usuario tras un reinicio del sistema | op.acc.6 | `1` |  | Sí |  |  |
| `Logon_DisplayLastLogonInfo` | Configuración del equipo/Componentes de Windows/Opciones de inicio de sesión de Windows/Mostrar información acerca de inicios de sesión anteriores durante inicio de sesión de usuario | op.acc.6 | `1` | Sí | Sí | Sí | Sí |
| `Logon_DontEnumerateConnectedUsers` | Inicio de sesión: no enumerar los usuarios conectados en un equipo unido a un dominio | op.acc.6 | `1` |  | Sí |  |  |
| `Logon_EnumerateLocalUsers` | Inicio de sesión: no enumerar los usuarios locales en equipos unidos a un dominio | op.acc.6 | `0` |  | Sí |  |  |
| `Logon_ReportControllerMissing` | Inicio de sesión: avisar si no se pudo contactar con el servidor de inicio de sesión (credenciales en caché) | op.acc.6 | `1` |  | Sí |  |  |
| `NetServer_AutoDisconnect` | Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender la sesión | op.exp.2 | entre `0` y `15` | Sí |  |  | Sí |

## OP_EXP_10

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Audit_ShutdownOnAuditFail` | Auditoría: apagar el sistema de inmediato si no se pueden registrar las auditorías de seguridad | op.exp.8 | `1` | Sí | Sí |  |  |
| `EventLog_App_MaxSize` | Aplicación: Tamaño máximo del registro | op.exp.8 | entre `33554432` y `4294901760` | Sí | Sí | Sí | Sí |
| `EventLog_App_RestrictGuest` | Aplicación: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí | Sí |
| `EventLog_App_RetentionMethod` | Aplicación: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí | Sí |
| `EventLog_Sec_MaxSize` | Seguridad: Tamaño máximo del registro | op.exp.8 | entre `167772160` y `4294901760` | Sí | Sí (propio) | Sí | Sí |
| `EventLog_Sec_RestrictGuest` | Seguridad: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí | Sí |
| `EventLog_Sec_RetentionMethod` | Seguridad: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí | Sí |
| `EventLog_Sys_MaxSize` | Sistema: Tamaño máximo del registro | op.exp.8 | entre `33554432` y `4294901760` | Sí | Sí | Sí | Sí |
| `EventLog_Sys_RestrictGuest` | Sistema: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí | Sí |
| `EventLog_Sys_RetentionMethod` | Sistema: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí | Sí |

- `EventLog_Sec_MaxSize`: el perfil ENS_599AB25 usa su propio archivo, con el valor esperado entre `16777216` y `4294901760`.

## OP_EXP_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `AdminTpl_DisableHomeGroup` | Grupo Hogar: impedir que el equipo se una a un grupo en el hogar | op.exp.2 | `1` |  | Sí |  |  |
| `Appx_3DViewer` | Aplicaciones (Appx) cuyo nombre coincide con '*3DViewer*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*3DViewer*` |  | Sí |  |  |
| `Appx_Advertising` | Aplicaciones (Appx) cuyo nombre coincide con '*Advertising*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Advertising*` |  | Sí |  |  |
| `Appx_Alarms` | Aplicaciones (Appx) cuyo nombre coincide con '*Alarms*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Alarms*` |  | Sí |  |  |
| `Appx_Bing` | Aplicaciones (Appx) cuyo nombre coincide con '*Bing*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Bing*` |  | Sí |  |  |
| `Appx_Camera` | Aplicaciones (Appx) cuyo nombre coincide con '*Camera*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Camera*` |  | Sí |  |  |
| `Appx_CandyCrush` | Aplicaciones (Appx) cuyo nombre coincide con '*CandyCrush*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*CandyCrush*` |  | Sí |  |  |
| `Appx_Clipchamp` | Aplicaciones (Appx) cuyo nombre coincide con '*Clipchamp*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Clipchamp*` |  | Sí |  |  |
| `Appx_Comm` | Aplicaciones (Appx) cuyo nombre coincide con '*Comm*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Comm*` |  | Sí |  |  |
| `Appx_DesktopApp` | Aplicaciones (Appx) cuyo nombre coincide con '*DesktopApp*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*DesktopApp*` |  | Sí |  |  |
| `Appx_DolbyAccess` | Aplicaciones (Appx) cuyo nombre coincide con '*DolbyAccess*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*DolbyAccess*` |  | Sí |  |  |
| `Appx_FeedbackHub` | Aplicaciones (Appx) cuyo nombre coincide con '*FeedbackHub*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*FeedbackHub*` |  | Sí |  |  |
| `Appx_Game` | Aplicaciones (Appx) cuyo nombre coincide con '*Game*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Game*` |  | Sí |  |  |
| `Appx_Gaming` | Aplicaciones (Appx) cuyo nombre coincide con '*Gaming*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Gaming*` |  | Sí |  |  |
| `Appx_GetHelp` | Aplicaciones (Appx) cuyo nombre coincide con '*GetHelp*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*GetHelp*` |  | Sí |  |  |
| `Appx_Getstarted` | Aplicaciones (Appx) cuyo nombre coincide con '*Getstarted*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Getstarted*` |  | Sí |  |  |
| `Appx_Holographic` | Aplicaciones (Appx) cuyo nombre coincide con '*Holographic*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Holographic*` |  | Sí |  |  |
| `Appx_Maps` | Aplicaciones (Appx) cuyo nombre coincide con '*Maps*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Maps*` |  | Sí |  |  |
| `Appx_Mess` | Aplicaciones (Appx) cuyo nombre coincide con '*Mess*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Mess*` |  | Sí |  |  |
| `Appx_MixedReality` | Aplicaciones (Appx) cuyo nombre coincide con '*MixedReality*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*MixedReality*` |  | Sí |  |  |
| `Appx_Office` | Aplicaciones (Appx) cuyo nombre coincide con '*Office*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Office*` |  | Sí |  |  |
| `Appx_OneConnect` | Aplicaciones (Appx) cuyo nombre coincide con '*OneConnect*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*OneConnect*` |  | Sí |  |  |
| `Appx_OneNote` | Aplicaciones (Appx) cuyo nombre coincide con '*OneNote*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*OneNote*` |  | Sí |  |  |
| `Appx_PPIProjection` | Aplicaciones (Appx) cuyo nombre coincide con '*PPIProjection*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*PPIProjection*` |  | Sí |  |  |
| `Appx_People` | Aplicaciones (Appx) cuyo nombre coincide con '*People*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*People*` |  | Sí |  |  |
| `Appx_Phone` | Aplicaciones (Appx) cuyo nombre coincide con '*Phone*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Phone*` |  | Sí |  |  |
| `Appx_PowerAutomateDesktop` | Aplicaciones (Appx) cuyo nombre coincide con '*PowerAutomateDesktop*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*PowerAutomateDesktop*` |  | Sí |  |  |
| `Appx_Print3D` | Aplicaciones (Appx) cuyo nombre coincide con '*Print3D*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Print3D*` |  | Sí |  |  |
| `Appx_QuickAssist` | Aplicaciones (Appx) cuyo nombre coincide con '*QuickAssist*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*QuickAssist*` |  | Sí |  |  |
| `Appx_Skype` | Aplicaciones (Appx) cuyo nombre coincide con '*Skype*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Skype*` |  | Sí |  |  |
| `Appx_SolitaireCollection` | Aplicaciones (Appx) cuyo nombre coincide con '*SolitaireCollection*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*SolitaireCollection*` |  | Sí |  |  |
| `Appx_SoundRec` | Aplicaciones (Appx) cuyo nombre coincide con '*SoundRec*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*SoundRec*` |  | Sí |  |  |
| `Appx_Sticky` | Aplicaciones (Appx) cuyo nombre coincide con '*Sticky*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Sticky*` |  | Sí |  |  |
| `Appx_Store` | Aplicaciones (Appx) cuyo nombre coincide con '*Store*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Store*` |  | Sí |  |  |
| `Appx_Wallet` | Aplicaciones (Appx) cuyo nombre coincide con '*Wallet*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Wallet*` |  | Sí |  |  |
| `Appx_Xbox` | Aplicaciones (Appx) cuyo nombre coincide con '*Xbox*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Xbox*` |  | Sí |  |  |
| `Appx_Zune` | Aplicaciones (Appx) cuyo nombre coincide con '*Zune*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*Zune*` |  | Sí |  |  |
| `Appx_screensk` | Aplicaciones (Appx) cuyo nombre coincide con '*screensk*': eliminadas | op.exp.2 | Ninguna aplicación que coincida con `*screensk*` |  | Sí |  |  |
| `Capability_HelloFace` | Capacidades de Windows cuyo nombre coincide con '*Hello-Face*': eliminadas | op.exp.2 | Ninguna capacidad que coincida con `*Hello-Face*` |  | Sí |  |  |
| `Capability_MediaPlayer` | Capacidades de Windows cuyo nombre coincide con '*MediaPlayer*': eliminadas | op.exp.2 | Ninguna capacidad que coincida con `*MediaPlayer*` |  | Sí |  |  |
| `Capability_QuickAssist` | Capacidades de Windows cuyo nombre coincide con '*QuickAssist*': eliminadas | op.exp.2 | Ninguna capacidad que coincida con `*QuickAssist*` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_1` | Instalación de dispositivos: identificador permitido n.º 1 (pantalla indirecta de Escritorio remoto) | op.acc.2 | `RdpIdd_IndirectDisplay` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_2` | Instalación de dispositivos: identificador permitido n.º 2 (bus de Escritorio remoto) | op.acc.2 | `ROOT\RDPBUS\0000` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_3` | Instalación de dispositivos: identificador permitido n.º 3 (bus de dispositivos en modo usuario (raíz)) | op.acc.2 | `ROOT\UMBUS` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_4` | Instalación de dispositivos: identificador permitido n.º 4 (bus de dispositivos en modo usuario) | op.acc.2 | `UMB\UMBUS` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_5` | Instalación de dispositivos: identificador permitido n.º 5 (teclado de Escritorio remoto) | op.acc.2 | `TS_INPT\TS_KBD` |  | Sí |  |  |
| `Devices_AllowDeviceIDs_6` | Instalación de dispositivos: identificador permitido n.º 6 (ratón de Escritorio remoto) | op.acc.2 | `TS_INPT\TS_MOU` |  | Sí |  |  |
| `Devices_AllowFormatAndEject` | Dispositivos: permitir formatear y expulsar medios extraíbles | op.acc.2 | `0` | Sí |  |  | Sí |
| `Devices_AllowInstanceIDs_1` | Instalación de dispositivos: entrada n.º 1 de la lista de instancias permitidas (valor de relleno, un espacio) | op.acc.2 | ` ` |  | Sí |  |  |
| `Devices_InstallAllowAdminInstall` | Instalación de dispositivos: permitir que los administradores omitan las restricciones de instalación | op.acc.2 | `1` |  | Sí |  |  |
| `Devices_InstallAllowDeviceIDs` | Instalación de dispositivos: activar la lista de identificadores de dispositivo permitidos | op.acc.2 | `1` |  | Sí |  |  |
| `Devices_InstallAllowInstanceIDs` | Instalación de dispositivos: activar la lista de identificadores de instancia permitidos | op.acc.2 | `1` |  | Sí |  |  |
| `Devices_InstallAllowRemoteRPC` | Instalación de dispositivos: no permitir la instalación remota mediante RPC | op.acc.2 | `0` |  | Sí |  |  |
| `Devices_InstallDenyUnspecified` | Instalación de dispositivos: impedir la instalación de dispositivos no descritos por otras directivas | op.acc.2 | `1` |  | Sí |  |  |
| `Devices_RemovableStorageDenyAll` | Almacenamiento extraíble: denegación de acceso a todas las clases de almacenamiento extraíble | op.acc.2 | `0` |  | Sí |  |  |
| `Devices_RestrictCDROM` | Dispositivos: restringir el acceso al CD-ROM sólo al usuario con sesión iniciada localmente | op.acc.2 | `1` | Sí | Sí | Sí | Sí |
| `Devices_RestrictFloppy` | Dispositivos: restringir el acceso a disquetes sólo al usuario con sesión iniciada localmente | op.acc.2 | `1` | Sí | Sí | Sí | Sí |
| `DomainMember_DisablePasswordChange` | Miembro de dominio: deshabilitar los cambios de contraseña de cuentas de equipo | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `DomainMember_MaximumMachineAccountPwdAge` | Miembro de dominio: duración máxima de contraseña de cuenta de equipo | op.exp.2 | entre `1` y `30` | Sí | Sí | Sí | Sí |
| `Logon_CachedLogonsCount` | Inicio de sesión interactivo: número de inicios de sesión anteriores que se almacenarán en caché (si el controlador de dominio no está disponible) | op.acc.6 | `0` | Sí | Sí | Sí | Sí |
| `Logon_PasswordExpiryWarning` | Inicio de sesión interactivo: pedir al usuario que cambie la contraseña antes de que expire | op.acc.6 | entre `1` y `10` | Sí |  |  | Sí |
| `Logon_RequireDCAuthToUnlock` | Inicio de sesión interactivo: requerir la autenticación del controlador de dominio para desbloquear la estación de trabajo | mp.eq.2 | `1` | Sí | Sí | Sí | Sí |
| `Memory_ClearPageFileAtShutdown` | Apagado: borrar el archivo de paginación de la memoria virtual | op.exp.2 | `1` | Sí | Sí | Sí | Sí |
| `Network_AccessibleSharesAnonymous` | Acceso a redes: recursos compartidos accesibles anónimamente | op.acc.2 | `(ninguno)` | Sí | Sí |  |  |
| `Network_AllowAnonymousSidNameTranslation` | Acceso de red: permitir traducción SID/nombre anónima | op.acc.2 | `0` | Sí | Sí | Sí | Sí |
| `Network_AnonNamedPipes` | Acceso a redes: canalizaciones con nombre accesibles anónimamente | op.acc.2 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `Network_DontAllowAnonEnumSam` | Acceso a redes: no permitir enumeraciones anónimas de cuentas SAM | op.acc.2 | `1` | Sí | Sí | Sí | Sí |
| `Network_DontAllowAnonEnumSamAndShares` | Acceso a redes: no permitir enumeraciones anónimas de cuentas y recursos compartidos SAM | op.acc.2 | `1` | Sí | Sí | Sí | Sí |
| `Network_DontAllowStoredCredsForNetworkAuth` | Acceso a redes: no permitir el almacenamiento de contraseñas y credenciales para la autenticación de la red | op.acc.6 | `1` | Sí | Sí |  |  |
| `Network_EveryoneIncludesAnonymous` | Acceso a redes: permitir la aplicación de los permisos Todos a los usuarios anónimos | op.acc.2 | `0` | Sí | Sí | Sí | Sí |
| `Network_ForceLogoffWhenLogonHoursExpire` | Seguridad de red: forzar el cierre de sesión cuando expire la hora de inicio de sesión | op.acc.4 | `1` | Sí |  |  |  |
| `Network_RemoteRegPaths` | Acceso a redes: rutas del Registro accesibles remotamente | op.acc.2 | `software\microsoft\windows nt\currentversion, system\currentcontrolset\control\productoptions, system\currentcontrolset\control\server applications` | Sí |  |  | Sí |
| `Network_RemoteRegPathsAndSubpaths` | Acceso a redes: rutas y subrutas del Registro accesibles remotamente | op.acc.2 | `Software\Microsoft\OLAP Server, Software\Microsoft\Windows NT\CurrentVersion\Perflib, Software\Microsoft\Windows NT\CurrentVersion\Print, Software\Microsoft\Windows NT\CurrentVersion\Windows, System\CurrentControlSet\Control\ContentIndex, System\CurrentControlSet\Control\Print\Printers, System\CurrentControlSet\Control\Terminal Server, System\CurrentControlSet\Control\Terminal Server\DefaultUserConfiguration, System\CurrentControlSet\Control\Terminal Server\UserConfig, System\CurrentControlSet\Services\CertSvc, System\CurrentControlSet\Services\EventLog, System\CurrentControlSet\Services\SysmonLog, System\CurrentControlSet\Services\WINS` | Sí |  |  | Sí |
| `Network_RestrictAnonPipesAndShares` | Acceso a redes: restringir acceso anónimo a canalizaciones con nombre y recursos compartidos | op.acc.2 | `1` | Sí | Sí | Sí | Sí |
| `Network_SharingSecurityModel` | Acceso a redes: modelo de seguridad y uso compartido para cuentas locales | op.acc.2 | `0` | Sí | Sí | Sí | Sí |
| `OptionalFeatures_Minimal` | Características opcionales de Windows: solo las de la lista de la guía | op.exp.2 | Solo habilitadas: `Client-DeviceLockdown`, `Client-KeyboardFilter`, `Client-UnifiedWriteFilter`, `Windows-Defender-ApplicationGuard`, `WorkFolders-Client`, `SmbDirect`, `MSRDC-Infrastructure`, `SearchEngine-Client-Package`, `Windows-Defender-Default-Definitions`, `Printing-PrintToPDFServices-Features`, `MicrosoftWindowsPowerShellV2Root`, `MicrosoftWindowsPowerShellV2`, `NetFx4-AdvSrvs`, `Internet-Explorer-Optional-amd64` |  | Sí |  |  |
| `RecoveryConsole_AdminAutoLogon` | Consola de recuperación: permitir el inicio de sesión administrativo automático | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `RecoveryConsole_AllowFloppyAndAllDrives` | Consola de recuperación: permitir la copia de disquetes y el acceso a todas las unidades y carpetas | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `Shutdown_AllowWithoutLogon` | Apagado: permitir apagar el sistema sin tener que iniciar sesión | op.exp.2 | `0` | Sí | Sí | Sí | Sí |
| `System_OptionalSubsystems` | Configuración del sistema: subsistemas opcionales | op.exp.2 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `System_StrengthenDefaultSystemObjects` | Objetos de sistema: reforzar los permisos predeterminados de los objetos internos del sistema (por ejemplo, vínculos simbólicos) | op.exp.2 | `1` | Sí | Sí | Sí | Sí |
| `UserRights_AccessFromNetwork` | Tener acceso a este equipo desde la red | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545` | Sí | Sí | Sí | Sí |
| `UserRights_ActAsPartOfOS` | Actuar como parte del sistema operativo | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_AddWorkstationsToDomain` | Agregar estaciones de trabajo al dominio | op.acc.4 | `*S-1-5-32-544` | Sí | Sí (propio) | Sí (propio) | Sí |
| `UserRights_AllowLocalLogon` | Permitir el inicio de sesión local | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545, *S-1-5-32-551` | Sí |  |  | Sí |
| `UserRights_AllowRDP` | Permitir inicio de sesión a través de Servicios de Escritorio remoto | op.acc.4 | `(ninguno)` | Sí |  |  | Sí |
| `UserRights_AssignPrimaryToken` | Reemplazar un símbolo (token) de nivel de proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20` | Sí | Sí | Sí | Sí |
| `UserRights_BackupFilesAndDirs` | Hacer copias de seguridad de archivos y directorios | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-551` | Sí | Sí | Sí | Sí |
| `UserRights_ChangeNotify` | Omitir comprobación de recorrido | op.acc.4 | `*S-1-5-11, *S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ChangeSystemTime` | Cambiar la hora del sistema | op.exp.8 | `*S-1-5-19, *S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ChangeTimeZone` | Cambiar la zona horaria | op.acc.4 | `*S-1-5-19, *S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_CreateGlobal` | Crear objetos globales | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544, *S-1-5-6` | Sí | Sí | Sí | Sí |
| `UserRights_CreatePagefile` | Crear un archivo de paginación | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_CreatePermanentObjects` | Crear objetos compartidos permanentes | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_CreateSymlinks` | Crear vínculos simbólicos | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_CreateToken` | Crear un objeto símbolo (token) | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_DebugPrograms` | Depurar programas | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_DelegateSessionUserImpersonate` | Obtener un token de suplantación para otro usuario en la misma sesión | op.acc.4 | `*S-1-5-32-544` |  | Sí |  |  |
| `UserRights_DenyBatch` | Denegar el inicio de sesión como trabajo por lotes | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí | Sí |
| `UserRights_DenyFromNetwork` | Denegar el acceso a este equipo desde la red | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí | Sí |
| `UserRights_DenyLocalLogon` | Denegar el inicio de sesión local | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí | Sí |
| `UserRights_DenyRDP` | Denegar inicio de sesión a través de Servicios de Escritorio remoto | op.acc.4 | `*S-1-1-0` | Sí | Sí | Sí | Sí |
| `UserRights_DenyService` | Denegar el inicio de sesión como servicio | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí | Sí |
| `UserRights_EnableDelegation` | Habilitar confianza con el equipo y las cuentas de usuario para delegación | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_GenerateSecurityAudits` | Generar auditorías de seguridad | op.exp.8 | `*S-1-5-19, *S-1-5-20` | Sí | Sí | Sí | Sí |
| `UserRights_Impersonate` | Suplantar a un cliente tras la autenticación | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544, *S-1-5-6` | Sí | Sí | Sí | Sí |
| `UserRights_IncreaseBasePriority` | Aumentar prioridad de programación | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_IncreaseQuota` | Ajustar las cuotas de memoria para un proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_IncreaseWorkingSet` | Aumentar el espacio de trabajo de un proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_LoadUnloadDrivers` | Cargar y descargar controladores de dispositivo | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_LockPages` | Bloquear páginas en la memoria | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_LogonAsBatch` | Iniciar sesión como proceso por lotes | op.acc.4 | `(ninguno)` | Sí |  |  | Sí |
| `UserRights_LogonAsService` | Iniciar sesión como servicio | op.acc.4 | `(ninguno)` | Sí |  |  | Sí |
| `UserRights_ManageAuditSecurityLog` | Administrar registro de seguridad y auditoría | op.exp.8 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ManageVolume` | Realizar tareas de mantenimiento del volumen | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ModifyFirmwareEnv` | Modificar valores de entorno firmware | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ModifyObjectLabel` | Modificar la etiqueta de un objeto | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_ProfileSingleProcess` | Generar perfiles de un solo proceso | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_ProfileSystemPerformance` | Generar perfiles de rendimiento del sistema | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_RemoteShutdown` | Forzar cierre desde un sistema remoto | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_RestoreFilesAndDirs` | Restaurar archivos y directorios | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-551` | Sí | Sí | Sí | Sí |
| `UserRights_Shutdown` | Apagar el sistema | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545` | Sí | Sí | Sí | Sí |
| `UserRights_SyncDirectoryServiceData` | Sincronizar los datos del servicio de directorio | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_TakeOwnership` | Tomar posesión de archivos y otros objetos | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |
| `UserRights_TrustedCredManAccess` | Obtener acceso al administrador de credenciales como un llamador de confianza | op.acc.4 | `(ninguno)` | Sí | Sí | Sí | Sí |
| `UserRights_Undock` | Quitar equipo de la estación de acoplamiento | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí | Sí |

- `UserRights_AddWorkstationsToDomain`: el perfil ENS_599AB25 usa su propio archivo, con el valor esperado `(ninguno)`.
- `UserRights_AddWorkstationsToDomain`: el perfil Media_Estandar usa su propio archivo, con el valor esperado `(ninguno)`.

## OP_EXP_5

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Firewall` | Firewall | mp.com.1 | Comprobación propia (ver el archivo) | Sí |  | Sí | Sí |
| `Update_Level` | Nivel de actualización | op.exp.4 | Comprobación propia (ver el archivo) | Sí |  | Sí | Sí |
| `WU_AU_AUOptions` | Windows Update: modo de las actualizaciones automáticas (descarga e instalación programada) | op.exp.4 | `4` |  | Sí |  |  |
| `WU_AU_AllowMUUpdateService` | Windows Update: recibir también actualizaciones de otros productos de Microsoft | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_AutoInstallMinorUpdates` | Windows Update: instalar de inmediato las actualizaciones menores | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_AutomaticMaintenanceEnabled` | Windows Update: instalar las actualizaciones durante el mantenimiento automático | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_IncludeRecommendedUpdates` | Windows Update: incluir las actualizaciones recomendadas en las automáticas | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_NoAutoRebootWithLoggedOnUsers` | Windows Update: no reiniciar automáticamente con usuarios conectados | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_NoAutoUpdate` | Windows Update: mantener activadas las actualizaciones automáticas | op.exp.4 | `0` |  | Sí |  |  |
| `WU_AU_ScheduledInstallDay` | Windows Update: día de la instalación programada | op.exp.4 | `2` |  | Sí |  |  |
| `WU_AU_ScheduledInstallSecondWeek` | Windows Update: instalar en la segunda semana del mes | op.exp.4 | `1` |  | Sí |  |  |
| `WU_AU_ScheduledInstallTime` | Windows Update: hora de la instalación programada | op.exp.4 | `4` |  | Sí |  |  |
| `WU_DeferFeatureUpdates` | Windows Update: aplazar las actualizaciones de características | op.exp.4 | `1` |  | Sí |  |  |
| `WU_DeferFeatureUpdatesPeriodInDays` | Windows Update: días de aplazamiento de las actualizaciones de características | op.exp.4 | `365` |  | Sí |  |  |
| `WU_DeferQualityUpdates` | Windows Update: aplazar las actualizaciones de calidad | op.exp.4 | `1` |  | Sí |  |  |
| `WU_DeferQualityUpdatesPeriodInDays` | Windows Update: días de aplazamiento de las actualizaciones de calidad | op.exp.4 | `30` |  | Sí |  |  |
| `WU_ManagePreviewBuilds` | Windows Update: control de las compilaciones preliminares (Insider) | op.exp.4 | `1` |  | Sí |  |  |
| `WU_SetDisableUXWUAccess` | Windows Update: no impedir a los usuarios el acceso a las funciones de Windows Update | op.exp.4 | `0` |  | Sí |  |  |

## OP_EXP_6

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Antivirus` | Antivirus | op.exp.6 | Comprobación propia (ver el archivo) | Sí |  | Sí | Sí |
| `Defender_CFA_AllowedApplicationsList` | Defender: usar la lista propia de aplicaciones permitidas del acceso controlado a carpetas | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_CFA_Enable` | Defender: activar el acceso controlado a carpetas | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_CFA_ProtectedFoldersList` | Defender: usar la lista propia de carpetas protegidas del acceso controlado a carpetas | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_DisableAntiSpyware` | Defender: no desactivar el antivirus de Microsoft Defender | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_DisableAutoExclusions` | Defender: desactivar las exclusiones automáticas | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_DisableRoutinelyTakingAction` | Defender: actuar automáticamente ante las amenazas detectadas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_NIS_DisableDatagramProcessing` | Defender: procesamiento de datagramas UDP en la inspección de red | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_NIS_DisableProtocolRecognition` | Defender: mantener el reconocimiento de protocolos (inspección de red) | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_NIS_DisableSignatureRetirement` | Defender: mantener la retirada de definiciones de la inspección de red | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_NetworkProtection` | Defender: protección de red en modo bloqueo | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_PUAProtection` | Defender: bloquear aplicaciones potencialmente no deseadas | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_RTP_DisableBehaviorMonitoring` | Defender: mantener activa la supervisión de comportamiento | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableIOAVProtection` | Defender: analizar los archivos descargados y adjuntos | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableOnAccessProtection` | Defender: supervisar la actividad de archivos y programas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableRawWriteNotification` | Defender: mantener las notificaciones de escritura directa en disco | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableRealtimeMonitoring` | Defender: mantener activa la protección en tiempo real | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableScanOnRealtimeEnable` | Defender: analizar procesos al activar la protección en tiempo real | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_DisableScriptScanning` | Defender: analizar scripts | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_IOAVMaxSize` | Defender: tamaño máximo de descargas y adjuntos analizados | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_LocalOverrideBehaviorMonitoring` | Defender: no permitir invalidar localmente la supervisión de comportamiento | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_LocalOverrideIOAVProtection` | Defender: no permitir invalidar localmente el análisis de descargas y adjuntos | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_LocalOverrideOnAccessProtection` | Defender: no permitir invalidar localmente la supervisión de archivos y programas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_LocalOverrideRealtimeMonitoring` | Defender: no permitir invalidar localmente la protección en tiempo real | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_LocalOverrideScanDirection` | Defender: no permitir invalidar localmente la dirección del análisis en tiempo real | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RTP_RealtimeScanDirection` | Defender: analizar archivos entrantes y salientes en tiempo real | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_RandomizeScheduleTaskTimes` | Defender: no aleatorizar la hora de las tareas programadas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_AllowPause` | Defender: no permitir a los usuarios pausar los análisis | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_CheckSignaturesBeforeScan` | Defender: actualizar las firmas antes de un análisis programado | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_Scan_DisableArchiveScanning` | Defender: analizar archivos comprimidos | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_DisableHeuristics` | Defender: mantener activa la detección heurística | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_DisablePackedExeScanning` | Defender: analizar ejecutables empaquetados | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_DisableRemovableDriveScanning` | Defender: analizar las unidades extraíbles en el análisis completo | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_MappedNetworkDrives` | Defender: incluir las unidades de red asignadas en el análisis completo | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Scan_QuickScanInterval` | Defender: intervalo en horas entre análisis rápidos | op.exp.6 | `24` |  | Sí |  |  |
| `Defender_Scan_ScanParameters` | Defender: tipo de análisis programado | op.exp.6 | `2` |  | Sí |  |  |
| `Defender_Scan_ScheduleDay` | Defender: día del análisis programado | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_Scan_ScheduleQuickScanTime` | Defender: hora del análisis rápido diario | op.exp.6 | `60` |  | Sí |  |  |
| `Defender_Scan_ScheduleTime` | Defender: hora del análisis programado | op.exp.6 | `120` |  | Sí |  |  |
| `Defender_ServiceKeepAlive` | Defender: mantener el servicio antimalware siempre en ejecución | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_Sig_ASSignatureDue` | Defender: días máximos de antigüedad de las firmas antispyware | op.exp.6 | `7` |  | Sí |  |  |
| `Defender_Sig_AVSignatureDue` | Defender: días máximos de antigüedad de las firmas antivirus | op.exp.6 | `7` |  | Sí |  |  |
| `Defender_Sig_DisableScanOnUpdate` | Defender: analizar tras actualizar las firmas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Sig_ScheduleDay` | Defender: día de la comprobación programada de firmas | op.exp.6 | `0` |  | Sí |  |  |
| `Defender_Sig_UpdateCatchupInterval` | Defender: días sin actualizar las firmas antes de forzar la actualización | op.exp.6 | `1` |  | Sí |  |  |
| `Defender_Sig_UpdateInterval` | Defender: intervalo en horas entre comprobaciones de firmas | op.exp.6 | `24` |  | Sí |  |  |
| `Defender_Sig_UpdateOnStartUp` | Defender: buscar firmas nuevas al iniciar el equipo | op.exp.6 | `1` |  | Sí |  |  |

## OP_EXP_8

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Audit_AccountLockout` | Auditoría: Bloqueo de cuentas | op.exp.8 | Errores |  | Sí |  |  |
| `Audit_AccountLogonEvents` | Auditar eventos de inicio de sesión de cuenta | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_AccountManagement` | Auditar la administración de cuentas | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_AuditPolicyChange` | Auditoría: Cambio de directiva de auditoría | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_AuthenticationPolicyChange` | Auditoría: Cambio de directiva de autenticación | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_CredentialValidation` | Auditoría: Validación de credenciales | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_DetailedFileShare` | Auditoría: Recurso compartido de archivos detallado | op.exp.8 | Errores |  | Sí |  |  |
| `Audit_DirectoryServiceAccess` | Auditar el acceso al servicio de directorio | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_FileShare` | Auditoría: Recurso compartido de archivos | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_ForceSubcategoryOverride` | Auditoría: la configuración de auditoría por subcategorías prevalece sobre la de categorías heredada | op.exp.8 | `1` |  | Sí |  |  |
| `Audit_GlobalSystemObjects` | Auditoría: auditar el acceso de objetos globales del sistema (deshabilitado) | op.exp.8 | `0` |  | Sí |  |  |
| `Audit_GroupMembership` | Auditoría: Pertenencia a grupos | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_Logon` | Auditoría: Inicio de sesión | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_LogonEvents` | Auditar eventos de inicio de sesión | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_MPSSVCRuleLevelPolicyChange` | Auditoría: Cambio de directiva de nivel de reglas MPSSVC | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_ObjectAccess` | Auditar el acceso a objetos | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_OtherLogonLogoffEvents` | Auditoría: Otros eventos de inicio y cierre de sesión | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_OtherObjectAccessEvents` | Auditoría: Otros eventos de acceso a objetos | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_OtherPolicyChangeEvents` | Auditoría: Otros eventos de cambio de directiva | op.exp.8 | Errores |  | Sí |  |  |
| `Audit_OtherSystemEvents` | Auditoría: Otros eventos del sistema | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_PlugAndPlayEvents` | Auditoría: Actividad PNP | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_PolicyChange` | Auditar el cambio de directivas | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_PrivilegeUse` | Auditar el uso de privilegios | op.exp.8 | `3` | Sí |  | Sí | Sí |
| `Audit_ProcessCreation` | Auditoría: Creación de procesos | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_ProcessTracking` | Auditar el seguimiento de procesos | op.exp.8 | `0` | Sí |  | Sí | Sí |
| `Audit_RemovableStorage` | Auditoría: Almacenamiento extraíble | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_SecurityGroupManagement` | Auditoría: Administración de grupos de seguridad | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_SecurityStateChange` | Auditoría: Cambio de estado de seguridad | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_SecuritySystemExtension` | Auditoría: Extensión del sistema de seguridad | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_SensitivePrivilegeUse` | Auditoría: Uso de privilegios confidenciales | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_SpecialLogon` | Auditoría: Inicio de sesión especial | op.exp.8 | Aciertos |  | Sí |  |  |
| `Audit_SystemEvents` | Auditar eventos del sistema | op.exp.8 | `1` (se aceptan `1`, `3`) | Sí |  | Sí | Sí |
| `Audit_SystemIntegrity` | Auditoría: Integridad del sistema | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `Audit_UserAccountManagement` | Auditoría: Administración de cuentas de usuario | op.exp.8 | Aciertos y errores |  | Sí |  |  |
| `PowerShell_ModuleLogging` | PowerShell: activar el registro de módulos | op.exp.8 | `1` |  | Sí |  |  |
| `PowerShell_ModuleLoggingNames` | PowerShell: registrar la ejecución de todos los módulos | op.exp.8 | `*` |  | Sí |  |  |
| `PowerShell_ScriptBlockLogging` | PowerShell: activar el registro de bloques de script | op.exp.8 | `1` |  | Sí |  |  |

## SVCS

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | ENS_599AB25 | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|:---:|
| `Service_AJRouter` | Servicio de enrutador de AllJoyn (AJRouter) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_AarSvc_Template` | Plantilla del servicio por usuario: Agent Activation Runtime (asistentes de voz) (AarSvc) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_AppReadiness` | Preparación de aplicaciones (AppReadiness) | op.exp.4 | Inicio `Manual` |  | Sí |  |  |
| `Service_BDESVC` | Servicio Cifrado de unidad BitLocker (BDESVC) | mp.si.2 | Inicio `Manual` |  | Sí |  |  |
| `Service_BITS` | Servicio de transferencia inteligente en segundo plano (BITS) | op.exp.4 | Inicio `Manual` | Sí | Sí | Sí | Sí |
| `Service_BTAGService` | Servicio de puerta de enlace de audio de Bluetooth (BTAGService) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_BcastDVRUserService_Template` | Plantilla del servicio por usuario: Difusión y Game DVR (BcastDVRUserService) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_BluetoothUserService_Template` | Plantilla del servicio por usuario: Soporte técnico de usuario de Bluetooth (BluetoothUserService) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_BthAvctpSvc` | Servicio AVCTP (BthAvctpSvc) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_CDPSvc` | Servicio de plataforma de dispositivos conectados (CDPSvc) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_CDPUserSvc_Template` | Plantilla del servicio por usuario: Plataforma de dispositivos conectados (CDPUserSvc) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_CaptureService_Template` | Plantilla del servicio por usuario: Captura de pantalla (OneCore) (CaptureService) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_CertPropSvc` | Propagación de certificados (CertPropSvc) | op.acc.6 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_ConsentUxUserSvc_Template` | Plantilla del servicio por usuario: ConsentUX (emparejamiento de dispositivos) (ConsentUxUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_CredentialEnrollmentManagerUserSvc_Template` | Plantilla del servicio por usuario: Administrador de inscripción de credenciales (CredentialEnrollmentManagerUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_CscService` | Archivos sin conexión (CscService) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_DPS` | Servicio de directivas de diagnóstico (DPS) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_DeviceAssociationBrokerSvc_Template` | Plantilla del servicio por usuario: Agente de asociación de dispositivos (DeviceAssociationBrokerSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_DeviceAssociationService` | Servicio de asociación de dispositivos (DeviceAssociationService) | op.exp.2 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_DevicePickerUserSvc_Template` | Plantilla del servicio por usuario: Selector de dispositivos (DevicePickerUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_DevicesFlowUserSvc_Template` | Plantilla del servicio por usuario: Flujo de dispositivos (DevicesFlowUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_DoSvc` | Optimización de distribución (DoSvc) | op.exp.4 | Inicio `Automatic` | Sí |  |  |  |
| `Service_FDResPub` | Publicación de recurso de detección de función (FDResPub) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_FontCache` | Servicio de caché de fuentes de Windows (FontCache) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_FrameServer` | Servicio FrameServer de la Cámara de Windows (FrameServer) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_HvHost` | Servicio de host HV (HvHost) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_IKEEXT` | Módulos de creación de claves de IPsec para IKE y AuthIP (IKEEXT) | op.exp.2 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_InventorySvc` | Servicio de inventario y compatibilidad de proveedores (InventorySvc) | op.exp.2 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_KeyIso` | Aislamiento de claves CNG (KeyIso) | op.exp.10 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_MapsBroker` | Administrador de mapas descargados (MapsBroker) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_MessagingService_Template` | Plantilla del servicio por usuario: Mensajería (SMS) (MessagingService) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_MicrosoftEdgeElevationService` | Microsoft Edge Elevation Service (MicrosoftEdgeElevationService) (MicrosoftEdgeElevationService) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_MixedRealityOpenXRSvc` | Servicio OpenXR de Windows Mixed Reality (MixedRealityOpenXRSvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_MsKeyboardFilter` | Filtro de teclado de Microsoft (MsKeyboardFilter) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_NPSMSvc_Template` | Plantilla del servicio por usuario: Administrador de sesiones multimedia en reproducción (NPSMSvc) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_NetSetupSvc` | Servicio de configuración de red (NetSetupSvc) | op.exp.4 | Inicio `Manual` |  | Sí |  |  |
| `Service_NetTcpPortSharing` | Uso compartido de puertos Net.Tcp (NetTcpPortSharing) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_Netlogon` | Net Logon (Netlogon) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_NlaSvc` | Reconocimiento de ubicación de red (NlaSvc) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_OneSyncSvc_Template` | Plantilla del servicio por usuario: Sincronización de cuentas y datos (OneSyncSvc) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_P9RdrService_Template` | Plantilla del servicio por usuario: Redirector Plan 9 (archivos de WSL) (P9RdrService) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_PenService_Template` | Plantilla del servicio por usuario: Lápiz (PenService) | op.exp.2 | `4` (solo si existe la clave) |  | Sí |  |  |
| `Service_PhoneSvc` | Servicio telefónico (PhoneSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_PimIndexMaintenanceSvc_Template` | Plantilla del servicio por usuario: Datos de contactos (PimIndexMaintenanceSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_PlugPlay` | Plug and Play (PlugPlay) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_PrintWorkflowUserSvc_Template` | Plantilla del servicio por usuario: Flujo de trabajo de impresión (PrintWorkflowUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_QWAVE` | Experiencia de calidad de audio y vídeo de Windows (qWave) (QWAVE) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_RasMan` | Administrador de conexiones de acceso remoto (RasMan) | op.acc.4 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_RemoteAccess` | Enrutamiento y acceso remoto (RemoteAccess) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_RemoteRegistry` | Registro remoto (RemoteRegistry) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_RetailDemo` | Servicio de prueba comercial (RetailDemo) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_RmSvc` | Servicio de administración de radio (RmSvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_SCPolicySvc` | Directiva de extracción de tarjetas inteligentes (SCPolicySvc) | mp.eq.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_SCardSvr` | Tarjeta inteligente (SCardSvr) | op.acc.6 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_SEMgrSvc` | Administrador de pagos y NFC/SE (SEMgrSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_SNMPTrap` | Captura de SNMP (SNMPTrap) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_SSDPSRV` | Detección SSDP (SSDPSRV) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_ScDeviceEnum` | Servicio de enumeración de dispositivos de tarjeta inteligente (ScDeviceEnum) | op.acc.6 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_SecurityHealthService` | Servicio de Seguridad de Windows (SecurityHealthService) | op.exp.6 | Inicio `Manual` |  | Sí |  |  |
| `Service_SessionEnv` | Configuración de Escritorio remoto (SessionEnv) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_SharedAccess` | Conexión compartida a Internet (ICS) (SharedAccess) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_SharedRealitySvc` | Servicio de datos espacial (SharedRealitySvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_ShellHWDetection` | Detección de hardware shell (ShellHWDetection) | op.exp.2 | Inicio `Disabled` | Sí | Sí (propio) | Sí | Sí |
| `Service_SmsRouter` | Servicio enrutador de SMS de Microsoft Windows. (SmsRouter) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_StiSvc` | Adquisición de imágenes de Windows (WIA) (StiSvc) | op.exp.2 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_StorSvc` | Servicio de almacenamiento (StorSvc) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_TapiSrv` | Telefonía (TapiSrv) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_TermService` | Servicios de Escritorio remoto (TermService) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_TextInputManagementService` | Servicio de administración de entrada de texto (TextInputManagementService) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_Themes` | Temas (Themes) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_TokenBroker` | Administrador de cuentas web (TokenBroker) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_TroubleshootingSvc` | Servicio de solución de problemas recomendado (TroubleshootingSvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_TrustedInstaller` | Instalador de módulos de Windows (TrustedInstaller) | op.exp.4 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_UdkUserSvc_Template` | Plantilla del servicio por usuario: Udk (componentes del shell) (UdkUserSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_UevAgentService` | Virtualización de la experiencia de usuario (UevAgentService) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_UmRdpService` | Redirector de puerto en modo usuario de Servicios de Escritorio remoto (UmRdpService) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_UnistoreSvc_Template` | Plantilla del servicio por usuario: Almacenamiento de datos de usuario (UnistoreSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_UserDataSvc_Template` | Plantilla del servicio por usuario: Acceso a datos de usuario (UserDataSvc) | op.exp.2 | `3` (solo si existe la clave) |  | Sí |  |  |
| `Service_UsoSvc` | Servicio orquestador de actualizaciones (UsoSvc) | op.exp.4 | Inicio `Automatic` | Sí | Sí (propio) | Sí | Sí |
| `Service_W32Time` | Hora de Windows (W32Time) | op.exp.8 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_WMPNetworkSvc` | Servicio de uso compartido de red del Reproductor de Windows Media (WMPNetworkSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_WPDBusEnum` | Enumerador de bus de dispositivos portátiles (WPDBusEnum) | op.acc.2 | Inicio `Manual` |  | Sí |  |  |
| `Service_WSearch` | Windows Search (WSearch) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_WdiServiceHost` | Host del servicio de diagnóstico (WdiServiceHost) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_WdiSystemHost` | Host de sistema de diagnóstico (WdiSystemHost) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_WerSvc` | Servicio Informe de errores de Windows (WerSvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_WinRM` | Administración remota de Windows (WS-Management) (WinRM) | op.acc.4 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_WpnService` | Servicio del sistema de notificaciones de inserción de Windows (WpnService) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_WpnUserService_Template` | Plantilla del servicio por usuario: Notificaciones de inserción de Windows (WpnUserService) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_WwanSvc` | Configuración automática de WWAN (WwanSvc) | op.exp.2 | Inicio `Disabled` | Sí |  |  | Sí |
| `Service_XblAuthManager` | Administración de autenticación de Xbox Live (XblAuthManager) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_XblGameSave` | Partida guardada en Xbox Live (XblGameSave) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_XboxGipSvc` | Xbox Accessory Management Service (XboxGipSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_XboxNetApiSvc` | Servicio de red de Xbox Live (XboxNetApiSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_autotimesvc` | Hora de la red de telefonía móvil (autotimesvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_bthserv` | Servicio de compatibilidad con Bluetooth (bthserv) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_camsvc` | Servicio Administrador de funcionalidad de acceso (camsvc) | op.exp.2 | Inicio `Manual` | Sí |  | Sí | Sí |
| `Service_cbdhsvc_Template` | Plantilla del servicio por usuario: Portapapeles (cbdhsvc) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_cloudidsvc` | Servicio de identidad en la nube de Microsoft (cloudidsvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí |  | Sí |
| `Service_diagsvc` | Diagnostic Execution Service (diagsvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_dmwappushservice` | Servicio de enrutamiento de mensajes de inserción del Protocolo de aplicación inalámbrica (WAP) de administración de dispositivos (dmwappushservice) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_edgeupdate` | Microsoft Edge Update Service (edgeupdate) (edgeupdate) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_edgeupdatem` | Microsoft Edge Update Service (edgeupdatem) (edgeupdatem) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_fdPHost` | Host de proveedor de detección de función (fdPHost) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_fhsvc` | Servicio de historial de archivos (fhsvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_icssvc` | Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_lfsvc` | Servicio de geolocalización (lfsvc) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_perceptionsimulation` | Servicio de simulación de percepción de Windows (perceptionsimulation) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_seclogon` | Inicio de sesión secundario (seclogon) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_shpamsvc` | Administrador de cuentas de PC compartido (shpamsvc) | op.exp.2 | Inicio `Disabled` |  | Sí |  |  |
| `Service_spectrum` | Servicio de percepción de Windows (spectrum) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_ssh-agent` | OpenSSH Authentication Agent (ssh-agent) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_upnphost` | Dispositivo host de UPnP (upnphost) | op.exp.2 | Inicio `Automatic` | Sí |  | Sí | Sí |
| `Service_vmicguestinterface` | Interfaz de servicio invitado de Hyper-V (vmicguestinterface) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmicheartbeat` | Servicio de latido de Hyper-V (vmicheartbeat) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmickvpexchange` | Servicio de intercambio de datos de Hyper-V (vmickvpexchange) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmicrdv` | Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmicshutdown` | Servicio de cierre de invitado de Hyper-V (vmicshutdown) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmictimesync` | Servicio de sincronización de hora de Hyper-V (vmictimesync) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmicvmsession` | Servicio PowerShell Direct de Hyper-V (vmicvmsession) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_vmicvss` | Solicitante de instantáneas de volumen de Hyper-V (vmicvss) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_wcncsvc` | Registrador de configuración de Windows Connect Now (wcncsvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_webthreatdefusersvc_Template` | Plantilla del servicio por usuario: Protección contra amenazas web (webthreatdefusersvc) | op.exp.2 | `2` (solo si existe la clave) |  | Sí |  |  |
| `Service_wercplsupport` | Soporte técnico del panel de control Informes de problemas (wercplsupport) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí | Sí |
| `Service_wlidsvc` | Ayudante para el inicio de sesión de cuenta Microsoft (wlidsvc) | op.exp.2 | Inicio `Disabled` | Sí |  |  | Sí |
| `Service_workfolderssvc` | Carpetas de trabajo (workfolderssvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí | Sí |
| `Service_wuauserv` | Windows Update (wuauserv) | op.exp.4 | Inicio `Manual` |  | Sí |  |  |

- `Service_ShellHWDetection`: el perfil ENS_599AB25 usa su propio archivo, con el valor esperado Inicio `Automatic`.
- `Service_UsoSvc`: el perfil ENS_599AB25 usa su propio archivo, con el valor esperado Inicio `Manual`.
