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

- No ejecutes `Main.ps1` con `-Action Set` o `Restore` en tu equipo de trabajo para probar un cambio: usa una máquina virtual o Windows Sandbox. Los tests no modifican el equipo: simulan el registro, `secedit`, `auditpol`, `icacls`, los servicios, los cmdlets de Appx y DISM y WMI.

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

- **Catálogo** (`Policies/<grupo>/<política>.psd1`, o `.ps1` para las políticas `Custom`): cada política se define una sola vez. Las carpetas de grupo siguen la numeración heredada de CLARA; la medida del ENS vigente se indica en cada política con `EnsMeasure` (ver [Medidas del ENS](README.md#medidas-del-ens)).
- **Perfiles** (`Profiles/<perfil>/profile.manifest.json`): cada perfil indica su guía de referencia (`Baseline`) y la lista ordenada de grupos y políticas que aplica.
- **Archivos propios de un perfil** (`Profiles/<perfil>/<grupo>/<política>.psd1` o `.ps1`): sustituyen a la política del catálogo con el mismo nombre en ese perfil, por ejemplo cuando la guía fija otro valor para esa categoría. Úsalos solo cuando el valor cambie de verdad entre perfiles, y explica en la cabecera del archivo por qué. Deben tener el mismo `Name`, `Type` y `EnsMeasure` que la del catálogo (los tests lo comprueban).
- **Perfiles heredados** (los de la CCN-STIC-599AB23, con `"Legacy": true` en su manifest): no se amplían con controles nuevos. Si `ENS_599AB25` necesita otro valor para una política que comparten, crea un archivo propio en `Profiles/ENS_599AB25/<grupo>/`; no cambies el valor del catálogo, que usan los perfiles heredados.

### Añadir o cambiar una política

1. Crea o edita el archivo en `Policies/<grupo>/`. El nombre del archivo debe coincidir con el `Name` de sus metadatos, y el grupo y el nombre solo pueden tener letras, números, `_` y `-`.
2. Rellena sus metadatos (la tabla del `.psd1`, o `$PolicyMeta` en una política `Custom`) según su tipo y los campos descritos en [Cómo añadir nuevas políticas](README.md#cómo-añadir-nuevas-políticas), incluida la medida del ENS (`EnsMeasure`), la referencia (`Reference`) y el origen del valor (`Source`, ver [Material del CCN](#material-del-ccn)). Los tipos son:
   - `Registry`, `Security` y `Service`. Una política `Registry` con `RequireExistingKey = $true` no aplica si la clave no existe, y nunca la crea.
   - `FileSecurity` (permisos de un archivo o carpeta, con `AccessRisk = 'SystemFileAcl'`).
   - `WindowsComponent` (aplicaciones, capacidades o características opcionales que se eliminan, con `AccessRisk = 'IrreversibleRemoval'`).
   - `AuditSubcategory` (subcategoría de la auditoría avanzada, por su GUID).
   - `Custom` (`.ps1` con su propia lógica), solo cuando ninguno de los anteriores sirve.

   El esquema de los metadatos (tipos, métodos de comparación, tipos de valor y demás valores admitidos) está en `Modules/WinEns/Private/PolicySchema.ps1`, y la herramienta rechaza al cargarla una política que no lo cumpla.
3. Añádela al manifest de cada perfil que deba aplicarla, en la posición en la que debe ejecutarse, o ejecuta `.\tools\Update-Manifests.ps1`, que escribe los manifests con su formato y añade al final las políticas propias de un perfil que todavía no lista. En los perfiles heredados, uno de categoría o información superior debe incluir todas las políticas de los inferiores (los tests lo comprueban).
4. Regenera la tabla de políticas y añádela al commit:

   ```powershell
   .\tools\Update-PolicyTable.ps1
   ```

   Si la política pertenece a `ENS_599AB25`, actualiza también `docs/COBERTURA_599AB25.md`, que se mantiene a mano.
5. Contrasta el valor con la guía CCN-STIC indicada en `Baseline` y explica en el commit de dónde sale.
6. Comprueba que la política pasa los tests de `tests\Profiles.Tests.ps1` (esquema, medidas, manifests, referencias) y de `tests\Catalog.Tests.ps1`, además de los del tipo de política.

No cambies el nombre de una política ni de un grupo existentes: las copias de seguridad y `config.json` se refieren a ellos por su nombre.

## Añadir una clave de configuración

Las claves de `config.json` se definen en `Modules/WinEns/Private/ConfigSchema.ps1` (tipo, valor por defecto, mínimo y descripción). Después, regenera la tabla de configuración del README con `.\tools\Update-ConfigTable.ps1`: el test de la documentación falla hasta que coincide con el esquema.

## Material del CCN

Las guías CCN-STIC y sus paquetes de configuración se publican con la licencia CC BY-NC-ND, que no permite distribuir obras derivadas. Por eso:

- **No subas al repositorio** las guías, los paquetes de scripts ni extractos de ellos (plantillas `.inf`, `registry.pol`, `.wfw`, CSV de auditoría...), ni siquiera para los tests.
- **No copies su texto** en el código, los comentarios, la documentación, las descripciones de las políticas ni los avisos (`SetNotice`, `Notice`). Escribe con tus propias palabras qué hace cada ajuste.
- **Sí puedes usar los valores y los nombres de los ajustes** (ruta y nombre del valor del registro, ajuste de seguridad, servicio, valor esperado), que es lo que la herramienta comprueba.
- Los textos que se muestran al usuario y los valores propios de cada organización (el aviso legal de inicio de sesión, los nombres de las cuentas integradas) no se toman de la guía: salen de `config.json` (`ConfigValueKey` o una clave propia).

Cada política indica de dónde sale su valor:

- Si viene de la guía: `Source = 'Guía'` y `Reference = 'CCN-STIC-599AB25 <apartado>'`, por ejemplo `'CCN-STIC-599AB25 7.2.2'` (los tests comprueban que toda política con `Source = 'Guía'` tiene una referencia a la CCN-STIC-599AB25).
- Si es una extensión que la guía no trae: `Source = 'Extensión'` y, como referencia, la documentación de Microsoft que la describe, con el formato `'Microsoft: <documento> (<ajuste>)'`, como en `Policies/MP_COM_1/LLMNR_Disabled.psd1`. Explica en el README por qué se añade.
- El esquema admite también `Source = 'CLARA'`, para los valores que proceden de los parámetros que comprueba CLARA. Las políticas del catálogo anteriores a la 3.0.0 no llevan `Source` ni `Reference`.

## Versiones y publicación

1. Actualiza la versión en `Modules/WinEns/Private/Version.ps1` siguiendo el [versionado semántico](https://semver.org/lang/es/) y describe los cambios en [CHANGELOG.md](CHANGELOG.md), con la fecha de publicación en lugar de "Sin publicar".
2. Haz el commit y crea el paquete:

   ```powershell
   .\tools\New-Release.ps1
   ```

   El paquete (`dist/win-ens-<versión>.zip`) se crea con `git archive`, así que solo contiene archivos confirmados en git, y nunca `config.json`, copias de seguridad, registros u otros archivos locales. Junto a él se crea su hash SHA-256 (`.sha256`).
3. Crea la etiqueta `v<versión>` y la *release* en GitHub con el paquete y su hash.
