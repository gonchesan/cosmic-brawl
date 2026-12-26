# GDD: autobattler de insectos guerreros

24 dic 2026

El jugador dirige un equipo de insectos guerreros, un capitán y sus esbirros, contra 7 rivales controlados por IA. Gana el último con vida. Cada ronda obliga a elegir una carta que trae una mejora y un costo leve para la misma unidad. El título está por definir.

**La idea central:** ningún equipo crece gratis. La habilidad del jugador está en decidir quién se fortalece, qué costo acepta y dónde se para cada uno.

## Decisiones por confirmar

Estos puntos no estaban definidos. El documento usa el valor propuesto hasta que se cambie.

| Tema | Valor propuesto | Alternativa |
| --- | --- | --- |
| Puntos de stats | 60 por esbirro, 75 el capitán | 60 a repartir entre todo el equipo |
| Elección del capitán | Al azar, con un cambio gratis del equipo inicial | Elegir entre 3 capitanes |
| Caída del capitán | No termina el combate | Derrota inmediata |
| Duración de las cartas | Permanentes toda la partida | Duran un número fijo de rondas |
| Mejora y desventaja en la misma unidad | Siempre: vienen en una sola carta | Repartirlas entre dos unidades |
| Control del capitán | Automático, como los esbirros | Manejarlo a mano |
| Activación de habilidades | Automática al terminar el cooldown | El jugador las activa a mano |
| Economía | Sin oro ni tienda | Oro para pagar cambios de cartas |
| Plataforma | PC, con controles aptos para táctil | Móvil primero |

## Partida y rondas

La partida reúne a 8 equipos, el jugador y 7 IA, con 100 puntos de vida cada uno. El objetivo es que dure entre 14 y 16 rondas, unos 20 minutos.

### Fases de una ronda

1. **Refuerzo** (solo rondas 4 y 8): el jugador elige 1 esbirro entre 3 generados al azar.
2. **Carta** (25 s): elige 1 de 3 cartas, cada una con una mejora y un costo leve, y la aplica entera a una unidad propia.
3. **Posicionamiento** (20 s): mueve sus piezas y ve la última formación conocida del rival.
4. **Combate** (hasta 45 s): todas las unidades pelean solas, también el capitán.
5. **Resultado** (5 s): el perdedor pierde vida y se actualiza la tabla.

Un reloj junto al título muestra el tiempo restante y avisa en los últimos 5 s. La pausa lo detiene. Si se acaba en la carta, el juego respeta lo ya elegido y sortea lo que falte; en el posicionamiento, se pelea con la formación actual. Los refuerzos no tienen límite de tiempo.

### Tamaño del equipo

| Rondas | Unidades | Composición |
| --- | --- | --- |
| 1 a 3 | 3 | 1 capitán y 2 esbirros |
| 4 a 7 | 4 | 1 capitán y 3 esbirros |
| 8 en adelante | 5 | 1 capitán y 4 esbirros |

### Daño al perder

**Daño = 5 + número de ronda + 2 por cada unidad rival en pie.** Perder la ronda 5 contra 3 sobrevivientes cuesta 16 de vida. Quien pierde siempre cae cerca de la ronda 8; quien gana la mitad, cerca de la 12 o 13.

### Emparejamiento

- Los rivales se sortean y no se repite el de la ronda anterior mientras queden 3 equipos o más.
- Con un número impar de equipos, el que sobra pelea contra una copia de otro equipo. La copia no pierde vida.
- Si dos equipos caen en la misma ronda, queda mejor ubicado el que tenía más vida al empezarla.
- Si los últimos dos caen juntos, gana el que ganó ese combate.

## Unidades

Cada unidad combina una especie de insecto, que define su aspecto y alcance, con cinco stats sorteados. El capitán usa las mismas reglas con 15 puntos más y se distingue por una corona o capa y un color propio.

### Stats y fórmulas

