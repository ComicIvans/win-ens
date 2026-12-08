# Políticas por perfil

> Documento generado con `tools/Update-PolicyTable.ps1` a partir del catálogo (`Policies/`) y de los perfiles (`Profiles/`). No lo edites a mano: los tests comprueban que está al día.

Cada política se define una vez en el catálogo. La columna de cada perfil indica si la aplica. El valor esperado es el del catálogo; si un perfil lo sustituye por su propio archivo, se indica debajo de la tabla del grupo. Las carpetas siguen la numeración heredada de CLARA, y la medida del ENS es la del anexo II del RD 311/2022 (ver [Medidas del ENS](../README.md#medidas-del-ens)).

| Perfil | Guía | Categoría | Información | Políticas |
|---|---|---|---|---:|
| Alta_UsoOficial | CCN-STIC-599AB23 | ALTA | Uso Oficial | 243 |
| Media_Estandar | CCN-STIC-599AB23 | MEDIA | Estándar | 216 |
| Media_UsoOficial | CCN-STIC-599AB23 | MEDIA | Uso Oficial | 231 |

## MP_COM_3

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `DomainMember_RequireSignOrSeal` | Miembro de dominio: cifrar o firmar digitalmente datos de un canal seguro (siempre) | mp.com.3 | `1` | Sí | Sí | Sí |
| `DomainMember_RequireStrongKey` | Miembro de dominio: requerir clave de sesión segura (Windows 2000 o posterior) | mp.com.3 | `1` | Sí | Sí | Sí |
| `DomainMember_SealWhenPossible` | Miembro de dominio: cifrar digitalmente datos de un canal seguro (cuando sea posible) | mp.com.2 | `1` | Sí | Sí | Sí |
| `DomainMember_SignWhenPossible` | Miembro de dominio: firmar digitalmente datos de un canal seguro (cuando sea posible) | mp.com.3 | `1` | Sí | Sí | Sí |
| `NetClient_SendPlaintextTo3rdPartySMB` | Cliente de redes de Microsoft: enviar contraseña sin cifrar a servidores SMB de terceros | mp.com.2 | `0` | Sí | Sí | Sí |
| `NetClient_SignAlways` | Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (siempre) | mp.com.3 | `1` | Sí | Sí | Sí |
| `NetClient_SignIfServerAgrees` | Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (si el servidor lo permite) | mp.com.3 | `1` | Sí | Sí | Sí |
| `NetSec_LDAPClientSigning` | Seguridad de red: requisitos de firma de cliente LDAP | mp.com.3 | `1` (se aceptan `1`, `2`) | Sí | Sí | Sí |
| `NetSec_LMCompatibilityLevel` | Seguridad de red: nivel de autenticación de LAN Manager | mp.com.3 | `5` | Sí | Sí | Sí |
| `NetSec_MinClientSessionSecurity` | Seguridad de red: seguridad de sesión mínima para clientes NTLM basados en SSP (incluida RPC segura) | mp.com.3 | `537395200` | Sí |  |  |
| `NetSec_MinServerSessionSecurity` | Seguridad de red: seguridad de sesión mínima para servidores NTLM basados en SSP (incluida RPC segura) | mp.com.3 | `537395200` | Sí |  |  |
| `NetSec_RestrictNTLM_AuditInDomain` | Seguridad de red: restringir NTLM: auditar la autenticación NTLM en este dominio | op.exp.8 | `7` | Sí | Sí | Sí |
| `NetSec_RestrictNTLM_AuditIncoming` | Seguridad de red: restringir NTLM: auditar el tráfico NTLM entrante | op.exp.8 | `2` | Sí | Sí | Sí |
| `NetSec_RestrictNTLM_AuthInDomain` | Seguridad de red: restringir NTLM: autenticación NTLM en este dominio | mp.com.3 | `1` (se aceptan `1`, `3`, `5`, `7`) | Sí |  |  |
| `NetSec_RestrictNTLM_Incoming` | Seguridad de red: restringir NTLM: tráfico NTLM entrante | mp.com.3 | `1` (se aceptan `1`, `2`) | Sí |  |  |
| `NetServer_ForceLogoff` | Servidor de red Microsoft: desconectar a los clientes cuando expire el tiempo de inicio de sesión | op.acc.4 | `1` | Sí |  | Sí |
| `NetServer_SMB_SignAlways` | Servidor de red Microsoft: firmar digitalmente las comunicaciones (siempre) | mp.com.3 | `1` | Sí |  |  |
| `NetServer_SPNTargetNameValidation` | Servidor de red Microsoft: nivel de validación de nombres de destino SPN del servidor | mp.com.3 | `2` | Sí | Sí | Sí |
| `NetServer_SignIfClientAgrees` | Servidor de red Microsoft: firmar digitalmente las comunicaciones (si el cliente lo permite) | mp.com.3 | `1` | Sí | Sí | Sí |

## MP_EQ_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Logon_DisableCAD` | Inicio de sesión interactivo: no requerir Ctrl+Alt+Supr | op.acc.6 | `0` | Sí | Sí | Sí |
| `Logon_DontDisplayLastUserName` | Inicio de sesión interactivo: no mostrar el último nombre de usuario | op.acc.6 | `1` | Sí | Sí | Sí |
| `Logon_DontDisplayLockedUserId` | Inicio de sesión interactivo: mostrar información de usuario cuando se bloquee la sesión | op.acc.6 | `3` | Sí | Sí | Sí |
| `Logon_InactivityTimeoutSecs` | Inicio de sesión interactivo: límite de inactividad del equipo | mp.eq.2 | entre `1` y `600` | Sí | Sí | Sí |
| `Logon_LegalNoticeCaption` | Inicio de sesión interactivo: título del mensaje legal | op.acc.6 | Cualquier texto no vacío (si no hay ninguno, `AVISO LEGAL`) | Sí | Sí | Sí |
| `Logon_LegalNoticeText` | Inicio de sesión interactivo: texto del mensaje legal | op.acc.6 | Cualquier texto no vacío (si no hay ninguno, se escribe uno genérico) | Sí | Sí | Sí |
| `Screensaver_Enable` | Configuración de usuario/Panel de control/Personalización/Habilitar protector de pantalla | mp.eq.2 | `1` | Sí |  | Sí |
| `Screensaver_PasswordProtect` | Configuración de usuario/Panel de control/Personalización/Proteger el protector de pantalla mediante contraseña | mp.eq.2 | `1` | Sí |  | Sí |

## OP_ACC_4

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `DC_AllowServerOperatorsScheduleTasks` | Controlador de dominio: permitir a los operadores de servidor programar tareas | op.acc.4 | `0` | Sí |  |  |
| `DC_RefuseMachinePwdChange` | Controlador de dominio: no permitir los cambios de contraseña de cuenta de equipo | op.exp.2 | `0` | Sí | Sí | Sí |
| `UAC_AdminApprovalModeBuiltinAdmin` | Control de cuentas de usuario: Modo de aprobación de administrador para la cuenta predefinida Administrador | op.acc.4 | `1` | Sí | Sí | Sí |
| `UAC_AdminPromptBehavior` | Control de cuentas de usuario: comportamiento de la petición de elevación para los administradores en Modo de aprobación de administrador | op.acc.4 | `2` (se aceptan `1`, `2`) | Sí | Sí | Sí |
| `UAC_EnableInstallerDetection` | Control de cuentas de usuario: detectar instalaciones de aplicaciones y pedir confirmación de elevación | op.acc.4 | `1` | Sí | Sí | Sí |
| `UAC_EnableLUA` | Control de cuentas de usuario: ejecutar todos los administradores en Modo de aprobación de administrador | op.acc.4 | `1` | Sí | Sí | Sí |
| `UAC_EnableVirtualization` | Control de cuentas de usuario: virtualizar los errores de escritura de archivo y de Registro en diferentes ubicaciones por usuario | op.acc.4 | `1` | Sí | Sí | Sí |
| `UAC_SecureDesktopPrompt` | Control de cuentas de usuario: cambiar al escritorio seguro cuando se pida confirmación de elevación | op.acc.4 | `1` | Sí | Sí | Sí |
| `UAC_UIAccessDesktop` | Control de cuentas de usuario: permitir que las aplicaciones UIAccess pidan confirmación de elevación sin usar el escritorio seguro | op.acc.4 | `0` | Sí | Sí | Sí |
| `UAC_UserPromptBehavior` | Control de cuentas de usuario: comportamiento de la petición de elevación para los usuarios estándar | op.acc.4 | `1` (se aceptan `0`, `1`) | Sí | Sí | Sí |

## OP_ACC_5

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Accounts_GuestAccountStatus` | Cuentas: estado de la cuenta de invitado | op.exp.2 | `0` | Sí | Sí | Sí |
| `Accounts_LimitBlankPwdToConsole` | Cuentas: limitar el uso de cuentas locales con contraseña en blanco sólo para iniciar sesión en la consola | op.acc.6 | `1` | Sí | Sí | Sí |
| `Crypto_ForceStrongKeyProtection` | Criptografía de sistema: forzar la protección con claves seguras para las claves de usuario almacenadas en el equipo | op.exp.10 | `2` | Sí | Sí | Sí |
| `DC_LDAPServerSigningRequirements` | Controlador de dominio: requisitos de firma de servidor LDAP | mp.com.3 | `2` | Sí |  |  |
| `Devices_AllowUndockWithoutLogon` | Dispositivos: permitir desacoplamiento sin tener que iniciar sesión | op.exp.2 | `0` | Sí | Sí | Sí |
| `Devices_PreventPrinterDriverInstall` | Dispositivos: impedir que los usuarios instalen controladores de impresora | op.acc.4 | `1` | Sí | Sí | Sí |
| `Logon_SmartCardRemovalBehavior` | Inicio de sesión interactivo: comportamiento de extracción de tarjeta inteligente | mp.eq.2 | `1` (se aceptan `1`, `2`, `3`) | Sí | Sí | Sí |
| `NetSec_AllowLocalSystemNullSessionFallback` | Seguridad de red: permitir retroceso a sesión NULL de LocalSystem | mp.com.3 | `0` | Sí | Sí | Sí |
| `NetSec_AllowPKU2UInternetIdentities` | Seguridad de red: permitir solicitudes de autenticación PKU2U a este equipo para usar identidades en Internet | op.acc.6 | `0` | Sí | Sí | Sí |
| `NetSec_LocalSystemUseComputerIdentityForNTLM` | Seguridad de red: permitir que LocalSystem use la identidad del equipo para NTLM | mp.com.3 | `1` | Sí | Sí | Sí |
| `NetSec_NoLMHash` | Seguridad de red: no almacenar valor de hash de LAN Manager en el próximo cambio de contraseña | op.acc.6 | `1` | Sí | Sí | Sí |
| `Pwd_ExpireEnabled` | Cuentas cuyas contraseñas nunca expiran | op.acc.6 | Comprobación propia (ver el archivo) | Sí | Sí | Sí |
| `Pwd_MaximumPasswordAge` | Vigencia máxima de la contraseña | op.acc.6 | entre `1` y `60` | Sí | Sí | Sí |
| `Pwd_MinimumPasswordAge` | Vigencia mínima de la contraseña | op.acc.6 | `2` o más | Sí | Sí | Sí |
| `Pwd_MinimumPasswordLength` | Longitud mínima de la contraseña | op.acc.6 | `10` o más | Sí | Sí | Sí |
| `Pwd_PasswordComplexity` | La contraseña debe cumplir los requisitos de complejidad | op.acc.6 | `1` | Sí | Sí | Sí |
| `Pwd_PasswordHistorySize` | Exigir historial de contraseñas | op.acc.6 | `24` o más | Sí | Sí | Sí |
| `Pwd_ReversibleEncryption` | Almacenar contraseñas con cifrado reversible | op.acc.6 | `0` | Sí | Sí | Sí |

## OP_ACC_6

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `AccountLockoutDurationResetTime` | Duración de bloqueo de cuenta y restablecimiento del contador | op.acc.6 | Comprobación propia (ver el archivo) | Sí | Sí | Sí |
| `AccountLockoutThreshold` | Umbral de bloqueo de cuenta | op.acc.6 | entre `1` y `5` | Sí | Sí | Sí |
| `Logon_DisplayLastLogonInfo` | Configuración del equipo/Componentes de Windows/Opciones de inicio de sesión de Windows/Mostrar información acerca de inicios de sesión anteriores durante inicio de sesión de usuario | op.acc.6 | `1` | Sí | Sí | Sí |
| `NetServer_AutoDisconnect` | Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender la sesión | op.exp.2 | entre `0` y `15` | Sí |  | Sí |

## OP_EXP_10

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Audit_ShutdownOnAuditFail` | Auditoría: apagar el sistema de inmediato si no se pueden registrar las auditorías de seguridad | op.exp.8 | `1` | Sí |  |  |
| `EventLog_App_MaxSize` | Aplicación: Tamaño máximo del registro | op.exp.8 | `33554432` | Sí | Sí | Sí |
| `EventLog_App_RestrictGuest` | Aplicación: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí |
| `EventLog_App_RetentionMethod` | Aplicación: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí |
| `EventLog_Sec_MaxSize` | Seguridad: Tamaño máximo del registro | op.exp.8 | `167772160` | Sí | Sí | Sí |
| `EventLog_Sec_RestrictGuest` | Seguridad: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí |
| `EventLog_Sec_RetentionMethod` | Seguridad: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí |
| `EventLog_Sys_MaxSize` | Sistema: Tamaño máximo del registro | op.exp.8 | `33554432` | Sí | Sí | Sí |
| `EventLog_Sys_RestrictGuest` | Sistema: Evitar que el grupo de invitados locales tenga acceso al registro | op.exp.8 | `1` | Sí | Sí | Sí |
| `EventLog_Sys_RetentionMethod` | Sistema: Método de retención del registro | op.exp.8 | `0` | Sí | Sí | Sí |

## OP_EXP_2

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Devices_AllowFormatAndEject` | Dispositivos: permitir formatear y expulsar medios extraíbles | op.acc.2 | `0` | Sí |  | Sí |
| `Devices_RestrictCDROM` | Dispositivos: restringir el acceso al CD-ROM sólo al usuario con sesión iniciada localmente | op.acc.2 | `1` | Sí | Sí | Sí |
| `Devices_RestrictFloppy` | Dispositivos: restringir el acceso a disquetes sólo al usuario con sesión iniciada localmente | op.acc.2 | `1` | Sí | Sí | Sí |
| `DomainMember_DisablePasswordChange` | Miembro de dominio: deshabilitar los cambios de contraseña de cuentas de equipo | op.exp.2 | `0` | Sí | Sí | Sí |
| `DomainMember_MaximumMachineAccountPwdAge` | Miembro de dominio: duración máxima de contraseña de cuenta de equipo | op.exp.2 | entre `1` y `30` | Sí | Sí | Sí |
| `Logon_CachedLogonsCount` | Inicio de sesión interactivo: número de inicios de sesión anteriores que se almacenarán en caché (si el controlador de dominio no está disponible) | op.acc.6 | `0` | Sí | Sí | Sí |
| `Logon_PasswordExpiryWarning` | Inicio de sesión interactivo: pedir al usuario que cambie la contraseña antes de que expire | op.acc.6 | entre `1` y `10` | Sí |  | Sí |
| `Logon_RequireDCAuthToUnlock` | Inicio de sesión interactivo: requerir la autenticación del controlador de dominio para desbloquear la estación de trabajo | mp.eq.2 | `1` | Sí | Sí | Sí |
| `Memory_ClearPageFileAtShutdown` | Apagado: borrar el archivo de paginación de la memoria virtual | op.exp.2 | `1` | Sí | Sí | Sí |
| `Network_AccessibleSharesAnonymous` | Acceso a redes: recursos compartidos accesibles anónimamente | op.acc.2 | `(ninguno)` | Sí |  |  |
| `Network_AllowAnonymousSidNameTranslation` | Acceso de red: permitir traducción SID/nombre anónima | op.acc.2 | `0` | Sí | Sí | Sí |
| `Network_AnonNamedPipes` | Acceso a redes: canalizaciones con nombre accesibles anónimamente | op.acc.2 | `(ninguno)` | Sí | Sí | Sí |
| `Network_DontAllowAnonEnumSam` | Acceso a redes: no permitir enumeraciones anónimas de cuentas SAM | op.acc.2 | `1` | Sí | Sí | Sí |
| `Network_DontAllowAnonEnumSamAndShares` | Acceso a redes: no permitir enumeraciones anónimas de cuentas y recursos compartidos SAM | op.acc.2 | `1` | Sí | Sí | Sí |
| `Network_DontAllowStoredCredsForNetworkAuth` | Acceso a redes: no permitir el almacenamiento de contraseñas y credenciales para la autenticación de la red | op.acc.6 | `1` | Sí |  |  |
| `Network_EveryoneIncludesAnonymous` | Acceso a redes: permitir la aplicación de los permisos Todos a los usuarios anónimos | op.acc.2 | `0` | Sí | Sí | Sí |
| `Network_ForceLogoffWhenLogonHoursExpire` | Seguridad de red: forzar el cierre de sesión cuando expire la hora de inicio de sesión | op.acc.4 | `1` | Sí |  |  |
| `Network_RemoteRegPaths` | Acceso a redes: rutas del Registro accesibles remotamente | op.acc.2 | `software\microsoft\windows nt\currentversion, system\currentcontrolset\control\productoptions, system\currentcontrolset\control\server applications` | Sí |  | Sí |
| `Network_RemoteRegPathsAndSubpaths` | Acceso a redes: rutas y subrutas del Registro accesibles remotamente | op.acc.2 | `Software\Microsoft\OLAP Server, Software\Microsoft\Windows NT\CurrentVersion\Perflib, Software\Microsoft\Windows NT\CurrentVersion\Print, Software\Microsoft\Windows NT\CurrentVersion\Windows, System\CurrentControlSet\Control\ContentIndex, System\CurrentControlSet\Control\Print\Printers, System\CurrentControlSet\Control\Terminal Server, System\CurrentControlSet\Control\Terminal Server\DefaultUserConfiguration, System\CurrentControlSet\Control\Terminal Server\UserConfig, System\CurrentControlSet\Services\CertSvc, System\CurrentControlSet\Services\EventLog, System\CurrentControlSet\Services\SysmonLog, System\CurrentControlSet\Services\WINS` | Sí |  | Sí |
| `Network_RestrictAnonPipesAndShares` | Acceso a redes: restringir acceso anónimo a canalizaciones con nombre y recursos compartidos | op.acc.2 | `1` | Sí | Sí | Sí |
| `Network_SharingSecurityModel` | Acceso a redes: modelo de seguridad y uso compartido para cuentas locales | op.acc.2 | `0` | Sí | Sí | Sí |
| `RecoveryConsole_AdminAutoLogon` | Consola de recuperación: permitir el inicio de sesión administrativo automático | op.exp.2 | `0` | Sí | Sí | Sí |
| `RecoveryConsole_AllowFloppyAndAllDrives` | Consola de recuperación: permitir la copia de disquetes y el acceso a todas las unidades y carpetas | op.exp.2 | `0` | Sí | Sí | Sí |
| `Shutdown_AllowWithoutLogon` | Apagado: permitir apagar el sistema sin tener que iniciar sesión | op.exp.2 | `0` | Sí | Sí | Sí |
| `System_OptionalSubsystems` | Configuración del sistema: subsistemas opcionales | op.exp.2 | `(ninguno)` | Sí | Sí | Sí |
| `System_StrengthenDefaultSystemObjects` | Objetos de sistema: reforzar los permisos predeterminados de los objetos internos del sistema (por ejemplo, vínculos simbólicos) | op.exp.2 | `1` | Sí | Sí | Sí |
| `UserRights_AccessFromNetwork` | Tener acceso a este equipo desde la red | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545` | Sí | Sí | Sí |
| `UserRights_ActAsPartOfOS` | Actuar como parte del sistema operativo | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_AddWorkstationsToDomain` | Agregar estaciones de trabajo al dominio | op.acc.4 | `*S-1-5-32-544` | Sí | Sí (propio) | Sí |
| `UserRights_AllowLocalLogon` | Permitir el inicio de sesión local | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545, *S-1-5-32-551` | Sí |  | Sí |
| `UserRights_AllowRDP` | Permitir inicio de sesión a través de Servicios de Escritorio remoto | op.acc.4 | `(ninguno)` | Sí |  | Sí |
| `UserRights_AssignPrimaryToken` | Reemplazar un símbolo (token) de nivel de proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20` | Sí | Sí | Sí |
| `UserRights_BackupFilesAndDirs` | Hacer copias de seguridad de archivos y directorios | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-551` | Sí | Sí | Sí |
| `UserRights_ChangeNotify` | Omitir comprobación de recorrido | op.acc.4 | `*S-1-5-11, *S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ChangeSystemTime` | Cambiar la hora del sistema | op.exp.8 | `*S-1-5-19, *S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ChangeTimeZone` | Cambiar la zona horaria | op.acc.4 | `*S-1-5-19, *S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_CreateGlobal` | Crear objetos globales | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544, *S-1-5-6` | Sí | Sí | Sí |
| `UserRights_CreatePagefile` | Crear un archivo de paginación | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_CreatePermanentObjects` | Crear objetos compartidos permanentes | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_CreateSymlinks` | Crear vínculos simbólicos | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_CreateToken` | Crear un objeto símbolo (token) | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_DebugPrograms` | Depurar programas | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_DenyBatch` | Denegar el inicio de sesión como trabajo por lotes | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí |
| `UserRights_DenyFromNetwork` | Denegar el acceso a este equipo desde la red | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí |
| `UserRights_DenyLocalLogon` | Denegar el inicio de sesión local | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí |
| `UserRights_DenyRDP` | Denegar inicio de sesión a través de Servicios de Escritorio remoto | op.acc.4 | `*S-1-1-0` | Sí | Sí | Sí |
| `UserRights_DenyService` | Denegar el inicio de sesión como servicio | op.acc.4 | `*S-1-5-32-546, *S-1-5-7` | Sí | Sí | Sí |
| `UserRights_EnableDelegation` | Habilitar confianza con el equipo y las cuentas de usuario para delegación | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_GenerateSecurityAudits` | Generar auditorías de seguridad | op.exp.8 | `*S-1-5-19, *S-1-5-20` | Sí | Sí | Sí |
| `UserRights_Impersonate` | Suplantar a un cliente tras la autenticación | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544, *S-1-5-6` | Sí | Sí | Sí |
| `UserRights_IncreaseBasePriority` | Aumentar prioridad de programación | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_IncreaseQuota` | Ajustar las cuotas de memoria para un proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_IncreaseWorkingSet` | Aumentar el espacio de trabajo de un proceso | op.acc.4 | `*S-1-5-19, *S-1-5-20, *S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_LoadUnloadDrivers` | Cargar y descargar controladores de dispositivo | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_LockPages` | Bloquear páginas en la memoria | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_LogonAsBatch` | Iniciar sesión como proceso por lotes | op.acc.4 | `(ninguno)` | Sí |  | Sí |
| `UserRights_LogonAsService` | Iniciar sesión como servicio | op.acc.4 | `(ninguno)` | Sí |  | Sí |
| `UserRights_ManageAuditSecurityLog` | Administrar registro de seguridad y auditoría | op.exp.8 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ManageVolume` | Realizar tareas de mantenimiento del volumen | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ModifyFirmwareEnv` | Modificar valores de entorno firmware | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ModifyObjectLabel` | Modificar la etiqueta de un objeto | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_ProfileSingleProcess` | Generar perfiles de un solo proceso | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_ProfileSystemPerformance` | Generar perfiles de rendimiento del sistema | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_RemoteShutdown` | Forzar cierre desde un sistema remoto | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_RestoreFilesAndDirs` | Restaurar archivos y directorios | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-551` | Sí | Sí | Sí |
| `UserRights_Shutdown` | Apagar el sistema | op.acc.4 | `*S-1-5-32-544, *S-1-5-32-545` | Sí | Sí | Sí |
| `UserRights_SyncDirectoryServiceData` | Sincronizar los datos del servicio de directorio | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_TakeOwnership` | Tomar posesión de archivos y otros objetos | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |
| `UserRights_TrustedCredManAccess` | Obtener acceso al administrador de credenciales como un llamador de confianza | op.acc.4 | `(ninguno)` | Sí | Sí | Sí |
| `UserRights_Undock` | Quitar equipo de la estación de acoplamiento | op.acc.4 | `*S-1-5-32-544` | Sí | Sí | Sí |

- `UserRights_AddWorkstationsToDomain`: el perfil Media_Estandar usa su propio archivo, con el valor esperado `(ninguno)`.

## OP_EXP_5

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Firewall` | Firewall | mp.com.1 | Comprobación propia (ver el archivo) | Sí | Sí | Sí |
| `Update_Level` | Nivel de actualización | op.exp.4 | Comprobación propia (ver el archivo) | Sí | Sí | Sí |

## OP_EXP_6

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Antivirus` | Antivirus | op.exp.6 | Comprobación propia (ver el archivo) | Sí | Sí | Sí |

## OP_EXP_8

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Audit_AccountLogonEvents` | Auditar eventos de inicio de sesión de cuenta | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_AccountManagement` | Auditar la administración de cuentas | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_DirectoryServiceAccess` | Auditar el acceso al servicio de directorio | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_LogonEvents` | Auditar eventos de inicio de sesión | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_ObjectAccess` | Auditar el acceso a objetos | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_PolicyChange` | Auditar el cambio de directivas | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_PrivilegeUse` | Auditar el uso de privilegios | op.exp.8 | `3` | Sí | Sí | Sí |
| `Audit_ProcessTracking` | Auditar el seguimiento de procesos | op.exp.8 | `0` | Sí | Sí | Sí |
| `Audit_SystemEvents` | Auditar eventos del sistema | op.exp.8 | `1` (se aceptan `1`, `3`) | Sí | Sí | Sí |

## SVCS

| Política | Descripción | Medida ENS | Valor esperado | Alta_UsoOficial | Media_Estandar | Media_UsoOficial |
|---|---|---|---|:---:|:---:|:---:|
| `Service_AJRouter` | Servicio de enrutador de AllJoyn (AJRouter) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_BITS` | Servicio de transferencia inteligente en segundo plano (BITS) | op.exp.4 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_BTAGService` | Servicio de puerta de enlace de audio de Bluetooth (BTAGService) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_BthAvctpSvc` | Servicio AVCTP (BthAvctpSvc) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_CDPSvc` | Servicio de plataforma de dispositivos conectados (CDPSvc) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_CertPropSvc` | Propagación de certificados (CertPropSvc) | op.acc.6 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_CscService` | Archivos sin conexión (CscService) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_DPS` | Servicio de directivas de diagnóstico (DPS) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_DeviceAssociationService` | Servicio de asociación de dispositivos (DeviceAssociationService) | op.exp.2 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_DoSvc` | Optimización de distribución (DoSvc) | op.exp.4 | Inicio `Automatic` | Sí |  |  |
| `Service_FDResPub` | Publicación de recurso de detección de función (FDResPub) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_FontCache` | Servicio de caché de fuentes de Windows (FontCache) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_FrameServer` | Servicio FrameServer de la Cámara de Windows (FrameServer) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_HvHost` | Servicio de host HV (HvHost) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_IKEEXT` | Módulos de creación de claves de IPsec para IKE y AuthIP (IKEEXT) | op.exp.2 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_InventorySvc` | Servicio de inventario y compatibilidad de proveedores (InventorySvc) | op.exp.2 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_KeyIso` | Aislamiento de claves CNG (KeyIso) | op.exp.10 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_MapsBroker` | Administrador de mapas descargados (MapsBroker) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_MicrosoftEdgeElevationService` | Microsoft Edge Elevation Service (MicrosoftEdgeElevationService) (MicrosoftEdgeElevationService) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_MixedRealityOpenXRSvc` | Servicio OpenXR de Windows Mixed Reality (MixedRealityOpenXRSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_MsKeyboardFilter` | Filtro de teclado de Microsoft (MsKeyboardFilter) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_Netlogon` | Net Logon (Netlogon) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_NlaSvc` | Reconocimiento de ubicación de red (NlaSvc) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_PhoneSvc` | Servicio telefónico (PhoneSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_PlugPlay` | Plug and Play (PlugPlay) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_QWAVE` | Experiencia de calidad de audio y vídeo de Windows (qWave) (QWAVE) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_RasMan` | Administrador de conexiones de acceso remoto (RasMan) | op.acc.4 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_RetailDemo` | Servicio de prueba comercial (RetailDemo) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_RmSvc` | Servicio de administración de radio (RmSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SCPolicySvc` | Directiva de extracción de tarjetas inteligentes (SCPolicySvc) | mp.eq.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_SCardSvr` | Tarjeta inteligente (SCardSvr) | op.acc.6 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_SEMgrSvc` | Administrador de pagos y NFC/SE (SEMgrSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SNMPTrap` | Captura de SNMP (SNMPTrap) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SSDPSRV` | Detección SSDP (SSDPSRV) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_ScDeviceEnum` | Servicio de enumeración de dispositivos de tarjeta inteligente (ScDeviceEnum) | op.acc.6 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_SessionEnv` | Configuración de Escritorio remoto (SessionEnv) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SharedAccess` | Conexión compartida a Internet (ICS) (SharedAccess) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SharedRealitySvc` | Servicio de datos espacial (SharedRealitySvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_ShellHWDetection` | Detección de hardware shell (ShellHWDetection) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_SmsRouter` | Servicio enrutador de SMS de Microsoft Windows. (SmsRouter) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_StiSvc` | Adquisición de imágenes de Windows (WIA) (StiSvc) | op.exp.2 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_StorSvc` | Servicio de almacenamiento (StorSvc) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_TapiSrv` | Telefonía (TapiSrv) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_TermService` | Servicios de Escritorio remoto (TermService) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_TextInputManagementService` | Servicio de administración de entrada de texto (TextInputManagementService) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_Themes` | Temas (Themes) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_TokenBroker` | Administrador de cuentas web (TokenBroker) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_TroubleshootingSvc` | Servicio de solución de problemas recomendado (TroubleshootingSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_TrustedInstaller` | Instalador de módulos de Windows (TrustedInstaller) | op.exp.4 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_UmRdpService` | Redirector de puerto en modo usuario de Servicios de Escritorio remoto (UmRdpService) | op.acc.4 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_UsoSvc` | Servicio orquestador de actualizaciones (UsoSvc) | op.exp.4 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_W32Time` | Hora de Windows (W32Time) | op.exp.8 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_WMPNetworkSvc` | Servicio de uso compartido de red del Reproductor de Windows Media (WMPNetworkSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_WSearch` | Windows Search (WSearch) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_WdiServiceHost` | Host del servicio de diagnóstico (WdiServiceHost) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_WdiSystemHost` | Host de sistema de diagnóstico (WdiSystemHost) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_WerSvc` | Servicio Informe de errores de Windows (WerSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_WinRM` | Administración remota de Windows (WS-Management) (WinRM) | op.acc.4 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_WpnService` | Servicio del sistema de notificaciones de inserción de Windows (WpnService) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_WwanSvc` | Configuración automática de WWAN (WwanSvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí |
| `Service_XblAuthManager` | Administración de autenticación de Xbox Live (XblAuthManager) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_XblGameSave` | Partida guardada en Xbox Live (XblGameSave) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_XboxGipSvc` | Xbox Accessory Management Service (XboxGipSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_XboxNetApiSvc` | Servicio de red de Xbox Live (XboxNetApiSvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_autotimesvc` | Hora de la red de telefonía móvil (autotimesvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_bthserv` | Servicio de compatibilidad con Bluetooth (bthserv) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_camsvc` | Servicio Administrador de funcionalidad de acceso (camsvc) | op.exp.2 | Inicio `Manual` | Sí | Sí | Sí |
| `Service_cloudidsvc` | Servicio de identidad en la nube de Microsoft (cloudidsvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí |
| `Service_diagsvc` | Diagnostic Execution Service (diagsvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_dmwappushservice` | Servicio de enrutamiento de mensajes de inserción del Protocolo de aplicación inalámbrica (WAP) de administración de dispositivos (dmwappushservice) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_edgeupdate` | Microsoft Edge Update Service (edgeupdate) (edgeupdate) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_edgeupdatem` | Microsoft Edge Update Service (edgeupdatem) (edgeupdatem) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_fdPHost` | Host de proveedor de detección de función (fdPHost) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_fhsvc` | Servicio de historial de archivos (fhsvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_icssvc` | Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_perceptionsimulation` | Servicio de simulación de percepción de Windows (perceptionsimulation) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_seclogon` | Inicio de sesión secundario (seclogon) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_spectrum` | Servicio de percepción de Windows (spectrum) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_ssh-agent` | OpenSSH Authentication Agent (ssh-agent) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_upnphost` | Dispositivo host de UPnP (upnphost) | op.exp.2 | Inicio `Automatic` | Sí | Sí | Sí |
| `Service_vmicguestinterface` | Interfaz de servicio invitado de Hyper-V (vmicguestinterface) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmicheartbeat` | Servicio de latido de Hyper-V (vmicheartbeat) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmickvpexchange` | Servicio de intercambio de datos de Hyper-V (vmickvpexchange) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmicrdv` | Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmicshutdown` | Servicio de cierre de invitado de Hyper-V (vmicshutdown) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmictimesync` | Servicio de sincronización de hora de Hyper-V (vmictimesync) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmicvmsession` | Servicio PowerShell Direct de Hyper-V (vmicvmsession) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_vmicvss` | Solicitante de instantáneas de volumen de Hyper-V (vmicvss) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_wcncsvc` | Registrador de configuración de Windows Connect Now (wcncsvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_wercplsupport` | Soporte técnico del panel de control Informes de problemas (wercplsupport) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
| `Service_wlidsvc` | Ayudante para el inicio de sesión de cuenta Microsoft (wlidsvc) | op.exp.2 | Inicio `Disabled` | Sí |  | Sí |
| `Service_workfolderssvc` | Carpetas de trabajo (workfolderssvc) | op.exp.2 | Inicio `Disabled` | Sí | Sí | Sí |
