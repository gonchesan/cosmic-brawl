# GDD: Cosmic Brawl, coliseo de alienígenas guerreros

24 dic 2026

El jugador lleva a su capitán por una arena abierta, con sus esbirros alrededor, en rondas de todos contra todos contra 7 rivales controlados por IA. Gana el último con líquido de clonación. Quien pelea aprende, y cada subida de nivel trae una mejora con una desventaja leve. El título es Cosmic Brawl.

**La idea central:** todo sale de la misma reserva. Matar le quita líquido a un rival, y revivir a un caído gasta el que mantiene al equipo en la partida. La habilidad del jugador está en qué peleas busca, dónde pone a su capitán y cuándo da órdenes.

## Decisiones por confirmar

Estos puntos no estaban definidos. El documento usa el valor propuesto hasta que se cambie.

| Tema | Valor propuesto | Alternativa |
| --- | --- | --- |
| Puntos de stats | 60 por esbirro, 75 el capitán | 60 a repartir entre todo el equipo |
| Elección del capitán | Elegir entre 3, cada uno con una habilidad y un estandarte al azar | Al azar, con un cambio gratis del equipo inicial |
| Caída del capitán | No termina el combate: vuelve como clon si alcanza el líquido | Derrota inmediata |
| Duración de las cartas | Permanentes toda la partida | Duran un número fijo de rondas |
| Control en combate | El jugador mueve a su capitán; ataques y habilidades salen solos | Todas las unidades pelean solas |
| Economía | Favor del Emperador, que da cajas durante el combate | Moneda para comprar en un mercader |
| Plataforma | PC, con controles aptos para táctil | Móvil primero |

## Partida y rondas

La partida reúne a 8 equipos, el jugador y 7 IA, con 100 puntos de líquido de clonación cada uno. En cada ronda pelean todos los equipos que quedan, y la gana el último en pie. El objetivo es que dure entre 6 y 9 rondas.

### Fases de una ronda

1. **Refuerzo** (solo rondas 2 y 4): el jugador elige 1 esbirro entre 3 de especies distintas.
2. **Presentación:** la cámara muestra toda la arena y baja hasta el capitán.
3. **Combate** (hasta 120 s): el jugador mueve a su capitán y los demás pelean solos.
4. **Resultado** (hasta pulsar Continuar): el puesto y cómo cambió el líquido, parte por parte.
5. **Cartas** (25 s cada una): una elección por cada unidad que subió de nivel.

No hay fase de formación. Si el equipo del jugador queda fuera, puede mirar a velocidad x2 o saltar al resultado.

Un reloj junto al título muestra el tiempo restante para elegir y avisa en los últimos 5 s. La pausa lo detiene. Si se acaba, el juego respeta lo ya elegido y sortea lo que falte: pacto o habilidad a reemplazar.

### Tamaño del equipo

| Rondas | Unidades | Composición |
| --- | --- | --- |
| 1 | 3 | 1 capitán y 2 esbirros |
| 2 y 3 | 4 | 1 capitán y 3 esbirros |
| 4 en adelante | 5 | 1 capitán y 4 esbirros |

### Líquido

Es a la vez la vida del equipo, lo que pagan los clones y el puntaje, y se muestra en una sola tabla con los 8 equipos, en vivo.

- **Matar** le quita líquido al equipo de la víctima y se lo da a quien más daño hizo en el último golpe: 2 por esbirro y 5 por capitán, hasta lo que tenga.
- **Clonar** lo gasta (ver Clonación).
- **Al terminar la ronda**, todos menos el ganador pierden 3 + 2 × número de ronda + 1 por cada puesto por debajo del segundo. Quedar 4.º en la ronda 5 cuesta 15.
- Un equipo que queda en 0 durante el combate sigue peleando, sin clones, y puede recuperarse matando. Si termina la ronda en 0, queda eliminado. El ganador de la ronda conserva 1 como mínimo.

### Puestos

- Un equipo cae cuando no tiene unidades en pie ni clones en camino. Caer más tarde da mejor puesto.
- Si dos caen a la vez, queda mejor el que hizo más daño.
- Entre los eliminados de la partida en la misma ronda, queda mejor ubicado el de mejor puesto en ella.

## Unidades

Cada unidad combina una especie alienígena, que define su aspecto, alcance y rasgo, con cinco stats sorteados. El capitán usa las mismas reglas con 15 puntos más, trae un estandarte, empieza con una habilidad al azar que sirva a su alcance y se distingue por una corona o capa y un color propio.

