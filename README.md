# Sistema de Recomendación de Películas

Aplicación Flutter para descubrimiento y recomendación de películas con arquitectura Clean Architecture + Riverpod.

## Características

- **Autenticación**: Login/Registro con JWT persistido
- **Búsqueda**: Buscar películas por título
- **Favoritos**: Agregar/quitar películas a favoritos (sincronizado con backend)
- **Recomendaciones IA**: Obtener recomendaciones personalizadas y generar nuevas

## Arquitectura

- **Patrón**: Clean Architecture + Feature Modules
- **Estado**: Riverpod (StateNotifier + AsyncValue)
- **Red**: Dio con interceptors (auth, logging, error mapping)
- **Navegación**: go_router con guards de autenticación
- **Errores**: Failure pattern con mapeo centralizado

## Estructura del Proyecto

```
lib/
  core/           # Constantes, errores, red, cache, servicios, DI
  domain/         # Entidades, interfaces de repositorio, casos de uso
  infra/          # Implementaciones de datasources y repositorios
  features/       # Módulos de features (auth, home, favorites, recommendations)
  widgets/        # Widgets compartidos
```

## Endpoints API

| Endpoint | Método | Descripción |
|----------|--------|-------------|
| `/users/register` | POST | Registro de usuario |
| `/users/login` | POST | Login de usuario |
| `/search?q=` | GET | Buscar películas |
| `/favorites` | POST | Agregar a favoritos (body: tmdb_id) |
| `/favorites` | GET | Listar favoritos |
| `/favorites/{id}` | DELETE | Quitar de favoritos |
| `/recommendations` | GET | Listar recomendaciones |
| `/recommendations/new` | GET | Nueva recomendación |

**Autenticación**: Header `Authorization: Bearer <token>` en endpoints protegidos.

## Comandos de Desarrollo

```bash
# Instalar dependencias
flutter pub get

# Ejecutar tests
flutter test

# Verificar formato
flutter format .

# Análisis estático
flutter analyze

# Ejecutar app
flutter run
```

## Requisitos

- Flutter 3.x
- Dart 3.x
- Backend corriendo en `http://localhost:8080`

## Configuración

La URL base del API se configura en `lib/core/constants/api_constants.dart`:
```dart
static const String baseUrl = 'http://localhost:8080';
```