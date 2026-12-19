# Grabaciones de Soothe

Los sonidos de la naturaleza y el cuenco son grabaciones reales hechas por otras personas, que las publicaron para que cualquiera las use. Las guías de respirar las toca un programa con un vibráfono muestreado, que también hicieron y publicaron otras personas. Gracias a cada una.

| Archivo | Grabación | Quién la hizo | Licencia | Dónde está |
| --- | --- | --- | --- | --- |
| `arroyo.m4a` | "Stream Soundscape from the Black Canyon Trail", Parque Nacional de las Montañas Rocosas, 25 de mayo de 2016 | J. Job, National Park Service (Estados Unidos) | Dominio público | https://www.nps.gov/romo/learn/photosmultimedia/sounds-ambient-soundscapes.htm |
| `aves.m4a` | "Dawn Chorus Birdsong": petirrojo, jilguero y zorzal, 29 de mayo de 2021 a las 4 de la mañana | squashy555 | CC0 1.0 | https://freesound.org/people/squashy555/sounds/573080/ |
| `mar.m4a` | "Calm ocean waves", isla Whidbey, estado de Washington | SamsterBirdies | CC0 1.0 | https://freesound.org/people/SamsterBirdies/sounds/578524/ |
| `lluvia.m4a` | "RAINVege_Forest.Drops On Grass,Bushes,Ferns And Leaves.Stable_EM": lluvia en un bosque, sobre helechos, arbustos y pasto | newlocknew | CC0 1.0 | https://freesound.org/people/newlocknew/sounds/865323/ |
| `fogata.m4a` | "campfire medium slight forest slap echo" | kyles | CC0 1.0 | https://freesound.org/people/kyles/sounds/453784/ |
| `cuenco.m4a` | "Sound recording of a hand-forged Nepalese Full Moon singing bowl (346.3 Hz, F4)": dos golpes de baqueta, cada uno con su cola | JAMBATI eu | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Sound_recording_of_a_hand-forged_Nepalese_Full_Moon_singing_bowl_(346.3_Hz,_F4).wav |

Licencias: [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) y [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). El National Park Service pide que se lo nombre cuando se usan sus grabaciones.

## Qué se les hizo

Ninguna grabación se usa tal cual. A cada una se le recortó un tramo, se le ajustó el volumen para que todas suenen parecido y se guardó en un formato más liviano. En detalle:

- **Tramo.** Arroyo: 150 s desde el segundo 30. Aves: 180 s desde el segundo 20. Mar: entera (180 s). Lluvia: 150 s desde el segundo 2. Fogata: 140 s desde el segundo 2. Cuenco: solo el primero de sus dos golpes, con su cola (23 s), sin el silencio del comienzo y con el final fundido.
- **Graves.** Un filtro quita lo que hay por debajo de 30 a 80 Hz (viento y ruido lejano) en todas menos las aves y el cuenco.
- **Volumen.** Todas quedan cerca de −24 LUFS; la fogata, cerca de −28, porque sus crujidos son golpes. En la lluvia y la fogata un limitador baja los pocos picos que pasaban el tope.
- **Formato.** 48 kHz, estéreo, AAC a 192 kbps. El cuenco va sin pérdida (ALAC).

De las cuatro de Freesound se usó la versión de escucha que el sitio ofrece sin cuenta (OGG a 192 kbps), no el archivo original.

Todo el proceso está en `herramientas/sonidos/preparar.sh` y la lista de fuentes, en `herramientas/sonidos/fuentes.tsv`.

## El vibráfono de las guías de respirar

Las guías de Marea, Suspiro y Caja (`guia-marea.m4a`, `guia-suspiro.m4a` y `guia-caja.m4a`) no son grabaciones de alguien tocando. Las notas están escritas en `Fuentes/Nucleo/Guia.swift` y las toca un programa, FluidSynth, con las muestras de vibráfono de un banco de sonidos:

| Instrumento | Banco de sonidos | Quiénes lo hicieron | Licencia | Dónde está |
| --- | --- | --- | --- | --- |
| "Vibraphone" (banco 0, programa 11) | MuseScore General (`MuseScore_General.sf2`, versión 0.2) | Frank Wen (FluidR3, el banco original), Michael Cowgill (FluidR3Mono, la versión en un canal) y S. Christian Collins (la adaptación para MuseScore) | MIT | https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/ |

### Qué se hizo

- **Notas.** Siete notas de la escala pentatónica de fa (fa, sol, la, do y re), una por segundo: suben al inhalar, bajan al exhalar y repiten la misma, más suave, al sostener el aire. En el suspiro, las dos últimas de la subida van seguidas, a medio segundo.
- **Afinación.** Cada nota se corrió unas centésimas de semitono para que el fa sea el del cuenco (346,3 Hz) y las demás queden afinadas con él. Para eso se midió antes cuánto desafina cada muestra del banco.
- **Sala.** La reverberación de FluidSynth, como una sala mediana, une cada nota con la siguiente. Sin coro.
- **Ciclo.** De lo que FluidSynth tocó se cortaron dos ciclos: el primero parte del silencio y el segundo, que ya trae la cola del anterior, es el que la app repite. Se comprobó que ese ciclo se repite idéntico, cuadro por cuadro, así que la vuelta no tiene costura.
- **Volumen.** Las tres llevan la misma ganancia: Marea queda en −24 LUFS, como los demás sonidos, y las otras, donde las dejan sus notas (Caja, un decibel y medio más abajo).
- **Formato.** 48 kHz, estéreo, 16 bits, sin pérdida (ALAC).

Todo el proceso está en `herramientas/sonidos/guias.sh`, que comprueba que el banco sea el mismo con que se midió la afinación.

### Licencia del banco

El banco pide que estos avisos acompañen a todo lo que se haga con él. Van tal como vienen en su archivo de licencia (`MuseScore_General_License.md`):

```
FluidR3 (original version) by Frank Wen Copyright (c) 2000-02

Mono conversion (FluidR3Mono) by Michael Cowgill Copyright (c) 2014-17

Adaptation for MuseScore_General.sf2 by S. Christian Collins Copyright (c) 2018-19

Temple Blocks instrument provided by Ethan Winer Copyright (c) 2002

Drumline Cymbals provided by Michael Schorsch Copyright (c) 2016

MuseScore_General.sf2 is shared under the MIT license as described in COPYING, as was FluidR3Mono and FluidR3 before it.

The acknowledgements and copyright notices above must be included in any derivative work.


COPYING
---

Mono version:  Copyright (c) 2014-16 Michael Cowgill 
Copyright (c) 2000-2002, 2008 Frank Wen <getfrank@gmail.com>

Permission is hereby granted, free of charge, to any person
obtaining a copy of this software and associated documentation
files (the "Software"), to deal in the Software without
restriction, including without limitation the rights to use,
copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following
conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
OTHER DEALINGS IN THE SOFTWARE.
```