### Stats y fórmulas

| Stat | Efecto | Con 12 puntos |
| --- | --- | --- |
| Vida | 200 + 20 × puntos | 440 de vida |
| Ataque | 10 + 2 × puntos de daño por golpe | 34 de daño |
| Defensa | Evita puntos ÷ (puntos + 30) del daño | 29% menos |
| Velocidad | 0,5 + 0,02 × puntos, en ataques por segundo | 0,74 por segundo |
| Energía | Acorta los cooldowns 1,5% por punto | 18% menos |

Una versión intermedia tuvo solo Vida, Ataque y Velocidad. Al volver a cinco, Defensa y Energía rinden más por punto que antes (el divisor era 40 y la Energía daba 1%), porque valían menos que las demás.

### Reparto al azar

1. Cada stat empieza en 5, lo que usa 25 puntos.
2. El juego sortea 2 stats favoritos, que tienen el triple de probabilidad de recibir puntos.
3. Reparte el resto de a un punto: 35 en un esbirro y 50 en un capitán.
4. Ningún stat inicial pasa de 25. Con cartas, el rango va de 1 a 40.

Los stats favoritos evitan que todas las unidades salgan parejas. Los esbirros de refuerzo llegan con 64 puntos en la ronda 2 y 68 en la ronda 4, para no quedar atrás.

### Experiencia y niveles

- Al terminar cada combate, cada unidad gana 30 de experiencia por pelear, hasta 40 según su parte del daño y la curación del equipo, y 5 por baja (15 como máximo).
- El nivel 2 pide 110 y cada nivel siguiente, 25 más. Una unidad sube como mucho un nivel por combate.
- Cada nivel da una elección de carta para esa unidad.

### Especies

La primera versión tiene 8 especies. Las que pelean a distancia hacen 20% menos de daño. Cada una tiene un rasgo pasivo, que actúa solo con sus golpes básicos o su cuerpo. Las habilidades llegan con cartas, salvo la inicial del capitán, que también reciben los rivales. Los 3 candidatos a capitán o refuerzo son de especies distintas. El equipo inicial siempre incluye al menos una de cada alcance.

| Especie | Alcance | Ataque básico | Rasgo |
| --- | --- | --- | --- |
| Titán de cuarzo | 1 | Puño de cristal | Recibe 6% menos de daño |
| Kraken terrestre | 1 | Latigazo de tentáculos | Cada 4.º golpe aturde 0,5 s |
| Segador | 1 | Cuchillas de energía | Se cura 15% del daño de sus golpes |
| Marciano lancero | 2 | Lanza de fotones | Pelea desde la segunda fila; cuenta como cuerpo a cuerpo |
| Ojo vigía | 4 | Rayo ocular | Apunta al enemigo con menos vida a su alcance |
| Artillero de plasma | 4 | Cañón de plasma | Salpica 30% del daño a los enemigos junto al objetivo |
| Medusa lumínica | 4 | Descarga de luz | Sus golpes curan al aliado más herido por 20% del daño |
| Gris psíquico | 4 | Ondas mentales | Sus golpes frenan 25% los ataques del objetivo por 2 s |

## Arena y combate

La arena es redonda, de 19 unidades de radio, con un muro alrededor. Cada equipo entra por una puerta con su color; las puertas se reparten parejas y se sortean en cada ronda.

La cámara mira desde arriba y sigue al capitán, así que no se ve toda la arena. Flechas en el borde de la pantalla señalan a los capitanes rivales que quedaron fuera de la vista.

### Obstáculos

Hay 3 distribuciones de rocas y cristales, que rotan por ronda. Son iguales desde los cuatro lados de la arena. Cortan el paso y tapan disparos, ráfagas y embestidas; la bomba de ácido y el salto pasan por encima.

### Comportamiento en combate

Esto vale para los esbirros; los capitanes tienen sus propias reglas.

1. Sin enemigos cerca, cada esbirro va a su lugar alrededor del capitán, un poco más rápido que lo normal.
2. Pelea con el enemigo más cercano entre los que están a 5 celdas o menos de él o de su capitán. Si hay empate, con el de menos vida.
3. Avanza a 2 celdas por segundo hasta tenerlo en alcance y a la vista, y ataca. Dos unidades no comparten celda.
4. Mantiene su objetivo hasta que cae, queda fuera de alcance por 2 s, una provocación lo cambia o se aleja más de 7 celdas de su capitán.
5. Usa cada habilidad cuando termina su cooldown y hay un objetivo válido.
6. Con el capitán caído, busca pelea por su cuenta.

