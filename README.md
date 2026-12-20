# Soothe

Sonidos para calmar la mente y tomarse una pausa, en la barra de menús del Mac.
Conectas los sonidos que quieres, eliges cuántos minutos, y suenan juntos. Al terminar, un toque de cuenco avisa y vuelve el silencio.
Su frase: "Sonido con ciencia para calmar la mente."

<p align="center"><img src="docs/img/panel.png" width="652" alt="El panel de Soothe con una pausa sonando: Marea, Arroyo y Aves conectados por cables al botón Parar, con los minutos y el volumen debajo. En la cabecera, la maceta con nueve hojas y, a su lado, dos que ya florecieron."></p>

Cada sonido está respaldado por estudios publicados, y la app dice cuánto: no todos pesan lo mismo.

**Hecho con Claude.** El diseño, el código y las pruebas los hizo Claude (Anthropic) en Claude Code, a partir de pedidos en lenguaje corriente. No es un producto de Anthropic ni cuenta con su respaldo.

**Autoría.** Dirección del software: Luis Lastra. Desarrollo: Claude (Anthropic).

**No es un tratamiento.** Soothe no reemplaza a un profesional de la salud. Se entrega tal cual, sin garantía.

## Qué trae

Quince sonidos en cinco filas. Las barras que acompañan a cada uno en la app dicen cuánto respaldo tiene: fuerte (muchos estudios y metaanálisis que coinciden), medio (hay ensayos a favor, con límites claros) o inicial (pocos estudios, chicos o con resultados mixtos).

| Fila | Sonido | Qué es | Respaldo |
| --- | --- | --- | --- |
| Respirar | Marea | Notas de vibráfono que suben 4 segundos y bajan 6: respiras con ellas, seis veces por minuto | Fuerte |
| | Suspiro | El suspiro cíclico: inhalar, inhalar un poco más y exhalar largo | Inicial |
| | Caja | La respiración en caja: inhalar, sostener, exhalar y sostener, 4 segundos cada parte | Inicial |
| Agua | Arroyo | Un arroyo de montaña | Medio |
| | Mar | Olas tranquilas en la orilla | Inicial |
| | Lluvia | Lluvia pareja sobre el bosque | Inicial |
| Bosque | Aves | El coro de aves del amanecer | Medio |
| | Fogata | Leña que cruje | Inicial |
| Ruido | Manto | Ruido grave y suave, con el espectro que se usa para tapar voces en oficinas | Medio |
| | Rosa | La misma energía en cada octava | Inicial |
| | Blanco | Todas las frecuencias con la misma fuerza | Inicial |
| Tonos | Alfa | Pulso binaural de 9 por segundo: un tono por oído, solo con audífonos | Inicial |
| | Theta | Pulso binaural de 6 por segundo, solo con audífonos | Inicial |
| | Pulso | Pulso monoaural: dos tonos que laten 10 veces por segundo, se oye sin audífonos | Inicial |
| | Cuenco | Un cuenco cantor que suena cada tanto | Inicial |

Los tres de respirar son los únicos que piden hacer algo: el sonido marca el ritmo y tú respiras con él. La guía son notas de vibráfono, una por segundo para que se puedan contar: suben mientras inhalas, bajan mientras exhalas y repiten la misma mientras sostienes el aire. Lo que calma es respirar lento; el sonido solo guía.

**Lo que quedó fuera, y por qué.** El ruido marrón y el verde (no encontramos estudios que los prueben para calmar ni para concentrarse), los tonos isocrónicos y los audios que saltan de un oído al otro, que circulan mucho en redes (el único ensayo que encontramos de los primeros no mostró efecto, y de los segundos no hay ensayos fuera de una terapia guiada), el audio 8D (no encontramos ensayos que lo prueben para calmar a personas adultas), el ASMR (solo le sirve a quien siente el hormigueo, y los estudios usan videos), la afinación a 432 hercios (dos estudios piloto, muy poco para sacar conclusiones) y la música (tiene buen respaldo, pero es otra cosa). El detalle está en la app, en "La ciencia".

