# Registro de cambios

Todos los cambios relevantes de WIN-ENS se anotan en este archivo. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y el proyecto usa [versionado semántico](https://semver.org/lang/es/): la versión está en `Modules/Version.ps1` y se registra en los informes de evidencias y en las copias de seguridad.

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