### Capitán

- Camina libre a 3,6 unidades por segundo (dos celdas vecinas están a 1,73). El jugador solo controla el movimiento.
- Ataca solo al enemigo más cercano a su alcance, también caminando. Cuerpo a cuerpo golpea en arco, con la mitad de daño a los demás alcanzados.
- Usa sus habilidades apenas puede. Con Salto gravitatorio cae sobre el enemigo más cercano, para no alejarse de donde lo llevan.
- Los golpes de los esbirros contra un capitán se avisan 0,45 s antes y se esquivan saliendo de la zona marcada. Los de otro capitán no se avisan.

### Estandartes

Actúan sobre el capitán y los aliados dentro de un círculo de 3,2 unidades. Se apagan mientras el capitán está caído.

| Estandarte | Efecto |
| --- | --- |
| De la ira | Tu capitán y los aliados cerca de él hacen 15% más de daño. |
| Del bastión | Tu capitán y los aliados cerca de él reciben 12% menos de daño. |
| Del rayo | Tu capitán y los aliados cerca de él atacan 15% más rápido. |
| Vital | Tu capitán y los aliados cerca de él recuperan 1% de su vida por segundo. |

### Cajas

- La primera tanda cae a los 8 s y las siguientes cada 12 s. Son cajas iguales repartidas alrededor del centro, una cada dos equipos en pie y 2 como mínimo.
- Una sombra con cuenta regresiva avisa 3 s antes. En el suelo duran 10 s.
- Solo las recogen los capitanes, al acercarse.

| Caja | Para | Efecto |
| --- | --- | --- |
| Cura de equipo | Equipo | Cura 20% de la vida |
| Fuerza de equipo | Equipo | 25% más de daño por 8 s |
| Escudo de equipo | Equipo | Absorbe 18% de la vida por 6 s |
| Cura del capitán | Capitán | Cura 45% de la vida |
| Furia del capitán | Capitán | Ataca 80% más rápido por 8 s |
| Habilidades listas | Capitán | Termina todos sus cooldowns |

### Órdenes

Son 3, para todo el equipo, y comparten una espera de 12 s. No se pueden dar con el capitán caído. Mover unidades de a una en pleno combate se descartó: compite con el control del capitán.

| Orden | Efecto |
| --- | --- |
| Reagruparse | Por 4 s dejan todo, van junto al capitán y pelean desde ahí |
| Avanzar | Por 4 s todos atacan al enemigo más cercano al capitán |
| Defender | Por 6 s se quedan donde están y pelean con quien tengan a mano |

### Clonación

- Un caído vuelve a los 4 s (el capitán, a los 6 s) con 50% de la vida. Los esbirros vuelven junto a su capitán, y el capitán, por su puerta.
- Cuesta 1 punto de líquido (el capitán, 3), y 1 más por cada vez que ya revivió en esa ronda.
- Cada equipo gasta como mucho 6 puntos por ronda, y nunca el último que le queda.
- Es siempre automática: no se activa ni se apaga.

### Favor del Emperador

La barra va de 0 a 100 y se conserva entre rondas. Al llenarse, el Emperador envía una caja 50% mejor cerca del capitán, que solo ese equipo puede recoger.

| Acción | Favor |
| --- | --- |
| Baja | +12 |
| Otra baja en menos de 3 s | +6 |
| Esquivar un golpe | +3 |
| Recoger una caja común | +8 |
| Pasar más de 10 s sin que el capitán pelee | −2 por segundo |

### Estadísticas del combate

El panel lista las unidades propias, ordenadas por daño, y se actualiza durante el combate.

- **Daño:** el causado después de los rasgos y desventajas. Incluye lo que absorbe un escudo y no cuenta lo que sobra en un golpe mortal.
- **Curación:** solo la vida recuperada de verdad. Los escudos no cuentan.
- Lo que quitan los Parásitos no se acredita a nadie.

### Final del combate

- Gana la ronda el último equipo en pie. Todas las unidades vuelven con la vida completa la ronda siguiente.
- Desde los 60 s empieza la Furia: todo el daño sube 10% por segundo.
- A los 120 s, los equipos que siguen en pie se ordenan por porcentaje de vida total.

## Pactos y cartas

Cada unidad que sube de nivel elige 1 de 3 pactos. Un pacto es una mejora y una desventaja leve, y las dos van a esa unidad. Las 3 mejoras ofrecidas son distintas y ningún pacto sube y baja el mismo stat.