| Stat | Efecto | Con 12 puntos |
| --- | --- | --- |
| Vida | 200 + 20 × puntos | 440 de vida |
| Ataque | 10 + 2 × puntos de daño por golpe | 34 de daño |
| Defensa | Reduce el daño en puntos ÷ (puntos + 40) | 23% menos |
| Velocidad | 0,5 + 0,02 × puntos, en ataques por segundo | 0,74 por segundo |
| Energía | Acorta los cooldowns 1% por punto | 12% menos |

### Reparto al azar

1. Cada stat empieza en 5, lo que usa 25 puntos.
2. El juego sortea 2 stats favoritos, que tienen el triple de probabilidad de recibir puntos.
3. Reparte el resto de a un punto: 35 en un esbirro y 50 en un capitán.
4. Ningún stat inicial pasa de 25. Con cartas, el rango va de 1 a 40.

Los stats favoritos evitan que todas las unidades salgan parejas. Los esbirros de refuerzo llegan con 64 puntos en la ronda 4 y 68 en la ronda 8, para no quedar atrás.

### Ejemplo de equipo inicial

| Unidad | Vida | Ataque | Defensa | Velocidad | Energía | Total |
| --- | --- | --- | --- | --- | --- | --- |
| Capitán, cuerpo a cuerpo | 18 | 20 | 14 | 13 | 10 | 75 |
| Esbirro, cuerpo a cuerpo | 22 | 8 | 15 | 6 | 9 | 60 |
| Esbirro, a distancia | 9 | 21 | 6 | 16 | 8 | 60 |

### Especies

La primera versión tiene 8 especies. Las que pelean a distancia hacen 20% menos de daño. Ninguna trae habilidades: esas llegan solo con cartas. El equipo inicial siempre incluye al menos una de cada alcance.

| Especie | Alcance | Ataque básico |
| --- | --- | --- |
| Escarabajo rinoceronte | 1 | Cornada |
| Ciervo volante | 1 | Pinzas |
| Mantis | 1 | Corte con las patas delanteras |
| Hormiga soldado | 1 | Lanza y mordida |
| Avispa | 4 | Dispara aguijones |
| Escarabajo bombardero | 4 | Chorro de líquido caliente |
| Luciérnaga | 4 | Destellos de luz |
| Cigarra | 4 | Ondas de sonido |

## Tablero y combate

El tablero es de hexágonos, con 6 columnas y 3 filas por lado. Es más chico que el de TFT porque hay como máximo 5 unidades por equipo.

### Posicionamiento

- El jugador arrastra sus piezas a cualquier celda de su mitad. Soltar una sobre otra las intercambia.
- Al tocar una pieza se ven su alcance, sus stats y sus cartas.
- La formación se guarda de una ronda a la siguiente.

### Comportamiento en combate

1. Cada unidad busca al enemigo más cercano. Si hay empate, al de menos vida.
2. Avanza a 2 celdas por segundo hasta tenerlo en alcance y ataca. Dos unidades no comparten celda.
3. Mantiene su objetivo hasta que cae, queda fuera de alcance por 2 s o una provocación lo cambia.
4. Usa cada habilidad cuando termina su cooldown y hay un objetivo válido.

Así, las unidades resistentes adelante protegen a las frágiles, y las esquinas sirven contra rivales que saltan o embisten.

### Final del combate

- Gana el equipo que deja al otro sin unidades. Todas vuelven con la vida completa la ronda siguiente.
- Desde los 30 s, todo el daño sube 10% por segundo.
- A los 45 s gana el equipo con mayor porcentaje de vida total. Un empate exacto no quita vida a nadie.

## Cartas

Cada ronda se aplica una carta, con una mejora y una desventaja leve de su misma rareza. Una carta fuerte cuesta más, pero siempre deja a la unidad mejor de lo que estaba.

### Rarezas

| Rareza | Mejora de stat | Desventaja de stat | Rondas 1 a 3 | Rondas 4 a 7 | Rondas 8 o más |
| --- | --- | --- | --- | --- | --- |
| Común | +6 | −2 | 70% | 50% | 30% |
| Rara | +10 | −3 | 25% | 35% | 40% |
| Épica | +15 | −5 | 5% | 15% | 30% |

