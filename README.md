# API de restaurantes (Cntr Alt Éxito)

API en Java con Javalin y JDBC que conecta la app Android con la base de datos MariaDB.

## Puesta en marcha en local

1. Arrancar MySQL en XAMPP.
2. En phpMyAdmin, ejecutar en este orden los scripts de la carpeta `sql/`:
   1. `01_tablas.sql`
   2. `02_funciones_triggers_procedimientos.sql`
   3. `datos_prueba.sql`
3. Abrir el proyecto en IntelliJ IDEA y recargar Maven.
4. Ejecutar `Main.java`. La API queda escuchando en `http://localhost:8080`.

## Estructura

- `Main.java`: rutas de la API.
- `Consultas.java`: todas las consultas SQL.
- `Db.java`: conexión con MariaDB.
- `GenerarHash.java`: genera el hash bcrypt de una contraseña, por si hace falta otra de prueba.

Todos los usuarios de prueba (`mesa1`, `mesa2`, `cocinero1`, `camarero1`) tienen la contraseña `1234`.

## Ramas

Cada uno trabaja en su rama (`sergio`, `alejandro`) y solo se fusiona en `main` al juntar el trabajo.
