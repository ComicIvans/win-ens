# Política de seguridad

WIN-ENS modifica la configuración de seguridad de Windows con privilegios de administrador, así que una vulnerabilidad en la herramienta puede afectar a todo el equipo. Agradecemos que nos avises de cualquier fallo de seguridad que encuentres.

## Versiones con soporte

| Versión | Soporte |
|---|---|
| 3.x | Sí: se corrigen los fallos en la última versión publicada y en la rama `master`. |
| 2.x y anteriores | No: actualiza a la 3.x. |

Antes de informar de un fallo, comprueba que sigue ocurriendo con la versión más reciente.

## Cómo informar de una vulnerabilidad

**No abras un issue público ni publiques los detalles** hasta que el fallo esté corregido.

1. Usa la opción **"Report a vulnerability"** de la pestaña **Security** del repositorio en GitHub (avisos de seguridad privados).
2. Si esa opción no está disponible, abre un issue **sin detalles técnicos** pidiendo un canal privado de contacto.

Incluye, si es posible:

- la versión o el commit de la herramienta y la versión de Windows;
- los pasos para reproducir el fallo y su impacto (por ejemplo, escalada de privilegios, alteración de copias de seguridad o aplicación de valores inseguros);
- si el fallo ya es público o se está explotando.

## Qué puedes esperar

Es un proyecto de código abierto mantenido sin actividad comercial, así que no hay plazos garantizados. Aun así, intentaremos:

- confirmar la recepción del aviso en un plazo razonable;
- acordar contigo la fecha de publicación de los detalles, una vez haya una corrección disponible;
- reconocer tu aportación en el aviso de seguridad, salvo que prefieras no aparecer.

## Alcance

Entran en el alcance, entre otros:

- la ejecución de código o la escalada de privilegios a través de los archivos de la herramienta, su configuración, sus copias de seguridad o sus registros;
- la restauración de valores manipulados o la aplicación de valores distintos de los que indica el perfil;
- la exposición de datos personales en los registros o las copias de seguridad.

Quedan fuera del alcance los valores de configuración que recomiendan las guías del CCN (comunícalos al CCN) y los fallos de Windows o de otros productos.

## Uso de la herramienta

La herramienta se distribuye "tal cual", sin garantía, según la [licencia](LICENSE). Consulta el apartado [Alcance, limitaciones y aviso legal](README.md#alcance-limitaciones-y-aviso-legal) del README.
