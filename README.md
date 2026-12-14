# Scrito

Reescribe con tu propia letra el texto de fotos de hojas ya escritas. Es una sola página web (`index.html`), sin servidor ni instalación.

## Qué hace

**Mi letra**: digitaliza tu letra de tres formas.
- Dibujando cada carácter en la pantalla (se guarda como trazo vectorial).
- Con una plantilla A4 imprimible: la rellenas, le haces una foto y se detectan las 4 marcas de las esquinas.
- Escaneando apuntes que ya tengas: escribes lo que pone en la foto, línea por línea, y la app localiza cada letra guiándose por ese texto. Funciona con letra fea, torcida, pegada o con trazos rotos: separa letras unidas por los puntos con menos tinta, une trozos rotos, usa la altura de cada letra (b, d, l, t suben; g, p, y bajan) y el tamaño esperado de cada una. Las dudosas salen en naranja y no se guardan hasta que las confirmes. La foto se endereza sola.
- **Ordenar mi letra**: iguala tamaños y apoya todas las letras en el renglón (con opción de deshacer).
- La plantilla ajusta el umbral a cada casilla, así que también capta bolígrafo flojo o lápiz.

Se pueden guardar varias variantes por carácter. Las tildes, la ñ y la diéresis se componen solas si faltan.

### Etiquetas de formato

Por defecto todo se escribe en azul. Las etiquetas se pueden combinar, por ejemplo `(Title: (Color_Red: Tema 5))`.

| Etiqueta | Resultado |
|---|---|
| `(Title: Mi título)` | Título grande, centrado y subrayado |
| `(Subtitle: Apartado)` | Subtítulo a la izquierda |
| `(Center: texto)` / `(Right: texto)` | Línea centrada o alineada a la derecha |
| `(Color_Black: Hola)` | Otro color: Black, Blue, Red, Green, Purple, Orange, Pink, Gray, Brown, Yellow, Cyan o un código (`Color_#C62828`) |
| `(Highlight: texto)` | Resaltado amarillo |
| `(Underline: texto)` / `(Bold: texto)` | Subrayado o trazo más grueso |
| `(Box: texto)` | Recuadro (varias líneas seguidas comparten recuadro) |

También en español: `Título`, `Subtítulo`, `Centro`, `Derecha`, `Color_Negro`, `Color_Rojo`, `Resaltar`, `Subrayar`, `Negrita`, `Recuadro`. Siguen funcionando `# título`, `## subtítulo`, `**color**`, `==resaltado==` y `> recuadro`. Un paréntesis normal, como (este), se escribe tal cual.

**Foto**: sube una o varias fotos de la hoja ya escrita. Escribe el texto nuevo (o importa un PDF, DOCX o TXT) y se escribe sobre los renglones.
- Si el texto no cabe en una hoja, sigue en otra foto distinta del banco, sin repetir. Flechas para pasar de hoja; JPG y PNG se descargan hoja a hoja y el PDF lleva todas.
- **Letras unidas**: en algunas palabras las letras se enlazan con un trazo, como si no se levantara el boli. Se regula en Más ajustes, Variación de las letras.
- **Espacio entre palabras** ajustable, con variación entre palabras (en Más ajustes, por defecto un poco).
- Los ajustes principales (tamaño, grosor, renglones, espacio entre palabras) están a la vista; el resto está en **Más ajustes**.
- **Igualar las letras que salieron demasiado grandes** (activado por defecto): si una letra quedó mucho más grande que las de su tipo (minúsculas, con palo, con cola, mayúsculas o números), se reduce un poco al escribir.
- Detecta la hoja y su inclinación (también la que queda dentro del recorte) y endereza los renglones.
- Borra la escritura conservando el papel, la luz y los renglones o la cuadrícula.
- Escribe el texto nuevo con tu letra sobre los mismos renglones, siguiendo su inclinación y curvatura, con el color de tinta de la foto.
- **Generar resultado** elige una de tus fotos al azar (si hay varias) y una variación nueva de la letra.
- Esquinas y pinceladas (borrar/proteger) se guardan por foto.
- Al terminar, aviso «¡Listo!» con botón para descargar en JPG (también PNG o PDF).

### Actividades

