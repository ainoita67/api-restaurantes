package org.example;

import java.sql.SQLException;
import java.util.List;
import java.util.Map;

/**
 * Todas las consultas SQL de la API, una por método.
 * Main.java solo llama a estos métodos: nunca escribe SQL.
 */
public class Consultas {

    // =====================================================================
    // LADO MESA (Sergio)
    // =====================================================================

    /** Datos de un usuario para el login (incluye el hash). null si no existe. */
    public static Map<String, Object> buscarUsuario(String login) throws SQLException {
        List<Map<String, Object>> filas = Db.consultar("""
                SELECT u.login, u.contrasena, u.tipo, u.id_restaurante, r.rol
                FROM usuario u
                LEFT JOIN empleado e ON e.login = u.login
                LEFT JOIN rol r ON r.id = e.id_rol
                WHERE u.login = ?""", login);
        return filas.isEmpty() ? null : filas.get(0);
    }

    /** Carta de un restaurante con su categoría y sus alérgenos. */
    public static List<Map<String, Object>> carta(int idRestaurante) throws SQLException {
        return Db.consultar("""
                SELECT p.id, p.nombre, p.descripcion, p.precio, c.nombre AS categoria,
                       GROUP_CONCAT(a.nombre SEPARATOR ', ') AS alergenos
                FROM producto p
                JOIN categoria c ON c.id_restaurante = p.id_restaurante AND c.id = p.id_categoria
                LEFT JOIN contener_alergeno ca ON ca.id_producto = p.id
                LEFT JOIN alergeno a ON a.id = ca.id_alergeno
                WHERE p.id_restaurante = ?
                GROUP BY p.id, p.nombre, p.descripcion, p.precio, c.nombre
                ORDER BY c.nombre, p.nombre""", idRestaurante);
    }

    /** La mesa pide un producto (el procedimiento crea el pedido si hace falta). */
    public static void anadirProducto(String mesa, int producto, int cantidad) throws SQLException {
        Db.ejecutar("CALL sp_anadir_producto(?, ?, ?)", mesa, producto, cantidad);
    }

    /** Pedido sin pagar de una mesa, con sus líneas. null si no tiene ninguno. */
    public static Map<String, Object> pedidoAbierto(String mesa) throws SQLException {
        List<Map<String, Object>> pedidos = Db.consultar(
                "SELECT id, fecha_hora, total FROM pedido WHERE login_mesa = ? AND pagado = FALSE",
                mesa);
        if (pedidos.isEmpty()) {
            return null;
        }
        Map<String, Object> pedido = pedidos.get(0);
        pedido.put("lineas", Db.consultar("""
                SELECT d.id AS linea, p.nombre AS producto, d.cantidad, d.precio_unitario, d.estado
                FROM detalle_pedido d
                JOIN producto p ON p.id = d.id_producto
                WHERE d.id_pedido = ?
                ORDER BY d.id""", pedido.get("id")));
        return pedido;
    }

    // =====================================================================
    // LADO PERSONAL: cocina, camarero y pago (Alejandro)
    // =====================================================================

    /** Platos pendientes y en preparación de un restaurante (pantalla de cocina). */
    public static List<Map<String, Object>> lineasCocina(int idRestaurante) throws SQLException {
        return Db.consultar("""
                SELECT d.id_pedido, d.id AS linea, m.numero AS mesa, p.nombre AS producto,
                       d.cantidad, d.estado, d.fecha_hora
                FROM detalle_pedido d
                JOIN pedido pe ON pe.id = d.id_pedido
                JOIN mesa m ON m.login = pe.login_mesa
                JOIN producto p ON p.id = d.id_producto
                WHERE p.id_restaurante = ? AND d.estado IN ('pendiente', 'en preparacion')
                ORDER BY d.fecha_hora""", idRestaurante);
    }

    /** Platos listos para servir de un restaurante (pantalla del camarero). */
    public static List<Map<String, Object>> lineasCamarero(int idRestaurante) throws SQLException {
        return Db.consultar("""
                SELECT d.id_pedido, d.id AS linea, m.numero AS mesa, p.nombre AS producto,
                       d.cantidad, d.hora_fin_cocina
                FROM detalle_pedido d
                JOIN pedido pe ON pe.id = d.id_pedido
                JOIN mesa m ON m.login = pe.login_mesa
                JOIN producto p ON p.id = d.id_producto
                WHERE p.id_restaurante = ? AND d.estado = 'listo'
                ORDER BY d.hora_fin_cocina""", idRestaurante);
    }

    /** Pasa un plato a su siguiente estado (los triggers comprueban el rol). */
    public static void avanzarEstado(int idPedido, int linea, String empleado) throws SQLException {
        Db.ejecutar("CALL sp_cambiar_estado(?, ?, ?)", idPedido, linea, empleado);
    }

    /** Marca un pedido como pagado. Devuelve false si el pedido no existe. */
    public static boolean pagar(int idPedido) throws SQLException {
        int filas = Db.ejecutar("UPDATE pedido SET pagado = TRUE WHERE id = ?", idPedido);
        return filas > 0;
    }
}
