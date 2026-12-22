# Chats Flotante

**¿Demasiados chats abiertos en Claude Code? Mira solo los que importan ahora.**

Unas barritas pequeñas en el borde izquierdo de tu Mac te dicen qué chats de Claude están trabajando y cuáles usaste hoy. Pasas el puntero, se abre la lista, tocas uno y te lleva a él.

<img src="docs/lista.png" width="300" alt="Lista abierta: chats corriendo ahora, con su tiempo, y chats recientes con su barra de uso"> <img src="docs/reposo.png" width="60" alt="En reposo: solo las barritas">

*English: a tiny floating dock for macOS that shows which Claude Code desktop chats are running right now and which ones you opened recently. Hover to expand, click to jump.*

## Qué hace

- **Corriendo ahora**: los chats que están trabajando, con el tiempo que llevan.
- **Recientes**: hasta 6 chats, el último que abriste primero. La barra cuenta las veces que abriste cada uno entre hoy y ayer.
- **Ver más**: el resto de los últimos 30 días, por tus grupos, con buscador.
- **☆** fija un chat. Arrastra las barritas para subirlas o bajarlas.
- Solo se ve cuando la app de Claude está a la vista, también si trabajas en otra pantalla.

| Color | Significa |
|---|---|
| 🟢 Verde | está corriendo |
| 🟠 Naranja | el chat donde estás |
| 🔵 Azul | recientes |
| 🟣 Morado | ya respondió y no lo has visto |

## Instalar

Necesitas macOS 13 o más nuevo, la app de escritorio de Claude y las herramientas de Xcode (`xcode-select --install`).

```bash
git clone https://github.com/joel-tovar/chats-flotante.git
cd chats-flotante
./instalar.sh
```

Queda arrancando sola con tu Mac. No muevas la carpeta después de instalar. Para quitarla: `./desinstalar.sh`. Si solo quieres compilarla: `./build.sh`.

## Privacidad

Todo pasa en tu computador: no envía nada a ninguna parte y no pide permiso de Accesibilidad. Lee los archivos locales de Claude (título, grupo, estado y última vez que abriste cada chat) y, la primera vez, las fechas de tus mensajes de los últimos 14 días para no empezar en cero. Guarda el conteo en `~/.claude/chats-frecuentes/`.

## Ten en cuenta

Es un proyecto personal, no oficial de Anthropic. Lee archivos internos de la app, así que una actualización de Claude puede obligar a ajustarlo. Si algo se daña, abre un *issue*.

## Licencia

[MIT](LICENSE)
