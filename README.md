# Autoscrito

Réplica de [Autoscrito](https://autoscrito.com): convierte texto o PDF en páginas escritas a mano con tu propia letra. Es una sola página web (`index.html`), sin servidor ni instalación.

## Qué hace

**Mi letra**: digitaliza tu letra de tres formas.
- Dibujando cada carácter en la pantalla (se guarda como trazo vectorial).
- Con una plantilla A4 imprimible: la rellenas, le haces una foto y se detectan las 4 marcas de las esquinas.
- Escaneando apuntes que ya tengas: se detecta cada letra y le asignas el carácter (tocándola o pegando el texto en orden). La foto se endereza sola.

Se pueden guardar varias variantes por carácter. Las tildes, la ñ y la diéresis se componen solas si faltan.

**Documento**: escribe o importa PDF, DOCX o TXT; las páginas se crean solas.
- Papel blanco, rayado, cuadriculado o pergamino.
- Imperfección, color de tinta, tamaño, interlineado, grosor, inclinación y espaciado.
- Botones de formato encima del texto y una guía de formato desplegable.
- Exporta a PDF, PNG, SVG y G-code (para plotter; solo letras dibujadas en pantalla).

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

**Foto final**: sube una o varias fotos de la hoja ya escrita.
- Detecta la hoja y su inclinación (también la que queda dentro del recorte) y endereza los renglones.
- Borra la escritura conservando el papel, la luz y los renglones o la cuadrícula.
- Escribe el texto nuevo con tu letra sobre los mismos renglones, siguiendo su inclinación y curvatura, con el color de tinta de la foto.
- **Generar resultado** elige una de tus fotos al azar (si hay varias) y una variación nueva de la letra.
- Esquinas y pinceladas (borrar/proteger) se guardan por foto.
- Descarga en JPG, PNG o PDF.

**Mis documentos**: todo se guarda solo mientras escribes (texto, ajustes, letra elegida y texto de Foto final).
- Nuevo, Duplicar, buscar, abrir y eliminar documentos.
- Copia de seguridad: exporta o importa tus letras y documentos en un archivo `.json` para pasarlos a otro dispositivo.

## Uso

Abre `index.html` en el navegador o publícalo con GitHub Pages (Settings → Pages → rama `main`, carpeta raíz): quedará en `https://drac311.github.io/scrito/`.

Todo se procesa en tu navegador. Tu letra, los documentos y las fotos se guardan en el almacenamiento local del navegador (IndexedDB); no se suben a ningún servidor.

Librerías cargadas bajo demanda desde cdnjs: jsPDF (PDF), pdf.js (importar PDF), mammoth (importar DOCX) y JSZip (exportar varias páginas). Tipografías de Google Fonts (Caveat y Figtree).
