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
  - **Templates.ps1**: Plantillas para validar objetos (configuración y varios tipos de `PolicyMeta`).

- **Profiles/**: Carpeta que contiene todos los perfiles, sus grupos y sus políticas.

  - **Media_Estandar/**, **Alta_UsoOficial/**, etc.: Carpetas de perfiles con subcarpetas de grupos (por ejemplo, `OP_ACC_4`), que contienen los scripts de políticas (`*.ps1`).  
    El orden de ejecución lo define el manifest `profile.manifest.json` de cada perfil.

- **Logs/**: Directorio donde se almacenan:

  - Archivos `.log` con los mensajes de ejecución.
  - Archivos `.json` con el estado final de la ejecución del perfil, sus grupos y sus políticas.
  - Archivos `.csv` con los resultados de la comprobación del sistema, en caso de que esté habilitado el guardado en la configuración.

- **Backups/**: Directorio donde se almacenan copias de seguridad del sistema antes de aplicar cambios, organizadas por máquina y perfil.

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
     - Inicializa todos los grupos y políticas definidos en el manifest.
     - Realiza copias de respaldo si la acción es `Set`.
     - Ejecuta la acción (`Test`, `Set` o `Restore`) sobre todos los grupos y políticas.
     - Valida los resultados en iteraciones sucesivas hasta que todas las políticas estén correctamente aplicadas/restauradas o se alcance el máximo configurado (`MaxValidationIterations`).

3. **Flujo Test / Set / Restore**

   - En modo **Test**, se comprueba el estado de las políticas sin modificar el sistema.
   - En modo **Set**, se aplican los cambios, creando backups previos, y se valida que los ajustes se apliquen correctamente con iteraciones.
   - En modo **Restore**, se restauran los valores desde una copia de seguridad seleccionada y se valida que las políticas recuperen su valor original.
   - En ejecución no interactiva:
     - En **Test/Set**, si se pasa `-ProfileName`, se omite la selección de perfil.
     - En **Restore**, si se pasa `-BackupName`, se omite la selección de copia; con `-Action RestoreLast` se restaura automáticamente la más reciente.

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

`Main.bat` reenvía a `Main.ps1` todos los parámetros que recibe, por ejemplo:

```bat
Main.bat -Action Test -ProfileName Media_Estandar -Quiet
```

En ejecución no interactiva no se pide confirmación antes de aplicar o restaurar un perfil.

### Códigos de salida

| Código | Significado |
| ------ | ----------- |
| `0` | La ejecución ha terminado correctamente. En `Test`, además, todas las políticas cumplen el perfil. |
| `1` | Error (también si se cancela la selección o los permisos de la carpeta no son seguros). |
| `2` | `Test` ha terminado, pero hay políticas que no cumplen el perfil. |
| `3` | `Set` o `Restore` ha terminado con errores (solo cuando `StopOnProfileError` está desactivado). |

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
4. Asegurar que el nombre del archivo coincide con `$PolicyMeta.Name`.
5. Añadir la política al manifest `profile.manifest.json` para definir su orden.
