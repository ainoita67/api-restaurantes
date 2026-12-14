package org.example;

import org.mindrot.jbcrypt.BCrypt;

/**
 * Ejecutar una sola vez para obtener el hash bcrypt de una contraseña de prueba.
 * Copiad el resultado en el UPDATE de datos_prueba.sql.
 */
public class GenerarHash {
    public static void main(String[] args) {
        System.out.println(BCrypt.hashpw("1234", BCrypt.gensalt()));
    }
}
