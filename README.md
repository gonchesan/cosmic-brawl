# Cosmic Brawl

Un coliseo de alienígenas guerreros: ocho equipos en la misma arena y gana el último en pie. Movés a tu capitán, tus esbirros pelean a su lado y cada mejora trae su desventaja. Matar te da líquido de clonación y clonar lo gasta; si se acaba, quedás fuera.

Es para un jugador, contra 7 equipos controlados por la IA.

## Descargar y jugar en Windows

1. Entrá a **Releases**, en esta misma página, y descargá `CosmicBrawl-<versión>-windows.zip` de la última versión.
2. Extraé el zip.
3. Abrí `CosmicBrawl.exe`. No hace falta instalar nada.

Windows puede mostrar "Windows protegió su PC" porque el ejecutable no está firmado. Si lo descargaste de este repositorio, elegí **Más información > Ejecutar de todas formas**.

## Controles

Se juega con mouse, teclado o mando. Los botones del mando siguen la disposición de Xbox.

| Acción | Teclado | Mando |
| --- | --- | --- |
| Mover al capitán y navegar menús | WASD o flechas | Stick izquierdo |
| Elegir | Enter | A |
| Volver | Borrar (Backspace) | B |
| Pausa | Esc o P | Start |
| Orden: reagrupar | 1 | X |
| Orden: avanzar | 2 | Y |
| Orden: defender | 3 | B |

## Desarrollo

Abrí `project.godot` con [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).

Para correr los tests, después de abrir el proyecto una vez en el editor:

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

Agregá `-- 1/4`, `-- 2/4`, etc. para lanzar partes a la vez.

### Publicar una versión

```sh
git tag v0.2.0
git push origin main v0.2.0
```

GitHub Actions corre los tests, exporta el juego y publica el zip en Releases. Para probar sin publicar, lanzá el workflow **Release** a mano desde la pestaña Actions: el zip queda como artefacto.

## Licencia

Todos los derechos reservados; ver [LICENSE](LICENSE). Hecho con Godot Engine; ver [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