## Mezclar

El panel es un tablero: todos los sonidos a la vista, en cinco filas, y un cable de cada uno hasta el botón de empezar. La regla es una sola: **uno por fila**.

- Los sonidos de filas distintas se mezclan: una guía para respirar, un agua, algo del bosque, un ruido y un tono pueden sonar juntos.
- Los de una misma fila son alternativas: dos aguas se tapan entre sí, dos ruidos sumados son solo otro ruido, dos ritmos de respiración no se pueden seguir a la vez. Conectar otro de la misma fila cambia uno por el otro.

Estas reglas son de acústica y de uso, no salen de estudios. Casi todos los estudios prueban un sonido a la vez; la app marca las dos mezclas que se parecen a lo que sonó en uno (arroyo con aves, y un pulso theta sobre ruido rosa). Mezclar es cuestión de gusto, y cada sonido conserva su propio respaldo.

Al mezclar, Soothe baja cada sonido para que el conjunto suene tan fuerte como uno solo, y deja el ruido y los tonos un poco más atrás.

**Cada fila tiene su volumen.** Al final de una fila conectada aparece un deslizador chico con una marca: en la marca, la fila suena como la dejó el reparto. Hacia la derecha sube hasta el doble (unos 6 decibeles) y hacia la izquierda baja hasta el silencio. Mover una fila no cambia las demás, y la app recuerda dónde quedó cada una.

## La ciencia

En el panel, "La ciencia" abre una ventana con una guía y una ficha por sonido. Se abre en la ficha del último sonido que conectaste. En el tablero, al pasar el cursor sobre un sonido o al conectarlo, la franja de abajo dice qué es y muestra sus barras.

<p align="center"><img src="docs/img/ciencia.png" width="600" alt="La ventana de la ciencia en la ficha de Marea: la curva de la respiración con sus notas, la tira de la onda debajo y los dos primeros resultados de los estudios."></p>

La ventana se lee mirando, no leyendo párrafos. Cada ficha trae:

- **Una figura de lo que suena de verdad.** La respiración es la curva del ritmo, con una marca en cada nota de la guía y un punto que la recorre a su paso. Debajo va una tira con la onda de Soothe a lo largo de esa respiración (un dibujo por segundo; en Caja, uno cada dos): la del momento que marca el punto va en tinta, con su punto rojo, y avanza con él. Los ruidos muestran su espectro medido, octava por octava. Los tonos, la onda de cada oído y el latido que resulta. Las grabaciones, la silueta de sus primeros 30 segundos. El cuenco, un minuto con sus toques.
- **Lo que encontraron los estudios**, de a un resultado: una cifra grande, una frase y una marca que dice hacia dónde apunta (a favor, a medias, en contra o sin estudios), con el enlace al artículo. Donde hay números que comparar, van como barras.
- **"Ojo"**, con los límites en una línea cada uno.
- **"Leer el detalle"**, que despliega el texto completo: qué es, qué se sabe, los límites y las citas.

La guía sigue la misma idea: las filas como capas de una mezcla, el volumen y los minutos sobre una regla, la onda en tres dibujos (inhalas, exhalas, suena una nota), la maceta en cinco (de la semilla a la flor) y lo que quedó fuera en tarjetas que se abren.

Cada afirmación se contrastó con el artículo que cita, con el texto completo cuando está disponible y con el resumen cuando no. Donde un sonido no tiene ensayos propios (el mar, la lluvia), la ficha lo dice y explica que su respaldo es el de la familia. Donde la app apuesta por algo que ningún estudio probó (que unas notas que suben y bajan, o una onda que se levanta y se aquieta, guíen la respiración tan bien como la barra o el video de los estudios), también lo dice. Las frases cortas no dicen nada que no esté en el texto completo: una prueba revisa que cada número de un resultado aparezca en él.

