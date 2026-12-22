#!/usr/bin/env python3
"""Cuenta cuántas veces abres cada chat de la app de Claude y arma la vista del panel.

Solo LEE los archivos de la app (lastFocusedAt = última vez que el chat estuvo al frente).
Escribe únicamente en su carpeta: ~/.claude/chats-frecuentes/{uso,vista}.json
  uso.py            actualiza el conteo y la vista
  uso.py ya         lo mismo, sin esperar a que la vista envejezca
  uso.py fijar ID   fija o suelta un chat arriba de la lista
"""
import fcntl, glob, json, os, sys, tempfile, time
from datetime import datetime

CASA = os.path.expanduser('~')
APP = os.environ.get('CHATS_APP', CASA + '/Library/Application Support/Claude')
SALIDA = os.environ.get('CHATS_SALIDA', CASA + '/.claude/chats-frecuentes')
TRANS = os.environ.get('CHATS_TRANS', CASA + '/.claude/projects')
DIA = 86400_000
GUARDA = 30 * DIA          # se guardan 30 días de aperturas
MISMA_VISITA = 60_000      # dos focos a menos de 1 min son la misma apertura


def leer(ruta, defecto):
    try:
        with open(ruta) as f:
            return json.load(f)
    except (OSError, ValueError):
        return defecto


def escribir(ruta, dato):
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(ruta))
    with os.fdopen(fd, 'w') as f:
        json.dump(dato, f, ensure_ascii=False, separators=(',', ':'))
    os.replace(tmp, ruta)


def grupos():
    """{idChat: nombre del grupo} y el orden de los grupos, tal como están en el panel."""
    prefs = leer(APP + '/claude_desktop_config.json', {}).get('preferences', {})
    asignado, nombres = {}, {}
    for org in (prefs.get('epitaxyPrefs', {}).get('dframe-group-scopes') or {}).values():
        for g in org.get('groups') or []:
            nombres[g['id']] = g.get('name', '')
        for chat, g in (org.get('assignments') or {}).items():
            asignado[chat.split(':', 1)[-1]] = g
    return {c: nombres[g] for c, g in asignado.items() if g in nombres}, list(nombres.values())


def corriendo():
    """{idChat: ms desde que trabaja} según la propia app: estado «busy» y proceso vivo."""
    ahora = {}
    for ruta in glob.glob(CASA + '/.claude/sessions/*.json'):
        d = leer(ruta, {})
        if d.get('status') != 'busy' or not d.get('hostSessionId'):
            continue
        try:
            os.kill(int(d['pid']), 0)
        except (OSError, KeyError, ValueError):
            continue
        ahora[d['hostSessionId']] = d.get('statusUpdatedAt') or d.get('updatedAt') or 0
    return ahora


def visitas_viejas(cli, desde):
    """Antes de este plugin no había contador: una visita = mensajes tuyos con 30+ min de separación."""
    marcas = []
    for ruta in glob.glob(f'{TRANS}/*/{cli}.jsonl'):
        with open(ruta, errors='ignore') as f:
            for linea in f:
                if '"kind":"human"' not in linea:
                    continue
                try:
                    d = json.loads(linea)
                    if d.get('type') != 'user':
                        continue
                    t = int(datetime.fromisoformat(d['timestamp'].replace('Z', '+00:00')).timestamp() * 1000)
                except (ValueError, KeyError):
                    continue
                if t >= desde:
                    marcas.append(t)
    visitas, ultimo = [], 0
    for t in sorted(marcas):
        if t - ultimo > 30 * 60_000:
            visitas.append(t)
        ultimo = t
    return visitas


