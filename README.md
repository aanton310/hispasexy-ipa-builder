# HispaSexy iOS Client (`HispaSexyClient`)

App iOS en pantalla completa para **hispasexy.org**, optimizada para **iPhone 15 Pro Max** e **iOS 27**, con el icono de HispaSexy y compilación automática de `.ipa` sin firmar en GitHub Actions.

## Características
- **Bloqueador nativo de publicidad y popups**:
  - Compilación nativa de reglas `WKContentRuleList` en WebKit para bloquear redes publicitarias, popunders y scripts de terceros antes de cargar.
  - Limpieza automática en DOM/CSS de cuadros de enlaces patrocinados, banners (`porngames`, `spicybox`, `pornjourney`, `<ins>`) y bloques de "Anúnciate / Advertise on Hispasexy".
  - Bloqueo de `window.open` y redirecciones publicitarias desde `WKNavigationDelegate` / `WKUIDelegate` (activado por defecto y configurable desde el menú `•••`).
- **Pantalla completa real (edge-to-edge)** con `UILaunchScreen` nativo, adaptación automática a Dynamic Island y barra de inicio, más opción de **Modo inmersivo** para ocultar la barra de estado.
- **Adaptación automática para iPhone 15 Pro Max**: ajusta tablas anchas (`width="990"`) y medios (`img`, `video`) para que todo se vea bien sin cortes horizontales, manteniendo la vista móvil `/movil/` y los temas claro/oscuro (`Hispanight`, `Hispademon`, etc.).
- **Privacidad**: bloqueo opcional con **Face ID / Touch ID** y **Escudo de privacidad** que difumina la app en la vista multitarea.
- **Menú rápido flotante (`•••`)**: navegación (Atrás, Adelante, Recargar, Arriba, Inicio), compartir/copiar enlace, abrir en Safari, limpiar caché y borrar cookies.
- **Multimedia y descargas**: video inline, Picture-in-Picture (PiP), pantalla completa en `<video>`, ventanas modales para enlaces externos y descargas con hoja de compartir de iOS.
- **Icono de HispaSexy**: icono opaco de `1024x1024` (`Format24bppRgb`) sin esquinas negras.

## Descargar el `.ipa`
1. Ve a la pestaña **Actions** en GitHub y abre la última ejecución de **Build Unsigned IPA**.
2. Descarga el artefacto **`HispaSexyClient-unsigned-ipa`** e instálalo en tu iPhone con AltStore, SideStore, Sideloadly o TrollStore.