| Etiqueta | Resultado |
|---|---|
| `(Activity: enunciado)` | Ejercicio numerado (1, 2, 3...) con el número en un círculo; `(Activity_5: ...)` para elegir el número |
| `(Blank)` / `(Blank: 15)` | Hueco para rellenar |
| `(Check: opción)` / `(Checked: opción)` | Casilla vacía o marcada |
| `(Options: a \| b \| c)` | Opciones en fila: a) b) c) |
| `(Arrow)` | Flecha dibujada a mano |

### Mates

| Etiqueta | Resultado |
|---|---|
| `(Math: 3/4)`, `(Math: (a+b)/(c-d))` | Fracciones (también anidadas) |
| `(Math: x^2)`, `(Math: 2^{10})`, `(Math: a_1)` | Potencias y subíndices |
| `(Math: sqrt{16})` | Raíz con su signo dibujado a mano |
| `*` `<=` `>=` `!=` `+-` `pi` | × ≤ ≥ ≠ ± π (también ÷ ° ²), dibujados a mano |
| `(Frac: 1/2)`, `(Sqrt: 9)` | Fracción o raíz sueltas |
| `(Column: 345 + 128 = 473)` | Cuenta en columna (+, −, ×) con las cifras alineadas |
| `(Division: 845 : 5 = 169 r 0)` | División con caja, cociente y resto |

### Análisis sintáctico (cajitas)

`(Syntax: [SN Sujeto: [Det: El] [N: perro]] [SV Predicado: [NV: come] [CD: huesos]].)` escribe la oración y debajo dibuja cajitas a mano (un poco torcidas) con cada función; las pequeñas arriba y las grandes debajo. `(Syntax_Brackets: ...)` usa corchetes en lugar de cajas. Se escribe directamente en el texto; el botón **Sintaxis** añade una plantilla para empezar.

La pestaña **Guía** tiene un resumen compacto de todas las etiquetas (texto, actividades, mates y sintaxis), con un botón para copiarla (por ejemplo, para pegarla en un asistente de IA y que escriba apuntes ya con formato). Incluye unas reglas para que el texto parezca escrito por una persona: sin patrones ni relleno, sin negrita ni guion doble salvo que haga falta y sin listas salvo que la actividad lo pida.

### Letra natural

- Cada letra sale con su propio tamaño, giro y grosor (y cada palabra con su propia inclinación y presión), para que no parezca una tipografía.
- **Espaciado** irregular entre letras y palabras (algunas casi se tocan, otras quedan más separadas).
- **Tinta irregular**: en algunas letras el final del trazo se aclara como si se levantara el boli, y otras salen entrecortadas como si se acabara la tinta.
- Todo se regula en "Variación de las letras" (Tamaño, Giro, Grosor, Espaciado, Tinta irregular, Letras unidas), en Foto. A 0 cada efecto se desactiva.
- Varias versiones de cada letra: "Guardar otra versión" al dibujar, varias plantillas rellenas subidas a la vez, o la misma letra varias veces al escanear apuntes. Al escribir se alterna entre versiones sin repetir la misma dos veces seguidas. Cada letra muestra cuántas versiones tiene.

### Ajustes guardados

Todos los ajustes se guardan solos: los de Foto (borrado, tamaño, márgenes, desenfoque, tinta, foto al azar, vista...) y los de Mi letra. En claude.ai también se sincronizan con tu cuenta.

**Mis textos** (en Guardados): el texto de Foto se guarda solo mientras escribes, con su nombre y la letra elegida.
- Nuevo, Duplicar, buscar, abrir y eliminar textos.
- Copia de seguridad: exporta o importa tus letras, textos y ajustes en un archivo `.json` para pasarlos a otro dispositivo.

## Uso

Abre `index.html` en el navegador o publícalo con GitHub Pages (Settings → Pages → rama `main`, carpeta raíz): quedará en `https://drac311.github.io/scrito/`.

Todo se procesa en tu navegador. Tu letra, los textos y las fotos se guardan en el almacenamiento local del navegador (IndexedDB); no se suben a ningún servidor.

Librerías cargadas bajo demanda desde cdnjs: jsPDF (PDF), pdf.js (importar PDF), mammoth (importar DOCX) y JSZip (exportar varias páginas). Tipografías de Google Fonts (Caveat y Figtree).