### Rarezas

| Rareza | Mejora de stat | Desventaja de stat | Rondas 1 y 2 | Rondas 3 a 5 | Rondas 6 o más |
| --- | --- | --- | --- | --- | --- |
| Común | +6 | −2 | 70% | 50% | 30% |
| Rara | +10 | −3 | 25% | 35% | 40% |
| Épica | +15 | −5 | 5% | 15% | 30% |

Los porcentajes son la probabilidad de cada pacto ofrecido. La primera subida de nivel del equipo siempre ofrece al menos una habilidad.

### Reglas de aplicación

- Solo se ofrecen pactos que la unidad pueda recibir completos. Si no puede pagar la rareza de una mejora, su costo baja una rareza.
- Embestida, Salto y Provocación solo van a unidades cuerpo a cuerpo.
- Antes de confirmar, la ficha muestra sus valores de antes y después.

### Habilidades

Las mejoras raras y épicas pueden dar una habilidad en lugar de puntos. Cada unidad tiene 2 espacios, y una tercera habilidad reemplaza a la que elija el jugador. Al empezar el combate, el cooldown arranca por la mitad.

| Habilidad | Rareza | Cooldown | Efecto |
| --- | --- | --- | --- |
| Embestida | Rara | 8 s | Carga hasta 3 celdas, hace 150% del ataque y aturde 1 s |
| Salto gravitatorio | Rara | 9 s | Salta sobre el enemigo más lejano y hace 130% del ataque |
| Escudo de energía | Rara | 12 s | Absorbe daño igual al 20% de su vida máxima por 5 s |
| Provocación | Rara | 12 s | Obliga a los enemigos a 2 celdas a atacarlo por 3 s |
| Bomba de ácido | Épica | 10 s | Hace 180% del ataque en un área de 1 celda |
| Ráfaga láser | Épica | 10 s | Golpea a 3 enemigos por 110% del ataque |
| Nanobots curativos | Épica | 14 s | Cura 15% de la vida máxima a aliados a 2 celdas |
| Frenesí | Épica | 11 s | Duplica la velocidad de ataque por 5 s |

### Desventajas especiales

Además de restar puntos, hay desventajas que cambian cómo pelea una unidad.

| Desventaja | Rareza | Efecto |
| --- | --- | --- |
| Criosueño | Común | No actúa el primer segundo |
| Blindaje agrietado | Rara | Recibe 6% más de daño |
| Parásitos | Épica | Pierde 0,8% de su vida máxima por segundo |
| Señal delatora | Épica | Los enemigos a 3 celdas lo eligen primero; recibe 12% más de daño |

Una misma desventaja especial no se acumula en la misma unidad.

## Rivales IA

Las 7 IA juegan con las mismas reglas, cartas y probabilidades que el jugador. Sus capitanes también esquivan, rodean obstáculos, buscan cajas, dan órdenes y se alejan con poca vida. La dificultad cambia qué tan bien deciden, nunca sus stats.

### Personalidades

| Perfil | Mejoras que prefiere |
| --- | --- |
| Agresiva | Ataque, Velocidad, Embestida |
| Muralla | Vida, Defensa, Escudo, Provocación |
| Artillera | Ataque, Ráfaga, Bomba de ácido |
| Caótica | Cualquiera, con peso a las épicas |

### Dificultad

| Nivel | Elección de cartas |
| --- | --- |
| Fácil | Al azar entre opciones válidas |
| Normal | Puntúa cada pacto entero según perfil y unidad |
| Difícil | Igual que Normal y cuida a su mejor unidad |

Cada partida mezcla los cuatro perfiles, y cada rival tiene nombre, retrato y color para que se lo reconozca.

## Arte, interfaz y sonido

La referencia es el tono de Botworld Adventure: 3D caricaturesco, colorido y amable. Los alienígenas, nombres, escenarios e íconos deben ser diseños originales.

### Dirección visual

- **Alienígenas:** guerreros de proporciones exageradas, extremidades gruesas y ojos grandes y expresivos. Deben resultar simpáticos, no desagradables.
- **Equipo:** armaduras, cristales, armas de energía y trajes espaciales.
- **Materiales:** superficies de colores vivos con partes luminosas, casi sin texturas realistas.
- **Arenas:** islotes lunares con cráteres, cristales y plantas raras, entre planetas y estrellas.
- **Lectura:** cada especie se reconoce por su silueta, y el equipo por un aro de color en la base.
- **Cartas visibles:** las habilidades agregan una pieza de equipo o un rasgo al alienígena; las desventajas agregan grietas, parásitos o interferencias alrededor.

