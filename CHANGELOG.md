# Registro de cambios

Todos los cambios relevantes de WIN-ENS se anotan en este archivo. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y el proyecto usa [versionado semántico](https://semver.org/lang/es/): la versión está en `Modules/WinEns/Private/Version.ps1` y se registra en los informes de evidencias y en las copias de seguridad.

## [3.0.0] - 2026-12-10

Perfil para la guía CCN-STIC-599AB25, tipos de política nuevos y una revisión a fondo del motor, las copias de seguridad, los informes y la configuración. La herramienta pasa a ser un módulo de PowerShell y cambian varios formatos y comportamientos (ver "Cambios incompatibles"), por eso sube la versión principal.

### Cambios incompatibles

- **Módulo de PowerShell.** El código está en el módulo `Modules/WinEns` (`WinEns.psd1`), que exporta `Invoke-WinEns` y `Get-WinEnsVersion`, y `Main.ps1` es solo el punto de entrada. Los parámetros de `Main.ps1` no cambian, pero los scripts que cargaban archivos de `Modules/` deben importar el módulo. Las políticas `Custom` propias escritas para la 2.0.0 deben adaptarse: ya no hay variables globales (`$Global:Info`, `$Global:Config`, etc. pasan a ser variables del módulo, `$script:`) y `Save-Backup` recibe el grupo (`Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name`).
- **Copias de seguridad en formato 3.** No restaures con la 2.0.0 una copia creada por la 3.0.0: no reconoce el formato nuevo. Las copias de la 2.0.0 se siguen pudiendo restaurar con la 3.0.0 (ver "Copias de seguridad e informes", más abajo).
- **Tipo de los valores del registro.** Un valor con un tipo distinto del que declara la política (por ejemplo, `REG_DWORD` en lugar de `REG_SZ`) ya no cumple, y `Set` lo vuelve a escribir con el tipo declarado. `ScRemoveOption` (`Logon_SmartCardRemovalBehavior`) y `AllocateDASD` (`Devices_AllowFormatAndEject`) se escriben ahora como `REG_SZ`, el tipo que usa Windows, así que los equipos bastionados con la 2.0.0 las mostrarán como no conformes hasta que se vuelva a ejecutar `Set`. Es el comportamiento previsto.
- **CSV de resultados.** Cambian el separador, el formato de los campos y las columnas (ver "Copias de seguridad e informes", más abajo). El informe de evidencias pasa a `Format = 2`; conserva los campos anteriores y añade otros.
- **Códigos de salida.**
  - `Test` y `Set` terminan con el código `2` si se han omitido políticas o grupos del perfil porque no están en `config.json`.
  - Una ejecución sin `-Action` en una sesión que no puede responder al menú (una tarea programada, un agente de gestión) termina con el código `1` en lugar de esperar.
  - `-Action` sin `-ProfileName`, o `-Action Restore` sin `-BackupName`, es un error en lugar de abrir el menú.
- **`-ConfigFile`** solo admite rutas relativas dentro de la carpeta de la herramienta.
- **Ejecuciones no interactivas.** Se detienen, salvo con `-Force`, si una carpeta superior a la de la herramienta tiene permisos inseguros o si `Set` o `Restore` se ejecutan en un equipo gestionado (dominio, Microsoft Entra ID o MDM). Sin `-Force`, también excluyen las políticas del perfil `ENS_599AB25` que eliminan componentes de Windows o cambian permisos de archivos del sistema y, en `Media_UsoOficial` y `Alta_UsoOficial`, `Service_wlidsvc` y `Service_cloudidsvc` en un equipo con cuentas Microsoft o de Microsoft Entra ID y `Service_WwanSvc` en uno con adaptadores de banda ancha móvil, que quedan como acciones manuales (código `2`). Una restauración no interactiva rechaza además las copias sin metadatos, incompletas o sin identificador del equipo.
- **Resultados distintos en equipos que antes cumplían.**
  - `Firewall` comprueba también que las conexiones entrantes se bloqueen por defecto, que se registren los paquetes descartados y que el registro tenga al menos 4096 KB.
  - `Antivirus` exige, en Microsoft Defender, firmas de 7 días como máximo y el modo de ejecución normal, y en los productos de terceros que las firmas estén al día.
  - `Update_Level` solo cuenta las actualizaciones de seguridad y acumulativas, y el plazo por defecto baja de 60 a 30 días (`UpdateMaxDays`).
  - La política de bloqueo de cuentas da como no conforme un umbral de bloqueo de 0.
  - Las políticas que solo tienen efecto en un miembro de dominio o en un controlador de dominio (`AppliesTo`) se muestran como "Sin efecto en equipo independiente" y no se aplican en un equipo independiente, también en los perfiles heredados.
- **Configuración.** `MaxValidationIterations` menor que 1, un valor `null` en cualquier clave o un campo desconocido en `PolicyExceptions` impiden arrancar, con un mensaje que enumera los problemas. Al cargar la configuración, se añaden a `ScriptsEnabled` los perfiles que no tiene, con todas sus políticas habilitadas: un perfil borrado a propósito de `config.json` vuelve a aparecer, así que, para no aplicar sus políticas, hay que ponerlas a `false`.
- **Manifests de los perfiles.** La herramienta ya no los modifica al ejecutarse: si un perfil tiene políticas que su manifest no lista, avisa y las ejecuta igualmente. El manifest se actualiza con `tools\Update-Manifests.ps1`.

### Perfiles

- Perfil `ENS_599AB25` (recomendado, aparece el primero en el menú): los ajustes del paquete de scripts de la CCN-STIC-599AB25 para clientes independientes (categorías BÁSICA, MEDIA y ALTA), en 14 grupos y 519 políticas, con un aviso de sus riesgos que se muestra al elegirlo. La correspondencia con el paquete, los ajustes descartados y su motivo están en `docs/COBERTURA_599AB25.md`.
  - Incluye unas pocas extensiones que el paquete no trae, marcadas con `Source = 'Extensión'`: registro de bloques de script y de módulos de PowerShell, LLMNR, NetBIOS sobre TCP/IP y LAPS.
  - SMBv1 se desactiva quitando la característica opcional `SMB1Protocol` (lista de `OptionalFeatures_Minimal`), además de `SMB1Server_Disabled`.
  - No incluye el tipo de inicio del servicio `WinDefend`: el paquete lo deja en manual, pero Windows protege ese servicio y no deja cambiarlo, y en manual el antivirus se quedaría sin arranque automático. Figura entre los ajustes descartados.
  - Las políticas `Biometrics_*` desarrollan la medida op.acc.6 (autenticación de usuarios de la organización).
  - El perfil aplaza 30 días las actualizaciones de calidad (`WU_DeferQualityUpdatesPeriodInDays`). No incluye `Update_Level`, pero esa política de los perfiles heredados da como no conforme un equipo sin actualizaciones de seguridad desde hace `UpdateMaxDays` días (30 por defecto): si un equipo con este perfil se comprueba también con un perfil heredado, conviene subir `UpdateMaxDays`, por ejemplo a 60.
- Los perfiles de la CCN-STIC-599AB23 (`Media_Estandar`, `Media_UsoOficial` y `Alta_UsoOficial`) pasan a ser heredados: llevan `"Legacy": true` en su manifest, el menú los marca como "(heredado, CCN-STIC-599AB23)" y no se amplían con los controles nuevos. Los manifests admiten también el campo `Notice` (aviso que se muestra al elegir el perfil) y `Baseline.Edition`.
- El menú muestra junto a cada perfil la categoría, la información y la guía para las que está pensado.
- Grupos nuevos `MP_COM_1` (perímetro seguro), `MP_COM_2` (protección de la confidencialidad) y `MP_SI_2` (criptografía).

### Políticas

- Tipo `FileSecurity`: permisos de archivos y carpetas del sistema, comparados de forma semántica (sin tener en cuenta el orden de las entradas ni los permisos heredados) y aplicados con `secedit` (`[File Security]`). La copia guarda el descriptor completo, propietario incluido.
- Tipo `WindowsComponent`: eliminación de aplicaciones (Appx), capacidades y características opcionales de Windows. Nunca elimina los paquetes que Windows marca como no eliminables. La restauración no los reinstala: deja una acción manual con lo que falta.
- Tipo `AuditSubcategory`: subcategorías de la auditoría avanzada, con `auditpol`.
- Valores nuevos de `AccessRisk`: `IrreversibleRemoval` y `SystemFileAcl` (esas políticas se confirman siempre salvo con `-Force`, una ejecución no interactiva las excluye salvo con `-Force` y la simulación las muestra), `MicrosoftAccount` (servicios de las cuentas Microsoft, si el equipo las usa), `MobileBroadband` (banda ancha móvil, si hay un adaptador) y `RemoteAccess`.
- Campos nuevos en las políticas: `RequireExistingKey` (si la clave del registro no existe, la política no aplica y la clave nunca se crea; lo usan las plantillas de servicios por usuario), `AppliesTo` (`DomainMember` o `DomainController`), `MinBuild` y `MaxBuild` (versiones de Windows en las que aplica), `Reference` y `Source` (de dónde sale el valor: `CLARA`, `Guía` o `Extensión`), `RequiresRestart` y `ToleratedValues` (cuentas que pueden tener un derecho de usuario además de las esperadas).
- Método de comparación `Subset`: el valor solo puede contener elementos de la lista esperada.
- Las políticas `Service` admiten `AllowedValues`.
- Políticas propias nuevas: `BitLocker_OSVolume`, `NetBIOS_Disabled`, `LAPS_Configured` (solo comprueba), `Accounts_RenameAdministrator` y `Accounts_RenameGuest`.
  - `BitLocker_OSVolume` cifra la unidad del sistema con XTS-AES 256, TPM y PIN, solo en una ejecución interactiva: pide confirmación, el PIN dos veces y la carpeta donde guarda la contraseña de recuperación. La contraseña solo se escribe en esa carpeta y no llega nunca al registro de la herramienta, las copias ni los informes. No usa el módulo BitLocker de PowerShell, que pasa la contraseña de recuperación y el PIN en claro a otros comandos, de modo que el registro de módulos de PowerShell (que el perfil activa para todos los módulos) los guardaría en el registro de eventos (evento 4103): habla con la clase WMI `Win32_EncryptableVolume` mediante .NET, y las acciones manuales que propone usan `manage-bde`. La restauración nunca descifra.
  - Las políticas de cambio de nombre usan los nombres de `AdministratorAccountName` y `GuestAccountName`; si están vacíos, solo comprueban que la cuenta no conserva su nombre predeterminado.
- `Firewall` comprueba la configuración activa y guarda y restaura todos los ajustes que comprueba. Los ajustes impuestos por una directiva de grupo quedan como acción manual, las conexiones salientes bloqueadas se dan por buenas y, con un cortafuegos de terceros activo, los ajustes de Windows se muestran como no verificables.
- `Antivirus` indica en la acción manual el motivo (estado del servicio, directiva, modo de ejecución, antigüedad de las firmas).
- `Update_Level` muestra la última actualización (KB y fecha) y la compilación con su revisión.
- `Pwd_ExpireEnabled` no cambia las cuentas de `PasswordNeverExpiresExclusions`.
- Los tamaños máximos de los registros de eventos (`EventLog_*_MaxSize`) aceptan cualquier valor desde el esperado hasta el máximo de Windows, y se avisa si una directiva de grupo los fija.

### Comprobación y aplicación

- Excepciones por organización (`PolicyExceptions`): una política sin `Value` es una excepción justificada (no cuenta como no conforme y `Set` y `Restore` no la tocan); con `Value`, se comprueba y aplica con ese valor. Los informes muestran "Excepción justificada" o "Excepción (valor alternativo)".
- En una máquina virtual, las políticas que podrían cortar la integración con el hipervisor (`AccessRisk = 'VirtualMachine'`) se tratan como excepciones justificadas (`VirtualMachineExceptions`).
- Las políticas que no aplican (fuera de dominio, versión de Windows, clave del registro inexistente, servicio no instalado) se muestran como "No aplica", con el motivo, y se cuentan aparte.
- Servicios: un servicio que no está instalado se muestra como "No instalado" y no aplica; uno protegido por Windows queda como acción manual; si `Set-Service` falla por otro motivo, se escribe el tipo de inicio en el registro y el cambio queda pendiente de reinicio. Se conserva el inicio automático retrasado. Un servicio deshabilitado que sigue en ejecución se detiene solo con `StopDisabledServices`; si no, se lista como pendiente de reinicio.
- Derechos de usuario: las cuentas que no se pueden traducir ya no detienen `Test`; la política no cumple y se listan. `RemoveUnknownPrivilegeSetEntries` solo afecta a `Set`.
- Si `secedit` devuelve un código distinto de 0, se vuelve a exportar la configuración y, si los ajustes se han aplicado, solo se avisa.
- Las definiciones de las políticas se validan al cargarlas (tipos, métodos de comparación, tipos de valor y demás conjuntos cerrados).
- Si tras `MaxValidationIterations` quedan políticas sin ajustar o sin restaurar, una última comprobación las nombra y las deja como acciones manuales.
- Las políticas o grupos del perfil que no están en `config.json` se avisan, no se ejecutan y se listan en el resumen.
- La ejecución termina en estado `CompletedWithErrors` si ha habido errores, y el JSON de la ejecución incluye un resumen con los recuentos.
- Se indica qué políticas necesitan un reinicio para tener efecto, y los informes las marcan mientras el reinicio esté pendiente.
- Antes de aplicar el perfil, se avisa de las cuentas cuya contraseña caducaría en ese momento por la edad máxima, y de que hay menos de dos administradores locales habilitados cuando se va a aplicar el bloqueo de cuentas.
- Antes de restaurar, se muestra el valor actual y el de la copia de cada política, y al terminar, un resumen (restauradas, sin cambios, omitidas, acciones manuales y errores).
- Las políticas `Custom` vuelven a comprobar el resultado después de `Set` antes de darlo por aplicado.

### Operación

- Registro de eventos de Windows: la herramienta registra el origen `WIN-ENS` en el registro Aplicación y escribe un evento al empezar cada `Test`, `Set` o `Restore` (1000) y otro al terminar (1001 correcto, 1002 con algo pendiente, 1003 con errores, cancelado o interrumpido), con la acción, el perfil, el resultado, el código de salida, el operador y los recuentos.
- El registro, el JSON de la ejecución, las copias y el informe de evidencias identifican al operador (cuenta y SID), el equipo y su `MachineId`, con horas ISO 8601.
- `LogRetentionDays` borra al arrancar los archivos de `Logs` más antiguos que ese número de días (0, el valor por defecto, no borra nada). Nunca borra copias de seguridad.
- La pausa al terminar solo se hace en una sesión interactiva sin `-Quiet` y sin la entrada redirigida.
- Si la ejecución se interrumpe, queda registrada como `Interrupted`, con su evento de fin.
- Salida en ASCII (`AsciiOutput`) para las consolas que no muestran bien los símbolos; con `auto` se decide según la consola.
- La consola muestra las columnas en castellano (Política, Esperado, Actual), y una política `NotEmpty` muestra como valor esperado "(cualquier texto no vacío)".

### Copias de seguridad e informes

- Copias de seguridad en formato 3: cada entrada describe lo que guarda (ruta, propiedad y tipo del valor del registro, claves creadas por `Set`, área de seguridad, nombre y tipo de inicio del servicio...). Si la definición de la política ha cambiado desde la copia, la restauración no escribe en el nuevo destino y lo deja como acción manual. Las copias se validan entrada a entrada antes de restaurarlas, y un grupo ilegible no impide restaurar los demás. Las copias de la 2.0.0 se siguen pudiendo restaurar.
- Los metadatos de las copias guardan el nombre del equipo y el operador, y se avisa si una copia se creó en un equipo con otro nombre. `RestoreLast` ignora las copias con fecha futura, y la lista de copias se ordena por fecha.
- CSV de resultados: el separador sale de `CsvDelimiter` (por defecto, el de la configuración regional); todos los campos van entre comillas, y los que empiezan por `=`, `+`, `-`, `@`, tabulador o retorno de carro llevan delante una comilla simple para que una hoja de cálculo no los interprete como fórmulas (salvo los números, como `-1`). La columna `Correcto` vale `Sí` o `No` (vacía en las excepciones justificadas y en las políticas no comprobadas) y hay tres columnas nuevas: `Estado`, `Habilitada` (`Sí`, `No` o `No configurada`) y `Justificación` (la de la excepción o el motivo por el que la política no aplica). Incluye una fila con el soporte de la versión de Windows y filas para las políticas que no se han comprobado.
- Informe de evidencias, `Format = 2`: cada política indica si está habilitada, su resultado, la excepción (justificación, aprobación, fecha y valor), el motivo por el que no aplica, si requiere reinicio y si está pendiente de él, y la referencia de la guía; el resumen añade excepciones, valores alternativos, políticas que no aplican, deshabilitadas, no configuradas, pendientes de reinicio y los recuentos por medida del ENS. Incluye también las políticas que no se han comprobado, el alcance del informe (es una comprobación técnica, no acredita la conformidad con el ENS) y los servicios pendientes de reinicio.

### Configuración

- Claves nuevas: `AdministratorAccountName`, `GuestAccountName`, `VirtualMachineExceptions`, `StopDisabledServices`, `BitLockerUsedSpaceOnly`, `BitLockerRecoveryFolder`, `PasswordNeverExpiresExclusions`, `UpdateMaxDays`, `LogRetentionDays`, `AsciiOutput`, `CsvDelimiter` y `PolicyExceptions`. Un `config.json` existente se reescribe una vez para añadirlas.
- Un único esquema (`ConfigSchema.ps1`) define los valores por defecto, la validación, las descripciones del menú y la tabla de configuración del README.
- Antes de guardar `config.json`, se copia el anterior en `config.json.bak`.
- "Ver configuración" acepta solo números en su menú.
- En `ScriptsEnabled`, un perfil o grupo con el valor `true` (en lugar de una lista) habilita todo lo que contiene.

### Seguridad

- La herramienta se niega a ejecutarse desde una carpeta que sea un enlace o un punto de unión, señala los que haya dentro de ella (y nunca los sigue) y revisa también los permisos de `.git`.
- `Logs`, `Backups` y `Temp` tienen permisos protegidos (SYSTEM, Administradores y el usuario que ejecuta la herramienta), que se vuelven a aplicar si han cambiado. Cada ejecución usa su propia subcarpeta temporal, y no se usa una carpeta temporal que sea un enlace.
- La plantilla de `secedit` se crea en exclusiva y queda abierta en solo lectura, con su hash comprobado, mientras `secedit` la aplica.
- `-ConfigFile` rechaza las rutas absolutas y las que salen de la carpeta de la herramienta, y se rechazan los argumentos con comillas dobles. La elevación relanza el mismo PowerShell (Windows PowerShell o PowerShell 7) con los argumentos entrecomillados de forma segura.
- Solo puede haber una ejecución a la vez.
- La restauración valida los valores de la copia antes de escribirlos: rangos válidos en Windows para cada ajuste de seguridad, formato de los derechos de usuario y ningún `=` en los valores de las plantillas de `secedit`.
- Ni la contraseña de recuperación de BitLocker ni el PIN llegan al registro de la herramienta, las copias, los informes ni el registro de eventos de PowerShell. El archivo de la contraseña nace con permisos solo para SYSTEM, Administradores y el operador; la contraseña no se muestra si hay una transcripción activa (también la de `powershell.config.json` o un `Start-Transcript` en curso), y el protector y el archivo se quitan si la ejecución se interrumpe antes de activar BitLocker.
- La reparación de permisos de la carpeta de la herramienta se niega a ejecutarse si dentro hay enlaces simbólicos o uniones, que `icacls /T` seguiría hasta carpetas del sistema.
- `Main.bat` llama a `powershell.exe` por su ruta completa, nunca a uno de la carpeta actual.

### Mantenibilidad

- Las políticas de datos (`Registry`, `Security`, `Service` y los tipos nuevos) se definen en archivos `.psd1`, que se leen sin ejecutarlos; las `Custom` siguen siendo `.ps1`. Un mismo nombre con las dos extensiones en una carpeta es un error.
- Los textos que dependen de la organización (aviso legal, nombres de las cuentas) salen de `config.json` (`ConfigValueKey`).
- Herramientas nuevas: `tools\Update-Manifests.ps1` (escribe los manifests) y `tools\Update-ConfigTable.ps1` (genera la tabla de configuración del README).
- Los tests usan el módulo (`InModuleScope`) y cubren los tipos de política, las copias en formato 3, los informes, la configuración y la línea de comandos. PSScriptAnalyzer vuelve a aplicar la regla `PSAvoidGlobalVars`.
- `.gitignore` excluye las carpetas `Logs/`, `Backups/` y `Temp/` completas y `config.json.bak`.
- Plantillas de incidencias en `.github/ISSUE_TEMPLATE` y una regla en `CONTRIBUTING.md` sobre el material del CCN.

### Corregido

- La ruta de `Devices_RestrictCDROM` tenía las barras invertidas duplicadas.
- Los valores `REG_DWORD` mayores de 2 GiB se leen como números sin signo, y un `REG_MULTI_SZ` de un solo elemento que contiene una coma ya no se divide.
- La restauración compara los valores con el mismo criterio (conjuntos, tipos) que la validación.
- La política de bloqueo de cuentas lee el umbral real, solo pide una acción manual después de `Set` y ya no repite la validación cuando la duración y el restablecimiento ya cumplen.
- `Pwd_ExpireEnabled` restaura a partir de la copia que se está restaurando.
- El error de una ejecución se guarda siempre como lista en el JSON, y un perfil omitido queda registrado.

## [2.0.0] - 2026-12-08

Revisión de seguridad, operación, normativa y mantenibilidad. Cambia el comportamiento en varios puntos (códigos de salida, formato de las copias, ubicación de las políticas), por eso sube la versión principal.

### Seguridad

- Antes de cargar ningún otro script, se comprueba que solo los administradores puedan modificar la carpeta de la herramienta, y se ofrece repararla (`-RepairPermissions` en modo no interactivo).
- `secedit` aplica cada ajuste con una plantilla mínima, una base de datos temporal y `/areas`, y se comprueban sus códigos de salida. Los archivos temporales usan nombres aleatorios.
- Las comparaciones numéricas admiten cotas (`MinimumValue` y `MaximumValue`), de modo que los valores que desactivan un control (`0` o `-1`) ya no se dan por buenos.
- Se validan los valores de las copias de seguridad antes de aplicarlos, y la validación de `Restore` detecta los fallos.

### Operación

- Simulación (`-WhatIf`), resumen de cambios con confirmación, punto de restauración y aviso de reinicio pendiente.
- Se excluyen por defecto las políticas que podrían cortar el acceso por Escritorio remoto o la integración con el hipervisor (`-Force` para aplicarlas).
- Las políticas de usuario (`HKCU`) se aplican a todos los perfiles de usuario y al perfil `Default`.
- Las copias de seguridad llevan metadatos (tipo, perfil, versión de la herramienta, huellas SHA-256, si están completas). La restauración se basa en el contenido de la copia y guarda antes una copia del estado actual (`PreRestore`).
- Las políticas `Custom` comprueban el resultado real, y las que solo se pueden corregir a mano se muestran como acciones manuales.
- Códigos de salida: `0` (sin nada pendiente), `1` (error), `2` (políticas que no cumplen o acciones manuales pendientes) y `3` (terminada con errores o restauración incompleta).

### Normativa

- Cada política indica la medida del anexo II del RD 311/2022 que desarrolla (`EnsMeasure`), y cada perfil la guía, la categoría y la información para las que está pensado (`Baseline`).
- Se comprueba si la versión de Windows sigue recibiendo actualizaciones de seguridad y si el equipo está gestionado (dominio, Microsoft Entra ID o MDM).
- Informe de evidencias de cada comprobación (JSON con su hash SHA-256), con la versión de la herramienta y la huella del perfil.
- Título y texto del aviso legal configurables, secciones de alcance y marco normativo en el README, y `SECURITY.md`.

### Mantenibilidad

- Catálogo único de políticas en `Policies/`: cada política se define una vez (antes había una copia por perfil, 690 archivos para 243 políticas). Los perfiles eligen sus políticas en el manifest y pueden sustituir una por su propio archivo. Las copias de seguridad y `config.json` existentes siguen siendo válidos.
- El manifest es la lista de políticas del perfil: las que no existen ya no se borran del manifest, y `Test` y `Set` se detienen con un error, porque la copia de la herramienta está incompleta.
- `config.json` solo se escribe cuando cambia su contenido, siempre como UTF-8 con BOM, y conserva las claves desconocidas (avisa de ellas). En PowerShell 7 ya no se rechaza al cargarlo (los números se leían como `Int64`).
- Tabla de políticas por perfil generada (`docs/POLITICAS.md`), documentación de todas las claves de configuración, `CONTRIBUTING.md` y este registro.
- Integración continua en GitHub Actions: PSScriptAnalyzer (en PowerShell 7) y Pester en Windows PowerShell 5.1 y PowerShell 7.
- `.gitattributes` y `.editorconfig` para unificar los finales de línea (CRLF) y la codificación. Script `tools/New-Release.ps1` para crear el paquete de una versión con su hash.

## Versiones anteriores

Las versiones anteriores no estaban numeradas. Su historial está en los commits del repositorio.
