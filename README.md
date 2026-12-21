# Scrito

Reescribe con tu propia letra el texto de fotos de hojas ya escritas. Es una sola página web (`index.html`), sin servidor ni instalación.

## Qué hace

**Mi letra**: digitaliza tu letra de tres formas.
- Dibujando cada carácter en la pantalla (se guarda como trazo vectorial).
- Con una plantilla A4 imprimible: la rellenas, le haces una foto y se detectan las 4 marcas de las esquinas.
- Escaneando apuntes que ya tengas: subes la foto, marcas los márgenes del cuaderno (lo de fuera se ignora) y pulsas **Reconocer toda la hoja**. Un reconocedor de letras propone qué es cada una: las seguras en azul y las dudosas en naranja, que se corrigen tocándolas. **Guardar las seguras** las añade todas a tu letra. Con **Leer con mi IA**, tu propio modelo (el mismo que tengas elegido para las tareas) lee cada renglón y la app reparte ese texto entre las letras de la foto: acierta mucho más, sobre todo con letras feas. Lo que ha leído se puede corregir y volver a repartir. Funciona desde drac311.github.io/scrito con «Abrir IA para Scrito.bat» abierto, y el modelo tiene que poder ver imágenes. También puedes tocar una letra suelta o arrastrar un recuadro: aparece una propuesta y tú decides. Zoom con dos dedos; en la vista previa se ajustan la línea donde apoya la letra y la altura de las minúsculas.
- El reconocedor es una red neuronal pequeña que funciona dentro del navegador, sin enviar nada. Está entrenada con unas 700.000 letras y números escritos a mano (EMNIST), 40.000 letras de 68 tipografías manuscritas y 62.000 formas que no son letras (renglones, cuadrícula, recuadros, agujeros, garabatos, manchas, dos letras pegadas), para que no confunda el cuaderno con letras. Decide mayúscula o minúscula por la altura en el renglón y detecta tildes y la ñ.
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
| `(Underline: texto)` | Subrayado |
| `(Box: texto)` | Recuadro (varias líneas seguidas comparten recuadro) |

También en español: `Título`, `Subtítulo`, `Centro`, `Derecha`, `Color_Negro`, `Color_Rojo`, `Subrayar`, `Recuadro`. Siguen funcionando `# título`, `## subtítulo`, `**color**` y `> recuadro`. Un paréntesis normal, como (este), se escribe tal cual.

