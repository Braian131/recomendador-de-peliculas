# Sistema de Recomendación de Películas

Este repositorio contiene el código fuente de un sistema de recomendación de películas estructurado en un backend desarrollado en Go y un cliente frontend construido con Flutter. 

El backend es una API monolítica con un worker en segundo plano, e integra un LLM (mediante la API de Groq) que genera recomendaciones a partir de las películas favoritas de cada usuario.

<p align="center">
  <img src="docs/demo.gif" alt="Demo: se busca una película, se guarda en favoritos, se pide una recomendación y se abre su detalle">
</p>

<img src="docs/para-vos.jpg" width="49%" alt="Pantalla Para vos, con las recomendaciones generadas"> <img src="docs/detalle.jpg" width="49%" alt="Detalle de Regreso al Futuro: Parte III">

## Arquitectura y Stack Tecnológico

**Backend:**
* **Lenguaje:** Go
* **Base de Datos:** PostgreSQL
* **Cola de trabajos y avisos (Pub/Sub):** Redis
* **Catálogo de películas:** TMDB API
* **Integración LLM:** Groq API
* **Infraestructura:** Docker y Docker Compose

**Frontend:**
* **Framework:** Flutter
* **Plataformas probadas:** Web y Linux (escritorio). Al estar hecho en Flutter, se puede llevar a Windows, Android e iOS [agregando esas plataformas](https://docs.flutter.dev/platform-integration) al proyecto.

### Cómo se genera una recomendación

```mermaid
flowchart LR
    App["App Flutter"]

    subgraph Backend["Backend en Go"]
        direction LR
        API["API"] -->|encola el pedido| Cola[("Cola en Redis")]
        Cola --> Worker["Worker"]
    end

    App <--> API
    Worker -->|pide un título| Groq["Groq (LLM)"]
    Worker -->|busca la película| TMDB["TMDB"]
    Worker -->|guarda el resultado| DB[("PostgreSQL")]

    classDef app fill:#1D3B57,stroke:#8CC8E8,color:#FFFFFF
    classDef externo fill:#B0303F,stroke:#C03B4B,color:#FFFFFF
    classDef datos fill:#313638,stroke:#93C7C1,color:#FFFFFF
    class App,API,Worker app
    class Groq,TMDB externo
    class Cola,DB datos
    style Backend fill:transparent,stroke:#7E9DB5
```

La API encola el pedido y lo deja abierto. El worker, que corre en el mismo proceso y atiende hasta cuatro pedidos a la vez, le pide un título a Groq según los favoritos del usuario, busca la película en TMDB, la guarda y avisa por Redis. Ahí la API le responde a la app; si pasan 60 segundos sin resultado, devuelve un error.

---

## Requisitos del Entorno

Para ejecutar el código fuente en un entorno local, se requiere:
* [Docker](https://docs.docker.com/get-docker/) y Docker Compose
* [Flutter SDK](https://docs.flutter.dev/get-started/install)
* Python 3 (para despliegue del servidor web local)

---

## Configuración Inicial

Antes de levantar los servicios, es necesario configurar las credenciales de acceso para el LLM y el catálogo de películas.

1. Desde la raíz del repositorio, crear el archivo `.env` a partir del ejemplo:

   ```bash
   cd Backend
   cp .env.example .env
   ```

2. Completar estas tres variables en `Backend/.env`:

   | Variable | Valor |
   |---|---|
   | `TMDB_API_KEY` | [API Key de TMDB (The Movie Database)](https://developer.themoviedb.org/docs/getting-started) |
   | `GROQ_API_KEY` | [API Key de la consola de Groq Cloud](https://console.groq.com/keys) |
   | `JWT_SECRET` | Una clave aleatoria propia, por ejemplo la salida de `openssl rand -hex 32` |

   Las demás variables ya tienen valores que funcionan en un entorno local. No hay que borrarlas: Docker Compose las necesita.

## Despliegue Local (Modo Desarrollo)

### 1. Inicialización del Backend
El entorno del servidor, la base de datos y Redis se encuentran completamente dockerizados. Desde la raíz del repositorio, ejecutar:

```bash
cd Backend
docker compose up -d --build
```

La API queda disponible en `http://localhost:8080`. Para comprobar que está activa, abrir `http://localhost:8080/ping`: debe responder `{"message":"pong"}`.

### 2. Ejecución del Cliente Frontend
Si se descarga la release, pasar directamente a la sección [Ejecución](#ejecución). Si no, desde la raíz del repositorio, descargar las dependencias:

```bash
cd Frontend
flutter pub get
```

Para inicializar la aplicación:
* **Linux (Escritorio):** `flutter run -d linux`
* **Web (Navegador):** `flutter run -d chrome --web-port 3000`

### 3. Cambiar los puertos (opcional)
Los puertos por defecto se cambian en `Backend/.env`. Después hay que volver a ejecutar `docker compose up -d`.

* **Cliente web (3000):** el backend solo acepta pedidos web desde los orígenes de `CORS_ALLOWED_ORIGINS`. Para usar otro puerto, modificar esa variable (admite varios orígenes separados por comas) y pasar el mismo puerto en `--web-port`.
* **API (8080):** modificar `PORT` e indicarle la nueva dirección al cliente al ejecutarlo o compilarlo, por ejemplo con `--dart-define=API_BASE_URL=http://localhost:9000`.
* **PostgreSQL (5432):** si ya hay otro PostgreSQL usando ese puerto, modificar `POSTGRES_PORT`, por ejemplo a `5434`. No hace falta cambiar nada más.
* **Redis (6379):** igual que PostgreSQL, con `REDIS_PORT`.

---

## Compilación (Modo Producción)

Para evaluar las versiones finales compiladas (Release):

### Plataforma Linux
 Generar el ejecutable nativo:
   ```bash
   cd Frontend
   flutter build linux --release
   ```
### Plataforma Web
Compilar los recursos web:
   ```bash
   cd Frontend
   flutter build web --release
   ```

## Ejecución

Las rutas parten de la carpeta `Frontend`. Si se descargó la release, parten de donde se extrajo cada archivo y cambian así:

| Archivo | Carpeta |
|---|---|
| `linux.zip` | `linux/x64/release/bundle/` |
| `web.zip` | `web/` |

### Plataforma Linux
1. Ejecutar el binario generado:
   ```bash
   cd build/linux/x64/release/bundle/
   ./movie_app
   ```

### Plataforma Web
1. Levantar un servidor web local para evitar bloqueos de CORS del navegador:
   ```bash
   cd build/web
   python3 -m http.server 3000
   ```
2. Acceder desde el navegador a `http://localhost:3000`

## Créditos

Los datos y las imágenes de las películas son de [TMDB](https://www.themoviedb.org).

> This product uses the TMDB API but is not endorsed or certified by TMDB.
