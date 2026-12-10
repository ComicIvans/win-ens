# WIN-ENS

Este repositorio contiene una colección de scripts de PowerShell diseñados para automatizar la **adecuación de equipos Windows cliente** (Windows 11 y las ediciones de Windows 10 que todavía reciben actualizaciones de seguridad; independientes, que no formen parte de un dominio) al [Esquema Nacional de Seguridad](https://www.boe.es/buscar/doc.php?id=BOE-A-2022-7191) (ENS) y a las guías CCN-STIC-599AB25 (perfil recomendado `ENS_599AB25`) y [CCN-STIC-599AB23](https://www.ccn-cert.cni.es/es/guias-de-acceso-publico-ccn-stic/7242-ccn-stic-599ab23-perfilado-de-seguridad-para-windows-cliente-cliente-miembro-o-cliente-independiente/file.html).

El proyecto permite:

1. **Comprobar** si se cumplen los requisitos de seguridad.
2. **Aplicar** de forma automática dichos requisitos, en función de un perfil seleccionado.
3. **Restaurar** un estado previo de configuración, para revertir cambios en caso de incidencia.

Se trata de un proyecto **modular, portátil y extensible**, en el que cada política puede disponer de una lógica independiente.

> Los perfiles heredados (CCN-STIC-599AB23) trabajan con los mismos parámetros que comprueba la herramienta [CLARA](https://www.ccn-cert.cni.es/es/soluciones-seguridad/clara.html) para elaborar el informe de cumplimiento. El perfil `ENS_599AB25` (519 políticas en 14 grupos) aplica los ajustes del paquete de scripts de la CCN-STIC-599AB25 para clientes independientes, incluido el cifrado del disco con BitLocker, salvo unos pocos que se descartan con su motivo (ver [Perfil ENS_599AB25](#perfil-ens_599ab25)). En todos, se comprueba además que la versión de Windows siga recibiendo actualizaciones de seguridad (ver [Versión de Windows y gestión del equipo](#versión-de-windows-y-gestión-del-equipo)).

> **Solo para información no clasificada.** Los perfiles están pensados para sistemas del ENS que tratan información no clasificada (incluida la calificada como USO OFICIAL). Ninguno sirve para sistemas con información clasificada (ver [Información clasificada](#información-clasificada)). Usar la herramienta, o que todas las políticas de un perfil cumplan, **no certifica ni acredita** la conformidad con el ENS (ver [Alcance, limitaciones y aviso legal](#alcance-limitaciones-y-aviso-legal)).

---

## Alcance, limitaciones y aviso legal

- **No certifica la conformidad con el ENS.** La conformidad se predica del *sistema de información*, no de un equipo, y exige, entre otras cosas, determinar la categoría del sistema (artículo 40 y anexo I del RD 311/2022), analizar los riesgos, aprobar una política de seguridad, elaborar la Declaración de Aplicabilidad (artículo 28), aplicar medidas organizativas y superar la auditoría o autoevaluación correspondiente (artículo 31). La herramienta solo ayuda a aplicar y comprobar una parte de las medidas técnicas de configuración de un equipo. Ni su uso ni sus informes (resultados, CSV o informe de evidencias) sustituyen a la certificación ni a la auditoría: son, como mucho, una evidencia más del estado de un equipo en un momento dado.
- **Solo información no clasificada.** Ningún perfil está pensado para sistemas que manejan información clasificada (DIFUSIÓN LIMITADA o superior), que requieren la acreditación del CCN (ver [Información clasificada](#información-clasificada)).
- **Medidas que no se aplican.** Las políticas excluidas (por ejemplo, para no perder el acceso por Escritorio remoto) o que requieren una acción manual se muestran al final y dejan el equipo como no conforme en la comprobación. Si la organización decide no aplicar una política o usar otro valor, debe declararlo en `PolicyExceptions` con su justificación (ver [Excepciones a políticas](#excepciones-a-políticas)) y documentar las medidas compensatorias en su Declaración de Aplicabilidad.
- **Equipos independientes.** Está pensada para equipos que no forman parte de un dominio ni se gestionan con Intune u otra MDM. En esos equipos, las directivas de grupo o de la MDM sustituyen a los cambios de la herramienta y son la vía adecuada para aplicar las guías. La herramienta avisa cuando detecta que el equipo está gestionado y, en una ejecución no interactiva, no aplica ni restaura nada en él salvo con `-Force`.
- **Sin aval del CCN.** Es un proyecto independiente, no desarrollado ni avalado por el Centro Criptológico Nacional. Los nombres CCN-STIC y CLARA se citan solo como referencia. El repositorio no incluye las guías ni las plantillas del CCN, que tienen sus propias condiciones de uso: consúltalas en el portal del CCN-CERT. Los valores de configuración proceden de la guía; los textos, avisos y descripciones del repositorio son propios.
- **Sin garantía.** Se distribuye "tal cual", según la [licencia](LICENSE). Cambiar la configuración de seguridad puede impedir el acceso al equipo o el funcionamiento de aplicaciones, y algunos cambios del perfil `ENS_599AB25` no se pueden deshacer con la herramienta (eliminación de aplicaciones y características). Pruébala antes en un equipo que no esté en producción, usa `-WhatIf` y conserva las copias de seguridad. Para informar de vulnerabilidades, consulta [SECURITY.md](SECURITY.md).

---

## Requisitos

- **Sistema operativo**: Windows 11 o una versión de Windows 10 que todavía reciba actualizaciones de seguridad, en su edición cliente (la herramienta avisa si se ejecuta en Windows Server, porque no está pensada para él). Las guías se escriben para las ediciones Pro, Enterprise y Education; Windows Home no tiene algunas de las herramientas de administración (por ejemplo, `lusrmgr.msc`) y, en Windows 10, se trata como sin soporte desde el fin de su ciclo de vida (ver [Versión de Windows y gestión del equipo](#versión-de-windows-y-gestión-del-equipo)).
- **PowerShell**: Windows PowerShell 5.1 (el que trae Windows y el que usa `Main.bat`) o PowerShell 7. Si se lanza desde un proceso de 32 bits en un Windows de 64 bits, `Main.ps1` se vuelve a lanzar con el PowerShell de 64 bits, para que lea el registro y el sistema de archivos reales.
- **Permisos**: una cuenta del grupo Administradores. Si la sesión no está elevada, `Main.ps1` pide la elevación con el mismo PowerShell.
- **Componentes de Windows** que usan algunas políticas: `secedit` y `auditpol` (opciones de seguridad, derechos de usuario, permisos de archivos y auditoría), `icacls`, los módulos de PowerShell de Appx y DISM (aplicaciones, capacidades y características), WMI (`Win32_EncryptableVolume`) y el módulo `TrustedPlatformModule` (BitLocker y TPM), y, en los perfiles heredados, los módulos `NetSecurity` (Firewall) y `Defender` (antivirus). Todos vienen con Windows; si falta alguno, la política correspondiente da un error o queda sin comprobar.
- **Ubicación**: una carpeta local que solo puedan modificar los administradores (ver [Ubicación y permisos](#ubicación-y-permisos)).

---

## Selección del perfil

La organización determina la categoría del sistema (BÁSICA, MEDIA o ALTA) según el anexo I del RD 311/2022, y el perfil se elige a partir de ella y de la información que trata el equipo. Aplica un único perfil por equipo.

| Perfil | Guía | Categoría del sistema | Información que trata |
|---|---|---|---|
| `ENS_599AB25` (recomendado) | CCN-STIC-599AB25, cliente independiente | BÁSICA, MEDIA y ALTA | Información del ENS no clasificada. |
| `Media_Estandar` (heredado) | CCN-STIC-599AB23 | MEDIA | Sin la calificación USO OFICIAL. |
| `Media_UsoOficial` (heredado) | CCN-STIC-599AB23 | MEDIA | Calificada como USO OFICIAL. |
| `Alta_UsoOficial` (heredado) | CCN-STIC-599AB23 | ALTA | En categoría ALTA, la guía solo contempla el perfil de USO OFICIAL. |

El menú muestra primero `ENS_599AB25` y marca los perfiles de la CCN-STIC-599AB23 como "(heredado, CCN-STIC-599AB23)"; al elegir uno, avisa de que es un perfil heredado. Se mantienen para los equipos que ya los aplicaban y no incorporan las políticas nuevas de `ENS_599AB25`, pero en la versión 3.0.0 sí cambian algunas comprobaciones, así que un equipo que cumplía con la 2.0.0 puede dejar de cumplir:

- `Firewall` exige, además de los tres perfiles activados, bloquear las conexiones entrantes por defecto, registrar los paquetes descartados y un registro de 4096 KB como mínimo (ver [Políticas que requieren una acción manual](#políticas-que-requieren-una-acción-manual)).
- `Antivirus` exige además que las firmas de Microsoft Defender tengan 7 días o menos y que esté en modo normal (no pasivo).
- `Update_Level` solo cuenta las actualizaciones de seguridad y acumulativas, con un máximo de 30 días (`UpdateMaxDays`).
- Si el umbral de bloqueo de cuenta es `0` (no bloquear nunca), `AccountLockoutDurationResetTime` no cumple, porque la duración del bloqueo no tiene efecto, y, si sigue en `0` después de `Set`, lo indica como acción manual.
- En `Media_UsoOficial` y `Alta_UsoOficial`, `Service_wlidsvc` y `Service_cloudidsvc` (si el equipo tiene cuentas Microsoft o de Microsoft Entra ID) y `Service_WwanSvc` (si tiene adaptadores de banda ancha móvil) se tratan como políticas de riesgo: en modo interactivo se pregunta si excluirlas, y una ejecución no interactiva las excluye salvo con `-Force` y termina con el código `2` (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)).
- Se comprueba el tipo de los valores del registro: `ScRemoveOption` y `AllocateDASD` (`Devices_AllowFormatAndEject`), que la versión 2.0.0 escribía como número, aparecen como no conformes hasta que `Set` los vuelve a escribir como texto (`REG_SZ`).

Para dejar de usar un perfil, deshabilita sus políticas en `ScriptsEnabled` (con `false`); no borres el perfil del archivo, porque la herramienta vuelve a añadir con todas sus políticas habilitadas los perfiles que no encuentra en él (ver [Configuración](#configuración)).

### Perfil ENS_599AB25

Contiene los ajustes del paquete de scripts de la guía para clientes independientes, salvo unos pocos que se descartan con su motivo (por ejemplo, el tipo de inicio del servicio `WinDefend`, que Windows protege), y unas pocas extensiones que la guía no trae (registro de PowerShell, LLMNR, NetBIOS sobre TCP/IP y LAPS), marcadas con `Source = 'Extensión'`. El cliente SMBv1 se desactiva al quitar la característica opcional `SMB1Protocol` (`OptionalFeatures_Minimal`). Su manifest indica la edición de la guía (`Edition`: cliente independiente), que se muestra en el menú y se guarda en el informe de evidencias. El detalle de qué ajuste del paquete corresponde a cada política, cuáles se han descartado y por qué está en [docs/COBERTURA_599AB25.md](docs/COBERTURA_599AB25.md). Al elegirlo, la herramienta muestra un aviso con sus riesgos, que son estos:

- **Elimina aplicaciones, capacidades y características de Windows** (`Appx_*`, `Capability_*` y `OptionalFeatures_Minimal`, en `OP_EXP_2`). Los patrones de la guía también coinciden con Office, Microsoft Store, Correo y Calendario, Teléfono y Cámara, y con el Instalador de aplicaciones (`Microsoft.DesktopAppInstaller`, que trae `winget`) y la Herramienta Recortes (`Microsoft.ScreenSketch`). Estas políticas se confirman siempre, también fuera de una sesión remota: una ejecución interactiva pregunta por ellas y una no interactiva las excluye, salvo que se indique `-Force`. La restauración no puede reinstalarlos: deja una acción manual con lo que falta. La lista de características que se mantienen incluye Windows PowerShell 2.0, como la guía, aunque permite eludir el registro de bloques de script; una excepción con `Value` en `PolicyExceptions` puede sustituir la lista (ver el ejemplo en [Excepciones a políticas](#excepciones-a-políticas)). Para conservar una aplicación o capacidad concreta, declara una excepción sin `Value` para su política.
- **Cambia los permisos de archivos del sistema** (`FileAcl_*`, en `OP_ACC_4`): TrustedInstaller pierde el acceso a esos archivos, y Windows Update o SFC podrían fallar al actualizarlos. También se confirman siempre, de la misma forma. La copia de seguridad guarda el descriptor completo de cada archivo o carpeta, pero no el de los elementos que contiene una carpeta cuyos permisos se propagan a ellos. Los descriptores proceden de la guía. La aplicación y la restauración de estos permisos solo se han probado con simulaciones (no en un equipo real): en particular, devolver el propietario a TrustedInstaller y los permisos de los elementos de una carpeta. Aplícalos antes en un equipo de pruebas con la misma versión de Windows.
- **Cifra la unidad del sistema con BitLocker** (`BitLocker_OSVolume`, en `MP_SI_2`), solo en una ejecución interactiva de `Set` (nunca con `-Action` ni en la simulación): pide confirmación, el PIN de arranque (dos veces) y una carpeta fuera de la herramienta (mejor una unidad extraíble cifrada con BitLocker To Go o una carpeta de red, porque `FVE_RdvDenyWriteAccess` deja en solo lectura las unidades extraíbles sin cifrar) donde guarda la contraseña de recuperación, que muestra una sola vez. El archivo nace con permisos solo para `SYSTEM`, `Administradores` y el operador, sin heredar los de la carpeta (las unidades FAT o exFAT no admiten permisos: guárdalo en un lugar seguro). No la muestra en pantalla si una transcripción de PowerShell puede copiarla (por directiva, por `powershell.config.json` o por un `Start-Transcript` en curso). Si la ejecución se interrumpe antes de activar BitLocker, quita el protector de recuperación y su archivo. Nunca la escribe en los registros, las copias ni el informe. No usa el módulo BitLocker de PowerShell, que pasa la contraseña de recuperación y el PIN en claro a otros comandos: el registro de módulos que activa `PowerShell_ModuleLoggingNames` los guardaría en el registro de eventos de PowerShell (evento 4103). Por eso habla directamente con WMI (`Win32_EncryptableVolume`) y las acciones manuales que propone usan `manage-bde`. Por la misma razón, no uses los cmdlets `*-BitLocker*` en un equipo con ese registro activado. La activación del cifrado solo se ha probado con simulaciones, no en un equipo real: pruébala antes en un equipo de pruebas. La restauración nunca descifra. `FVE_RdvDenyWriteAccess` deja las unidades extraíbles sin cifrar en solo lectura, y `FVE_EnableBDEWithNoTPM` permite BitLocker sin TPM, aunque `BitLocker_OSVolume` siempre exige TPM y PIN. Ver `BitLockerUsedSpaceOnly` y `BitLockerRecoveryFolder` en [Configuración](#configuración).
- **Bloqueo de cuentas sin desbloqueo automático**: la duración del bloqueo es indefinida (también en los perfiles heredados) y `Accounts_AllowAdministratorLockout` permite bloquear también la cuenta Administrador integrada, que `Accounts_AdminAccountStatus` deshabilita. Mantén al menos dos cuentas de administrador habilitadas y ten preparado el procedimiento de [Desbloqueo de cuentas](#desbloqueo-de-cuentas).
- **Auditoría avanzada** (las 23 políticas de tipo `AuditSubcategory`, en `OP_EXP_8`): se aplica con `auditpol`, y su lectura y escritura solo se han probado con simulaciones, no en un equipo real. Comprueba el resultado con `auditpol /get /category:*` tras aplicar el perfil.
- **Nombres de las cuentas integradas**: la guía publica nombres fijos, que no se copian. `Accounts_RenameAdministrator` y `Accounts_RenameGuest` usan `AdministratorAccountName` y `GuestAccountName` de config.json; si están vacíos, solo comprueban que la cuenta no conserva su nombre predeterminado y el cambio queda como acción manual.
- **Caducidad de las contraseñas**: `Pwd_MaximumPasswordAge` fija una vigencia máxima de 60 días. Antes de aplicarla, la herramienta avisa de las cuentas habilitadas cuya contraseña es más antigua y caducará en cuanto se aplique el perfil.
- **Cuentas Microsoft**: deshabilitar el servicio de identidad en la nube `cloudidsvc` (`Service_cloudidsvc`) puede impedir el inicio de sesión con cuentas Microsoft o de Microsoft Entra ID. La herramienta solo pregunta por esta política si detecta esas cuentas (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)). Los perfiles heredados de uso oficial deshabilitan además `wlidsvc` y `WwanSvc` (banda ancha móvil), con la misma pregunta.
- **Otros cambios con efecto visible**: `Devices_InstallDenyUnspecified` impide a los usuarios estándar instalar dispositivos nuevos, `Defender_CFA_Enable` (acceso controlado a carpetas) puede bloquear aplicaciones legítimas, y las políticas `Service_*_Template` deshabilitan servicios por usuario.
- **Aplazamiento de las actualizaciones**: `WU_DeferQualityUpdatesPeriodInDays` aplaza 30 días las actualizaciones de calidad. Este perfil no incluye `Update_Level`, pero si compruebas el mismo equipo con esa política (perfiles heredados), una actualización aplazada 30 días puede hacer que falle con el valor por defecto de `UpdateMaxDays` (`30`): súbelo, por ejemplo, a `60`.

Los perfiles para Difusión Limitada y para información clasificada todavía no se incluyen: se añadirán cuando se disponga de sus paquetes de configuración. En cualquier caso, esos sistemas requieren la acreditación del CCN (artículo 2.2 del ENS).

### Desbloqueo de cuentas

Con una duración de bloqueo indefinida, una cuenta bloqueada por intentos fallidos no se desbloquea sola: solo la puede desbloquear otro administrador. Antes de aplicar el perfil:

1. **Crea una cuenta de administrador de emergencia**, local, distinta de la que se usa a diario, con una contraseña larga que se guarde en un lugar seguro (por ejemplo, en sobre cerrado o en el gestor de contraseñas de la organización). No la uses para el trabajo diario, para que no acumule intentos fallidos.
2. **Comprueba que hay al menos dos cuentas de administrador habilitadas.** La cuenta Administrador integrada queda deshabilitada (`Accounts_AdminAccountStatus`) y, con `Accounts_AllowAdministratorLockout`, también se puede bloquear.

Para desbloquear una cuenta, inicia sesión con otra cuenta de administrador y:

- En las ediciones Pro, Enterprise y Education, abre `lusrmgr.msc` (Usuarios y grupos locales), abre las propiedades de la cuenta y desmarca "La cuenta está bloqueada".
- En cualquier edición, desde un PowerShell elevado (sustituye `<nombre>` por el nombre de la cuenta):

  ```powershell
  $cuenta = [ADSI]"WinNT://$env:COMPUTERNAME/<nombre>,user"
  $cuenta.IsAccountLocked = $false
  $cuenta.SetInfo()
  ```

Si todas las cuentas de administrador quedan bloqueadas, la herramienta no ofrece ninguna forma de recuperarlas: hacen falta medios ajenos a Windows (por ejemplo, el entorno de recuperación), que con BitLocker requieren la contraseña de recuperación. Si la organización no puede asumir ese riesgo, puede declarar una excepción justificada para `Accounts_AllowAdministratorLockout` o para `AccountLockoutDurationResetTime` (ver [Excepciones a políticas](#excepciones-a-políticas)).

### Información clasificada

USO OFICIAL es una calificación de información **no clasificada**. **Ningún perfil sirve para sistemas que manejan información clasificada** (DIFUSIÓN LIMITADA o superior), que, además del ENS, se rigen por su normativa específica (entre otras, la Ley 9/1968 de Secretos Oficiales) y requieren la acreditación del sistema.

---

## Marco normativo

- **Esquema Nacional de Seguridad** ([Real Decreto 311/2022](https://www.boe.es/buscar/act.php?id=BOE-A-2022-7191)): aplica al sector público y a sus proveedores (artículo 2). El artículo 20 (mínimo privilegio) exige aplicar guías de configuración de seguridad, como las CCN-STIC. Cada política indica la medida del anexo II que desarrolla (ver [Medidas del ENS](#medidas-del-ens)).
- **Guías CCN-STIC**: los perfiles siguen la guía indicada al principio de este documento. Cada perfil indica en su manifest (`Baseline`) la guía, la categoría, la información y, si la guía tiene varias, la edición para las que está pensado; ese dato se muestra al ejecutarlo y se guarda en el informe de evidencias. El perfil `ENS_599AB25` sigue la guía CCN-STIC-599AB25 (septiembre de 2026), de perfilado de seguridad para Windows 11, en su edición para clientes independientes; los perfiles heredados siguen la CCN-STIC-599AB23, con los parámetros que comprueba CLARA (ver [Selección del perfil](#selección-del-perfil)).
- **Protección de datos** (RGPD y Ley Orgánica 3/2018): el aviso legal de inicio de sesión debe identificar a la organización y remitir a su política de uso de los dispositivos y a su información sobre protección de datos. El artículo 87 de la LOPDGDD exige fijar e informar los criterios de uso de los dispositivos, con participación de la representación de los trabajadores (ver [Aviso legal de inicio de sesión](#aviso-legal-de-inicio-de-sesión)). Los registros, los informes y las copias de seguridad contienen identificadores de cuentas (ver [Tratamiento de datos y conservación](#tratamiento-de-datos-y-conservación)).
- **Directiva NIS2** (Directiva (UE) 2022/2555): no se ha transpuesto todavía en España. La herramienta no acredita su cumplimiento.
- **Reglamento de Ciberresiliencia** (Reglamento (UE) 2024/2847): el proyecto es software libre que se desarrolla sin actividad comercial. Quien lo integre en un producto o servicio comercial debe valorar sus propias obligaciones.

---

## Medidas del ENS

Cada política indica en `EnsMeasure` la medida del anexo II del RD 311/2022 que desarrolla. La asignación es propia del proyecto, hecha a partir del texto del anexo II publicado en el BOE: es orientativa y no procede del CCN. La medida aparece en la columna `Medida ENS` del CSV de resultados y en el informe de evidencias, que también cuenta los resultados por medida.

Los nombres de las carpetas de grupos (`OP_ACC_5`, `OP_EXP_5`, `OP_EXP_10`...) siguen la numeración que usa CLARA, heredada del Real Decreto 3/2010, y no siempre coinciden con la medida vigente. Por ejemplo, las contraseñas de `OP_ACC_5` corresponden a `op.acc.6` (`op.acc.5` es ahora la autenticación de usuarios externos) y los registros de eventos de `OP_EXP_10` a `op.exp.8` (`op.exp.10` es ahora la protección de claves criptográficas). Además, CLARA agrupa el cortafuegos en `OP_EXP_5`, aunque `op.exp.5` es la gestión de cambios: corresponde a `mp.com.1`.

| Medida | Nombre en el anexo II | ENS_599AB25 | Media_Estandar | Media_UsoOficial | Alta_UsoOficial |
|---|---|---|---|---|---|
| `op.acc.2` | Requisitos de acceso | 24 | 9 | 12 | 13 |
| `op.acc.4` | Proceso de gestión de derechos de acceso | 111 | 51 | 56 | 58 |
| `op.acc.6` | Mecanismo de autenticación (usuarios de la organización) | 32 | 22 | 23 | 24 |
| `op.exp.2` | Configuración de seguridad | 104 | 85 | 89 | 89 |
| `op.exp.4` | Mantenimiento y actualizaciones de seguridad | 21 | 4 | 4 | 5 |
| `op.exp.6` | Protección frente a código dañino | 47 | 1 | 1 | 1 |
| `op.exp.8` | Registro de la actividad | 43 | 24 | 24 | 25 |
| `op.exp.10` | Protección de claves criptográficas | 1 | 2 | 2 | 2 |
| `mp.eq.2` | Bloqueo de puesto de trabajo | 3 | 4 | 6 | 6 |
| `mp.com.1` | Perímetro seguro | 24 | 1 | 1 | 1 |
| `mp.com.2` | Protección de la confidencialidad | 18 | 2 | 2 | 2 |
| `mp.com.3` | Protección de la integridad y de la autenticidad | 21 | 11 | 11 | 17 |
| `mp.si.2` | Criptografía | 70 | 0 | 0 | 0 |

Según la medida, el anexo II exige sus refuerzos por la categoría del sistema (`op.exp.2`, `op.exp.4`, `op.exp.6`, `op.exp.10` y `mp.com.1`) o por el nivel (BAJO, MEDIO o ALTO) de una dimensión de seguridad (las `op.acc`, `op.exp.8`, `mp.eq.2`, `mp.com.2` y `mp.com.3`). Un sistema de categoría ALTA no tiene por qué tener todas sus dimensiones en nivel ALTO, así que los refuerzos de estas últimas dependen de la valoración de cada dimensión. Las medidas y los refuerzos que la herramienta no cubre deben aplicarse por otros medios. Entre otros:

- `op.acc.1` (identificación), `op.acc.3` (segregación de funciones), `op.acc.5` (usuarios externos), `op.exp.3` (gestión de la configuración de seguridad) y `mp.info.6` (copias de seguridad).
- `mp.eq.3` (protección de dispositivos portátiles), incluido el cifrado del disco (BitLocker) de su refuerzo R1, en los perfiles heredados (`ENS_599AB25` lo aplica con `BitLocker_OSVolume`).
- El segundo factor de autenticación para el acceso desde zonas no controladas (`op.acc.6` R8) y la limitación de la ventana de acceso (`op.acc.6` R6).
- El cierre de las sesiones tras un periodo de inactividad mayor (`mp.eq.2` R1).
- En los perfiles heredados, la configuración del antivirus (`op.exp.6`), del que solo se comprueba el estado, y la de Windows Update (`op.exp.4`), de la que solo se comprueba la fecha de la última actualización de seguridad; `ENS_599AB25` las aplica como indica la guía. Los perfiles heredados deshabilitan los servicios `edgeupdate` y `edgeupdatem`, como hace la plantilla de la guía, así que Microsoft Edge no se actualiza solo y hay que mantenerlo al día por otra vía (ver [Valores discutibles de la plantilla](#valores-discutibles-de-la-plantilla)).

Algunas políticas (`DomainMember_*`, `DC_*`, las de NTLM en el dominio o `Logon_RequireDCAuthToUnlock`) no tienen efecto en un equipo independiente; se mantienen porque forman parte de la plantilla de la guía. Las que indican `AppliesTo` (`DomainMember`, `DomainOrEntraMember` o `DomainController`) aparecen como "no aplica" en un equipo que no está en un dominio (ni unido a Microsoft Entra ID, en el caso de `DomainOrEntraMember`) o que no es un controlador de dominio, y no se cuentan como incumplidas.

---

## Versión de Windows y gestión del equipo

Antes de comprobar o aplicar un perfil, la herramienta lee la versión de Windows (compilación y edición) y avisa si ya no recibe actualizaciones de seguridad o si deja de recibirlas en menos de 90 días (medida `op.exp.4`). Si ya no las recibe por ninguna vía, lo añade a las acciones manuales, así que la comprobación, la simulación y la aplicación terminan con el código `2`. Las fechas proceden de las páginas de ciclo de vida de Microsoft y están en `Modules/WinEns/Private/SystemInfo.ps1`, revisadas el 8 de diciembre de 2026 (Windows 11 desde la 21H2 hasta la 26H2 y la 26H1, y Windows 10 22H2, 21H2 LTSC, 1809 LTSC y 1607 LTSB): hay que actualizarlas cuando Microsoft publique una versión nueva. Si la versión o la edición no figuran en la tabla, o si el equipo no es un Windows cliente (por ejemplo, Windows Server), la herramienta no supone nada y avisa de que hay que comprobarlo.

Windows 10 22H2 dejó de recibir actualizaciones el 14 de octubre de 2025. Las ediciones Pro, Enterprise y Education solo las reciben con el programa de actualizaciones extendidas (ESU) para organizaciones, como máximo hasta el 10 de octubre de 2028; la herramienta no puede comprobar con fiabilidad si el equipo está inscrito, así que avisa en todo caso, pero no lo cuenta como acción manual. Las ediciones Home no pueden acogerse a ese programa, y el programa para particulares excluye el uso en organizaciones, así que se tratan como sin soporte.

También avisa si el equipo está unido a un dominio o a Microsoft Entra ID, o inscrito en una MDM como Intune: sus directivas pueden sustituir los cambios de la herramienta. En ese caso, antes de aplicar un perfil o restaurar una copia, el aviso se añade a la confirmación en modo interactivo; en modo no interactivo la ejecución se cancela (código `1`) salvo que se indique `-Force`.

---

## Informe de evidencias

Cada comprobación (`Test`) guarda en `Logs/<MachineId>` un informe `<fecha>_<perfil>_evidencias.json` y, a su lado, un archivo `.sha256` con su hash en el formato de `sha256sum`. El informe sirve como evidencia del estado del equipo para la auditoría o la autoevaluación. En la versión 3.0.0 su formato pasa a ser el `2` (campo `Format`); los programas que lean los informes de la 2.0.0 (formato `1`) deben revisar los campos nuevos. Contiene:

- La herramienta: su versión, el commit, si se ejecuta desde un clon de git, y una huella SHA-256 del perfil (el contenido de sus políticas y el orden, la guía y, si la tiene, la edición de su manifest), que identifica el conjunto exacto de políticas usado. La huella no depende de la codificación ni de los saltos de línea de los archivos.
- El alcance del informe (`Scope`): qué comprueba y qué no demuestra.
- El perfil y su guía de referencia (`Baseline`, con la edición si la tiene), la fecha y hora de inicio y de fin con su zona horaria, y el equipo: nombre, `MachineId`, versión de Windows, estado de su soporte y si está gestionado.
- El operador que ejecutó la comprobación (cuenta de Windows y su SID), para la trazabilidad (`op.exp.8`).
- Si hay un reinicio pendiente desde la última aplicación o restauración, y los servicios deshabilitados que siguen en ejecución hasta reiniciar.
- Cada política, con su medida del ENS, su referencia en la guía, el valor esperado y el actual, su resultado (`Result`: cumple, no cumple, excepción, no aplica o no comprobada, con su texto en `ResultLabel`), si está habilitada en la configuración, los datos de la excepción que tenga (tipo, justificación, quién la aprobó, fecha y valor alternativo), el motivo por el que no aplica, si requiere reinicio y si su valor puede no estar en vigor todavía por un reinicio pendiente, y, si la hay, la acción manual pendiente. Las políticas que no se han comprobado (desactivadas en la configuración o cuya comprobación ha fallado) aparecen sin resultado, con sus datos leídos de su archivo, y los grupos desactivados se listan aparte.
- Las políticas y grupos del perfil que faltan en la configuración y no se han ejecutado (`NotConfigured`).
- Un resumen con el número de políticas que cumplen, que no cumplen, con excepción, que no aplican y que no se han comprobado (estos cinco suman el total), y además las que usan un valor alternativo, las deshabilitadas, las no configuradas, las pendientes de reinicio, las acciones manuales, los errores y el recuento por medida del ENS (`ByMeasure`).

El hash detecta cambios accidentales, pero no es una firma: la protección frente a modificaciones la dan los permisos de la carpeta (ver [Ubicación y permisos](#ubicación-y-permisos)). El informe contiene datos personales (ver [Tratamiento de datos y conservación](#tratamiento-de-datos-y-conservación)). El informe se puede desactivar con la opción `SaveEvidenceReport` de `config.json`.

### Resultados en CSV

Con `SaveResultsAsCSV`, cada comprobación guarda también en `Logs/<MachineId>` un CSV con una fila por política. En la versión 3.0.0 cambia su formato:

- El separador es el de `CsvDelimiter` (por defecto, el separador de listas de la configuración regional, `;` en español, en lugar de la coma) y todos los campos van entre comillas.
- Las columnas son `Grupo`, `Política`, `Medida ENS`, `Descripción`, `Esperado`, `Actual`, `Correcto` (`Sí` o `No`; `Sí` en las que no aplican y vacío en las excepciones justificadas y en las no comprobadas), `Estado` (con "(pendiente de reinicio)" si corresponde), `Habilitada` (`Sí`, `No` o `No configurada`) y `Justificación` (la de la excepción o el motivo por el que no aplica).
- Incluye una fila con el soporte de la versión de Windows (`Sistema` / `Windows_Support`, medida `op.exp.4`) y filas para las políticas que no se han comprobado.
- Los campos que empiezan por `=`, `+`, `-`, `@`, un tabulador o un retorno de carro llevan delante una comilla simple, para que Excel no los interprete como fórmulas (salvo los números, como `-1`).

El CSV no incluye el operador ni el equipo: el registro de quién ejecutó la herramienta y en qué equipo son los archivos JSON (el informe de evidencias y el estado de la ejecución) y el registro de eventos de Windows.

---

## Registro de eventos de Windows

Cada comprobación, simulación, aplicación o restauración de un perfil deja un resumen en el registro de eventos **Aplicación** de Windows, con el origen `WIN-ENS` (la herramienta lo registra la primera vez). Así queda constancia de cada ejecución aunque se borren los archivos de `Logs`, y se puede recoger con un sistema de recogida de eventos.

| Id. | Nivel | Cuándo |
|---|---|---|
| `1000` | Información | Empieza la acción sobre un perfil (o una copia, en `Restore`). |
| `1001` | Información | La acción termina con el código `0`. |
| `1002` | Advertencia | La acción termina con el código `2` (algo pendiente). |
| `1003` | Error | La acción termina con cualquier otro código, también si se cancela o se interrumpe. |

El evento final indica el resultado, el código de salida, el perfil, la copia restaurada, los recuentos (cumplen, no cumplen, no comprobadas, excepciones, no aplican, acciones manuales, no configuradas, cambios previstos, valores restaurados y errores), el operador y su SID, el equipo y su `MachineId`, la hora de inicio, la versión de la herramienta y el nombre del archivo de registro. Solo se escribe si se escribió el de inicio, así que una ejecución que se detiene antes de empezar la acción (por ejemplo, por los permisos de la carpeta o por un error de configuración) no deja eventos. Un fallo al escribir en el registro de eventos nunca detiene la ejecución: solo se anota en el archivo de registro.

---

## Tratamiento de datos y conservación

La herramienta guarda en su carpeta:

| Carpeta o archivo | Contenido | Datos personales |
|---|---|---|
| `Logs/<MachineId>` | Registro de cada ejecución (`.log`), estado final (`.json`), resultados (`.csv`), informes de evidencias (`_evidencias.json` y `.sha256`) y el aviso de reinicio pendiente (`pending-restart.json`). | Nombre del equipo, cuenta y SID del operador, y, en los valores de algunas políticas, nombres y SID de cuentas (por ejemplo, las cuentas cuya contraseña no caduca, las que tienen cada derecho de usuario o los perfiles con valores distintos en las políticas de usuario) y nombres de servicios o tareas. |
| `Backups/<MachineId>` | Copias de seguridad (ver [Copias de seguridad y restauración](#copias-de-seguridad-y-restauración)). | Nombre del equipo, cuenta y SID del operador, y los identificadores de cuentas de algunas políticas, como `Pwd_ExpireEnabled`. |
| `Temp` | Archivos temporales de cada ejecución, en su propia carpeta, que se borran al terminar. Las carpetas que deja una ejecución interrumpida se borran al arrancar la siguiente. | Los que contengan las plantillas que se pasan a `secedit` (por ejemplo, SID de cuentas), solo mientras dura la ejecución. |
| `config.json` y `config.json.bak` | Configuración y la versión anterior que se guarda antes de cada cambio. | Los que ponga la organización (por ejemplo, en `PasswordNeverExpiresExclusions` o en `ApprovedBy` de `PolicyExceptions`). |

`Logs`, `Backups` y `Temp` se crean con permisos solo para `SYSTEM`, `Administradores` y la cuenta que ejecuta la herramienta. La herramienta no envía datos fuera del equipo por sí misma; la única excepción es la contraseña de recuperación de BitLocker, si el operador elige guardarla en una carpeta de red.

Son datos personales (RGPD): la organización debe fijar cuánto tiempo los conserva. Con `LogRetentionDays` mayor que `0`, al arrancar se eliminan los archivos de `Logs` más antiguos que ese número de días (nunca los de la ejecución en curso ni `pending-restart.json`). Las copias de seguridad no se eliminan nunca de forma automática, porque son las que permiten deshacer los cambios: bórralas a mano cuando ya no las necesites. El resumen del registro de eventos de Windows sigue la retención que tenga configurada el registro Aplicación.

---

## Aviso legal de inicio de sesión

Las políticas `Logon_LegalNoticeCaption` y `Logon_LegalNoticeText` muestran un aviso antes de iniciar sesión. Su título y su texto se configuran en `config.json`:

- `LegalNoticeCaption`: título del aviso.
- `LegalNoticeText`: texto del aviso. Debe identificar a la organización y remitir a su política de uso de los dispositivos y a su información sobre protección de datos.

Si se configuran, la política exige ese título o texto (sin distinguir mayúsculas de minúsculas) y lo escribe si el equipo tiene otro. Si se dejan vacíos (el valor por defecto), se respeta el aviso que ya tenga el equipo y, si no tiene ninguno, se escribe uno genérico; en ese caso, al aplicar el perfil se avisa de que conviene personalizarlo. El texto genérico no identifica a la organización, así que no basta para cumplir lo anterior: revisa su redacción con el delegado de protección de datos (DPD) de la organización. El archivo `config.json` se lee como UTF-8, así que admite tildes.

---

## Estructura General del Proyecto

La lógica está en el módulo de PowerShell `WinEns` (`Modules/WinEns/`); el script principal (`Main.ps1`) actúa como punto de entrada.

- **Main.ps1**: Script principal (entry point).

  - Si se ejecuta en un PowerShell de 32 bits en un Windows de 64 bits, se vuelve a lanzar con el de 64 bits en la misma consola y devuelve su código de salida.
  - Comprueba privilegios de administrador y eleva si es necesario, con el mismo PowerShell y reenviando los parámetros recibidos; espera a que termine el proceso elevado y devuelve su código de salida.
  - Comprueba los permisos de la carpeta de la herramienta antes de cargar ningún otro script (ver [Ubicación y permisos](#ubicación-y-permisos)).
  - Importa el módulo `WinEns` y llama a `Invoke-WinEns`, que inicializa la configuración y los directorios de logs y backups, ejecuta la acción indicada por parámetros (CLI) o muestra el menú de acciones.
  - Al terminar, espera a que se pulse Enter (salvo con `-Quiet`, si la sesión no es interactiva o si la entrada está redirigida) y devuelve el código de salida de la ejecución.

- **Main.bat**: Lanzador para `cmd`. Usa el Windows PowerShell de 64 bits aunque se ejecute desde un `cmd` de 32 bits, reenvía todos los parámetros a `Main.ps1` y devuelve su código de salida.

- **Modules/WinEns/**: Módulo con toda la lógica. `WinEns.psm1` carga los archivos de `Private/` y `Public/` y solo exporta `Invoke-WinEns` y `Get-WinEnsVersion`. El estado de cada ejecución vive en variables del módulo, no en variables globales.

  - **Public/Invoke-WinEns.ps1**: Prepara la ejecución (información, carpetas, registros y configuración), impide dos ejecuciones simultáneas y ejecuta la acción o el menú.
  - **Private/Cli.ps1**: Menú de acciones, selección de perfiles y copias, preparación de las carpetas de datos, conservación de los registros y final de cada ejecución con su código de salida.
  - **Private/State.ps1**, **Private/Exit.ps1** y **Private/Strict.ps1**: Estado de la ejecución, final de la ejecución (el módulo nunca llama a `exit`) y lectura segura de miembros opcionales con `Set-StrictMode`.
  - **Private/InstallSecurity.ps1**: Comprobación y reparación de los permisos de la carpeta de la herramienta.
  - **Private/Config.ps1** y **Private/ConfigSchema.ps1**: Gestión del archivo de configuración (`config.json` por defecto) y su sincronización con los perfiles; esquema de las claves (tipo, valor por defecto, descripción y validación), del que se genera la tabla de [Configuración](#configuración).
  - **Private/Catalog.ps1**: Localiza el archivo de cada política (el del perfil o el del catálogo), la lista de políticas de un perfil y las excepciones de `PolicyExceptions`.
  - **Private/Manifest.ps1**: Lectura del manifest de cada perfil y del orden de ejecución.
  - **Private/Version.ps1**: Versión de la herramienta (ver [CHANGELOG.md](CHANGELOG.md)).
  - **Private/PrintsAndLogs.ps1**: Funciones de impresión y registro con formato homogéneo y colores (`Show-Info`, `Show-Error`, `Show-Success`, etc.) y CSV de resultados.
  - **Private/EventLog.ps1**: Resumen de cada ejecución en el registro de eventos de Windows (ver [Registro de eventos de Windows](#registro-de-eventos-de-windows)).
  - **Private/Utils.ps1**: Funciones de utilidad, conversión y validación recursiva de objetos, guardado de archivos en disco (backups, info), etc.
  - **Private/PolicySchema.ps1** y **Private/Templates.ps1**: Validación de los metadatos de las políticas (`PolicyMeta`): valores admitidos de cada campo y plantillas con los campos obligatorios de cada tipo (ver [Referencia de los metadatos](#referencia-de-los-metadatos-policymeta)).
  - **Private/Policy.Registry.ps1**, **Policy.UserRegistry.ps1**, **Policy.Security.ps1**, **Policy.Service.ps1**, **Policy.FileSecurity.ps1**, **Policy.WindowsComponent.ps1**, **Policy.AuditSubcategory.ps1** y **Policy.Custom.ps1**: Ejecución de cada tipo de política, con las funciones comunes en **PolicyCommon.ps1** y el uso de `secedit` en **Secedit.ps1**.
  - **Private/LocalAccounts.ps1**: Cuentas locales y miembros del grupo Administradores, leídos con ADSI.
  - **Private/ProfileExecutor.ps1**: Orquesta la ejecución de perfiles completos recorriendo grupos y políticas.
  - **Private/BackupStore.ps1**: Metadatos, comprobación de integridad y selección de las copias de seguridad.
  - **Private/SafeOperation.ps1**: Detección de sesiones de Escritorio remoto y máquinas virtuales, puntos de restauración y aviso de reinicio pendiente.
  - **Private/SystemInfo.ps1**: Versión de Windows, ciclo de vida de su soporte y detección de equipos gestionados (dominio, Microsoft Entra ID o MDM).
  - **Private/Evidence.ps1**: Informe de evidencias de una comprobación y su hash.

- **Policies/**: Catálogo de políticas. Cada política se define una sola vez, en `Policies/<grupo>/<política>.psd1` (un archivo de datos con sus metadatos) o, si es de tipo `Custom`, en `Policies/<grupo>/<política>.ps1`, y la usan todos los perfiles que la incluyen. Los grupos (por ejemplo, `OP_ACC_4`) siguen la numeración de CLARA (ver [Medidas del ENS](#medidas-del-ens)). La lista de políticas de cada perfil, con su valor esperado, está en [docs/POLITICAS.md](docs/POLITICAS.md).

- **Profiles/**: Carpeta con los perfiles (**ENS_599AB25/**, **Media_Estandar/**, **Media_UsoOficial/**, **Alta_UsoOficial/**).

  - El manifest `profile.manifest.json` de cada perfil indica la guía para la que está pensado y qué grupos y políticas del catálogo aplica, en el orden en que se ejecutan (ver [Orden de ejecución de grupos y políticas](#orden-de-ejecución-de-grupos-y-políticas)).
  - Un perfil puede tener su propia versión de una política en `Profiles/<perfil>/<grupo>/<política>.psd1` (o `.ps1`), que sustituye a la del catálogo en ese perfil. Por ejemplo, `Media_Estandar` tiene su propia `UserRights_AddWorkstationsToDomain`, porque la guía fija para él un valor distinto del de los perfiles de uso oficial, y `ENS_599AB25` tiene las suyas de `Service_UsoSvc`, `Service_ShellHWDetection`, `EventLog_Sec_MaxSize` y `UserRights_AddWorkstationsToDomain`.

- **docs/**, **tools/** y **tests/**: Documentación (tabla de políticas generada y correspondencia con el paquete de la CCN-STIC-599AB25), scripts de mantenimiento (tablas de políticas y de configuración, manifests y paquete de cada versión) y tests de Pester. No intervienen en la ejecución. **tools/** y **tests/** no se incluyen en el paquete de cada versión; **docs/** sí (ver [Desarrollo](#desarrollo)).

- **Logs/**: Directorio, con una subcarpeta por equipo (`MachineId`), donde se almacenan:

  - Archivos `.log` con los mensajes de ejecución. La primera línea indica la versión, la hora de inicio, el operador y su SID, el equipo, el `MachineId` y la versión de PowerShell.
  - Archivos `.json` con el estado final de la ejecución del perfil, sus grupos y sus políticas, el operador y el equipo.
  - Archivos `.csv` con los resultados de la comprobación del sistema, en caso de que esté habilitado el guardado en la configuración (ver [Resultados en CSV](#resultados-en-csv)).
  - Informes de evidencias (`_evidencias.json`) de cada comprobación, con su hash en un archivo `.sha256` (ver [Informe de evidencias](#informe-de-evidencias)).
  - `pending-restart.json`, que indica que hay un reinicio pendiente desde la última aplicación o restauración.

- **Backups/**: Directorio donde se almacenan copias de seguridad del sistema antes de aplicar cambios, organizadas por máquina y perfil (ver [Copias de seguridad y restauración](#copias-de-seguridad-y-restauración)).

- **Temp/**: Directorio para los archivos temporales (por ejemplo, las plantillas que se pasan a `secedit`). Cada ejecución usa su propia carpeta (`Temp/<fecha>_<proceso>`), cada operación usa un nombre aleatorio y borra sus archivos al terminar.

---

## Funcionamiento Paso a Paso

1. **Inicio (Main.ps1)**

   - Si el proceso es de 32 bits en un Windows de 64 bits, se vuelve a lanzar con el PowerShell de 64 bits.
   - Comprueba privilegios de administrador y eleva si es necesario.
   - Comprueba que la carpeta de la herramienta solo pueda modificarla un administrador. Si no es así, detiene la ejecución u ofrece reparar los permisos.
   - Importa el módulo `WinEns` y llama a `Invoke-WinEns`, que comprueba que no haya otra ejecución en curso y crea el objeto con la información de la ejecución (operador, equipo, hora de inicio).
   - Inicializa la configuración y los directorios de logs, backups y temporales, comparando configuración con la estructura real de archivos y mostrando discrepancias, y elimina los registros antiguos si `LogRetentionDays` lo indica.
   - Si se proporciona `-Action`, se omite el menú y se ejecuta directamente la acción indicada; en caso contrario, se muestra el menú y se gestiona la selección del usuario.

2. **Ejecución de perfiles y grupos**

   - `Invoke-WinEns` (a través de `Cli.ps1`) escribe el evento de inicio y llama a `Invoke-Profile` dentro de `ProfileExecutor.ps1`, que:
     - Inicializa todos los grupos y políticas definidos en el manifest y habilitados en la configuración (en `Restore`, los que contiene la copia).
     - En `Set`, calcula qué políticas no cumplen, excluye las que podrían cortar el acceso o no se pueden deshacer, muestra los cambios previstos y pide confirmación. Después crea un punto de restauración y la copia de respaldo de las políticas que van a cambiar.
     - En `Restore`, comprueba qué políticas tienen un valor distinto del de la copia, muestra los cambios (valor actual frente al de la copia) y guarda una copia del estado actual de esas políticas antes de restaurarlas.
     - Ejecuta la acción (`Test`, `Set` o `Restore`) sobre los grupos y políticas afectados.
     - Valida los resultados en iteraciones sucesivas hasta que todas las políticas estén correctamente aplicadas/restauradas o se alcance el máximo configurado (`MaxValidationIterations`).

3. **Flujo Test / Set / Restore**

   - En modo **Test**, se comprueba el estado de las políticas sin modificar el sistema.
   - En modo **simulación** (`-WhatIf` o la opción del menú), se muestra lo que haría `Set` sin modificar nada ni crear copias.
   - En modo **Set**, se aplican los cambios, creando backups previos, y se valida que los ajustes se apliquen correctamente con iteraciones.
   - En modo **Restore**, se restauran los valores desde una copia de seguridad seleccionada y se valida que las políticas recuperen su valor original.
   - En ejecución no interactiva:
     - En **Test/Set**, `-ProfileName` es obligatorio y se omite la selección de perfil.
     - En **Restore**, `-BackupName` es obligatorio y se omite la selección de copia; con `-Action RestoreLast` se restaura automáticamente la copia más reciente creada al aplicar un perfil.

4. **Registro e impresión**
   - Todos los mensajes y resultados se registran en un archivo `.log`.
   - El estado de ejecución general, perfiles, grupos y políticas se registra en un `.json`.
   - En modo **Test**, los resultados pueden guardarse en `.csv` si está habilitado en la configuración, y se guarda el informe de evidencias.
   - Al terminar, se escribe el evento final en el registro de eventos de Windows.
   - Los mensajes en pantalla usan colores y un formato homogéneo. Las tablas de resultados tienen las columnas `Política`, `Esperado` y `Actual`.

---

## Cómo Empezar a Usarlo

1. **Descarga** el paquete de la versión (`win-ens-<versión>.zip`) y su hash (`win-ens-<versión>.zip.sha256`) desde la página de versiones (*Releases*) del repositorio, o clona el repositorio con `git`.
2. **Comprueba el paquete** antes de extraerlo. Desde PowerShell, en la carpeta de la descarga (sustituye la versión):

   ```powershell
   $esperado = (Get-Content .\win-ens-3.0.0.zip.sha256).Split(' ')[0]
   $real = (Get-FileHash .\win-ens-3.0.0.zip -Algorithm SHA256).Hash
   if ($real -eq $esperado) { 'Hash correcto' } else { 'El hash NO coincide: no uses el paquete' }
   Unblock-File .\win-ens-3.0.0.zip
   ```

   `-eq` no distingue mayúsculas de minúsculas, así que da igual que el archivo `.sha256` esté en minúsculas. `Unblock-File` quita la marca de "descargado de Internet" del `.zip` antes de extraerlo, para que no la hereden los scripts (si no, PowerShell puede pedir confirmación o negarse a cargarlos). El hash solo prueba que el paquete no se ha dañado ni cambiado respecto al que se publicó: compáralo con el de la página de la versión, no con uno recibido por otra vía.
3. **Extrae o clona** la herramienta en una carpeta local que solo puedan modificar los administradores, por ejemplo `%ProgramFiles%\WIN-ENS` (ver [Ubicación y permisos](#ubicación-y-permisos)). **No la instales en una carpeta sincronizada con la nube** (OneDrive, Nextcloud, Dropbox, Google Drive...): el cliente de sincronización se ejecuta con la cuenta del usuario y puede reemplazar los scripts con una versión modificada en otro equipo, que luego se ejecutaría como administrador; además subiría a la nube las copias de seguridad y los registros, que contienen datos personales.
4. **Ejecuta** `Main.ps1` (o `Main.bat`) con PowerShell **como Administrador** (o deja que el script fuerce la elevación).
5. Selecciona la acción y el perfil a aplicar, o usa parámetros para ejecución no interactiva. Empieza por una comprobación y una simulación antes de aplicar nada.
6. Consulta las carpetas `Logs` y `Backups` para ver resultados y copias, y revisa la salida en pantalla para seguir la ejecución.

---

## Configuración

La configuración está en `config.json`, en la carpeta de la herramienta (o en el indicado con `-ConfigFile`, que debe ser una ruta relativa dentro de esa carpeta). Si no existe, se crea al arrancar con los valores por defecto y con todas las políticas habilitadas. El archivo se lee como UTF-8 y solo se escribe cuando cambia su contenido (por ejemplo, al añadir políticas nuevas desde el menú), siempre como UTF-8 con BOM; antes de sobrescribirlo, la versión anterior se guarda en `config.json.bak`. La opción "Ver configuración" del menú muestra el valor de cada clave y las diferencias con los perfiles.

<!-- config-table:start -->
| Clave | Por defecto | Descripción |
|---|---|---|
| `EnforceMinimumPolicyValues` | `false` | Si está activado, se exige exactamente el valor del perfil. Si no, se aceptan los valores más estrictos (por ejemplo, una longitud mínima de contraseña mayor) y cualquiera de los valores permitidos. |
| `TestOnlyEnabled` | `false` | Si está activado, `Test` solo comprueba las políticas habilitadas en `ScriptsEnabled`. Si no, comprueba todas las políticas (también las deshabilitadas) de los perfiles y grupos que figuran en `ScriptsEnabled`. |
| `SaveResultsAsCSV` | `false` | Guarda en `Logs` un CSV con el resultado de cada comprobación, con la medida del ENS de cada política. |
| `SaveEvidenceReport` | `true` | Guarda en `Logs` el informe de evidencias de cada comprobación y su hash (ver [Informe de evidencias](#informe-de-evidencias)). |
| `StopOnProfileError` | `true` | Detiene la ejecución ante cualquier error en un perfil, grupo o política. Si está desactivado, se continúa con el resto y la ejecución termina con el código `3`. |
| `MaxValidationIterations` | `5` | Número máximo de rondas para validar que todas las políticas se han aplicado o restaurado. Debe ser `1` o más: la validación no se puede omitir. |
| `RemoveUnknownPrivilegeSetEntries` | `false` | En los derechos de usuario (`PrivilegeSet`), solo afecta a `Set`: si el valor esperado contiene cuentas o grupos cuyo nombre no se puede traducir a un SID en este equipo, los quita de la lista que se escribe. Si está desactivado, la política no se aplica (se produce un error) y se indica que se active esta opción. Al comprobar, las entradas del equipo que no se pueden traducir a un SID hacen que la política no cumpla, sin detener la ejecución. |
| `CreateRestorePoint` | `true` | Crea un punto de restauración del sistema antes de aplicar un perfil (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)). |
| `LegalNoticeCaption` | `""` | Título del aviso legal de inicio de sesión (ver [Aviso legal de inicio de sesión](#aviso-legal-de-inicio-de-sesión)). |
| `LegalNoticeText` | `""` | Texto del aviso legal de inicio de sesión. |
| `AdministratorAccountName` | `""` | Nombre que debe tener la cuenta integrada de administrador. Si está vacío, solo se comprueba que no conserva el nombre predeterminado y la herramienta no la renombra: queda como acción manual. Conviene un nombre que no sea fácil de adivinar. |
| `GuestAccountName` | `""` | Nombre que debe tener la cuenta integrada de invitado. Si está vacío, solo se comprueba que no conserva el nombre predeterminado y la herramienta no la renombra: queda como acción manual. |
| `VirtualMachineExceptions` | `true` | En una máquina virtual, las políticas que deshabilitarían los servicios de integración con el hipervisor (las que tienen `AccessRisk` `VirtualMachine`, como `HvHost` o los `vmic*`) se tratan como una excepción justificada: `Test` no las cuenta como incumplidas y `Set` no las aplica. Si está desactivado, se tratan como el resto. |
| `StopDisabledServices` | `false` | Si está activado, `Set` detiene los servicios que deshabilita y que están en ejecución. Si no, siguen en ejecución hasta que se reinicia el equipo y se indican como pendientes de reinicio. |
| `BitLockerUsedSpaceOnly` | `false` | Al cifrar la unidad del sistema con BitLocker, cifra solo el espacio usado (más rápido). Si está desactivado, se cifra la unidad completa, que también protege los restos de datos borrados que quedan en el espacio libre. |
| `BitLockerRecoveryFolder` | `""` | Carpeta que se propone para guardar la clave de recuperación de BitLocker (por ejemplo, en una unidad extraíble cifrada con BitLocker To Go o en una carpeta de red: `FVE_RdvDenyWriteAccess` deja en solo lectura las unidades extraíbles sin cifrar). Solo se usa como propuesta en la pregunta interactiva: el cifrado nunca se activa sin ella. |
| `PasswordNeverExpiresExclusions` | `[]` | Cuentas locales (nombre o SID) a las que la política `Pwd_ExpireEnabled` no quita nunca la opción "La contraseña nunca expira", por ejemplo, cuentas que usa una aplicación con la contraseña guardada. Se indican como acción manual. Ejemplo: `["svc_backup", "S-1-5-21-...-1001"]`. |
| `UpdateMaxDays` | `30` | Número máximo de días desde la última actualización de seguridad o acumulativa instalada para que la política `Update_Level` se cumpla (30, como CLARA). |
| `LogRetentionDays` | `0` | Días que se conservan los archivos de la carpeta `Logs` (registros, resultados e informes de evidencias). Al arrancar, se eliminan los más antiguos. Con `0` no se elimina nunca nada, y la organización decide cuánto tiempo los conserva. |
| `AsciiOutput` | `"auto"` | Con `true`, la consola muestra solo caracteres ASCII (sin símbolos ni marcos de dibujo); con `false`, usa siempre los símbolos; con `"auto"`, la herramienta decide según la consola en la que se ejecuta. |
| `CsvDelimiter` | `"auto"` | Separador del CSV de resultados: un único carácter (por ejemplo, `";"`) o `"auto"`, que usa el separador de listas de la configuración regional del equipo (`;` en español), para que Excel lo abra en columnas. |
| `PolicyExceptions` | `{}` | Excepciones a políticas, por perfil: `{ "<perfil>": { "<política>": { "Justification": "...", "ApprovedBy": "...", "Date": "AAAA-MM-DD", "Value": ... } } }`. `Justification` (texto no vacío) y `Date` (fecha `AAAA-MM-DD`) son obligatorias; `ApprovedBy` es opcional. Sin `Value`, la política es una excepción justificada: `Test` la muestra como "Excepción justificada" (no como incumplida) y `Set` y `Restore` no la modifican. Con `Value`, ese valor sustituye al esperado del perfil, la política se comprueba y se aplica con él y los informes la marcan como "Excepción (valor alternativo)". Los valores de la plantilla del CCN que son discutibles se mantienen por defecto: apartarse de ellos es una decisión de la organización, que asume el riesgo y debe dejarla justificada aquí. Un campo desconocido (por ejemplo, `Value` mal escrito) detiene la ejecución. |
| `ScriptsEnabled` | Todas habilitadas | Políticas habilitadas, por perfil y grupo: `{ "<perfil>": { "<grupo>": { "<política>": true } } }`. `Set` solo aplica las habilitadas (`true`); `Restore` no la tiene en cuenta, porque se basa en el contenido de la copia. |
<!-- config-table:end -->

Las claves desconocidas (por ejemplo, una mal escrita) se avisan al arrancar y no se tienen en cuenta, pero se conservan en el archivo. Las claves que faltan se añaden con su valor por defecto. Si el tipo o el valor de alguna no es válido (por ejemplo, un texto donde se espera `true` o `false`), la ejecución se detiene y el mensaje indica qué claves fallan y por qué.

Sobre `RemoveUnknownPrivilegeSetEntries`: al comprobar un derecho de usuario (`PrivilegeSet`), una entrada del equipo que no se puede traducir a una cuenta o grupo hace que la política no cumpla, pero la comprobación nunca se detiene, tampoco en `Test`. La opción solo afecta a `Set`, cuando el valor esperado contiene nombres que no existen en el equipo: si está activada, se quitan de la lista que se escribe; si no, la política no se aplica, se indica el error y se pide que se active la opción.

Al arrancar, se comparan los perfiles, grupos y políticas de `ScriptsEnabled` con los de cada perfil:

- Los **perfiles** que no están en `ScriptsEnabled` (por ejemplo, uno que trae una versión nueva de la herramienta) se añaden con todas sus políticas habilitadas. Por eso, para desactivar un perfil hay que poner sus políticas a `false`, no borrarlo del archivo.
- Los **grupos y políticas** nuevos de un perfil que ya está en el archivo no se añaden solos: no se ejecutan, se avisa de ello y la comprobación o la aplicación termina con el código `2` hasta que se añaden a la configuración desde "Ver configuración".
- Las políticas que ya no existen se muestran como diferencias.

### Excepciones a políticas

`PolicyExceptions` registra las decisiones de la organización de no aplicar una política, o de aplicarla con otro valor. Cada excepción indica su justificación (`Justification`, obligatoria), la fecha de la decisión (`Date`, `AAAA-MM-DD`, obligatoria) y, si se quiere, quién la aprobó (`ApprovedBy`). Los nombres de perfil y de política no distinguen mayúsculas de minúsculas, y un perfil o una política que no existen generan un aviso al arrancar.

- **Sin `Value`**: excepción justificada. `Test` muestra la política como "Excepción justificada" (no la cuenta como incumplida) y `Set` y `Restore` no la tocan. Es la única forma posible para las políticas `Custom` y para las de aplicaciones y capacidades (`Appx_*` y `Capability_*`, método `Absent`).
- **Con `Value`**: ese valor sustituye al esperado del perfil, y la política se comprueba y se aplica con él. Los informes la marcan como "Excepción (valor alternativo)". El valor debe ser válido para la política: un número entero dentro de sus cotas, un tipo de inicio de servicio (`Automatic`, `Manual`, `Disabled`...), una lista de textos para los métodos de conjuntos (`ExactSet`, `PrivilegeSet`, `KeepOnly`...), uno de `NoAuditing`, `Success`, `Failure` o `SuccessAndFailure` para la auditoría, o un SDDL que empiece por `D:` para los permisos de archivos. Si no lo es, la política da un error al cargarse durante la ejecución del perfil, que se trata como cualquier otro error (ver `StopOnProfileError`).

Al cargar la configuración solo se comprueba el formato de cada excepción: un campo desconocido, una justificación vacía, una fecha que no tiene el formato `AAAA-MM-DD` o un `Value` nulo detienen la ejecución antes de empezar.

En una máquina virtual con `VirtualMachineExceptions` activado, la herramienta añade sola una excepción justificada para los servicios de integración con el hipervisor; una excepción que la organización escriba para la misma política tiene prioridad.

Ejemplo: quitar Windows PowerShell 2.0 de la lista de características que conserva `ENS_599AB25` y conservar la aplicación Cámara:

```json
"PolicyExceptions": {
  "ENS_599AB25": {
    "OptionalFeatures_Minimal": {
      "Justification": "PowerShell 2.0 permite eludir el registro de bloques de script; no lo usa ninguna aplicación",
      "ApprovedBy": "Responsable de seguridad",
      "Date": "2026-12-09",
      "Value": ["Client-DeviceLockdown", "Client-KeyboardFilter", "Client-UnifiedWriteFilter", "Windows-Defender-ApplicationGuard", "WorkFolders-Client", "SmbDirect", "MSRDC-Infrastructure", "SearchEngine-Client-Package", "Windows-Defender-Default-Definitions", "Printing-PrintToPDFServices-Features", "NetFx4-AdvSrvs", "Internet-Explorer-Optional-amd64"]
    },
    "Appx_Camera": {
      "Justification": "La cámara se usa para videoconferencias",
      "Date": "2026-12-09"
    }
  }
}
```

### Valores discutibles de la plantilla

Algunos valores de las plantillas de la guía son discutibles, porque son menos seguros que el valor de Windows o porque rompen funciones del sistema. La herramienta los mantiene por defecto, para seguir la guía; apartarse de ellos es una decisión de la organización, que debe dejarla en `PolicyExceptions` con un `Value` y su justificación. La columna "Valor más seguro" indica cuál de los dos reduce la superficie de ataque, que no siempre es el de la plantilla.

| Políticas | Perfiles | Valor de la plantilla | Alternativa | Valor más seguro |
|---|---|---|---|---|
| `Service_WinRM`, `Service_SSDPSRV`, `Service_upnphost`, `Service_fdPHost`, `Service_FDResPub`, `Service_RasMan`, `Service_bthserv`, `Service_BTAGService`, `Service_BthAvctpSvc` | Heredados | `Automatic` (Windows usa `Manual`) | `Manual`, o `Disabled` si no se usan (Bluetooth, administración remota, descubrimiento de red) | La alternativa |
| `Service_Themes`, `Service_FontCache`, `Service_WerSvc` | Heredados | `Disabled` | `Manual` o `Automatic`, el valor de Windows: sin ellos se pierden los temas visuales, la caché de fuentes o el envío de informes de errores | La plantilla |
| `Service_edgeupdate`, `Service_edgeupdatem`, `Service_MicrosoftEdgeElevationService` | Heredados | `Disabled` | `Manual` o `Automatic`: con la plantilla Microsoft Edge no se actualiza solo, lo que va contra `op.exp.4` si no se actualiza por otra vía | La alternativa, salvo que Edge se actualice por otra vía |
| `Service_HvHost` y `Service_vmic*` | Heredados | `Disabled` | `Manual` en máquinas virtuales Hyper-V; ya lo cubre `VirtualMachineExceptions` | La plantilla, en un equipo físico |
| `UserRights_IncreaseBasePriority` | Todos | Solo Administradores | Añadir Window Manager Group (`*S-1-5-90-0`), que Windows incluye por defecto | La plantilla |
| `UserRights_CreateSymlinks` | Todos | Solo Administradores | Añadir Virtual Machines (`*S-1-5-83-0`) en equipos con Hyper-V | La plantilla |
| `UserRights_ProfileSystemPerformance` | Todos | Solo Administradores | Añadir `NT SERVICE\WdiServiceHost`, que usa el servicio de diagnóstico | La plantilla |
| `UserRights_LogonAsService` | `Media_UsoOficial`, `Alta_UsoOficial` | Nadie | Añadir Virtual Machines (`*S-1-5-83-0`) en equipos con Hyper-V y las cuentas de los servicios que lo necesiten | La plantilla |
| `Network_RemoteRegPathsAndSubpaths` | `Media_UsoOficial`, `Alta_UsoOficial` | Lista de Windows más `CertSvc` y `WINS` | La lista de Windows, sin esas dos rutas | La alternativa |
| `OptionalFeatures_Minimal` | `ENS_599AB25` | Conserva Windows PowerShell 2.0 | La misma lista sin `MicrosoftWindowsPowerShellV2Root` ni `MicrosoftWindowsPowerShellV2` (ver el ejemplo anterior) | La alternativa |
| `FVE_RdvDenyWriteAccess` | `ENS_599AB25` | `1` (unidades extraíbles sin cifrar en solo lectura) | `0` | La plantilla |
| `Defender_CFA_Enable` | `ENS_599AB25` | `1` (acceso controlado a carpetas) | `2` (solo auditoría) mientras se prueban las aplicaciones | La plantilla |
| `Devices_InstallDenyUnspecified` | `ENS_599AB25` | `1` (los usuarios estándar no instalan dispositivos) | `0` | La plantilla |
| `Accounts_AllowAdministratorLockout` | `ENS_599AB25` | `1` | `0`, si no se puede garantizar una segunda cuenta de administrador (ver [Desbloqueo de cuentas](#desbloqueo-de-cuentas)) | La plantilla |

Los derechos de usuario se comparan como conjuntos exactos: si Windows o una función instalada (Hyper-V, por ejemplo) añaden una cuenta del sistema, la política no cumple y `Set` la quita. Si se prefiere tolerarla, declara un `Value` con la lista de la plantilla más esa cuenta. Antes de usar un valor de esta tabla, comprueba en `docs/POLITICAS.md` el valor esperado de tu perfil y el nombre exacto de la política.

### Métodos de comparación

Cada política indica en `ComparisonMethod` cómo se compara el valor del equipo con el valor esperado (`ExpectedValue`):

| Método | Tipos | Cumple si el valor del equipo... |
|---|---|---|
| `AllowedValues` | `Registry`, `Security`, `Service` | Está en `AllowedValues`. Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. Al aplicar, se escribe `ExpectedValue`. |
| `LessOrEqual` | `Registry`, `Security` | Es menor o igual que `ExpectedValue` (y mayor o igual que `MinimumValue`, si se indica). Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. |
| `GreaterOrEqual` | `Registry`, `Security` | Es mayor o igual que `ExpectedValue` (y menor o igual que `MaximumValue`, si se indica). Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. |
| `ExactSet` | `Registry` | Contiene exactamente los mismos elementos que `ExpectedValue`, sin importar el orden ni los duplicados (valores de varias cadenas). Un valor que no existe no equivale a una lista vacía, salvo que tampoco exista el esperado. |
| `Subset` | `Registry` | Solo contiene elementos de `ExpectedValue` (sin distinguir mayúsculas de minúsculas). Una lista vacía cumple; un valor que no existe, no. Al aplicar, se quitan los elementos que sobran (o se escribe la lista esperada si no existe). Ninguna política lo usa todavía. |
| `NotEmpty` | `Registry` | No está vacío. Si lo está, se escribe `ExpectedValue` (lo usa el aviso legal cuando no se configura). |
| `PrivilegeSet` | `Security` | Asigna el derecho de usuario exactamente a las cuentas o grupos de `ExpectedValue`, comparados por su SID. Las entradas del equipo que no se pueden traducir a un SID hacen que no cumpla (ver `RemoveUnknownPrivilegeSetEntries`). Con `ToleratedValues`, también cumple si sobran solo cuentas de esa lista, que `Set` conserva; ninguna política lo usa todavía. |
| `SecurityDescriptor` | `FileSecurity` | Los permisos (DACL) del archivo o carpeta equivalen al SDDL de `ExpectedValue`, comparados de forma semántica (no como texto). |
| `Absent` | `WindowsComponent` | No hay ninguna aplicación o capacidad cuyo nombre coincida con `Pattern`. Al aplicar, se eliminan. |
| `KeepOnly` | `WindowsComponent` | Solo están habilitadas las características opcionales de `ExpectedValue`. Al aplicar, se deshabilitan las demás. |
| `AuditSetting` | `AuditSubcategory` | La subcategoría de auditoría tiene la configuración de `ExpectedValue` (`NoAuditing`, `Success`, `Failure` o `SuccessAndFailure`). |

En las políticas de registro, también se comprueba el tipo del valor (`ValueKind`): un valor con otro tipo no cumple aunque su contenido coincida (por ejemplo, "1 (REG_DWORD, se esperaba REG_SZ)"), y `Set` lo vuelve a escribir con el tipo declarado. Las políticas de tipo `Service` comparan el tipo de inicio del servicio con `ExpectedValue` (o con `AllowedValues`), y las de tipo `Custom` implementan su propia comprobación. Al restaurar, los valores de la copia se validan antes de aplicarlos con los rangos que admite Windows (no con las cotas del perfil), y se rechazan los que no tienen el formato esperado.

---

## Ejecución no interactiva (CLI)

Parámetros disponibles en `Main.ps1`:

- `-Action`: `Test`, `Set`, `Restore` o `RestoreLast`. Es obligatorio cuando la sesión no es interactiva (por ejemplo, en una tarea programada): sin él, la ejecución termina con el código `1` en lugar de esperar una respuesta en el menú.
- `-ProfileName`: nombre de la carpeta de perfil en `Profiles/`. Obligatorio con `Test` y `Set` en una ejecución no interactiva.
- `-BackupName`: nombre exacto de la carpeta en `Backups/<MachineId>/`. Obligatorio con `Restore` en una ejecución no interactiva.
- `-ConfigFile`: ruta alternativa a `config.json`, relativa a la carpeta de la herramienta y sin salir de ella (por ejemplo, `config\equipos-aula.json`). Se rechazan las rutas absolutas, las que llevan unidad y las que salen de la carpeta con `..`, porque la configuración decide qué se aplica como administrador y debe tener los mismos permisos que la herramienta.
- `-Quiet`: evita la pausa final. Tampoco hay pausa si la sesión no es interactiva o si la entrada está redirigida.
- `-RepairPermissions`: si los permisos de la carpeta de la herramienta no son seguros, los repara sin preguntar (ver [Ubicación y permisos](#ubicación-y-permisos)).
- `-WhatIf`: simula la aplicación del perfil (`-Action Set`, que se asume si no se indica). No modifica nada.
- `-Force`: asume los riesgos que, si no, harían que se excluyera una política o se cancelara la ejecución:
  - aplica también, sin preguntar, las políticas marcadas con `AccessRisk` que afectan al equipo (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)), incluidas la eliminación de componentes de Windows y los permisos de archivos del sistema; también en el menú interactivo, donde no se hace la pregunta de excluirlas;
  - aplica o restaura en un equipo gestionado (dominio, Microsoft Entra ID o MDM);
  - en una ejecución no interactiva, continúa aunque una carpeta superior a la de la herramienta permita a otras cuentas renombrarla o reemplazarla (ver [Ubicación y permisos](#ubicación-y-permisos)).

Los valores de `-ProfileName`, `-BackupName` y `-ConfigFile` no admiten comillas dobles (`"`). `Main.bat` reenvía a `Main.ps1` todos los parámetros que recibe y devuelve su código de salida, por ejemplo:

```bat
Main.bat -Action Test -ProfileName ENS_599AB25 -Quiet
```

Si se lanza desde un proceso de 32 bits (por ejemplo, un agente de gestión de 32 bits), `Main.bat` usa el Windows PowerShell de 64 bits, y `Main.ps1` hace lo mismo si se le llama directamente desde un PowerShell de 32 bits. Si hay que elevar, el proceso elevado se lanza en otra ventana; la herramienta espera a que termine y devuelve su código de salida. Dos ejecuciones simultáneas en el mismo equipo no son posibles: la segunda termina con el código `1`.

En ejecución no interactiva no se pide confirmación antes de aplicar o restaurar un perfil. Las políticas que podrían cortar el acceso o que no se pueden deshacer se excluyen salvo que se indique `-Force`, y una copia que no supera la comprobación de integridad, o cuyo origen no se puede comprobar, no se restaura.

Para comprobar qué cambiaría antes de aplicar un perfil en un equipo:

```bat
Main.bat -Action Set -ProfileName ENS_599AB25 -WhatIf -Quiet
```

### Códigos de salida

| Código | Significado |
| ------ | ----------- |
| `0` | La ejecución ha terminado correctamente y no queda nada pendiente. En `Test`, todas las políticas cumplen el perfil (o tienen una excepción justificada, o no aplican); con `-WhatIf`, no hay nada que cambiar. |
| `1` | Error o cancelación: entre otros, la operación se cancela, los permisos de la carpeta no son seguros, ya hay otra ejecución en curso, `-ConfigFile` no es válido, falta `-Action`, `-ProfileName` o `-BackupName` en una ejecución no interactiva, la configuración no es válida, o el equipo está gestionado y no se ha indicado `-Force` al aplicar o restaurar sin interacción. |
| `2` | La ejecución ha terminado, pero queda algo pendiente: en `Test`, hay políticas que no cumplen, [acciones manuales](#políticas-que-requieren-una-acción-manual) pendientes (por ejemplo, una versión de Windows sin soporte) o políticas y grupos del perfil que faltan en la configuración; con `-WhatIf`, hay cambios que aplicar, acciones manuales pendientes o políticas que faltan en la configuración; en `Set`, hay acciones manuales pendientes (incluidas las políticas excluidas por riesgo) o políticas que faltan en la configuración. |
| `3` | La acción (`Test`, `-WhatIf`, `Set` o `Restore`) ha terminado con errores (solo cuando `StopOnProfileError` está desactivado), o `Restore` ha terminado pero alguna política no se ha podido restaurar y ha quedado como acción manual (por ejemplo, porque la cuenta o el perfil de usuario ya no existe). |

---

## Simulación y protección del acceso

Antes de aplicar un perfil, la herramienta:

1. Calcula qué políticas no cumplen. Solo esas se cambian y se guardan en la copia de seguridad.
2. Busca entre ellas las marcadas con `AccessRisk`:
   - `RemoteDesktop` y `RemoteAccess`: deniegan o retiran el inicio de sesión por Escritorio remoto, deshabilitan sus servicios o bloquean las conexiones entrantes (`Firewall_*_DefaultInboundAction` en `ENS_599AB25`). También el `Firewall` de los perfiles heredados, cuando activarlo bloquearía el Escritorio remoto porque no hay ninguna regla de entrada habilitada que lo permita, y `Accounts_LimitBlankPwdToConsole`, porque las cuentas con contraseña en blanco dejan de poder iniciar sesión por Escritorio remoto. Solo se tienen en cuenta si la herramienta se ejecuta en una sesión de Escritorio remoto: la sesión actual suele mantenerse, pero no se podría volver a conectar.
   - `VirtualMachine`: deshabilitan los servicios de integración de Hyper-V (apagado ordenado, sincronización horaria, copias de seguridad del host...). Solo se tienen en cuenta si el equipo es una máquina virtual y `VirtualMachineExceptions` está desactivado; si está activado, son excepciones justificadas.
   - `MicrosoftAccount`: deshabilitan servicios que necesitan las cuentas Microsoft o de Microsoft Entra ID (`Service_wlidsvc` y `Service_cloudidsvc`). Solo se tienen en cuenta si el equipo tiene alguna de esas cuentas habilitada.
   - `MobileBroadband`: deshabilitan la banda ancha móvil (`Service_WwanSvc`). Solo se tienen en cuenta si el equipo tiene adaptadores de banda ancha móvil.
   - `IrreversibleRemoval`: eliminan aplicaciones, capacidades o características de Windows, que la herramienta no puede reinstalar. Se tienen en cuenta siempre al aplicar, nunca al restaurar.
   - `SystemFileAcl`: cambian los permisos de archivos y carpetas del sistema. Se tienen en cuenta siempre.

   En modo interactivo se pregunta si excluirlas (recomendado), aplicarlas o cancelar; en modo no interactivo se excluyen. Con `-Force` se aplican sin preguntar, en los dos modos. Las excluidas aparecen al final como acciones manuales pendientes.
3. Muestra los cambios previstos (valor esperado frente al actual) y pide confirmación. Si se va a aplicar `Pwd_MaximumPasswordAge`, avisa de las cuentas cuya contraseña caducará en ese momento. Con `-WhatIf` termina aquí; la simulación incluye las políticas `IrreversibleRemoval` y `SystemFileAcl` en la lista de cambios, para que se vean.
4. Si `CreateRestorePoint` está activado en la configuración (por defecto, sí), crea un punto de restauración del sistema. Requiere que la protección del sistema esté activada (la herramienta no la activa) y Windows solo crea uno cada 24 horas; si no se crea, se avisa y se pregunta si continuar.
5. Crea la copia de seguridad y aplica los cambios.

Al terminar un `Set` o un `Restore` que ha cambiado algo, se recomienda reiniciar: algunos ajustes (derechos de usuario, servicios, opciones de seguridad, características opcionales) no se aplican del todo hasta entonces. Si se ejecuta `Test` antes de reiniciar, se muestra un aviso, porque algunos resultados pueden no reflejar todavía los cambios, y el informe de evidencias marca las políticas afectadas.

---

## Servicios

- Un servicio que no está instalado en el equipo aparece como "No instalado" y cuenta como "no aplica": no desaparece del informe ni del CSV, y `Set` no intenta cambiarlo.
- Los servicios que Windows protege y cuyo tipo de inicio no se puede cambiar (acceso denegado) quedan como acción manual.
- Si el tipo de inicio no se puede cambiar por otro motivo, la herramienta lo escribe en el registro (valor `Start` del servicio) y el cambio queda pendiente de reinicio.
- Un servicio que se deshabilita sigue en ejecución hasta que se reinicia el equipo, salvo que `StopDisabledServices` esté activado, y se indica como pendiente de reinicio en el resultado y en el informe de evidencias.

---

## Copias de seguridad y restauración

Cada copia es una carpeta `Backups/<MachineId>/<fecha>_<perfil>` con un archivo JSON por grupo y un archivo `_metadata.json` con el tipo de copia, el perfil, la fecha, el equipo (`MachineId` y nombre), el operador, la versión de la herramienta y la huella SHA-256 de cada archivo.

Las copias guardan solo lo necesario para deshacer los cambios, pero algunas contienen identificadores de cuentas de usuario (nombres y SID), como la de `Pwd_ExpireEnabled`, que solo incluye las cuentas que la ejecución puede cambiar. La herramienta no las elimina nunca de forma automática (ver [Tratamiento de datos y conservación](#tratamiento-de-datos-y-conservación)).

- Al aplicar un perfil, solo se guardan las políticas que van a cambiar. Si no hay nada que cambiar, no se crea ninguna copia.
- Antes de restaurar, se comprueba qué políticas tienen hoy un valor distinto del de la copia: solo esas se copian y se restauran, y se muestra cada cambio (valor actual y valor de la copia). Si todas coinciden, no se cambia nada ni se crea ninguna copia. Al terminar, se muestra un resumen de lo restaurado.
- Antes de restaurar, se guarda una copia del estado actual de esas políticas (tipo `PreRestore`), de modo que la propia restauración también se puede deshacer. Si esa copia no se puede guardar, no se restaura nada. Restaurar una copia `PreRestore` vuelve a aplicar valores del perfil, así que antes se hacen las mismas comprobaciones de `AccessRisk` que al aplicarlo (salvo `IrreversibleRemoval`, porque la restauración nunca elimina componentes). En una ejecución no interactiva, las políticas afectadas se excluyen salvo que se indique `-Force`, y la restauración termina con el código `3`. Las copias cuyo tipo no se puede confirmar (sin metadatos válidos, como las creadas con versiones anteriores) solo se restauran en modo interactivo (ver el último punto), y en ellas se hacen las mismas preguntas por precaución.
- La restauración se basa en el contenido de la copia, no en el perfil ni en la configuración actuales: se restauran las políticas que contiene la copia, aunque el perfil se haya desactivado en la configuración. Las políticas o grupos que ya no existen en el perfil se muestran como no restaurados. Los valores de la copia se validan antes de aplicarlos (ver [Métodos de comparación](#métodos-de-comparación)).
- La restauración no reinstala las aplicaciones, capacidades ni características eliminadas: las deja como acción manual. Tampoco descifra la unidad cifrada con BitLocker (indica cómo hacerlo con `manage-bde -off`).
- `RestoreLast` restaura la copia más reciente creada al aplicar un perfil, sin tener en cuenta las copias `PreRestore`, para no volver a un estado ya adecuado, ni las copias incompletas (la ejecución que las creó se interrumpió antes de cambiar nada), ni las que tienen una fecha posterior a la actual (con un margen de 90 minutos por el cambio de hora). Si la copia más reciente tiene archivos dañados o que no se pueden leer, se selecciona igualmente y la comprobación de integridad detiene la restauración, en lugar de restaurar en silencio una copia más antigua.
- Antes de restaurar se comprueba la integridad de la copia: que pertenezca a este equipo (`MachineId`), que los nombres sean válidos y que los archivos no se hayan modificado. Si se creó en un equipo con otro nombre (por ejemplo, en una imagen clonada), se avisa. Las huellas detectan archivos dañados o editados, pero no son una firma: la protección frente a modificaciones malintencionadas la dan los permisos de la carpeta (ver [Ubicación y permisos](#ubicación-y-permisos)). En modo interactivo se puede restaurar igualmente una copia con errores tras confirmarlo; en modo no interactivo, no.
- Las copias cuyo origen o integridad no se pueden comprobar (sin metadatos, como las creadas con versiones anteriores, incompletas o sin el equipo en el que se crearon) solo se restauran en modo interactivo, tras confirmarlo; una ejecución no interactiva las rechaza con el código `1`.

---

## Políticas que requieren una acción manual

Algunas políticas no se ajustan automáticamente porque hacerlo podría dejar el equipo o una cuenta sin servicio. En esos casos la herramienta no cambia nada, lo indica al final de la ejecución y termina con el código `2`.

En todos los perfiles:

- **Duración del bloqueo de cuenta** (`AccountLockoutDurationResetTime`): si el umbral de bloqueo es `0` o no está definido, las cuentas nunca se bloquean y la duración no tiene efecto; hay que habilitar `AccountLockoutThreshold`.
- Las políticas excluidas por riesgo (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)), los servicios protegidos por Windows (ver [Servicios](#servicios)) y los perfiles de usuario cuyo registro no se ha podido cargar.
- Una versión de Windows que ya no recibe actualizaciones de seguridad (ver [Versión de Windows y gestión del equipo](#versión-de-windows-y-gestión-del-equipo)).

En `ENS_599AB25`:

- **Cifrado de la unidad del sistema** (`BitLocker_OSVolume`): si la unidad no está cifrada y la ejecución no es interactiva (o es una simulación), si no hay un TPM preparado, si el cifrado está pendiente de reinicio o en curso, si la unidad se está descifrando o está cifrada con otro método, si la protección está suspendida o si falta el protector TPM y PIN, queda como acción manual con lo que hay que hacer (con el comando de `manage-bde` que corresponda).
- **LAPS** (`LAPS_Configured`): solo aplica a los equipos unidos a un dominio o a Microsoft Entra ID (en un equipo independiente aparece como "no aplica"). La herramienta no configura Windows LAPS: si no está configurado, queda como acción manual, que se resuelve con la directiva de grupo o con Intune.
- **Nombres de las cuentas integradas** (`Accounts_RenameAdministrator` y `Accounts_RenameGuest`), si `AdministratorAccountName` o `GuestAccountName` están vacíos y la cuenta conserva su nombre predeterminado.

En los perfiles heredados:

- **Nivel de actualización** (`Update_Level`): comprueba que la última actualización de seguridad o acumulativa instalada tenga menos de `UpdateMaxDays` días (30 por defecto). Las busca en las revisiones instaladas de tipo "Security Update" y en el historial local de Windows Update (categorías de actualizaciones de seguridad y acumulativas), sin contar las firmas de Microsoft Defender (KB2267602) ni la herramienta de eliminación de software malintencionado (KB890830), y muestra el KB, su fecha y la compilación del sistema. No instala actualizaciones: hay que hacerlo desde Windows Update y reiniciar. No cuenta las actualizaciones pendientes, porque requería una búsqueda en línea lenta.
- **Antivirus** (`Antivirus`): comprueba que haya un antivirus activo con todas sus protecciones: si es Microsoft Defender, que esté en modo normal y que sus firmas tengan 7 días o menos; si es de otro fabricante, que Windows lo indique con las firmas al día. Si no lo hay, hay que activarlo desde Seguridad de Windows.
- **Firewall** (`Firewall`): comprueba el estado efectivo (el que resulta de la configuración local y de las directivas) de los perfiles Dominio, Privado y Público: que estén activados, que bloqueen las conexiones entrantes por defecto (un valor sin configurar cuenta como bloqueo), que permitan o bloqueen las salientes (bloquearlas es más estricto que la plantilla y también se acepta), que registren los paquetes descartados y que el registro tenga 4096 KB o más. Si hay un firewall de terceros activo, la política cumple y la configuración del Firewall de Windows se muestra como no verificable. `Set` solo cambia los perfiles que fallan y nunca reduce el tamaño del registro. Los valores que fija una directiva de grupo quedan como acción manual.
- **Cuentas cuyas contraseñas nunca expiran** (`Pwd_ExpireEnabled`): activa la caducidad de la contraseña de las cuentas locales habilitadas (salvo Invitado, DefaultAccount, WDAGUtilityAccount y las de `PasswordNeverExpiresExclusions`). No cambia las cuentas que usan servicios, tareas programadas con contraseña guardada o el inicio de sesión automático de Windows, ni las vinculadas a una cuenta Microsoft o Entra ID, ni las que tienen activada la opción "El usuario no puede cambiar la contraseña", ni las que tienen una contraseña más antigua que la duración máxima (caducaría en ese momento): hay que cambiar antes esa contraseña. La copia de seguridad solo guarda las cuentas cuya contraseña nunca expira (o, antes de restaurar, las cuentas que contiene la copia que se restaura). Al restaurar una copia que vuelve a activar la caducidad (por ejemplo, una copia `PreRestore`), se hacen las mismas comprobaciones. La duración máxima se lee de nuevo justo antes de ajustar la política, después de aplicar `Pwd_MaximumPasswordAge`. Las cuentas usadas de otras formas (por ejemplo, aplicaciones que inician sesión con una contraseña guardada) no se pueden detectar: revisa la lista de la columna `Actual` antes de aplicar el perfil.

Cuando la herramienta no puede cambiar nada de una política (por ejemplo, no hay ninguna actualización reciente o todas las cuentas afectadas requieren una acción manual), la política no se cuenta como un cambio previsto: no genera copia de seguridad, punto de restauración ni aviso de reinicio, y solo aparece entre las acciones manuales pendientes, también con `-WhatIf`.

Al restaurar, las cuentas o perfiles de usuario de la copia que ya no existen, o cuyo registro no se puede cargar, los componentes eliminados y los valores que la copia no permite restaurar (por ejemplo, una opción de seguridad que no estaba definida originalmente y que `secedit` no puede eliminar) se muestran como acciones manuales pendientes y la restauración termina con el código `3`.

---

## Políticas de usuario (HKCU)

Las políticas de registro con rutas `HKCU:\` (por ejemplo, las del protector de pantalla de los perfiles de uso oficial) se aplican a todos los perfiles de usuario del equipo y al perfil `Default`, que es la plantilla de los usuarios que inician sesión por primera vez, no solo al administrador que ejecuta la herramienta. Los registros de los usuarios que no han iniciado sesión se cargan temporalmente y se descargan al terminar. Un perfil cuyo registro no se puede cargar (por ejemplo, porque está en uso por otro proceso) se considera no conforme.

La copia de seguridad guarda el valor de cada perfil. Solo se modifican los perfiles que figuran en la copia: si queda alguno sin ajustar (por ejemplo, uno cuyo registro no se pudo cargar al crear la copia), se muestra como acción manual pendiente. Las copias anteriores, que solo tenían el valor del usuario que ejecutó la herramienta, se restauran únicamente en ese usuario.

---

## Ubicación y permisos

La herramienta se ejecuta como administrador y carga sus propios scripts, perfiles, configuración y copias de respaldo. Si un usuario sin privilegios pudiera modificar cualquiera de esos archivos, podría ejecutar código como administrador la siguiente vez que se usara la herramienta.

Por eso, al arrancar y antes de cargar ningún otro script, `Main.ps1` comprueba que:

- El propietario de la carpeta de la herramienta y de todo su contenido sea `SYSTEM`, `Administradores`, `TrustedInstaller` o el usuario que la ejecuta.
- Ninguna otra cuenta o grupo (por ejemplo, `Usuarios` o `Usuarios autenticados`) tenga permisos de escritura, modificación o cambio de permisos.
- No haya enlaces simbólicos, puntos de unión ni otros puntos de reanálisis dentro de la carpeta, y que la propia carpeta no lo sea.
- En un clon de git, la carpeta `.git` y los archivos que git ejecuta o lee al arrancar (configuración, `HEAD`, *hooks*...) cumplan lo mismo; el resto de `.git` no se recorre.
- Ninguna carpeta superior permita a otras cuentas borrar, renombrar, reemplazar o cambiar los permisos de la carpeta de la herramienta. En modo interactivo se pregunta si continuar; en modo no interactivo la ejecución se cancela, salvo que se indique `-Force`, porque la reparación no puede corregir las carpetas superiores.

Si la comprobación falla, en modo interactivo se ofrece reparar los permisos; en modo no interactivo la ejecución se detiene, salvo que se indique `-RepairPermissions`. Si dentro de la carpeta hay enlaces simbólicos o uniones, no se reparan los permisos (`icacls` los seguiría y cambiaría los permisos de su destino): hay que eliminarlos antes. La reparación asigna la propiedad al usuario que ejecuta la herramienta (para que `git` sin elevar no rechace el repositorio), concede control total a `SYSTEM`, `Administradores` y el usuario actual, deja a `Usuarios` solo con lectura y ejecución y hace que todo el contenido herede esos permisos. Después vuelve a proteger `Logs`, `Backups` y `Temp`, que solo pueden leer `SYSTEM`, `Administradores` y el usuario que ejecuta la herramienta.

Instalar la herramienta en `%ProgramFiles%` evita la mayoría de problemas, porque esa carpeta ya tiene permisos adecuados. En carpetas como el escritorio, `Descargas` o una unidad compartida, lo normal es que la comprobación pida reparar los permisos. No uses una carpeta sincronizada con la nube (ver [Cómo Empezar a Usarlo](#cómo-empezar-a-usarlo)).

---

## Orden de ejecución de grupos y políticas

El archivo `Profiles/<Perfil>/profile.manifest.json` define qué políticas aplica el perfil y en qué orden. Cada política se busca primero en la carpeta del perfil y, si no está, en el catálogo (`Policies/`).

- Las políticas propias del perfil que el manifest no incluye se ejecutan al final (en orden alfabético), con un aviso. La herramienta nunca escribe el manifest mientras se ejecuta: para añadirlas, ejecuta `.\tools\Update-Manifests.ps1` y confirma el resultado en el repositorio.
- Las políticas del manifest que no existen ni en el perfil ni en el catálogo se mantienen en el manifest, que es la lista de políticas que requiere el perfil. Al arrancar se muestra un aviso, y `Test` y `Set` se detienen con un error, porque la copia de la herramienta está incompleta. `Restore` no se detiene: se basa en el contenido de la copia, y las políticas que ya no existen se muestran como no restauradas.

---

## Cómo añadir nuevas políticas

Consulta también [CONTRIBUTING.md](CONTRIBUTING.md), con el entorno de desarrollo y lo que hay que comprobar antes de enviar un cambio.

1. Crear carpeta de perfil en `Profiles/` si es necesario. Su `profile.manifest.json` debe incluir `Baseline` con la guía (`Guide`), la categoría (`Category`) y la información (`Information`) para las que está pensado y, si la guía tiene varias ediciones, la edición (`Edition`). En los perfiles heredados, la categoría (`MEDIA` o `ALTA`) debe coincidir con el principio del nombre de la carpeta. El manifest también admite `Legacy` (`true` en los perfiles de una guía anterior, que el menú muestra al final como heredados) y `Notice` (un aviso que se muestra al elegir el perfil).
2. Crear la carpeta del grupo en el catálogo (`Policies/`), si no existe.
3. Añadir el archivo de la política en la carpeta del grupo: un `.psd1` con la tabla de sus metadatos o, si es de tipo `Custom`, un `.ps1`. No puede haber un `.psd1` y un `.ps1` con el mismo nombre en la misma carpeta, y un `.psd1` no puede ser de tipo `Custom`. Si un perfil necesita otro valor, crear en `Profiles/<perfil>/<grupo>/` un archivo con el mismo nombre, que sustituye al del catálogo en ese perfil (debe tener el mismo `Name`, `Type` y `EnsMeasure`):
   - Si es un tipo soportado (`Registry`, `Security`, `Service`, `FileSecurity`, `WindowsComponent` o `AuditSubcategory`), el `.psd1` solo contiene la tabla de metadatos (ver [Referencia de los metadatos](#referencia-de-los-metadatos-policymeta)). Con `ConfigValueKey` la política toma su valor esperado de esa clave de la configuración cuando no está vacía (por ejemplo, `LegalNoticeCaption`).
   - Si es un tipo nuevo, usar tipo `Custom` en el objeto `$PolicyMeta` de un `.ps1` e implementar funciones `Initialize-Policy`, `Test-Policy`, `Backup-Policy`, `Set-Policy`, `Restore-Policy` y `Assert-Policy`.
   - En los métodos de comparación `LessOrEqual` y `GreaterOrEqual` se pueden indicar las cotas opcionales `MinimumValue` y `MaximumValue`. Úsalas cuando un valor extremo desactive el control: por ejemplo, en `AccountLockoutThreshold` (`LessOrEqual 5`), el valor `0` significa "no bloquear nunca", así que se define `MinimumValue = 1`.
   - Si la política puede cortar el acceso, no se puede deshacer o cambia permisos del sistema, añadir el `AccessRisk` que corresponda (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)). Las de tipo `FileSecurity` deben tener `SystemFileAcl` y las de tipo `WindowsComponent`, `IrreversibleRemoval`. Los tests comprueban que las políticas conocidas lo tengan.
   - Indicar en `EnsMeasure` la medida del anexo II del RD 311/2022 que desarrolla (por ejemplo, `EnsMeasure = 'op.exp.2'`), con el mismo valor en todos los perfiles (ver [Medidas del ENS](#medidas-del-ens)). Los tests lo exigen.
   - Si al aplicarla conviene avisar de algo (por ejemplo, que se escribirá un valor genérico), definir `SetNotice` con el texto del aviso.
   - En una política `Custom` que no deba ajustarse automáticamente, definir `RequiresManualAction` y `ManualActionReason` en `$PolicyMeta` (y `ManualActionOnly = $true` cuando no haya nada que la herramienta pueda cambiar, para que no se planifique como un cambio). `Assert-Policy` debe comprobar el resultado real (en `Set`, que la política cumple; en `Restore`, que se ha recuperado el valor de la copia), no devolver siempre `$true`.
4. Asegurar que el nombre del archivo coincide con el `Name` de sus metadatos.
5. Añadir la política al manifest `profile.manifest.json` de cada perfil que deba aplicarla, en el orden en que debe ejecutarse, o ejecutar `.\tools\Update-Manifests.ps1` si es una política propia de un perfil. En los perfiles heredados, un perfil de categoría o información superior debe incluir todas las políticas de los inferiores.
6. Regenerar la tabla de políticas con `.\tools\Update-PolicyTable.ps1`. Si se añade una clave de configuración, se declara en `Modules/WinEns/Private/ConfigSchema.ps1` y se regenera la tabla de [Configuración](#configuración) con `.\tools\Update-ConfigTable.ps1`.

### Referencia de los metadatos (PolicyMeta)

Los metadatos de cada política se validan al cargarla (`PolicySchema.ps1` y `Templates.ps1`): un campo obligatorio que falta, un valor fuera de los admitidos o un campo que no corresponde a su tipo dan un error que indica la política y el campo, y la política no se ejecuta.

Campos comunes:

| Campo | Obligatorio | Descripción |
|---|---|---|
| `Name` | Sí | Nombre de la política; debe coincidir con el del archivo. |
| `Description` | Sí | Texto que se muestra en la tabla de resultados. |
| `Type` | Sí | `Registry`, `Security`, `Service`, `FileSecurity`, `WindowsComponent`, `AuditSubcategory` o `Custom` (este, solo en un `.ps1`). |
| `EnsMeasure` | Sí (tests) | Medida del anexo II, por ejemplo `op.exp.2`. |
| `ExpectedValue` | Según el tipo | Valor esperado. No lo usan las políticas `Custom`. |
| `ComparisonMethod` | Según el tipo | Ver [Métodos de comparación](#métodos-de-comparación). En `Service` es opcional (`AllowedValues` o ninguno). |
| `AllowedValues` | Con `AllowedValues` | Lista no vacía de valores que cumplen. |
| `MinimumValue`, `MaximumValue` | No | Cotas numéricas de `LessOrEqual` y `GreaterOrEqual`. |
| `ToleratedValues` | No | Solo con `PrivilegeSet`: cuentas que pueden sobrar sin que la política deje de cumplir. |
| `AccessRisk` | No | `RemoteDesktop`, `RemoteAccess`, `VirtualMachine`, `MicrosoftAccount`, `MobileBroadband`, `IrreversibleRemoval` o `SystemFileAcl`. |
| `AppliesTo` | No | `All` (por defecto), `DomainMember`, `DomainOrEntraMember` (dominio o Microsoft Entra ID) o `DomainController`. Fuera de ese ámbito, la política no aplica. |
| `MinBuild`, `MaxBuild` | No | Compilaciones de Windows (enteros positivos, `MinBuild` no mayor que `MaxBuild`) en las que aplica la política. |
| `RequiresRestart` | No | `$true` o `$false`. Si no se indica, se deduce del tipo (servicios, derechos de usuario, rutas `HKCU`, `EnableLUA` y características opcionales requieren reinicio). |
| `ConfigValueKey` | No | Clave de `config.json` de la que se toma el valor esperado cuando no está vacía. |
| `SetNotice` | No | Aviso que se muestra al aplicarla. |
| `Reference` | No | Apartado de la guía del que procede, por ejemplo `CCN-STIC-599AB25 7.1.3`. Se guarda en el informe de evidencias. |
| `Source` | No | Origen del valor: `CLARA`, `Guía` o `Extensión` (ajuste que la guía no trae). |

Campos de cada tipo:

| Tipo | Campos obligatorios | Notas |
|---|---|---|
| `Registry` | `Path`, `Property`, `ValueKind`, `ExpectedValue`, `ComparisonMethod` | `Path` empieza por `HKLM:\` o `HKCU:\`. `ValueKind`: `DWord`, `QWord`, `String`, `ExpandString` o `MultiString`. Métodos: `AllowedValues`, `LessOrEqual`, `GreaterOrEqual`, `ExactSet`, `Subset` o `NotEmpty`. `RequireExistingKey = $true` (no admitido en `HKCU`) hace que la política no aplique si la clave no existe, y `Set` nunca la crea. |
| `Security` | `Area`, `Property`, `ExpectedValue`, `ComparisonMethod` | `Area`: `Privilege Rights`, `System Access`, `Event Audit`, `Registry Values`, `Kerberos Policy`, `System Log`, `Security Log` o `Application Log`. Métodos: `AllowedValues`, `LessOrEqual`, `GreaterOrEqual` o `PrivilegeSet`. Las cuentas se indican por SID con `*` delante (por ejemplo, `*S-1-5-32-544`). |
| `Service` | `ServiceName`, `ExpectedValue` | Tipo de inicio: `Automatic`, `Manual`, `Disabled`... |
| `FileSecurity` | `Path`, `Mode`, `ExpectedValue`, `ComparisonMethod` | `Path` admite variables de entorno (`%SystemRoot%\...`). `Mode` es la columna de modo de la plantilla de seguridad: `0` (se propaga a los elementos que contiene), `1` (reemplaza los permisos de los elementos que contiene) o `2` (no permite reemplazar sus permisos). `ExpectedValue` es un SDDL que empieza por `D:`. Método: `SecurityDescriptor`. Requiere `AccessRisk = 'SystemFileAcl'`. |
| `WindowsComponent` | `Kind`, `ExpectedValue`, `ComparisonMethod` | `Kind`: `AppxPackage` o `Capability` (método `Absent`, con `Pattern` y `ExpectedValue = 'Absent'`) u `OptionalFeature` (método `KeepOnly`, con la lista de características que se conservan). Requiere `AccessRisk = 'IrreversibleRemoval'`. |
| `AuditSubcategory` | `SubcategoryGuid`, `ExpectedValue`, `ComparisonMethod` | `SubcategoryGuid` es el GUID de la subcategoría entre llaves. Método: `AuditSetting`, con `NoAuditing`, `Success`, `Failure` o `SuccessAndFailure`. |
| `Custom` | `IsValid` (inicialmente `$null`) | Solo en un `.ps1`, con las funciones indicadas arriba. Admite `RequiresManualAction`, `ManualActionReason` y `ManualActionOnly`. |

El orden de los campos en el archivo no importa: al leerlos, la herramienta pone primero `Name`, `Description`, `Type`, `EnsMeasure`, `Kind`, `Pattern`, `SubcategoryGuid`, `Mode` y `RequireExistingKey`, y el resto en orden alfabético.

---

## Desarrollo

- Los cambios se describen en [CHANGELOG.md](CHANGELOG.md), y la versión de la herramienta, que sigue el [versionado semántico](https://semver.org/lang/es/), está en `Modules/WinEns/Private/Version.ps1`.
- La integración continua (`.github/workflows/ci.yml`) ejecuta en cada cambio PSScriptAnalyzer (en PowerShell 7) y los tests de Pester en Windows PowerShell 5.1 y PowerShell 7. Los tests comprueban también que las tablas generadas (`docs/POLITICAS.md` y la de [Configuración](#configuración)) estén al día.
- [CONTRIBUTING.md](CONTRIBUTING.md) explica cómo preparar el entorno, ejecutar los tests, añadir políticas y crear el paquete de una versión con su hash (`tools/New-Release.ps1`).