Los porcentajes son la probabilidad de cada carta ofrecida. La ronda 2 siempre ofrece al menos una habilidad.

### Reglas de aplicación

- La mejora y la desventaja van siempre a la misma unidad, y ninguna carta sube y baja el mismo stat.
- Una unidad puede recibir cartas en rondas seguidas.
- Si nadie puede pagar un costo de la rareza de la mejora, el costo baja una rareza.
- Si un stat no tiene puntos suficientes para pagar la desventaja completa, esa unidad no es un objetivo válido.
- Solo se ofrecen cartas con al menos un objetivo válido.
- Antes de confirmar, la unidad muestra sus valores de antes y después.

### Habilidades

Las mejoras raras y épicas pueden dar una habilidad en lugar de puntos. Cada unidad tiene 2 espacios, y una tercera habilidad reemplaza a la que elija el jugador. Al empezar el combate, el cooldown arranca por la mitad.

| Habilidad | Rareza | Cooldown | Efecto |
| --- | --- | --- | --- |
| Embestida | Rara | 8 s | Carga hasta 3 celdas, hace 150% del ataque y aturde 1 s |
| Salto de langosta | Rara | 9 s | Salta sobre el enemigo más lejano y hace 130% del ataque |
| Caparazón endurecido | Rara | 12 s | Absorbe daño igual al 20% de su vida máxima por 5 s |
| Provocación | Rara | 12 s | Obliga a los enemigos a 2 celdas a atacarlo por 3 s |
| Bomba de ácido | Épica | 10 s | Hace 180% del ataque en un área de 1 celda |
| Ráfaga de aguijones | Épica | 10 s | Golpea a 3 enemigos por 110% del ataque |
| Jalea real | Épica | 14 s | Cura 15% de la vida máxima a aliados a 2 celdas |
| Frenesí | Épica | 15 s | Aumenta 60% la velocidad de ataque por 5 s |

### Desventajas especiales

Además de restar puntos, hay desventajas que cambian cómo pelea una unidad.

| Desventaja | Rareza | Efecto |
| --- | --- | --- |
| Despertar lento | Común | No actúa el primer segundo |
| Patas pesadas | Común | Se mueve 20% más lento |
| Caparazón agrietado | Rara | Recibe 6% más de daño |
| Aletargado | Rara | Sus cooldowns duran 12% más; requiere una habilidad, que puede ser la de la misma carta |
| Parásitos | Épica | Pierde 0,8% de su vida máxima por segundo |
| Olor delator | Épica | Los enemigos a 3 celdas lo eligen primero; recibe 5% más de daño |

Una misma desventaja especial no se acumula en la misma unidad.

## Rivales IA

Las 7 IA juegan con las mismas reglas, cartas y probabilidades que el jugador. La dificultad cambia qué tan bien deciden, nunca sus stats.

### Personalidades

| Perfil | Mejoras que prefiere | Formación |
| --- | --- | --- |
| Agresiva | Ataque, Velocidad, Embestida | Todos adelante |
| Muralla | Vida, Defensa, Provocación | Tanques al frente, resto detrás |
| Artillera | Ataque, Energía, Bomba de ácido | A distancia en las esquinas |
| Caótica | Cualquiera, con peso a las épicas | Cambia cada ronda |

### Dificultad

| Nivel | Elección de cartas | Posicionamiento |
| --- | --- | --- |
| Fácil | Al azar entre opciones válidas | Fija según su perfil |
| Normal | Puntúa cada carta según perfil y unidad | Ordena por alcance y resistencia |
| Difícil | Igual que Normal y cuida a su mejor unidad | Simula varias formaciones contra la última del rival |

Cada partida mezcla los cuatro perfiles, y cada rival tiene nombre, retrato y color para que se lo reconozca.

## Arte, interfaz y sonido

La referencia es el tono de Botworld Adventure: 3D caricaturesco, colorido y amable. Los insectos, nombres, escenarios e íconos deben ser diseños originales.

### Dirección visual

