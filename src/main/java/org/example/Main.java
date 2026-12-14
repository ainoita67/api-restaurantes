package org.example;

import io.javalin.Javalin;
import org.mindrot.jbcrypt.BCrypt;

import java.sql.SQLException;
import java.util.Map;

/**
 * Rutas de la API: qué URL hace qué.
 * Aquí no hay SQL: cada ruta llama a un método de Consultas.java.
 */
public class Main {

    // Lo que la app envía en el cuerpo (JSON) de cada petición
    record PeticionLogin(String login, String contrasena) {}
    record PeticionProducto(String mesa, int producto, int cantidad) {}
    record PeticionEstado(String empleado) {}

    // Records nuevos de Sergio (añadir debajo)


    // Records nuevos de Alejandro (añadir debajo)


    public static void main(String[] args) {
        Javalin app = Javalin.create();

        // ---------- ERRORES ----------
        // Si un trigger lanza SIGNAL ("Quedan platos sin servir"...), llega aquí
        // y se devuelve a la app como {"error": "Quedan platos sin servir"}
        app.exception(SQLException.class, (e, ctx) -> {
            String mensaje = String.valueOf(e.getMessage()).replaceFirst("^\\(conn=\\d+\\) ", "");
            ctx.status(400).json(Map.of("error", mensaje));
        });
        app.exception(Exception.class, (e, ctx) -> {
            e.printStackTrace();
            ctx.status(500).json(Map.of("error", "Error interno: " + e.getMessage()));
        });

        // =================================================================
        // LADO MESA (Sergio)
        // =================================================================

        // Login de mesas y empleados
        app.post("/login", ctx -> {
            PeticionLogin p = ctx.bodyAsClass(PeticionLogin.class);
            Map<String, Object> usuario = Consultas.buscarUsuario(p.login());
            if (usuario == null) {
                ctx.status(401).json(Map.of("error", "Usuario o contraseña incorrectos"));
                return;
            }
            // PHP genera hashes "$2y$"; jBCrypt solo entiende "$2a$" (son equivalentes)
            String hash = ((String) usuario.get("contrasena")).replaceFirst("^\\$2y\\$", "\\$2a\\$");
            if (!BCrypt.checkpw(p.contrasena(), hash)) {
                ctx.status(401).json(Map.of("error", "Usuario o contraseña incorrectos"));
                return;
            }
            usuario.remove("contrasena"); // nunca devolver el hash
            ctx.json(usuario);
        });

        // Carta de un restaurante
        app.get("/restaurantes/{id}/carta", ctx -> {
            int idRestaurante = Integer.parseInt(ctx.pathParam("id"));
            ctx.json(Consultas.carta(idRestaurante));
        });

        // La mesa pide un producto
        app.post("/pedido/producto", ctx -> {
            PeticionProducto p = ctx.bodyAsClass(PeticionProducto.class);
            Consultas.anadirProducto(p.mesa(), p.producto(), p.cantidad());
            ctx.status(201).json(Map.of("mensaje", "Producto añadido"));
        });

        // La mesa ve su pedido abierto con sus líneas
        app.get("/mesas/{login}/pedido", ctx -> {
            Map<String, Object> pedido = Consultas.pedidoAbierto(ctx.pathParam("login"));
            if (pedido == null) {
                ctx.status(404).json(Map.of("error", "La mesa no tiene ningún pedido abierto"));
                return;
            }
            ctx.json(pedido);
        });

        // =================================================================
        // LADO PERSONAL: cocina, camarero y pago (Alejandro)
        // =================================================================

        // Pantalla de cocina
        app.get("/restaurantes/{id}/cocina", ctx -> {
            int idRestaurante = Integer.parseInt(ctx.pathParam("id"));
            ctx.json(Consultas.lineasCocina(idRestaurante));
        });

        // Pantalla del camarero
        app.get("/restaurantes/{id}/camarero", ctx -> {
            int idRestaurante = Integer.parseInt(ctx.pathParam("id"));
            ctx.json(Consultas.lineasCamarero(idRestaurante));
        });

        // Pasar un plato al siguiente estado
        app.put("/pedidos/{pedido}/lineas/{linea}/avanzar", ctx -> {
            int idPedido = Integer.parseInt(ctx.pathParam("pedido"));
            int linea = Integer.parseInt(ctx.pathParam("linea"));
            PeticionEstado p = ctx.bodyAsClass(PeticionEstado.class);
            Consultas.avanzarEstado(idPedido, linea, p.empleado());
            ctx.json(Map.of("mensaje", "Estado actualizado"));
        });

        // Pagar un pedido (el trigger comprueba que todo está servido)
        app.put("/pedidos/{id}/pagar", ctx -> {
            int idPedido = Integer.parseInt(ctx.pathParam("id"));
            if (!Consultas.pagar(idPedido)) {
                ctx.status(404).json(Map.of("error", "Ese pedido no existe"));
                return;
            }
            ctx.json(Map.of("mensaje", "Pedido pagado"));
        });

        app.start(8080);
    }
}