Los textos completos están en `Fuentes/Nucleo/Catalogo.swift`; los resultados en corto, en `Fuentes/Nucleo/Hallazgos.swift`; y los datos de las figuras, en `Fuentes/Nucleo/Figuras.swift`.

## La Onda

Mientras suena una pausa, la marca de Soothe cobra vida. La onda se levanta cuando inhalas y se aquieta cuando exhalas, viaja hacia el punto rojo, y el punto late con cada nota de la guía. Lo que acompaña a la guía (el mar, la lluvia, un ruido) le riza el trazo. Sin guía, la onda sigue el nivel de lo que suena: con el mar, sube con cada ola.

<p align="center"><img src="docs/img/onda.png" width="830" alt="La ventana de la Onda en cinco momentos: en silencio, al empezar a inhalar, inhalando, con el aire adentro y exhalando."></p>

Vive en dos lugares:

- **En una ventana chica** que aparece sola cuando empieza la pausa y se va cuando termina. Flota sobre las demás ventanas, así que se ve con el panel cerrado. Debajo de la onda dice lo mismo que la cabecera del panel ("Inhala", "Exhala", "Sostén"). Se mueve arrastrándola y recuerda dónde la dejaste. Para ocultarla, pasa el cursor por encima y toca la × de su esquina, o usa "Ocultar la onda" en el pie del panel. El mismo botón la trae de vuelta.
- **En el ícono de la barra de menús**, en chico: la onda sube y baja con la respiración y el punto late con las notas.

Cada movimiento sale de algo que está pasando. El alto de la onda sale del mismo reloj que dice "Inhala" y "Exhala". El latido sale de las notas escritas de la guía. El rizo sale de medir lo que de verdad pasa por el mezclador: el nivel y ocho bandas, de 100 a 8000 hercios. La onda espera lo que la salida de audio tarda en sonar, para ir a tiempo también con audífonos inalámbricos.

La app lo cuenta en "La ciencia": la guía tiene una sección, "La onda", con sus tres movimientos dibujados, y dice sin vueltas que ningún estudio la ha probado.

Si tienes activado "Reducir movimiento" en los ajustes de accesibilidad del Mac, la onda de la ventana solo sube y baja con la respiración, sin viajar ni latir, y el ícono queda quieto.

**Lo que cuesta.** En macOS 26 y 27 la barra de menús la dibuja otro proceso, y cada imagen nueva del ícono le toma al sistema entre 10 y 20 milésimas de segundo. Por eso el ícono manda 3 imágenes por segundo (su onda avanza un punto de pantalla por segundo: no necesita más) y la ventana se dibuja 30 veces por segundo. En el equipo donde se midió, una pausa con todo a la vista gasta entre 6 y 10 % de un núcleo; sin la Onda, menos de 1 %. `herramientas/costo.sh` lo mide en tu Mac.

## La maceta

En la cabecera del panel hay una maceta. Cada pausa que llega a su cuenco le suma una hoja. Con la hoja 14 florece, y la pausa siguiente siembra otra: la que floreció pasa a la repisa, a su lado. No hay una última: la repisa sigue creciendo.

<p align="center"><img src="docs/img/maceta.png" width="830" alt="La ventana de la Onda al terminar una pausa, en cinco momentos: la onda hecha una línea, la línea que baja mientras de ella sale la maceta, la maceta ya apoyada con ocho hojas, la novena hoja brotando y la maceta con nueve hojas sobre las palabras 9 pausas."></p>

Se la ve crecer en la ventana de la Onda. Cuando la pausa termina, la onda se aquieta hasta ser una línea, la línea baja y se vuelve el suelo, y de ella sale la maceta tal como estaba; el punto rojo de la onda queda como su yema, y entonces le brota la hoja de esa pausa. Debajo dice cuántas pausas llevas. Unos segundos después la ventana se va, como siempre.

Si el panel está abierto cuando la pausa termina, la hoja también sale ahí, en la cabecera. Y si nadie la vio salir, porque la ventana de la onda estaba oculta y el panel cerrado, la hoja espera: la maceta sigue como estaba y la hoja brota la próxima vez que abras el panel. Si lo cierras antes de que termine de salir, vuelve a empezar cuando lo abras de nuevo.

