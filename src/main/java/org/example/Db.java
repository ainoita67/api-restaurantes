package org.example;

import java.sql.*;
import java.util.*;

/**
 * Conexión con MariaDB y dos métodos genéricos para lanzar SQL.
 * No contiene ninguna consulta concreta: esas están en Consultas.java.
 */
public class Db {

    // Datos de conexión (en AWS solo cambiaréis estas tres líneas)
    private static final String URL  = "jdbc:mariadb://localhost:3306/restaurantes";
    private static final String USER = "root";
    private static final String PASS = "";

    public static Connection conectar() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASS);
    }

    /**
     * Para SELECT. Devuelve una lista de filas; cada fila es un Map "columna -> valor".
     * Javalin convierte esta lista a JSON automáticamente.
     */
    public static List<Map<String, Object>> consultar(String sql, Object... params) throws SQLException {
        try (Connection con = conectar();
             PreparedStatement ps = con.prepareStatement(sql)) {
            for (int i = 0; i < params.length; i++) {
                ps.setObject(i + 1, params[i]);
            }
            try (ResultSet rs = ps.executeQuery()) {
                ResultSetMetaData md = rs.getMetaData();
                List<Map<String, Object>> filas = new ArrayList<>();
                while (rs.next()) {
                    Map<String, Object> fila = new LinkedHashMap<>();
                    for (int c = 1; c <= md.getColumnCount(); c++) {
                        Object valor = rs.getObject(c);
                        // Las fechas se envían como texto: "2026-12-14 13:05:00"
                        if (valor instanceof java.util.Date || valor instanceof java.time.temporal.TemporalAccessor) {
                            valor = valor.toString();
                        }
                        fila.put(md.getColumnLabel(c), valor);
                    }
                    filas.add(fila);
                }
                return filas;
            }
        }
    }

    /**
     * Para INSERT, UPDATE, DELETE y CALL. Devuelve cuántas filas se han modificado.
     */
    public static int ejecutar(String sql, Object... params) throws SQLException {
        try (Connection con = conectar();
             PreparedStatement ps = con.prepareStatement(sql)) {
            for (int i = 0; i < params.length; i++) {
                ps.setObject(i + 1, params[i]);
            }
            ps.execute();
            return ps.getUpdateCount();
        }
    }
}
