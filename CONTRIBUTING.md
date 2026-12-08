# Cómo contribuir

Gracias por querer mejorar WIN-ENS. Este documento explica cómo preparar el entorno, cómo están organizadas las políticas y qué comprobar antes de enviar un cambio. Para notificar una vulnerabilidad, sigue [SECURITY.md](SECURITY.md) en lugar de abrir una incidencia pública.

## Entorno

- Windows 10 o 11, con Windows PowerShell 5.1 y PowerShell 7. La herramienta tiene que funcionar en las dos versiones.
- [Pester](https://pester.dev/) 6.3.0 y [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer) 1.25.0, las versiones que usa la integración continua:

  ```powershell
  Install-Module -Name Pester -RequiredVersion 6.3.0 -Scope CurrentUser -SkipPublisherCheck
  Install-Module -Name PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser
  ```

  Windows PowerShell trae Pester 3.4, que no entiende la sintaxis de los tests: importa la versión 6.3.0 explícitamente.

- No ejecutes `Main.ps1` con `-Action Set` o `Restore` en tu equipo de trabajo para probar un cambio: usa una máquina virtual o Windows Sandbox. Los tests no modifican el equipo: simulan el registro, `secedit` y los servicios.

## Tests y análisis estático

Ejecuta los tests en las dos versiones de PowerShell antes de enviar un cambio:

```powershell
Import-Module Pester -RequiredVersion 6.3.0
Invoke-Pester -Path .\tests
```

Y el análisis estático, que no debe dar ningún aviso (la integración continua falla con cualquiera):

```powershell
'Main.ps1', 'Modules', 'Policies', 'Profiles', 'tools' | ForEach-Object { Invoke-ScriptAnalyzer -Path $_ -Recurse -Settings .\PSScriptAnalyzerSettings.psd1 }
Invoke-ScriptAnalyzer -Path .\tests -Recurse -Settings .\tests\PSScriptAnalyzerSettings.psd1
```

`PSScriptAnalyzerSettings.psd1` explica por qué se excluye cada regla. No añadas exclusiones nuevas sin justificarlas; para un caso concreto, usa `[Diagnostics.CodeAnalysis.SuppressMessageAttribute()]` con un comentario.

## Codificación y finales de línea

- Los archivos se guardan con finales de línea CRLF (`.gitattributes` y `.editorconfig` lo aplican).
- Los scripts (`.ps1`, `.psd1`) que contienen caracteres no ASCII, como tildes, deben guardarse como UTF-8 **con BOM**: sin él, Windows PowerShell 5.1 los lee con la página de códigos ANSI y las tildes se rompen. Los manifests de los perfiles también llevan BOM.
- Los mensajes que ve el usuario están en castellano; los comentarios y los nombres del código, en inglés.

## Organización de las políticas

- **Catálogo** (`Policies/<grupo>/<política>.ps1`): cada política se define una sola vez. Las carpetas de grupo siguen la numeración heredada de CLARA; la medida del ENS vigente se indica en cada política con `EnsMeasure` (ver [Medidas del ENS](README.md#medidas-del-ens)).
- **Perfiles** (`Profiles/<perfil>/profile.manifest.json`): cada perfil indica su guía de referencia (`Baseline`) y la lista ordenada de grupos y políticas que aplica.
- **Archivos propios de un perfil** (`Profiles/<perfil>/<grupo>/<política>.ps1`): sustituyen a la política del catálogo con el mismo nombre en ese perfil, por ejemplo cuando la guía fija otro valor para esa categoría. Úsalos solo cuando el valor cambie de verdad entre perfiles, y explica en la cabecera del archivo por qué. Deben tener el mismo `Name`, `Type` y `EnsMeasure` que la del catálogo (los tests lo comprueban).

### Añadir o cambiar una política

1. Crea o edita el archivo en `Policies/<grupo>/`. El nombre del archivo debe coincidir con `$PolicyMeta.Name`, y el grupo y el nombre solo pueden tener letras, números, `_` y `-`.
2. Rellena `$PolicyMeta` según su tipo (`Registry`, `Security`, `Service` o `Custom`) y los campos descritos en [Cómo añadir nuevas políticas](README.md#cómo-añadir-nuevas-políticas), incluida la medida del ENS (`EnsMeasure`).
3. Añádela al manifest de cada perfil que deba aplicarla, en la posición en la que debe ejecutarse. Un perfil de categoría o información superior debe incluir todas las políticas de los inferiores (los tests lo comprueban).
4. Regenera la tabla de políticas y añádela al commit:

   ```powershell
   .\tools\Update-PolicyTable.ps1
   ```

5. Contrasta el valor con la guía CCN-STIC indicada en `Baseline` y explica en el commit de dónde sale.

No cambies el nombre de una política ni de un grupo existentes: las copias de seguridad y `config.json` se refieren a ellos por su nombre.

## Versiones y publicación

1. Actualiza la versión en `Modules/Version.ps1` siguiendo el [versionado semántico](https://semver.org/lang/es/) y describe los cambios en [CHANGELOG.md](CHANGELOG.md), con la fecha de publicación en lugar de "Sin publicar".
2. Haz el commit y crea el paquete:

   ```powershell
   .\tools\New-Release.ps1
   ```

   El paquete (`dist/win-ens-<versión>.zip`) se crea con `git archive`, así que solo contiene archivos confirmados en git, y nunca `config.json`, copias de seguridad, registros u otros archivos locales. Junto a él se crea su hash SHA-256 (`.sha256`).
3. Crea la etiqueta `v<versión>` y la *release* en GitHub con el paquete y su hash.