- **Qué cuenta como una pausa.** La que llega a su cuenco. Pararla antes no suma. Una pausa sin fin no tiene cuenco: suma si la paras después de tres minutos, que es lo que dura la más corta. Una pausa que se corta sola (el Mac se durmió, cambió la salida de audio) no suma.
- **Lo que no hace.** No cuenta días seguidos, no se marchita y no avisa nada. Si pasas un mes sin abrir Soothe, la maceta sigue igual.
- **La repisa.** En la cabecera se ven las últimas cinco que florecieron; si hay más, un número lo dice. Un clic en la maceta abre una ventana con todas, seis por tabla.

<p align="center"><img src="docs/img/repisa.png" width="540" alt="La repisa con catorce macetas florecidas en tres tablas, bajo el texto 14 macetas, 196 pausas."></p>

La app lo cuenta en "La ciencia", en la sección "La maceta", sin prometer nada: no encontramos ningún estudio de una planta que crezca con cada pausa. Lo más cercano son dos trabajos. Un metaanálisis de 38 estudios de apps para la depresión no encontró que las que traían elementos de juego (puntos, niveles, barras de avance) bajaran más los síntomas ni se siguieran usando más (Six y cols., 2021). Y en siete experimentos con rachas de días seguidos, ver la racha rota quitó ganas de seguir (Silverman y Barasch, 2023): por eso la maceta suma y nunca resta. De ese segundo trabajo se leyó el resumen y una nota de sus autoras, no el artículo completo.

Con "Reducir movimiento" activado, al terminar la pausa la ventana muestra la maceta ya con su hoja nueva, quieta, y se va antes. En el panel la hoja aparece ya crecida.

## Usarla

1. Abre **Soothe**. No tiene ventana principal: muestra una bienvenida por unos segundos y su ícono queda en la barra de menús. Al abrir no suena nada.
2. Abre el panel desde el ícono: un clic lo muestra y otro clic lo guarda. Si no lo encuentras, abre Soothe otra vez: el panel aparece justo debajo.
3. Conecta lo que quieres oír. Un clic en un sonido lo conecta, y otro clic lo saca. También puedes tirar un cable: arrastra desde un sonido hasta otro de otra fila y quedan conectados los dos. Mientras llevas el cable, los de su misma fila se apagan, porque con esos no se mezcla.
4. Elige cuántos minutos (3, 5, 10, 15 o sin fin) y el volumen. Va bajo: si tienes que alzar la voz para hablar encima del sonido, está muy fuerte. Si quieres más de un sonido y menos de otro, cada fila conectada tiene su propio deslizador.
5. Aprieta el botón de **Empezar**. Para detener, **Parar**.

Con el panel abierto, la barra espaciadora empieza y para, y Esc lo cierra. Con una pausa en curso puedes conectar y sacar sonidos sin que se corte; si sacas el último, la pausa termina. Si hay una guía de respiración conectada, la cabecera dice cuándo inhalar y exhalar, y el botón late con el aire.

Mientras suena, la Onda queda a la vista en una ventana chica y en el ícono de la barra, aunque cierres el panel. Si no la quieres, "Ocultar la onda", en el pie del panel, saca la ventana.

Al terminar el tiempo suena un cuenco y el sonido se va de a poco, y la maceta suma una hoja. Si el Mac se duerme, la pausa se corta y no se reanuda sola. Si cambia la salida de audio (se desconectan los audífonos, por ejemplo), el sonido para en vez de seguir por los parlantes.

**Versiones nuevas.** Una vez al día Soothe le pregunta a GitHub cuál es la última versión publicada. Si hay una más nueva, el panel lo dice en una línea sobre el pie, con un botón "Descargar" que abre su página; Soothe no descarga ni instala nada sola. Es lo único que hace por internet: una consulta pública, que no envía ningún dato tuyo, y la respuesta no se guarda. Para apagarla: `defaults write local.soothe buscarVersiones -bool false` (y para volver a encenderla, `-bool true`), y reabrir Soothe.

