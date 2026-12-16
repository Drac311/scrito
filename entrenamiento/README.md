# Entrenamiento del reconocedor de letras

1. `prep.py`: carga EMNIST (bymerge) y genera 70.000 formas que no son letras.
2. `fonts.py`: dibuja letras con 68 tipografías manuscritas de Fontsource, simulando una foto.
3. `train.py`: red convolucional pequeña (212.000 parámetros), 48 clases (47 de EMNIST + "no es una letra"). Primero 3 épocas desde cero y luego 2 de ajuste con las tipografías (`INIT=m1.pt LR=1.5e-3 OUT=m2.pt python3 train.py 2`).
4. `export.py`: pliega la normalización, cuantiza a 8 bits y genera el modelo que va dentro de index.html.

Precisión en la parte de prueba: 89,9 %. Rechaza el 99,4 % de las formas que no son letras.