- **Insectos:** guerreros de pie, con proporciones exageradas, extremidades gruesas y ojos grandes y expresivos. Deben resultar simpáticos, no desagradables.
- **Equipo:** armaduras y armas hechas con hojas, espinas, semillas, corteza y piedras.
- **Materiales:** caparazones brillantes de colores vivos, casi sin texturas realistas.
- **Arenas:** claros circulares vistos a escala de insecto, entre pasto alto, hongos, raíces y objetos humanos olvidados.
- **Lectura:** cada especie se reconoce por su silueta, y el equipo por un aro de color en la base.
- **Cartas visibles:** las habilidades agregan una pieza de equipo o un rasgo al insecto; las desventajas agregan grietas, moho o moscas alrededor.

### Pantallas

1. Menú principal: jugar, dificultad y opciones.
2. Equipo inicial: las 3 unidades, sus stats y el botón de cambio gratis.
3. Partida: tablero al centro, tabla de vida a un lado y unidades abajo.
4. Elección de cartas: 3 cartas grandes sobre el tablero, con las unidades a la vista para asignarlas.
5. Resultado final: posición, equipo y cartas usadas.

En combate, cada unidad muestra su barra de vida y un ícono circular por habilidad que se llena con el cooldown. Hay velocidades x1 y x2.

### Sonido

Choques de caparazón, zumbidos y chasquidos, un sonido propio por habilidad y música que sube de intensidad en el combate. Las mejoras y las desventajas suenan claramente distintas.

## Implementación en Godot

La lógica del combate va separada de lo que se ve en pantalla. Así, el mismo código resuelve los combates entre IA sin dibujarlos y permite probar el balance con miles de partidas.

### Módulos

| Módulo | Responsabilidad |
| --- | --- |
| `MatchManager` | Rondas, fases, vida y emparejamientos |
| `CombatSim` | Combate puro a 20 pasos por segundo, sin nodos visuales |
| `CombatView` | Animaciones, efectos y barras a partir de los eventos del simulador |
| `CardSystem` | Oferta, rareza, validación y aplicación de cartas |
| `AIController` | Elección de cartas y formación de cada rival |
| `UnitGenerator` | Sorteo de especie y stats |

### Datos editables

Especies, cartas, habilidades y perfiles de IA se guardan como recursos (`Resource`, archivos `.tres`). Los números de balance van en un único `BalanceConfig`, para ajustarlos sin tocar código.

### Reglas técnicas

- Todo sorteo usa un generador con semilla guardada, para poder repetir una partida y reproducir errores.
- El simulador no usa la física de Godot: trabaja con celdas, distancias y tiempos propios.
- El tablero usa coordenadas axiales, y el movimiento, `AStar2D` o una búsqueda propia.
- La velocidad x2 acelera la vista, no cambia el resultado.

## Alcance

Primero hay que comprobar que elegir una mejora con su costo es divertido. El arte final viene después.

| Etapa | Incluye | Se da por lista cuando |
| --- | --- | --- |
| 1. Prototipo | Tablero, 3 unidades con formas simples, cartas de stats y 1 rival | Se juegan 5 rondas seguidas y la elección genera dudas reales |
| 2. Partida completa | 8 equipos, refuerzos, 8 habilidades, desventajas especiales e IA Normal | Una partida termina sin errores en unos 20 minutos |
| 3. Primera versión | 8 especies con arte, 3 dificultades, sonido y tutorial | Un jugador nuevo termina una partida sin ayuda |

### Metas de balance

Los números de este documento son un punto de partida, todavía sin probar. Con partidas simuladas entre IA del mismo nivel se busca:

- Duración media del combate entre 20 y 30 s.
- Menos de 10% de combates que lleguen a los 45 s.
- Ninguna carta presente en más del 25% de los equipos ganadores por encima de su frecuencia de oferta.
- Ningún perfil de IA con más del 35% de victorias, ajustado por cantidad de participantes.

### Fuera de la primera versión

- Multijugador en línea.
- Tienda, oro y objetos.
- Sinergias entre especies.
- Progreso permanente entre partidas.