**No pide ningún permiso.** Solo recuerda tus preferencias: los sonidos conectados, los minutos, el volumen, el volumen de cada fila, si quieres ver la ventana de la onda y dónde la dejaste. Aparte guarda un número, cuántas pausas llevas, que es de donde sale la maceta, y una marca mientras la última hoja espera a que la veas salir. No guarda fechas ni un historial.

## Compilarla

```
./build.sh            # compila e instala en /Applications
./build.sh --local    # compila y deja la app en .build/ sin instalar
```

Necesita un Mac con chip de Apple, macOS 14 o posterior y las herramientas de línea de comandos de Apple (`xcode-select --install`). No necesita Xcode ni otras dependencias.

La app se firma con una firma local. Si la copias a otro Mac, la primera vez macOS la bloquea porque no está notarizada por Apple: se abre desde Ajustes del Sistema > Privacidad y seguridad > "Abrir igualmente".

## Probarla

```
./probar.sh                          # las pruebas de la lógica y del sonido
./probar.sh --hilos                  # las mismas, con el detector de carreras entre hilos
./probar.sh --memoria                # las mismas, con el detector de errores de memoria
herramientas/ensayo.sh               # enciende el motor de sonido de verdad, con la salida muda, y ensaya una pausa completa
herramientas/gestos.sh               # clics y cables sobre el panel de verdad, sin mover el mouse
herramientas/toque.sh                # le pregunta al sistema, punto por punto, si un clic sobre cada ventana le llega
herramientas/costo.sh                # mide cuánto procesador gasta la Onda, con el ícono y la ventana de verdad
herramientas/medir.sh                # mide las voces sintetizadas (sonoridad, espectro, pico)
herramientas/escuchar.sh             # qué oye en cada grabación el clasificador de sonidos de macOS
herramientas/figuras.sh              # mide las grabaciones y los ruidos y escribe los datos de las figuras de "La ciencia"
herramientas/sonidos/guias.sh        # vuelve a tocar y armar las guías de respirar (necesita FluidSynth)
herramientas/imagenes.sh             # vuelve a dibujar las imágenes de este README con la app compilada
.build/Soothe.app/Contents/MacOS/Soothe --dibujar .build/muestras    # dibuja el panel y las ventanas en PNG
```

Las pruebas cubren las reglas de la pausa y de la mezcla, el catálogo (que cada cita del texto tenga su estudio, que los DOI estén bien formados, que cada grabación tenga su crédito), el espectro y el nivel de cada voz, que una mezcla suene tan fuerte como un sonido solo, el mezclador con dos hilos a la vez, las grabaciones reales leídas con el mismo cargador de la app, las guías de respirar (que cada nota escrita suene donde dice y con su altura, que estén afinadas con el cuenco, que su ciclo se repita sin costura y que al entrar una no se cruce con la anterior), el volumen de cada fila, la regla que abre y cierra el panel desde el ícono (y que no lo cierra un clic que cayó dentro de él), las figuras de "La ciencia" (que lo dibujado sea lo que suena, y que la tira de la onda sea lo que hace la onda de la app) la Onda (que quieta sea la marca punto por punto, que suba al inhalar y baje al exhalar, que el punto lata con cada nota, que su oído no escuche a la guía ni al cuenco, y que de un cuadro al siguiente el dibujo nunca salte) y la maceta (qué pausas cuentan y cuáles no, que cada una sume una hoja y la número 14 traiga la flor, que la planta completa quepa en su lugar, que a la izquierda de la repisa quepa la frase más larga de la cabecera, y que el final en la ventana parta exactamente de la onda hecha línea). No usan dependencias.

