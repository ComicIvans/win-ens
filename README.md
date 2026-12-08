# WIN-ENS

Este repositorio contiene una colección de scripts de PowerShell diseñados para automatizar la **adecuación de equipos Windows cliente** (Windows 11 y las ediciones de Windows 10 que todavía reciben actualizaciones de seguridad; independientes, que no formen parte de un dominio) al [Esquema Nacional de Seguridad](https://www.boe.es/buscar/doc.php?id=BOE-A-2022-7191) (ENS) y a la guía [CCN-STIC-599AB23](https://www.ccn-cert.cni.es/es/guias-de-acceso-publico-ccn-stic/7242-ccn-stic-599ab23-perfilado-de-seguridad-para-windows-cliente-cliente-miembro-o-cliente-independiente/file.html).

El proyecto permite:

1. **Comprobar** si se cumplen los requisitos de seguridad.
2. **Aplicar** de forma automática dichos requisitos, en función de un perfil seleccionado.
3. **Restaurar** un estado previo de configuración, para revertir cambios en caso de incidencia.

Se trata de un proyecto **modular, portátil y extensible**, en el que cada política puede disponer de una lógica independiente.

> Actualmente, los scripts solo trabajan con los mismos parámetros que comprueba la herramienta [CLARA](https://www.ccn-cert.cni.es/es/soluciones-seguridad/clara.html) para elaborar el informe de cumplimiento. Fuera de ellos, solo se comprueba que la versión de Windows siga recibiendo actualizaciones de seguridad (ver [Versión de Windows y gestión del equipo](#versión-de-windows-y-gestión-del-equipo)). Otras medidas, como el cifrado del disco, quedan fuera (ver [Medidas del ENS](#medidas-del-ens)).

---

## Alcance, limitaciones y aviso legal

- **No acredita la conformidad con el ENS.** La conformidad se predica del *sistema de información*, no de un equipo, y exige, entre otras cosas, determinar la categoría del sistema (artículo 40 y anexo I del RD 311/2022), analizar los riesgos, aprobar una política de seguridad, elaborar la Declaración de Aplicabilidad (artículo 28), aplicar medidas organizativas y superar la auditoría o autoevaluación correspondiente (artículo 31). La herramienta solo ayuda a aplicar y comprobar una parte de las medidas técnicas de configuración de un equipo.
- **Medidas que no se aplican.** Las políticas excluidas (por ejemplo, para no perder el acceso por Escritorio remoto) o que requieren una acción manual se muestran al final y dejan el equipo como no conforme en la comprobación. Si la organización decide no aplicarlas, debe justificarlo y documentar las medidas compensatorias en su Declaración de Aplicabilidad.
- **Equipos independientes.** Está pensada para equipos que no forman parte de un dominio ni se gestionan con Intune u otra MDM. En esos equipos, las directivas de grupo o de la MDM sustituyen a los cambios de la herramienta y son la vía adecuada para aplicar las guías. La herramienta avisa cuando detecta que el equipo está gestionado.
- **Sin aval del CCN.** Es un proyecto independiente, no desarrollado ni avalado por el Centro Criptológico Nacional. Los nombres CCN-STIC y CLARA se citan solo como referencia. El repositorio no incluye las guías ni las plantillas del CCN, que tienen sus propias condiciones de uso: consúltalas en el portal del CCN-CERT.
- **Sin garantía.** Se distribuye "tal cual", según la [licencia](LICENSE). Cambiar la configuración de seguridad puede impedir el acceso al equipo o el funcionamiento de aplicaciones: pruébala antes en un equipo que no esté en producción, usa `-WhatIf` y conserva las copias de seguridad. Para informar de vulnerabilidades, consulta [SECURITY.md](SECURITY.md).

---

## Selección del perfil

La organización determina la categoría del sistema (BÁSICA, MEDIA o ALTA) según el anexo I del RD 311/2022, y el perfil se elige a partir de ella y de la información que trata el equipo. Aplica un único perfil por equipo.

| Perfil | Categoría del sistema | Información que trata |
|---|---|---|
| `Media_Estandar` | MEDIA | Sin la calificación USO OFICIAL. |
| `Media_UsoOficial` | MEDIA | Calificada como USO OFICIAL. |
| `Alta_UsoOficial` | ALTA | En categoría ALTA, la guía solo contempla el perfil de USO OFICIAL. |

La categoría BÁSICA no tiene un perfil propio en la herramienta.

### Información clasificada

USO OFICIAL es una calificación de información **no clasificada**. **Ningún perfil sirve para sistemas que manejan información clasificada** (DIFUSIÓN LIMITADA o superior), que, además del ENS, se rigen por su normativa específica (entre otras, la Ley 9/1968 de Secretos Oficiales) y requieren la acreditación del sistema.

---

## Marco normativo

- **Esquema Nacional de Seguridad** ([Real Decreto 311/2022](https://www.boe.es/buscar/act.php?id=BOE-A-2022-7191)): aplica al sector público y a sus proveedores (artículo 2). El artículo 20 (mínimo privilegio) exige aplicar guías de configuración de seguridad, como las CCN-STIC. Cada política indica la medida del anexo II que desarrolla (ver [Medidas del ENS](#medidas-del-ens)).
- **Guías CCN-STIC**: los perfiles siguen la guía indicada al principio de este documento, con los parámetros que comprueba CLARA. Cada perfil indica en su manifest (`Baseline`) la guía, la categoría y la información para las que está pensado; ese dato se muestra al ejecutarlo y se guarda en el informe de evidencias. En septiembre de 2026 el CCN publicó la guía CCN-STIC-599AB25, de perfilado de seguridad para Windows 11. Los perfiles todavía no se han revisado frente a ella: siguen la CCN-STIC-599AB23 hasta que se comparen sus valores con los de la nueva guía.
- **Protección de datos** (RGPD y Ley Orgánica 3/2018): el aviso legal de inicio de sesión debe identificar a la organización y remitir a su política de uso de los dispositivos y a su información sobre protección de datos. El artículo 87 de la LOPDGDD exige fijar e informar los criterios de uso de los dispositivos, con participación de la representación de los trabajadores (ver [Aviso legal de inicio de sesión](#aviso-legal-de-inicio-de-sesión)). Los registros y las copias de seguridad contienen identificadores de cuentas (ver [Copias de seguridad y restauración](#copias-de-seguridad-y-restauración)).
- **Directiva NIS2** (Directiva (UE) 2022/2555): no se ha transpuesto todavía en España. La herramienta no acredita su cumplimiento.
- **Reglamento de Ciberresiliencia** (Reglamento (UE) 2024/2847): el proyecto es software libre que se desarrolla sin actividad comercial. Quien lo integre en un producto o servicio comercial debe valorar sus propias obligaciones.

---

## Medidas del ENS

Cada política indica en `EnsMeasure` la medida del anexo II del RD 311/2022 que desarrolla. La asignación es propia del proyecto, hecha a partir del texto del anexo II publicado en el BOE: es orientativa y no procede del CCN. La medida aparece en la columna `Medida ENS` del CSV de resultados y en el informe de evidencias.

Los nombres de las carpetas de grupos (`OP_ACC_5`, `OP_EXP_5`, `OP_EXP_10`...) siguen la numeración que usa CLARA, heredada del Real Decreto 3/2010, y no siempre coinciden con la medida vigente. Por ejemplo, las contraseñas de `OP_ACC_5` corresponden a `op.acc.6` (`op.acc.5` es ahora la autenticación de usuarios externos) y los registros de eventos de `OP_EXP_10` a `op.exp.8` (`op.exp.10` es ahora la protección de claves criptográficas). Además, CLARA agrupa el cortafuegos en `OP_EXP_5`, aunque `op.exp.5` es la gestión de cambios: corresponde a `mp.com.1`.

| Medida | Nombre en el anexo II | Media_Estandar | Media_UsoOficial | Alta_UsoOficial |
|---|---|---|---|---|
| `op.acc.2` | Requisitos de acceso | 9 | 12 | 13 |
| `op.acc.4` | Proceso de gestión de derechos de acceso | 51 | 56 | 58 |
| `op.acc.6` | Mecanismo de autenticación (usuarios de la organización) | 22 | 23 | 24 |
| `op.exp.2` | Configuración de seguridad | 85 | 89 | 89 |
| `op.exp.4` | Mantenimiento y actualizaciones de seguridad | 4 | 4 | 5 |
| `op.exp.6` | Protección frente a código dañino | 1 | 1 | 1 |
| `op.exp.8` | Registro de la actividad | 24 | 24 | 25 |
| `op.exp.10` | Protección de claves criptográficas | 2 | 2 | 2 |
| `mp.eq.2` | Bloqueo de puesto de trabajo | 4 | 6 | 6 |
| `mp.com.1` | Perímetro seguro | 1 | 1 | 1 |
| `mp.com.2` | Protección de la confidencialidad | 2 | 2 | 2 |
| `mp.com.3` | Protección de la integridad y de la autenticidad | 11 | 11 | 17 |

Según la medida, el anexo II exige sus refuerzos por la categoría del sistema (`op.exp.2`, `op.exp.4`, `op.exp.6`, `op.exp.10` y `mp.com.1`) o por el nivel (BAJO, MEDIO o ALTO) de una dimensión de seguridad (las `op.acc`, `op.exp.8`, `mp.eq.2`, `mp.com.2` y `mp.com.3`). Un sistema de categoría ALTA no tiene por qué tener todas sus dimensiones en nivel ALTO, así que los refuerzos de estas últimas dependen de la valoración de cada dimensión. Las medidas y los refuerzos que la herramienta no cubre deben aplicarse por otros medios. Entre otros:

- `op.acc.1` (identificación), `op.acc.3` (segregación de funciones), `op.acc.5` (usuarios externos), `op.exp.3` (gestión de la configuración de seguridad) y `mp.info.6` (copias de seguridad).
- `mp.eq.3` (protección de dispositivos portátiles), incluido el cifrado del disco (BitLocker) de su refuerzo R1.
- El segundo factor de autenticación para el acceso desde zonas no controladas (`op.acc.6` R8) y la limitación de la ventana de acceso (`op.acc.6` R6).
- El cierre de las sesiones tras un periodo de inactividad mayor (`mp.eq.2` R1).
- La configuración del antivirus (`op.exp.6`), del que solo se comprueba el estado, y la de Windows Update (`op.exp.4`). Los perfiles deshabilitan los servicios `edgeupdate` y `edgeupdatem`, como hace la plantilla de la guía, así que Microsoft Edge no se actualiza solo y hay que mantenerlo al día por otra vía.

Algunas políticas (`DomainMember_*`, `DC_*`, las de NTLM en el dominio o `Logon_RequireDCAuthToUnlock`) no tienen efecto en un equipo independiente; se mantienen porque forman parte de la plantilla de la guía.

---

## Versión de Windows y gestión del equipo

Antes de comprobar o aplicar un perfil, la herramienta lee la versión de Windows (compilación y edición) y avisa si ya no recibe actualizaciones de seguridad o si deja de recibirlas en menos de 90 días (medida `op.exp.4`). Si ya no las recibe por ninguna vía, lo añade a las acciones manuales, así que la comprobación, la simulación y la aplicación terminan con el código `2`. Las fechas proceden de las páginas de ciclo de vida de Microsoft y están en `Modules/SystemInfo.ps1`, revisadas el 8 de diciembre de 2026: hay que actualizarlas cuando Microsoft publique una versión nueva. Si la versión o la edición no figuran en la tabla, la herramienta no supone nada y avisa de que hay que comprobarlo.

Windows 10 22H2 dejó de recibir actualizaciones el 14 de octubre de 2025. Las ediciones Pro, Enterprise y Education solo las reciben con el programa de actualizaciones extendidas (ESU) para organizaciones, como máximo hasta el 10 de octubre de 2028; la herramienta no puede comprobar con fiabilidad si el equipo está inscrito, así que avisa en todo caso, pero no lo cuenta como acción manual. Las ediciones Home no pueden acogerse a ese programa, y el programa para particulares excluye el uso en organizaciones, así que se tratan como sin soporte.

También avisa si el equipo está unido a un dominio o a Microsoft Entra ID, o inscrito en una MDM como Intune: sus directivas pueden sustituir los cambios de la herramienta.

---

## Informe de evidencias

Cada comprobación (`Test`) guarda en `Logs/<MachineId>` un informe `<fecha>_<perfil>_evidencias.json` y, a su lado, un archivo `.sha256` con su hash en el formato de `sha256sum`. El informe sirve como evidencia del estado del equipo para la auditoría o la autoevaluación, y contiene:

- La herramienta: el commit, si se ejecuta desde un clon de git, y una huella SHA-256 del perfil (el contenido de sus políticas y el orden y la guía de su manifest), que identifica el conjunto exacto de políticas usado. La huella no depende de la codificación ni de los saltos de línea de los archivos.
- El perfil y su guía de referencia (`Baseline`), la fecha y hora con su zona horaria, y el equipo: nombre, `MachineId`, versión de Windows, estado de su soporte y si está gestionado.
- El operador que ejecutó la comprobación (cuenta de Windows y su SID), para la trazabilidad (`op.exp.8`).
- Cada política, con su medida del ENS, el valor esperado y el actual, si cumple y, si la hay, la acción manual pendiente. Las políticas que no se han comprobado (desactivadas en la configuración o cuya comprobación ha fallado) aparecen sin resultado, y los grupos desactivados se listan aparte. Además, un resumen con el número de políticas que cumplen, que no cumplen y que no se han comprobado.

El hash detecta cambios accidentales, pero no es una firma: la protección frente a modificaciones la dan los permisos de la carpeta (ver [Ubicación y permisos](#ubicación-y-permisos)). El informe contiene datos personales (RGPD): el nombre del equipo, la cuenta y el SID del operador y, en los valores de algunas políticas, nombres y SID de cuentas (por ejemplo, las cuentas cuya contraseña no caduca, las que tienen cada derecho de usuario o los perfiles con valores distintos en las políticas de usuario). La organización debe fijar cuánto tiempo conserva los informes. El informe se puede desactivar con la opción `SaveEvidenceReport` de `config.json`.

---

## Aviso legal de inicio de sesión

Las políticas `Logon_LegalNoticeCaption` y `Logon_LegalNoticeText` muestran un aviso antes de iniciar sesión. Su título y su texto se configuran en `config.json`:

- `LegalNoticeCaption`: título del aviso.
- `LegalNoticeText`: texto del aviso. Debe identificar a la organización y remitir a su política de uso de los dispositivos y a su información sobre protección de datos.

Si se configuran, la política exige ese título o texto (sin distinguir mayúsculas de minúsculas) y lo escribe si el equipo tiene otro. Si se dejan vacíos (el valor por defecto), se respeta el aviso que ya tenga el equipo y, si no tiene ninguno, se escribe uno genérico; en ese caso, al aplicar el perfil se avisa de que conviene personalizarlo. El archivo `config.json` se lee como UTF-8, así que admite tildes.

---

## Estructura General del Proyecto

La estructura se basa en un enfoque modular, con toda la lógica en la carpeta `Modules/` salvo el script principal (`Main.ps1`), que actúa como punto de entrada.

- **Main.ps1**: Script principal (entry point).

  - Comprueba privilegios de administrador y eleva si es necesario.
  - Comprueba los permisos de la carpeta de la herramienta antes de cargar ningún otro script (ver [Ubicación y permisos](#ubicación-y-permisos)).
  - Inicializa configuración, directorios de logs y backups.
  - Soporta ejecución no interactiva por parámetros (CLI) y reenvía los parámetros al elevar privilegios.
  - Muestra el menú de acciones y, si procede, gestiona la selección del perfil.
  - Llama a `Invoke-Profile` de `ProfileExecutor.ps1` para ejecutar la lógica.

- **Modules/**: Carpeta que agrupa el resto de la lógica del proyecto:

  - **InstallSecurity.ps1**: Comprobación y reparación de los permisos de la carpeta de la herramienta.
  - **Config.ps1**: Gestión del archivo de configuración (`config.json` por defecto), detección y sincronización con la estructura real (ver [Configuración](#configuración)).
  - **Catalog.ps1**: Localiza el archivo de cada política (el del perfil o el del catálogo) y la lista de políticas de un perfil.
  - **Manifest.ps1**: Lectura del manifest de cada perfil y del orden de ejecución.
  - **Version.ps1**: Versión de la herramienta (ver [CHANGELOG.md](CHANGELOG.md)).
  - **PrintsAndLogs.ps1**: Funciones de impresión y registro con formato homogéneo y colores (`Show-Info`, `Show-Error`, `Show-Success`, etc.).
  - **Utils.ps1**: Funciones de utilidad, conversión y validación recursiva de objetos, guardado de archivos en disco (backups, info), etc.
  - **PolicyExecutor.ps1**: Lógica genérica para ejecutar tipos de políticas predeterminados.
  - **ProfileExecutor.ps1**: Orquesta la ejecución de perfiles completos recorriendo grupos y políticas.
  - **BackupStore.ps1**: Metadatos, comprobación de integridad y selección de las copias de seguridad.
  - **SafeOperation.ps1**: Detección de sesiones de Escritorio remoto y máquinas virtuales, puntos de restauración y aviso de reinicio pendiente.
  - **SystemInfo.ps1**: Versión de Windows, ciclo de vida de su soporte y detección de equipos gestionados (dominio, Microsoft Entra ID o MDM).
  - **Evidence.ps1**: Informe de evidencias de una comprobación y su hash.
  - **Templates.ps1**: Plantillas para validar objetos (configuración y varios tipos de `PolicyMeta`).

- **Policies/**: Catálogo de políticas. Cada política se define una sola vez, en `Policies/<grupo>/<política>.ps1`, y la usan todos los perfiles que la incluyen. Los grupos (por ejemplo, `OP_ACC_4`) siguen la numeración de CLARA (ver [Medidas del ENS](#medidas-del-ens)). La lista de políticas de cada perfil, con su valor esperado, está en [docs/POLITICAS.md](docs/POLITICAS.md).

- **Profiles/**: Carpeta con los perfiles (**Media_Estandar/**, **Media_UsoOficial/**, **Alta_UsoOficial/**).

  - El manifest `profile.manifest.json` de cada perfil indica la guía para la que está pensado y qué grupos y políticas del catálogo aplica, en el orden en que se ejecutan (ver [Orden de ejecución de grupos y políticas](#orden-de-ejecución-de-grupos-y-políticas)).
  - Un perfil puede tener su propia versión de una política en `Profiles/<perfil>/<grupo>/<política>.ps1`, que sustituye a la del catálogo en ese perfil. Por ejemplo, `Media_Estandar` tiene su propia `UserRights_AddWorkstationsToDomain`, porque la guía fija para él un valor distinto del de los perfiles de uso oficial.

- **docs/**, **tools/** y **tests/**: Documentación generada, scripts de mantenimiento (tabla de políticas y paquete de cada versión) y tests de Pester. No intervienen en la ejecución. **tools/** y **tests/** no se incluyen en el paquete de cada versión; **docs/** sí (ver [Desarrollo](#desarrollo)).

- **Logs/**: Directorio donde se almacenan:

  - Archivos `.log` con los mensajes de ejecución.
  - Archivos `.json` con el estado final de la ejecución del perfil, sus grupos y sus políticas.
  - Archivos `.csv` con los resultados de la comprobación del sistema, incluida la medida del ENS de cada política, en caso de que esté habilitado el guardado en la configuración.
  - Informes de evidencias (`_evidencias.json`) de cada comprobación, con su hash en un archivo `.sha256` (ver [Informe de evidencias](#informe-de-evidencias)).

- **Backups/**: Directorio donde se almacenan copias de seguridad del sistema antes de aplicar cambios, organizadas por máquina y perfil (ver [Copias de seguridad y restauración](#copias-de-seguridad-y-restauración)).

- **Temp/**: Directorio para los archivos temporales (por ejemplo, las plantillas que se pasan a `secedit`). Cada operación usa un nombre aleatorio y borra sus archivos al terminar.

---

## Funcionamiento Paso a Paso

1. **Inicio (Main.ps1)**

   - Comprueba privilegios de administrador y eleva si es necesario.
   - Comprueba que la carpeta de la herramienta solo pueda modificarla un administrador. Si no es así, detiene la ejecución u ofrece reparar los permisos.
   - Importa el resto de archivos.
   - Crea `$Global:Info`.
   - Inicializa la configuración y los directorios de logs/backups, comparando configuración con la estructura real de archivos y mostrando discrepancias.
   - Si se proporciona `-Action`, se omite el menú y se ejecuta directamente la acción indicada; en caso contrario, se muestra el menú y se gestiona la selección del usuario.

2. **Ejecución de perfiles y grupos**

   - `Main.ps1` llama a `Invoke-Profile` dentro de `ProfileExecutor.ps1`, que:
     - Inicializa todos los grupos y políticas definidos en el manifest (en `Restore`, los que contiene la copia).
     - En `Set`, calcula qué políticas no cumplen, excluye las que podrían cortar el acceso remoto o la integración con el hipervisor, muestra los cambios previstos y pide confirmación. Después crea un punto de restauración y la copia de respaldo de las políticas que van a cambiar.
     - En `Restore`, comprueba qué políticas tienen un valor distinto del de la copia y guarda una copia del estado actual de esas políticas antes de restaurarlas.
     - Ejecuta la acción (`Test`, `Set` o `Restore`) sobre los grupos y políticas afectados.
     - Valida los resultados en iteraciones sucesivas hasta que todas las políticas estén correctamente aplicadas/restauradas o se alcance el máximo configurado (`MaxValidationIterations`).

3. **Flujo Test / Set / Restore**

   - En modo **Test**, se comprueba el estado de las políticas sin modificar el sistema.
   - En modo **simulación** (`-WhatIf` o la opción del menú), se muestra lo que haría `Set` sin modificar nada ni crear copias.
   - En modo **Set**, se aplican los cambios, creando backups previos, y se valida que los ajustes se apliquen correctamente con iteraciones.
   - En modo **Restore**, se restauran los valores desde una copia de seguridad seleccionada y se valida que las políticas recuperen su valor original.
   - En ejecución no interactiva:
     - En **Test/Set**, si se pasa `-ProfileName`, se omite la selección de perfil.
     - En **Restore**, si se pasa `-BackupName`, se omite la selección de copia; con `-Action RestoreLast` se restaura automáticamente la copia más reciente creada al aplicar un perfil.

4. **Registro e impresión**
   - Todos los mensajes y resultados se registran en un archivo `.log`.
   - El estado de ejecución general, perfiles, grupos y políticas se registra en un `.json`.
   - En modo **Test**, los resultados pueden guardarse en `.csv` si está habilitado en la configuración.
   - Los mensajes en pantalla usan colores y un formato homogéneo.

---

## Cómo Empezar a Usarlo

1. **Descarga o clona** este repositorio en una carpeta que solo puedan modificar los administradores, por ejemplo `%ProgramFiles%\win-ens` (ver [Ubicación y permisos](#ubicación-y-permisos)).
2. **Ejecuta** `Main.ps1` (o `Main.bat`) con PowerShell **como Administrador** (o deja que el script fuerce la elevación).
3. Selecciona la acción y el perfil a aplicar, o usa parámetros para ejecución no interactiva.
4. Consulta las carpetas `Logs` y `Backups` para ver resultados y copias.
5. Revisa la salida en pantalla para seguir la ejecución.

---

## Configuración

La configuración está en `config.json`, en la carpeta de la herramienta (o en el indicado con `-ConfigFile`, relativo a esa carpeta). Si no existe, se crea al arrancar con los valores por defecto y con todas las políticas habilitadas. El archivo se lee como UTF-8 y solo se escribe cuando cambia su contenido (por ejemplo, al añadir políticas nuevas desde el menú), siempre como UTF-8 con BOM. La opción "Ver configuración" del menú muestra el valor de cada clave y las diferencias con los perfiles.

| Clave | Por defecto | Descripción |
|---|---|---|
| `EnforceMinimumPolicyValues` | `false` | Si está activado, se exige exactamente el valor del perfil. Si no, se aceptan los valores más estrictos (por ejemplo, una longitud mínima de contraseña mayor) y cualquiera de los valores permitidos. |
| `TestOnlyEnabled` | `false` | Si está activado, `Test` solo comprueba las políticas habilitadas en `ScriptsEnabled`. Si no, comprueba todas las políticas (también las deshabilitadas) de los perfiles y grupos que figuran en `ScriptsEnabled`. |
| `SaveResultsAsCSV` | `false` | Guarda en `Logs` un CSV con el resultado de cada comprobación, con la medida del ENS de cada política. |
| `SaveEvidenceReport` | `true` | Guarda en `Logs` el informe de evidencias de cada comprobación y su hash (ver [Informe de evidencias](#informe-de-evidencias)). |
| `StopOnProfileError` | `true` | Detiene la ejecución ante cualquier error en un perfil, grupo o política. Si está desactivado, se continúa con el resto y la ejecución termina con el código `3`. |
| `MaxValidationIterations` | `5` | Número máximo de rondas para validar que todas las políticas se han aplicado o restaurado. |
| `RemoveUnknownPrivilegeSetEntries` | `false` | En los derechos de usuario (`PrivilegeSet`), no tiene en cuenta en la comparación las cuentas o grupos cuyo nombre no se puede traducir a un SID. Si el resto de la lista coincide, la política se da por buena y esas entradas se mantienen; si no, al aplicarla se escribe la lista esperada, que ya no las incluye. Si está desactivado y hay alguna, se produce un error al comprobar la política (también en `Test`), que detiene la ejecución si `StopOnProfileError` está activado, y se indica que se active esta opción. |
| `CreateRestorePoint` | `true` | Crea un punto de restauración del sistema antes de aplicar un perfil (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)). |
| `LegalNoticeCaption` | `""` | Título del aviso legal de inicio de sesión (ver [Aviso legal de inicio de sesión](#aviso-legal-de-inicio-de-sesión)). |
| `LegalNoticeText` | `""` | Texto del aviso legal de inicio de sesión. |
| `ScriptsEnabled` | Todas habilitadas | Políticas habilitadas, por perfil y grupo: `{ "<perfil>": { "<grupo>": { "<política>": true } } }`. `Set` solo aplica las habilitadas (`true`); `Restore` no la tiene en cuenta, porque se basa en el contenido de la copia. |

Las claves desconocidas (por ejemplo, una mal escrita) se avisan al arrancar y no se tienen en cuenta, pero se conservan en el archivo. Las claves que faltan se añaden con su valor por defecto. Si el tipo de alguna no es válido (por ejemplo, un texto donde se espera `true` o `false`), la ejecución se detiene y el detalle queda en el registro.

Al arrancar, se comparan las políticas de `ScriptsEnabled` con las de cada perfil: las políticas nuevas no se aplican, y los perfiles o grupos nuevos tampoco se comprueban, hasta que se añaden a la configuración (el menú ofrece hacerlo); las que ya no existen se muestran como diferencias.

### Métodos de comparación

Cada política indica en `ComparisonMethod` cómo se compara el valor del equipo con el valor esperado (`ExpectedValue`):

| Método | Tipos | Cumple si el valor del equipo... |
|---|---|---|
| `AllowedValues` | `Registry`, `Security` | Está en `AllowedValues`. Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. Al aplicar, se escribe `ExpectedValue`. |
| `LessOrEqual` | `Registry`, `Security` | Es menor o igual que `ExpectedValue` (y mayor o igual que `MinimumValue`, si se indica). Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. |
| `GreaterOrEqual` | `Registry`, `Security` | Es mayor o igual que `ExpectedValue` (y menor o igual que `MaximumValue`, si se indica). Con `EnforceMinimumPolicyValues`, debe ser exactamente `ExpectedValue`. |
| `ExactSet` | `Registry` | Contiene exactamente los mismos elementos que `ExpectedValue`, sin importar el orden ni los duplicados (valores de varias cadenas). |
| `NotEmpty` | `Registry`, `Security` | No está vacío. Si lo está, se escribe `ExpectedValue` (lo usa el aviso legal cuando no se configura). |
| `PrivilegeSet` | `Security` | Asigna el derecho de usuario exactamente a las cuentas o grupos de `ExpectedValue`, comparados por su SID. |

Las políticas de tipo `Service` comparan el tipo de inicio del servicio con `ExpectedValue`, y las de tipo `Custom` implementan su propia comprobación.

---

## Ejecución no interactiva (CLI)

Parámetros disponibles en `Main.ps1`:

- `-Action`: `Test`, `Set`, `Restore` o `RestoreLast`.
- `-ProfileName`: nombre de la carpeta de perfil en `Profiles/`.
- `-BackupName`: nombre exacto de la carpeta en `Backups/<MachineId>/`.
- `-ConfigFile`: ruta alternativa a `config.json`.
- `-Quiet`: evita la pausa final.
- `-RepairPermissions`: si los permisos de la carpeta de la herramienta no son seguros, los repara sin preguntar (ver [Ubicación y permisos](#ubicación-y-permisos)).
- `-WhatIf`: simula la aplicación del perfil (`-Action Set`, que se asume si no se indica). No modifica nada.
- `-Force`: aplica también las políticas que podrían cortar el acceso por Escritorio remoto o la integración con el hipervisor (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)).

`Main.bat` reenvía a `Main.ps1` todos los parámetros que recibe, por ejemplo:

```bat
Main.bat -Action Test -ProfileName Media_Estandar -Quiet
```

En ejecución no interactiva no se pide confirmación antes de aplicar o restaurar un perfil. Las políticas que podrían cortar el acceso remoto o la integración con el hipervisor se excluyen salvo que se indique `-Force`, y una copia que no supera la comprobación de integridad no se restaura.

Para comprobar qué cambiaría antes de aplicar un perfil en un equipo:

```bat
Main.bat -Action Set -ProfileName Media_Estandar -WhatIf -Quiet
```

### Códigos de salida

| Código | Significado |
| ------ | ----------- |
| `0` | La ejecución ha terminado correctamente y no queda nada pendiente. En `Test`, todas las políticas cumplen el perfil; con `-WhatIf`, no hay nada que cambiar. |
| `1` | Error (también si se cancela la operación o los permisos de la carpeta no son seguros). |
| `2` | La ejecución ha terminado, pero queda algo pendiente: en `Test`, hay políticas que no cumplen o [acciones manuales](#políticas-que-requieren-una-acción-manual) pendientes (por ejemplo, una versión de Windows sin soporte); con `-WhatIf`, hay cambios que aplicar o acciones manuales pendientes; en `Set`, hay acciones manuales pendientes. |
| `3` | La acción (`Test`, `-WhatIf`, `Set` o `Restore`) ha terminado con errores (solo cuando `StopOnProfileError` está desactivado), o `Restore` ha terminado pero alguna política no se ha podido restaurar (por ejemplo, porque la cuenta o el perfil de usuario ya no existe). |

---

## Simulación y protección del acceso

Antes de aplicar un perfil, la herramienta:

1. Calcula qué políticas no cumplen. Solo esas se cambian y se guardan en la copia de seguridad.
2. Busca entre ellas las marcadas con `AccessRisk`:
   - `RemoteDesktop`: deniegan o retiran el inicio de sesión por Escritorio remoto o deshabilitan sus servicios. También el Firewall, cuando activarlo bloquearía el Escritorio remoto porque no hay ninguna regla de entrada habilitada que lo permita, y `Accounts_LimitBlankPwdToConsole`, porque las cuentas con contraseña en blanco dejan de poder iniciar sesión por Escritorio remoto. Solo se tienen en cuenta si la herramienta se ejecuta en una sesión de Escritorio remoto: la sesión actual suele mantenerse, pero no se podría volver a conectar.
   - `VirtualMachine`: deshabilitan los servicios de integración de Hyper-V (apagado ordenado, sincronización horaria, copias de seguridad del host...). Solo se tienen en cuenta si el equipo es una máquina virtual.

   En modo interactivo se pregunta si excluirlas (recomendado), aplicarlas o cancelar; en modo no interactivo se excluyen salvo que se indique `-Force`. Las excluidas aparecen al final como acciones manuales pendientes.
3. Muestra los cambios previstos (valor esperado frente al actual) y pide confirmación. Con `-WhatIf` termina aquí.
4. Si `CreateRestorePoint` está activado en la configuración (por defecto, sí), crea un punto de restauración del sistema. Requiere que la protección del sistema esté activada (la herramienta no la activa) y Windows solo crea uno cada 24 horas; si no se crea, se avisa y se pregunta si continuar.
5. Crea la copia de seguridad y aplica los cambios.

Al terminar un `Set` o un `Restore` que ha cambiado algo, se recomienda reiniciar: algunos ajustes (derechos de usuario, servicios, opciones de seguridad) no se aplican del todo hasta entonces. Si se ejecuta `Test` antes de reiniciar, se muestra un aviso, porque algunos resultados pueden no reflejar todavía los cambios.

---

## Copias de seguridad y restauración

Cada copia es una carpeta `Backups/<MachineId>/<fecha>_<perfil>` con un archivo JSON por grupo y un archivo `_metadata.json` con el tipo de copia, el perfil, la fecha y la huella SHA-256 de cada archivo.

Las copias guardan solo lo necesario para deshacer los cambios, pero algunas contienen identificadores de cuentas de usuario (nombres y SID), como la de `Pwd_ExpireEnabled`, que solo incluye las cuentas que la ejecución puede cambiar. Los registros de `Logs` también pueden incluir nombres de cuentas, servicios o tareas (por ejemplo, en las acciones manuales). Son datos personales (RGPD): la organización debe fijar cuánto tiempo se conservan las copias y los registros, y eliminar los que ya no necesite; la herramienta no los elimina.

- Al aplicar un perfil, solo se guardan las políticas que van a cambiar. Si no hay nada que cambiar, no se crea ninguna copia.
- Antes de restaurar, se comprueba qué políticas tienen hoy un valor distinto del de la copia: solo esas se copian y se restauran. Si todas coinciden, no se cambia nada ni se crea ninguna copia.
- Antes de restaurar, se guarda una copia del estado actual de esas políticas (tipo `PreRestore`), de modo que la propia restauración también se puede deshacer. Si esa copia no se puede guardar, no se restaura nada. Restaurar una copia `PreRestore` vuelve a aplicar valores del perfil, así que antes se hacen las mismas comprobaciones de Escritorio remoto y máquina virtual que al aplicarlo. Por precaución, también se hacen con las copias cuyo tipo no se puede confirmar (sin metadatos válidos, como las creadas con versiones anteriores): en una sesión de Escritorio remoto no interactiva, las políticas afectadas se excluyen salvo que se indique `-Force`, y la restauración termina con el código `3`.
- La restauración se basa en el contenido de la copia, no en el perfil ni en la configuración actuales: se restauran las políticas que contiene la copia, aunque el perfil se haya desactivado en la configuración. Las políticas o grupos que ya no existen en el perfil se muestran como no restaurados.
- `RestoreLast` restaura la copia más reciente creada al aplicar un perfil, sin tener en cuenta las copias `PreRestore`, para no volver a un estado ya adecuado, ni las copias incompletas (la ejecución que las creó se interrumpió antes de cambiar nada). Si la copia más reciente tiene archivos dañados o que no se pueden leer, se selecciona igualmente y la comprobación de integridad detiene la restauración, en lugar de restaurar en silencio una copia más antigua.
- Antes de restaurar se comprueba la integridad de la copia: que pertenezca a este equipo, que los nombres sean válidos y que los archivos no se hayan modificado. Las huellas detectan archivos dañados o editados, pero no son una firma: la protección frente a modificaciones malintencionadas la dan los permisos de la carpeta (ver [Ubicación y permisos](#ubicación-y-permisos)). En modo interactivo se puede restaurar igualmente una copia con errores tras confirmarlo; en modo no interactivo, no.
- Las copias creadas con versiones anteriores (sin metadatos) se siguen pudiendo restaurar; solo se avisa de que no se puede comprobar su integridad.

---

## Políticas que requieren una acción manual

Algunas políticas no se ajustan automáticamente porque hacerlo podría dejar el equipo o una cuenta sin servicio. En esos casos la herramienta no cambia nada, lo indica al final de la ejecución y termina con el código `2`:

- **Nivel de actualización** (`Update_Level`): comprueba que la última actualización de Windows instalada tenga menos de 60 días (sin contar las firmas de Microsoft Defender ni la herramienta de eliminación de software malintencionado). No instala actualizaciones: hay que hacerlo desde Windows Update y reiniciar. Ya no se cuentan las actualizaciones pendientes, porque requería una búsqueda en línea lenta.
- **Antivirus** (`Antivirus`): comprueba que haya un antivirus activo con todas sus protecciones. Si no lo hay, hay que activarlo desde Seguridad de Windows.
- **Cuentas cuyas contraseñas nunca expiran** (`Pwd_ExpireEnabled`): activa la caducidad de la contraseña de las cuentas locales habilitadas (salvo Invitado, DefaultAccount y WDAGUtilityAccount). No cambia las cuentas que usan servicios, tareas programadas con contraseña guardada o el inicio de sesión automático de Windows, ni las vinculadas a una cuenta Microsoft o Entra ID, ni las que tienen activada la opción "El usuario no puede cambiar la contraseña", ni las que tienen una contraseña más antigua que la duración máxima (caducaría en ese momento): hay que cambiar antes esa contraseña. La copia de seguridad solo guarda las cuentas cuya contraseña nunca expira (o, antes de restaurar, las cuentas que contiene la copia que se restaura). Al restaurar una copia que vuelve a activar la caducidad (por ejemplo, una copia `PreRestore`), se hacen las mismas comprobaciones. La duración máxima se lee de nuevo justo antes de ajustar la política, después de aplicar `Pwd_MaximumPasswordAge`. Las cuentas usadas de otras formas (por ejemplo, aplicaciones que inician sesión con una contraseña guardada) no se pueden detectar: revisa la lista de la columna `Current` antes de aplicar el perfil.
- Las políticas excluidas por riesgo de pérdida de acceso (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)) y los perfiles de usuario cuyo registro no se ha podido cargar.
- Una versión de Windows que ya no recibe actualizaciones de seguridad (ver [Versión de Windows y gestión del equipo](#versión-de-windows-y-gestión-del-equipo)).

Cuando la herramienta no puede cambiar nada de una política (por ejemplo, no hay ninguna actualización reciente o todas las cuentas afectadas requieren una acción manual), la política no se cuenta como un cambio previsto: no genera copia de seguridad, punto de restauración ni aviso de reinicio, y solo aparece entre las acciones manuales pendientes, también con `-WhatIf`.

Al restaurar, las cuentas o perfiles de usuario de la copia que ya no existen, o cuyo registro no se puede cargar, y los valores que la copia no permite restaurar (por ejemplo, una opción de seguridad que no estaba definida originalmente y que `secedit` no puede eliminar) se muestran como acciones manuales pendientes y la restauración termina con el código `3`.

---

## Políticas de usuario (HKCU)

Las políticas de registro con rutas `HKCU:\` (por ejemplo, las del protector de pantalla de los perfiles de uso oficial) se aplican a todos los perfiles de usuario del equipo y al perfil `Default`, que es la plantilla de los usuarios que inician sesión por primera vez, no solo al administrador que ejecuta la herramienta. Los registros de los usuarios que no han iniciado sesión se cargan temporalmente y se descargan al terminar. Un perfil cuyo registro no se puede cargar (por ejemplo, porque está en uso por otro proceso) se considera no conforme.

La copia de seguridad guarda el valor de cada perfil. Solo se modifican los perfiles que figuran en la copia: si queda alguno sin ajustar (por ejemplo, uno cuyo registro no se pudo cargar al crear la copia), se muestra como acción manual pendiente. Las copias anteriores, que solo tenían el valor del usuario que ejecutó la herramienta, se restauran únicamente en ese usuario.

---

## Ubicación y permisos

La herramienta se ejecuta como administrador y carga sus propios scripts, perfiles y copias de respaldo. Si un usuario sin privilegios pudiera modificar cualquiera de esos archivos, podría ejecutar código como administrador la siguiente vez que se usara la herramienta.

Por eso, al arrancar y antes de cargar ningún otro script, `Main.ps1` comprueba que:

- El propietario de la carpeta de la herramienta y de todo su contenido sea `SYSTEM`, `Administradores`, `TrustedInstaller` o el usuario que la ejecuta.
- Ninguna otra cuenta o grupo (por ejemplo, `Usuarios` o `Usuarios autenticados`) tenga permisos de escritura, modificación o cambio de permisos.
- No haya enlaces simbólicos ni puntos de unión dentro de la carpeta.
- Ninguna carpeta superior permita a otras cuentas borrar, renombrar o cambiar los permisos de la carpeta de la herramienta. Este caso solo genera un aviso.

Si la comprobación falla, en modo interactivo se ofrece reparar los permisos; en modo no interactivo la ejecución se detiene, salvo que se indique `-RepairPermissions`. La reparación asigna la propiedad al usuario que ejecuta la herramienta (para que `git` sin elevar no rechace el repositorio), concede control total a `SYSTEM`, `Administradores` y el usuario actual, deja a `Usuarios` solo con lectura y hace que todo el contenido herede esos permisos.

Instalar la herramienta en `%ProgramFiles%` evita la mayoría de problemas, porque esa carpeta ya tiene permisos adecuados. En carpetas como el escritorio, `Descargas` o una unidad compartida, lo normal es que la comprobación pida reparar los permisos.

---

## Orden de ejecución de grupos y políticas

El archivo `Profiles/<Perfil>/profile.manifest.json` define qué políticas aplica el perfil y en qué orden. Cada política se busca primero en la carpeta del perfil y, si no está, en el catálogo (`Policies/`).

- Las políticas propias del perfil que el manifest no incluye se añaden al final (en orden alfabético) y se guardan en el manifest.
- Las políticas del manifest que no existen ni en el perfil ni en el catálogo se mantienen en el manifest, que es la lista de políticas que requiere el perfil. Al arrancar se muestra un aviso, y `Test` y `Set` se detienen con un error, porque la copia de la herramienta está incompleta. `Restore` no se detiene: se basa en el contenido de la copia, y las políticas que ya no existen se muestran como no restauradas.
- El manifest solo se escribe cuando cambia su contenido.

---

## Cómo añadir nuevas políticas

Consulta también [CONTRIBUTING.md](CONTRIBUTING.md), con el entorno de desarrollo y lo que hay que comprobar antes de enviar un cambio.

1. Crear carpeta de perfil en `Profiles/` si es necesario. Su `profile.manifest.json` debe incluir `Baseline` con la guía (`Guide`), la categoría (`Category`, `MEDIA` o `ALTA`, que debe coincidir con el principio del nombre de la carpeta) y la información (`Information`) para las que está pensado.
2. Crear la carpeta del grupo en el catálogo (`Policies/`), si no existe.
3. Añadir el script `.ps1` de la política en la carpeta del grupo. Si un perfil necesita otro valor, crear en `Profiles/<perfil>/<grupo>/` un archivo con el mismo nombre, que sustituye al del catálogo en ese perfil (debe tener el mismo `Name`, `Type` y `EnsMeasure`):
   - Si es un tipo soportado por `PolicyExecutor.ps1`, definir solo el objeto `$PolicyMeta`.
   - Si es un tipo nuevo, usar tipo `Custom` en `$PolicyMeta` e implementar funciones `Initialize-Policy`, `Test-Policy`, `Backup-Policy`, `Set-Policy`, `Restore-Policy` y `Assert-Policy`.
   - En los métodos de comparación `LessOrEqual` y `GreaterOrEqual` se pueden indicar las cotas opcionales `MinimumValue` y `MaximumValue`. Úsalas cuando un valor extremo desactive el control: por ejemplo, en `AccountLockoutThreshold` (`LessOrEqual 5`), el valor `0` significa "no bloquear nunca", así que se define `MinimumValue = 1`.
   - Si la política puede cortar el acceso por Escritorio remoto o la integración con el hipervisor, añadir `AccessRisk = 'RemoteDesktop'` o `AccessRisk = 'VirtualMachine'`. Los tests comprueban que las políticas conocidas lo tengan.
   - Indicar en `EnsMeasure` la medida del anexo II del RD 311/2022 que desarrolla (por ejemplo, `EnsMeasure = 'op.exp.2'`), con el mismo valor en todos los perfiles (ver [Medidas del ENS](#medidas-del-ens)). Los tests lo exigen.
   - Si al aplicarla conviene avisar de algo (por ejemplo, que se escribirá un valor genérico), definir `SetNotice` con el texto del aviso.
   - En una política `Custom` que no deba ajustarse automáticamente, definir `RequiresManualAction` y `ManualActionReason` en `$PolicyMeta` (y `ManualActionOnly = $true` cuando no haya nada que la herramienta pueda cambiar, para que no se planifique como un cambio). `Assert-Policy` debe comprobar el resultado real (en `Set`, que la política cumple; en `Restore`, que se ha recuperado el valor de la copia), no devolver siempre `$true`.
4. Asegurar que el nombre del archivo coincide con `$PolicyMeta.Name`.
5. Añadir la política al manifest `profile.manifest.json` de cada perfil que deba aplicarla, en el orden en que debe ejecutarse. Un perfil de categoría o información superior debe incluir todas las políticas de los inferiores.
6. Regenerar la tabla de políticas con `.\tools\Update-PolicyTable.ps1`.

---

## Desarrollo

- Los cambios se describen en [CHANGELOG.md](CHANGELOG.md), y la versión de la herramienta, que sigue el [versionado semántico](https://semver.org/lang/es/), está en `Modules/Version.ps1`.
- La integración continua (`.github/workflows/ci.yml`) ejecuta en cada cambio PSScriptAnalyzer (en PowerShell 7) y los tests de Pester en Windows PowerShell 5.1 y PowerShell 7.
- [CONTRIBUTING.md](CONTRIBUTING.md) explica cómo preparar el entorno, ejecutar los tests, añadir políticas y crear el paquete de una versión con su hash (`tools/New-Release.ps1`).