def main():
    os.makedirs(SALIDA, exist_ok=True)
    # varios chats abiertos preguntan a la vez: si la vista es fresca, se devuelve la misma
    try:
        if len(sys.argv) == 1 and time.time() - os.stat(SALIDA + '/vista.json').st_mtime < 6:
            return
    except OSError:
        pass
    candado = open(SALIDA + '/.candado', 'w')
    fcntl.flock(candado, fcntl.LOCK_EX)
    ahora = int(time.time() * 1000)
    uso = leer(SALIDA + '/uso.json', {})
    fichas, abre = uso.setdefault('fichas', {}), uso.setdefault('abre', {})
    fijos = uso.setdefault('fijos', [])
    primera = not uso.get('desde')
    uso.setdefault('desde', ahora)

    if len(sys.argv) == 3 and sys.argv[1] == 'fijar':
        c = sys.argv[2]
        fijos.remove(c) if c in fijos else fijos.append(c)

    vivos = set()
    for ruta in glob.glob(APP + '/claude-code-sessions/*/*/local_*.json'):
        cid = os.path.basename(ruta)[:-5]
        try:
            mt = os.stat(ruta).st_mtime_ns
        except OSError:
            continue
        vivos.add(cid)
        f = fichas.get(cid)
        if not f or f['mt'] != mt:
            d = leer(ruta, None)
            if d is None:          # la app lo está escribiendo: se lee en la próxima vuelta
                continue
            f = fichas[cid] = {
                'mt': mt, 't': d.get('title') or 'Sin título', 'cli': d.get('cliSessionId'),
                'foco': d.get('lastFocusedAt') or 0, 'act': d.get('lastActivityAt') or 0,
                'arch': bool(d.get('isArchived')), 'rut': bool(d.get('scheduledTaskId')),
                'padre': (d.get('spawnedFrom') or {}).get('sessionId'),
            }
        veces = abre.setdefault(cid, [])
        if primera and not f['rut'] and f['act'] > ahora - 14 * DIA:
            veces += visitas_viejas(f['cli'], ahora - 14 * DIA)
        if f['foco'] and f['foco'] > (veces[-1] if veces else 0) + MISMA_VISITA:
            veces.append(f['foco'])
        abre[cid] = [t for t in veces if t > ahora - GUARDA]
        if not abre[cid]:
            del abre[cid]
    for cid in list(fichas):
        if cid not in vivos:
            fichas.pop(cid); abre.pop(cid, None)
    uso['fijos'] = fijos = [c for c in fijos if c in fichas]

    de, orden = grupos()
    vivos_ya = corriendo()
    # la barra cuenta hoy y ayer: lo de la semana pasada ya no manda
    ayer = int(datetime.now().replace(hour=0, minute=0, second=0, microsecond=0).timestamp() * 1000) - DIA
    chats, rutinas = [], 0
    for cid, f in fichas.items():
        if f['arch'] and cid not in vivos_ya:
            continue
        veces = abre.get(cid, [])
        if f['rut'] and not veces and cid not in vivos_ya:
            rutinas += 1
            continue
        if not veces and f['act'] < ahora - 30 * DIA and cid not in vivos_ya:
            continue
        chats.append({
            'id': cid, 'cli': f['cli'], 't': f['t'], 'g': de.get(cid) or de.get(f.get('padre')) or '', 'r': f['rut'],
            'n': sum(t >= ayer for t in veces),
            'c': vivos_ya.get(cid, 0),   # desde cuándo está trabajando (0 = quieto)
            'u': max(f['foco'], veces[-1] if veces else 0), 'a': f['act'],
            'f': cid in fijos, 'nuevo': bool(f['foco']) and f['act'] > f['foco'] + 60_000,
        })
    chats.sort(key=lambda c: (-c['u'], -c['a']))
    activos = sum(not f['arch'] for f in fichas.values())
    escribir(SALIDA + '/uso.json', uso)
    escribir(SALIDA + '/vista.json', {
        'chats': chats, 'grupos': orden, 'total': activos, 'rutinas': rutinas, 'desde': uso['desde']})


if __name__ == '__main__':
    main()
    with open(SALIDA + '/vista.json') as f:
        print(f.read())