El ensayo no se oye: genera el sonido, lo mide y no lo deja salir. Comprueba en el Mac donde corre que cada sonido llega a sonar, que cinco suenan juntos, y que una pausa empieza, suma y saca sonidos, sigue al volumen general y al de cada fila, termina con su cuenco, se detiene con Parar y se corta si el Mac se duerme, y que solo las pausas que corresponde suman una hoja. Al final ensaya la Onda con ese mismo motor: que se levante al inhalar, que la guía no entre a su oído, que lo que acompaña le rice el trazo y que al parar vuelva a ser la marca. Y la cuenta de pausas, en una caja de preferencias de prueba que borra al terminar: que suba al llegar al cuenco, que quede guardada aparte de las preferencias, que nunca baje, y que la hoja que nadie vio salir quede anotada hasta que se la ve, también si la app se cerró entremedio. Lo que no puede ensayar es el cambio de salida de audio: para eso hay que desenchufar unos audífonos de verdad.

El ensayo de gestos tampoco necesita permisos: la app arma su panel en una ventana que no se ve y se manda a sí misma los clics y los arrastres, tal como llegarían del sistema, y comprueba qué quedó conectado, que el deslizador de cada fila responde, que el ícono de la barra abre y cierra el panel, que el botón del pie oculta y muestra la onda, y que su ventana aparece al empezar una pausa, se oculta con su × y se va sola al terminar. También que un clic en la maceta pide la repisa, que una pausa completa (con el reloj adelantado) deja ver la maceta en la ventana antes de que se vaya, y que la ventana de la repisa crece de a una tabla y se desplaza cuando pasan de seis. Que con una versión más nueva publicada aparece la línea sobre el pie y "Descargar" pide su página. Y que, con la onda oculta y el panel cerrado, la hoja de la pausa espera y sale cuando el panel se abre: lo mira en fotos de la cabecera. Con una carpeta (`Soothe --gestos <carpeta>`) deja ahí esas fotos y las de la repisa, tomadas sin mostrar nada.

El ensayo de toque mira lo que el de gestos no puede: si el clic llega. Abre el panel, la bienvenida, "La ciencia", la repisa y la ventana de la Onda a la vista durante unos segundos y le pregunta al sistema, punto por punto, qué ventana recibiría un clic ahí, con la misma regla con que macOS los reparte. Existe porque en macOS 27 un panel con esquinas redondas daba por transparentes algunas piezas dibujadas (el resalte gris de un sonido bajo el cursor, las líneas finas, la pista de los deslizadores): un clic ahí se iba a la app de atrás y el panel se cerraba solo. El panel ahora recibe todos los clics de su marco, y el ensayo mide al final el mismo panel sin ese arreglo para saber si el sistema lo sigue necesitando. Con una carpeta deja un mapa de cada medición. Conviene no tocar el equipo mientras corre; si algo tapa la pantalla un momento, repite la pasada. Por qué se abre y se cierra el panel queda además en el registro del sistema: `/usr/bin/log show --last 1h --predicate 'subsystem == "local.soothe"'`.

El ensayo de costo pone el ícono y la ventana de la Onda de verdad, con una pausa muda, y mide por tramos cuánto procesador gasta Soothe y cuánto los procesos del sistema que dibujan la pantalla. El porcentaje cambia con lo ocupado que esté el equipo (un Mac en reposo usa sus núcleos lentos, y el mismo trabajo ocupa más tiempo), así que sirve para comparar tramos de una misma corrida.

`escuchar.sh` es un primer filtro para una grabación nueva: dice qué reconoce el clasificador y si en algún momento aparecen voces, pasos o motores. Corre en el equipo, sin red. Ninguna de estas herramientas reemplaza al oído: cómo suena cada cosa se decide escuchando.

## Cómo está hecho

