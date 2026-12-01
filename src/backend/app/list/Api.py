import threading
from contextlib import asynccontextmanager
from fastapi.middleware.cors import CORSMiddleware
from fastapi import FastAPI
import logica


# NUEVO: al arrancar el servidor se carga la copia del disco y se lanza
# el bucle que lee el origen cada X segundos en segundo plano.
@asynccontextmanager
async def al_arrancar(app: FastAPI):
    logica.cargar_copia()
    threading.Thread(target=logica.bucle_automatico, daemon=True).start()
    yield


app = FastAPI(title="Servicio", lifespan=al_arrancar)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],     # desarrollo: cualquier origen
    allow_methods=["*"],     # GET, POST...
    allow_headers=["*"],
)

@app.get("/terremotos")
def listar_terremotos():
    # Devuelve todos, del más reciente al más antiguo (logica ya los mantiene ordenados)
    return logica.historial


@app.get("/notificaciones")
def obtener_notificaciones():
    # CAMBIO: se coge el candado para no perder terremotos si el bucle
    # automático añade uno justo mientras copiamos y vaciamos la lista.
    with logica.candado:
        alertas = list(logica.pendientes_notificar)
        logica.pendientes_notificar.clear()
    return alertas


@app.post("/actualizar")
def leer_ahora():
    # Lectura manual: lee el origen en este instante
    nuevos = logica.actualizar()
    return {
        "nuevos_detectados": len(nuevos),
        "terremotos": nuevos,
    }
