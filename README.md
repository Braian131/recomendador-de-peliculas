# Sistema de Recomendación de Películas

Este repositorio contiene el código fuente de un sistema de recomendación de películas estructurado en un backend desarrollado en Go y un cliente frontend construido con Flutter. 

El proyecto opera bajo una arquitectura de microservicios e integra un LLM (mediante la API de Groq) para la generación de recomendaciones personalizadas basadas en procesamiento de lenguaje natural.

## Arquitectura y Stack Tecnológico

**Backend:**
* **Lenguaje:** Go
* **Base de Datos:** PostgreSQL
* **Caché:** Redis
* **Integración LLM:** Groq API
* **Infraestructura:** Docker y Docker Compose

**Frontend:**
* **Framework:** Flutter
* **Plataformas Soportadas:** Web y Linux (Desktop)

---

## Requisitos del Entorno

Para ejecutar el código fuente en un entorno local, se requiere:
* [Docker](https://docs.docker.com/get-docker/) y Docker Compose
* [Flutter SDK](https://docs.flutter.dev/get-started/install)
* Python 3 (para despliegue del servidor web local)

---

## Configuración Inicial

Antes de levantar los servicios, es necesario configurar las credenciales de acceso para el LLM y el catálogo de películas.

1. Posicionarse en el directorio `/backend`.
2. Crear un archivo `.env` en la raíz de dicho directorio tomando como base el archivo `.env.example`.
3. Agregar las claves de acceso a las APIs obtenidas desde sus respectivos portales:

   * **TMDB:** [Obtener API Key de TMDB (The Movie Database)](https://developer.themoviedb.org/docs/getting-started)
   * **Groq:** [Obtener API Key de la Consola de Groq Cloud](https://console.groq.com/keys)

   El archivo `.env` debe quedar con la siguiente estructura:
   ```env
   TMDB_API_KEY=tu_api_key_aqui
   GROQ_API_KEY=tu_api_key_aqui
   ```

## Despliegue Local (Modo Desarrollo)

### 1. Inicialización del Backend
El entorno del servidor, la base de datos y la caché se encuentran completamente dockerizados. Desde la raíz del repositorio, ejecutar:

```bash
cd backend
docker-compose up -d
```

### 2. Ejecución del Cliente Frontend (Si se descarga la release saltarse hasta la seccion de Ejecucion)
Posicionarse en el directorio del frontend y descargar las dependencias:

```bash
cd frontend
flutter pub get
```

Para inicializar la aplicación:
* **Linux (Escritorio):** `flutter run -d linux`
* **Web (Navegador):** `flutter run -d chrome`

---

## Compilación (Modo Producción)

Para evaluar las versiones finales compiladas (Release):

### Plataforma Linux
 Generar el ejecutable nativo:
   ```bash
   cd frontend
   flutter build linux --release
   ```
### Plataforma Web
Compilar los recursos web:
   ```bash
   cd frontend
   flutter build web --release
   ```

## Ejecucion 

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