- `Fuentes/Nucleo`: la lógica y el sonido, sin interfaz. El catálogo, las reglas de la pausa y de la mezcla (`Conductor`), las voces sintetizadas, el mezclador, las medidas, la Onda (`Onda.swift`: lo que oye, cómo se mueve y qué se dibuja) y la maceta (`Maceta.swift`: qué se ve con cada cuenta de pausas y su dibujo).
- `Fuentes/Nucleo/Versiones.swift` y `Fuentes/App/BuscadorVersiones.swift`: la consulta diaria por una versión nueva, igual que la de Seer.
- `Fuentes/App`: la barra de menús con su ícono, el panel con su tablero, la ventana de la Onda, la de la repisa, la de la ciencia y el motor que conecta el mezclador con la salida del Mac.
- `Pruebas`: las pruebas, con un arnés propio.
- `herramientas`: lo que mide las voces, ensaya el sonido en vivo, los gestos, el toque y el costo de la Onda, revisa y prepara las grabaciones, toca las guías de respirar, mide los datos de las figuras, dibuja el ícono y dibuja las imágenes de este README.
- `docs/img`: esas imágenes. Las dibuja la app misma, no son capturas retocadas.
- `Recursos/Sonidos`: las grabaciones, las guías de respirar y sus créditos.

**El sonido.** Todo va a 48 kHz. Los ruidos y los tonos se sintetizan en el momento; el agua, el bosque y el cuenco son grabaciones reales. Las guías de respirar son notas de un vibráfono muestreado: están escritas en `Fuentes/Nucleo/Guia.swift`, las toca un programa (FluidSynth) y quedan guardadas como grabación, con el fa afinado al del cuenco para que suenen bien juntos. Todos quedan a una sonoridad parecida (cerca de −24 LUFS con el volumen de la app al máximo; la fogata va unos 5 dB más abajo porque sus crujidos son golpes) para que cambiar de uno a otro no sorprenda. Cada fila tiene su pista en el mezclador; al mezclar, los niveles se reparten para que el conjunto suene tan fuerte como un sonido solo, y encima de ese reparto va el volumen que cada fila tiene en el tablero. Empezar, cambiar y parar son siempre fundidos de igual potencia, nunca cortes, y un techo suave impide que la mezcla recorte. Una guía de respirar es la excepción en un punto: cuando entra, lo que sonaba en su fila (otra guía, o la misma que todavía se estaba yendo) se apaga en dos décimas de segundo, antes de su primera nota, para que no se crucen dos ritmos.

**La Onda.** El mezclador guarda aparte los últimos 2048 cuadros de lo que acompaña a la guía: todo menos la pista de Respirar y el cuenco del final, después del volumen de cada fila y antes del volumen general, para que bajar el volumen de la app no la aplaste. El hilo de audio solo copia; quien mide es el hilo principal, cada vez que va a dibujar: el nivel (de −46 a −16 decibeles), y con una transformada de Fourier, ocho bandas que se comparan con su propio promedio de los últimos segundos. Así un sonido parejo no mueve nada y una ola que rompe sí. El alto de la onda con una guía no se mide: sale del patrón de la respiración, el mismo que escribe "Inhala" en la cabecera. Quieta, la Onda es el dibujo de la marca punto por punto, y una prueba lo revisa.

## Grabaciones y licencias

El código es de uso libre (licencia 0BSD, en `LICENSE`).

Las grabaciones son de otras personas, que las publicaron para que cualquiera las use: cinco están en dominio público o bajo CC0, y el cuenco, bajo CC BY 4.0 (pide nombrar a su autor, JAMBATI eu). A cada una se le recortó un tramo y se le ajustó el volumen.

Las guías de respirar no son grabaciones de alguien tocando: las toca un programa con las muestras de vibráfono del banco de sonidos MuseScore General, de Frank Wen, Michael Cowgill y S. Christian Collins, publicado con licencia MIT (pide conservar sus avisos de derechos, que van en los créditos).

El detalle y los enlaces están en `Recursos/Sonidos/CREDITOS.md` y también dentro de la app, en "La ciencia".

## El nombre

Soothe significa calmar. Viene del inglés antiguo sōðian, "probar que algo es verdad": la misma raíz de soothsayer, el adivino, que al pie de la letra es "el que dice la verdad".
