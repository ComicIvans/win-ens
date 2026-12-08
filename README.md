# WIN-ENS

Este repositorio contiene una colección de scripts de PowerShell diseñados para automatizar la **adecuación de equipos Windows 10 u 11** (independientes, que no formen parte de un dominio) al [Esquema Nacional de Seguridad](https://www.boe.es/buscar/doc.php?id=BOE-A-2022-7191) (ENS) y a la guía [CCN-STIC-599AB23](https://www.ccn-cert.cni.es/es/guias-de-acceso-publico-ccn-stic/7242-ccn-stic-599ab23-perfilado-de-seguridad-para-windows-cliente-cliente-miembro-o-cliente-independiente/file.html).

El proyecto permite:

1. **Comprobar** si se cumplen los requisitos de seguridad.
2. **Aplicar** de forma automática dichos requisitos, en función de un perfil seleccionado.
3. **Restaurar** un estado previo de configuración, para revertir cambios en caso de incidencia.

Se trata de un proyecto **modular, portátil y extensible**, en el que cada política puede disponer de una lógica independiente.

> Actualmente, los scripts solo trabajan con los mismos parámetros que comprueba la herramienta [CLARA](https://www.ccn-cert.cni.es/es/soluciones-seguridad/clara.html) para elaborar el informe de cumplimiento.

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
  - **Config.ps1**: Gestión del archivo de configuración (`config.json` por defecto), detección y sincronización con la estructura real.
  - **PrintsAndLogs.ps1**: Funciones de impresión y registro con formato homogéneo y colores (`Show-Info`, `Show-Error`, `Show-Success`, etc.).
  - **Utils.ps1**: Funciones de utilidad, conversión y validación recursiva de objetos, guardado de archivos en disco (backups, info), etc.
  - **PolicyExecutor.ps1**: Lógica genérica para ejecutar tipos de políticas predeterminados.
  - **ProfileExecutor.ps1**: Orquesta la ejecución de perfiles completos recorriendo grupos y políticas.
  - **BackupStore.ps1**: Metadatos, comprobación de integridad y selección de las copias de seguridad.
  - **SafeOperation.ps1**: Detección de sesiones de Escritorio remoto y máquinas virtuales, puntos de restauración y aviso de reinicio pendiente.
  - **Templates.ps1**: Plantillas para validar objetos (configuración y varios tipos de `PolicyMeta`).

- **Profiles/**: Carpeta que contiene todos los perfiles, sus grupos y sus políticas.

  - **Media_Estandar/**, **Alta_UsoOficial/**, etc.: Carpetas de perfiles con subcarpetas de grupos (por ejemplo, `OP_ACC_4`), que contienen los scripts de políticas (`*.ps1`).  
    El orden de ejecución lo define el manifest `profile.manifest.json` de cada perfil.

- **Logs/**: Directorio donde se almacenan:

  - Archivos `.log` con los mensajes de ejecución.
  - Archivos `.json` con el estado final de la ejecución del perfil, sus grupos y sus políticas.
  - Archivos `.csv` con los resultados de la comprobación del sistema, en caso de que esté habilitado el guardado en la configuración.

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
     - En `Restore`, guarda una copia del estado actual antes de restaurar nada.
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
| `2` | La ejecución ha terminado, pero queda algo pendiente: en `Test`, hay políticas que no cumplen; con `-WhatIf`, hay cambios que aplicar; en `Set`, hay [acciones manuales](#políticas-que-requieren-una-acción-manual) pendientes. |
| `3` | La acción (`Test`, `-WhatIf`, `Set` o `Restore`) ha terminado con errores (solo cuando `StopOnProfileError` está desactivado), o `Restore` ha terminado pero alguna política no se ha podido restaurar (por ejemplo, porque la cuenta o el perfil de usuario ya no existe). |

---

## Simulación y protección del acceso

Antes de aplicar un perfil, la herramienta:

1. Calcula qué políticas no cumplen. Solo esas se cambian y se guardan en la copia de seguridad.
2. Busca entre ellas las marcadas con `AccessRisk`:
   - `RemoteDesktop`: deniegan o retiran el inicio de sesión por Escritorio remoto o deshabilitan sus servicios. También el Firewall, cuando activarlo bloquearía el Escritorio remoto porque no hay ninguna regla de entrada habilitada que lo permita. Solo se tienen en cuenta si la herramienta se ejecuta en una sesión de Escritorio remoto: la sesión actual suele mantenerse, pero no se podría volver a conectar.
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
- Antes de restaurar, se guarda una copia del estado actual (tipo `PreRestore`), de modo que la propia restauración también se puede deshacer. Si esa copia no se puede guardar, no se restaura nada. Restaurar una copia `PreRestore` vuelve a aplicar valores del perfil, así que antes se hacen las mismas comprobaciones de Escritorio remoto y máquina virtual que al aplicarlo. Por precaución, también se hacen con las copias cuyo tipo no se puede confirmar (sin metadatos válidos, como las creadas con versiones anteriores): en una sesión de Escritorio remoto no interactiva, las políticas afectadas se excluyen salvo que se indique `-Force`, y la restauración termina con el código `3`.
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

Cuando la herramienta no puede cambiar nada de una política (por ejemplo, no hay ninguna actualización reciente o todas las cuentas afectadas requieren una acción manual), la política no se cuenta como un cambio previsto: no genera copia de seguridad, punto de restauración ni aviso de reinicio, y solo aparece entre las acciones manuales pendientes, también con `-WhatIf`.

Al restaurar, las cuentas o perfiles de usuario de la copia que ya no existen, o cuyo registro no se puede cargar, se muestran como acciones manuales pendientes y la restauración termina con el código `3`.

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

El orden lo define el archivo `Profiles/<Perfil>/profile.manifest.json`.  
El manifest se sincroniza automáticamente: conserva el orden existente, añade nuevas entradas al final (orden alfabético entre nuevas) y elimina las que ya no existan.

---

## Cómo añadir nuevas políticas

1. Crear carpeta de perfil en `Profiles/` si es necesario.
2. Crear carpeta de grupo dentro del perfil.
3. Añadir script `.ps1` de la política dentro del grupo:
   - Si es un tipo soportado por `PolicyExecutor.ps1`, definir solo el objeto `$PolicyMeta`.
   - Si es un tipo nuevo, usar tipo `Custom` en `$PolicyMeta` e implementar funciones `Initialize-Policy`, `Test-Policy`, `Backup-Policy`, `Set-Policy`, `Restore-Policy` y `Assert-Policy`.
   - En los métodos de comparación `LessOrEqual` y `GreaterOrEqual` se pueden indicar las cotas opcionales `MinimumValue` y `MaximumValue`. Úsalas cuando un valor extremo desactive el control: por ejemplo, en `AccountLockoutThreshold` (`LessOrEqual 5`), el valor `0` significa "no bloquear nunca", así que se define `MinimumValue = 1`.
   - Si la política puede cortar el acceso por Escritorio remoto o la integración con el hipervisor, añadir `AccessRisk = 'RemoteDesktop'` o `AccessRisk = 'VirtualMachine'`. Los tests comprueban que las políticas conocidas lo tengan.
   - En una política `Custom` que no deba ajustarse automáticamente, definir `RequiresManualAction` y `ManualActionReason` en `$PolicyMeta` (y `ManualActionOnly = $true` cuando no haya nada que la herramienta pueda cambiar, para que no se planifique como un cambio). `Assert-Policy` debe comprobar el resultado real (en `Set`, que la política cumple; en `Restore`, que se ha recuperado el valor de la copia), no devolver siempre `$true`.
4. Asegurar que el nombre del archivo coincide con `$PolicyMeta.Name`.
5. Añadir la política al manifest `profile.manifest.json` para definir su orden.