**Voz**: grabas tu voz ahí mismo leyendo una frase (o subes un audio y escribes lo que dices), escribes un texto y devuelve un .mp3 con ese texto dicho con tu voz. Puede crearse en el propio dispositivo, sin PC ([NeuTTS Nano Spanish](https://huggingface.co/mradermacher/neutts-nano-spanish-GGUF) con wllama, NeuCodec con ONNX Runtime Web y eSpeak NG; la primera vez descarga unos 400 MB y, para aprender una voz nueva, otros 550 MB), o en tu PC a través del mismo servidor que la IA («Iniciar IA para Scrito.bat»), que la primera vez instala Python y NeuTTS solo y pide un token de lectura de Hugging Face (se guarda solo en el PC).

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
| `(Activity: respuesta)` | Ejercicio numerado (1, 2, 3...): el número en un círculo en negro y la respuesta en azul; `(Activity_5: ...)` para elegir el número |
| `a) respuesta` | Apartado de un ejercicio: la letra (o «1.», «2)»…) al principio de la línea sale en negro y el resto en azul |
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

La pestaña **Guía** tiene un resumen compacto de todas las etiquetas (texto, actividades, mates y sintaxis), con un botón para copiarla (por ejemplo, para pegarla en un asistente de IA y que escriba apuntes ya con formato). Incluye unas reglas para que el texto parezca escrito por una persona: sin patrones ni relleno, sin negrita ni guion doble salvo que haga falta y sin listas salvo que la actividad lo pida. También pide no usar nada que no se usaría en un cuaderno, no copiar enunciados (solo el número del ejercicio, que sale en negro, con la respuesta en azul).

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

### Resolver tareas con tu IA

En **Foto** hay una tarjeta «Resolver una tarea con tu IA»: subes el PDF o las fotos de la tarea, tu IA local la resuelve con el formato de la guía, el texto queda en «Nuevo texto» (y en Mis textos) y se genera la foto con tu letra.

- Funciona con Ollama (`/api/chat`), con llama.cpp (`llama-server`) o con cualquier servidor compatible con OpenAI (`/v1/chat/completions`), publicado en internet con [ngrok](https://ngrok.com). El tipo de servidor y el modelo se detectan solos al pulsar «Probar conexión».
- **Lo más fácil: `herramientas/Iniciar IA para Scrito.bat`.** Es un lanzador pequeño: descarga de GitHub la última versión del servidor (el .bat de abajo, que lleva dentro la cola `puerta.js`), la guarda en `%APPDATA%\Scrito\servidor` y la abre. Cuando el servidor lleva 20 minutos sin uso, mira si hay una versión nueva en GitHub; si la hay, se cierra, el lanzador la instala y lo vuelve a abrir solo con el mismo modelo, la misma URL y la misma clave. Si no hay internet, usa la versión que ya tenía.
- En Windows, `herramientas/Abrir IA para Scrito.bat` lo hace todo: busca tus modelos (los de Ollama y los .gguf de LM Studio, Hugging Face, llama.cpp, Descargas, Escritorio, Documentos…), los muestra en una sola lista (los .gguf partidos en varios archivos salen como uno, sin repetidos ni modelos de imagen, y marca los que ven imágenes) y, según el que elijas, arranca Ollama o llama-server (con su mmproj para ver imágenes: lo busca en la carpeta del modelo y en las de encima y, si no está, lo descarga solo de Hugging Face). Después abre ngrok y abre Scrito ya conectado, con la URL y la clave puestas.
- La primera vez pide el authtoken de ngrok y, si faltan ngrok o llama.cpp, ofrece instalarlos con winget.
- La puerta también puede buscar en internet, leer páginas y arrancar servidores MCP (`/scrito/search`, `/scrito/fetch`, `/scrito/mcp`) para otras apps que se conecten con la misma URL y clave. Los servidores MCP se configuran en `%APPDATA%\Scrito\mcp.json` y solo se pueden cambiar desde el propio PC.
- **Cola de turnos**: entre ngrok y tu IA hay una pequeña «puerta» (`herramientas/puerta.js`, la arranca el .bat con Node.js). Si varias personas piden tareas a la vez, van de una en una; mientras esperan, Scrito les dice cuántas personas tienen delante. Si alguien cierra la página, deja su sitio. Como mucho esperan 25 y cada tarea puede durar hasta 15 minutos.
- **Siempre abierto**: la ventana del .bat vigila cada 30 segundos. Si la IA, la cola o ngrok se cierran o dejan de responder, los vuelve a abrir solos. Tras 20 minutos sin que nadie la use (y sin tareas en marcha), lo reinicia todo para que no se quede colgado, con la misma URL y la misma clave. Mientras esté abierta, el PC no se suspende. Para apagarlo todo, pulsa A en esa ventana.
- **Protección de la clave**: la clave tiene 32 caracteres aleatorios, imposible de adivinar probando. Además, una IP que falla la clave 5 veces en 15 minutos queda bloqueada 30 minutos, cada fallo tarda casi un segundo en responder, la comparación no da pistas por el tiempo y, si hay muchos fallos desde muchas IP a la vez, durante media hora solo entran las IP que ya usaron la clave bien. ngrok también limita los intentos fallidos por IP antes de que lleguen a tu PC.
- Para que solo tu Scrito pueda usar tu IA, el .bat crea una clave propia y ngrok rechaza las peticiones que no la llevan (política de tráfico de ngrok). La clave y la dirección de ngrok se guardan en `%APPDATA%\Scrito\scrito-ia.cfg` y son siempre las mismas (ngrok da a cada cuenta gratuita una dirección fija), así que en Scrito solo se ponen una vez.
- Para fotos o PDF escaneados hace falta un modelo que vea imágenes (qwen2.5vl, gemma3, llava…). Del PDF se envía también el texto.
- Las apps de claude.ai no pueden conectarse a servidores de fuera, así que esto funciona en la versión web de GitHub Pages: https://drac311.github.io/scrito/ . Tus letras y textos se pasan de una versión a otra con la copia de seguridad (Guardados); las fotos se vuelven a subir.

### Colores y jerarquía

Los títulos y subtítulos salen en negro; los números de ejercicio y las letras de los apartados, también; lo que responde el alumno, en azul. La guía explica el orden: Title, Subtitle (si hay), un Activity por ejercicio con su número y los apartados a), b)… debajo.

### Renglones

La detección de renglones funciona con líneas muy claras o finas y con sombras: compara cada fila con el papel de alrededor, mira la hoja en cuatro franjas y aprovecha que los renglones están a la misma distancia para completar los que apenas se ven. Si está activado «Uno sí, uno no», la app lo indica junto al número de renglones para escribir.

(Highlight) y (Bold) ya no existen: si aparecen en un texto, se escribe su contenido normal.

- **Sin PC: modelos en el propio dispositivo.** En «Conexión con tu IA», Tipo → «En este dispositivo». Un modelo pequeño funciona dentro del navegador con [wllama](https://github.com/ngxson/wllama) (llama.cpp en WebAssembly; usa la GPU con WebGPU si la hay). Se descarga una vez y después va sin internet. Todos necesitan menos de 3 GB de RAM:
  - Qwen3.5 2B (1,3 GB): el más listo; lee fotos y PDF escaneados (la primera foto descarga 670 MB más).
  - Qwen2.5 1.5B (1,1 GB): ligero, solo texto.
  - Qwen2.5 Math 1.5B (1,0 GB): matemáticas paso a paso, solo texto.
  - DeepScaleR 1.5B (1,1 GB): matemáticas difíciles, piensa antes de responder (más lento).
  Con estos modelos se usa una guía de formato más corta, y si el PDF trae texto se le pasa solo el texto para que vaya más rápido. Solo funciona desde drac311.github.io/scrito (en claude.ai no se pueden descargar modelos). `sw.js` solo añade las cabeceras que dejan usar varios hilos.