### Pantallas

1. Menú principal: jugar, dificultad y opciones.
2. Capitán inicial: 3 candidatos con sus stats y su habilidad.
3. Partida: arena al centro, tabla de líquido a un lado y unidades abajo.
4. Cartas: 3 pactos grandes con la unidad que los recibe al lado; la ficha de la unidad muestra el antes y el después.
5. Resultado final: posición, equipo y cartas usadas.

En combate, cada unidad muestra su barra de vida, verde en las propias y del color del equipo en las rivales. Las propias y los capitanes muestran además un ícono circular por habilidad que se llena con el cooldown. A la derecha está el panel de daño y curación, y debajo, las órdenes. A la izquierda están el Favor y la tabla de líquido. La velocidad x2 aparece solo si el capitán cayó y no vuelve; Saltar, si cayó todo el equipo.

### Sonido

Rayos, impactos de cristal y descargas de energía, un sonido propio por habilidad y música que sube de intensidad en el combate. Las mejoras y las desventajas suenan claramente distintas.

## Implementación en Godot

La lógica del combate va separada de lo que se ve en pantalla. Así, el mismo código resuelve los combates entre IA sin dibujarlos y permite probar el balance con miles de partidas.

### Módulos

| Módulo | Responsabilidad |
| --- | --- |
| `MatchManager` | Rondas, líquido y eliminación |
| `ArenaLayout` | Puertas, obstáculos y línea de visión |
| `CombatSim` | Combate puro a 20 pasos por segundo, sin nodos visuales |
| `CaptainInput` | Lo que pide un capitán en cada paso; guardarlo permite repetir un combate |
| `CaptainPilot` | Maneja a los capitanes de la IA |
| `CombatView` | Hace avanzar el combate con las órdenes del jugador y muestra sus eventos |
| `CardSystem` | Oferta, rareza, validación y aplicación de cartas |
| `AIController` | Elección de cartas y refuerzos de cada rival |
| `UnitGenerator` | Sorteo de especie y stats |

### Datos editables

Especies, cartas, habilidades y perfiles de IA se guardan como recursos (`Resource`, archivos `.tres`). Los números de balance van en un único `BalanceConfig`, para ajustarlos sin tocar código.

### Reglas técnicas

- Todo sorteo usa un generador con semilla guardada, para poder repetir una partida y reproducir errores.
- El simulador no usa la física de Godot: trabaja con celdas, distancias y tiempos propios.
- La arena usa coordenadas axiales, y el movimiento de los esbirros, `AStar2D`.
- La velocidad x2 acelera la vista, no cambia el resultado.
- Lo que pasa fuera de pantalla se simula igual, pero no se dibuja ni suena.

## Alcance

Primero hay que comprobar que elegir una mejora con su costo es divertido. El arte final viene después.

| Etapa | Incluye | Se da por lista cuando |
| --- | --- | --- |
| 1. Prototipo | Tablero, 3 unidades con formas simples, cartas de stats y 1 rival | Se juegan 5 rondas seguidas y la elección genera dudas reales |
| 2. Partida completa | 8 equipos, refuerzos, 8 habilidades, desventajas especiales e IA Normal | Una partida termina sin errores en unos 15 minutos |
| 3. Primera versión | 8 especies con arte, 3 dificultades, sonido y tutorial | Un jugador nuevo termina una partida sin ayuda |

### Metas de balance

Los números se ajustan con `tools/simulate_matches.gd`. Miden el balance, no la diversión: eso se prueba jugando. Con partidas simuladas entre IA del mismo nivel se busca:

- Duración media de la ronda entre 50 y 90 s.
- Menos de 10% de combates que lleguen a los 120 s.
- Entre 1 y 2 cartas por equipo y ronda.
- Cada carta aparece en equipos ganadores entre x0,75 y x1,25 de lo normal para su rareza.
- Cada especie gana entre x0,75 y x1,25 de lo esperado por aparición.
- Mediana de 6 a 9 rondas.
- Ningún perfil de IA con más del 35% de victorias, ajustado por cantidad de participantes.

### Fuera de la primera versión

- Multijugador en línea.
- Mercader entre rondas, con armas y mejoras del cuerpo. Es lo próximo a diseñar; falta decidir si se paga con Favor o con otra moneda.
- Sinergias entre especies.
- Progreso permanente entre partidas.
