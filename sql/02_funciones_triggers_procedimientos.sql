-- =====================================================================
-- 2 FUNCIONES, 3 TRIGGERS y 6 PROCEDIMIENTOS
-- =====================================================================
SET NAMES utf8mb4;
USE restaurantes;

DELIMITER //

-- FUNCIÓN 1: devuelve el restaurante de un usuario (mesa o empleado)
CREATE FUNCTION fn_restaurante_de(p_login VARCHAR(50)) RETURNS INT
READS SQL DATA
BEGIN
    RETURN (SELECT id_restaurante FROM usuario WHERE login = p_login);
END//

-- FUNCIÓN 2: devuelve el rol de un empleado (cocinero, camarero...)
CREATE FUNCTION fn_rol_de(p_login VARCHAR(50)) RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    RETURN (SELECT r.rol FROM empleado e JOIN rol r ON r.id = e.id_rol
            WHERE e.login = p_login);
END//

-- TRIGGER 1: antes de pedir un producto.
-- Comprueba que el producto es del restaurante de la mesa y copia su precio.
CREATE TRIGGER trg_detalle_bi
BEFORE INSERT ON detalle_pedido
FOR EACH ROW
BEGIN
    IF (SELECT id_restaurante FROM producto WHERE id = NEW.id_producto)
       <> (SELECT fn_restaurante_de(login_mesa) FROM pedido WHERE id = NEW.id_pedido) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto no es de este restaurante';
    END IF;
    SET NEW.precio_unitario = (SELECT precio FROM producto WHERE id = NEW.id_producto);
END//

-- TRIGGER 2: antes de cambiar el estado de un plato.
-- Solo cocina un cocinero, y solo sirve un camarero o un encargado,
-- en los dos casos del mismo restaurante que el pedido.
CREATE TRIGGER trg_detalle_bu
BEFORE UPDATE ON detalle_pedido
FOR EACH ROW
BEGIN
    DECLARE v_restaurante INT;
    SET v_restaurante = (SELECT fn_restaurante_de(login_mesa) FROM pedido WHERE id = NEW.id_pedido);

    IF NEW.estado = 'en preparacion'
       AND (COALESCE(fn_rol_de(NEW.login_cocinero), '') <> 'cocinero'
            OR COALESCE(fn_restaurante_de(NEW.login_cocinero), 0) <> v_restaurante) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un cocinero puede preparar el plato';
    END IF;
    IF NEW.estado = 'servido'
       AND (COALESCE(fn_rol_de(NEW.login_camarero), '') NOT IN ('camarero', 'encargado')
            OR COALESCE(fn_restaurante_de(NEW.login_camarero), 0) <> v_restaurante) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un camarero o encargado puede servir el plato';
    END IF;
END//

-- TRIGGER 3: antes de pagar.
-- No deja pagar si queda algún plato sin servir.
CREATE TRIGGER trg_pedido_bu
BEFORE UPDATE ON pedido
FOR EACH ROW
BEGIN
    IF NEW.pagado AND EXISTS (SELECT 1 FROM detalle_pedido
                              WHERE id_pedido = NEW.id AND estado <> 'servido') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quedan platos sin servir';
    END IF;
END//

-- PROCEDIMIENTO 1: la mesa pide un producto.
-- Busca el pedido sin pagar de la mesa (si no hay, lo crea),
-- añade el producto y actualiza el total.
CREATE PROCEDURE sp_anadir_producto(IN p_mesa VARCHAR(50), IN p_producto INT, IN p_cantidad INT)
BEGIN
    DECLARE v_pedido INT;
    DECLARE v_linea INT;

    SET v_pedido = (SELECT id FROM pedido WHERE login_mesa = p_mesa AND pagado = FALSE LIMIT 1);
    IF v_pedido IS NULL THEN
        INSERT INTO pedido (login_mesa) VALUES (p_mesa);
        SET v_pedido = LAST_INSERT_ID();
    END IF;

    -- Siguiente número de línea. Se usa MAX y no COUNT para que no se repita
    -- un número cuando se ha quitado un plato del pedido.
    SET v_linea = (SELECT COALESCE(MAX(id), 0) + 1 FROM detalle_pedido WHERE id_pedido = v_pedido);

    INSERT INTO detalle_pedido (id_pedido, id, cantidad, id_producto, estado, fecha_hora)
    VALUES (v_pedido, v_linea, p_cantidad, p_producto, 'pendiente', NOW());

    UPDATE pedido
    SET total = (SELECT SUM(cantidad * precio_unitario) FROM detalle_pedido WHERE id_pedido = v_pedido)
    WHERE id = v_pedido;
END//

-- PROCEDIMIENTO 2: la mesa cambia la cantidad de un plato.
-- Solo se puede si el plato sigue pendiente. Después recalcula el total.
CREATE PROCEDURE sp_cambiar_cantidad(IN p_pedido INT, IN p_linea INT, IN p_cantidad INT)
BEGIN
    DECLARE v_estado VARCHAR(20);
    SET v_estado = (SELECT estado FROM detalle_pedido WHERE id_pedido = p_pedido AND id = p_linea);

    IF v_estado IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El plato no existe';
    ELSEIF v_estado <> 'pendiente' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo se puede cambiar un plato pendiente';
    END IF;

    UPDATE detalle_pedido SET cantidad = p_cantidad
    WHERE id_pedido = p_pedido AND id = p_linea;

    UPDATE pedido
    SET total = (SELECT SUM(cantidad * precio_unitario) FROM detalle_pedido WHERE id_pedido = p_pedido)
    WHERE id = p_pedido;
END//

-- PROCEDIMIENTO 3: la mesa quita un plato.
-- Solo se puede si el plato sigue pendiente. Después recalcula el total.
CREATE PROCEDURE sp_quitar_linea(IN p_pedido INT, IN p_linea INT)
BEGIN
    DECLARE v_estado VARCHAR(20);
    SET v_estado = (SELECT estado FROM detalle_pedido WHERE id_pedido = p_pedido AND id = p_linea);

    IF v_estado IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El plato no existe';
    ELSEIF v_estado <> 'pendiente' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo se puede quitar un plato pendiente';
    END IF;

    DELETE FROM detalle_pedido WHERE id_pedido = p_pedido AND id = p_linea;

    -- COALESCE: si el pedido se queda sin platos, el total es 0 y no NULL
    UPDATE pedido
    SET total = (SELECT COALESCE(SUM(cantidad * precio_unitario), 0)
                 FROM detalle_pedido WHERE id_pedido = p_pedido)
    WHERE id = p_pedido;
END//

-- PROCEDIMIENTO 4: cocina o camarero pasa un plato al siguiente estado.
-- pendiente -> en preparacion -> listo -> servido, guardando quién y a qué hora.
CREATE PROCEDURE sp_cambiar_estado(IN p_pedido INT, IN p_linea INT, IN p_empleado VARCHAR(50))
BEGIN
    DECLARE v_estado VARCHAR(20);
    SET v_estado = (SELECT estado FROM detalle_pedido WHERE id_pedido = p_pedido AND id = p_linea);

    IF v_estado IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El plato no existe';
    ELSEIF v_estado = 'pendiente' THEN
        UPDATE detalle_pedido
        SET estado = 'en preparacion', login_cocinero = p_empleado, hora_inicio_cocina = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    ELSEIF v_estado = 'en preparacion' THEN
        UPDATE detalle_pedido SET estado = 'listo', hora_fin_cocina = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    ELSEIF v_estado = 'listo' THEN
        UPDATE detalle_pedido SET estado = 'servido', login_camarero = p_empleado, hora_servido = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El plato ya está servido';
    END IF;
END//

-- PROCEDIMIENTO 5: crear una mesa.
-- Inserta el usuario y la mesa en una transacción: o se crean los dos o ninguno.
-- La contraseña llega ya cifrada con bcrypt desde la API.
CREATE PROCEDURE sp_crear_mesa(IN p_login VARCHAR(50), IN p_contrasena VARCHAR(255),
                               IN p_restaurante INT, IN p_numero INT,
                               IN p_capacidad INT, IN p_descripcion VARCHAR(255))
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    INSERT INTO usuario (login, contrasena, tipo, id_restaurante)
    VALUES (p_login, p_contrasena, 'mesa', p_restaurante);
    INSERT INTO mesa (login, numero, capacidad, descripcion)
    VALUES (p_login, p_numero, p_capacidad, p_descripcion);
    COMMIT;
END//

-- PROCEDIMIENTO 6: crear un empleado.
-- Igual que sp_crear_mesa, pero con nombre, apellidos y rol.
CREATE PROCEDURE sp_crear_empleado(IN p_login VARCHAR(50), IN p_contrasena VARCHAR(255),
                                   IN p_restaurante INT, IN p_nombre VARCHAR(60),
                                   IN p_apellidos VARCHAR(100), IN p_rol VARCHAR(20))
BEGIN
    DECLARE v_id_rol INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_id_rol = (SELECT id FROM rol WHERE rol = p_rol);
    IF v_id_rol IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El rol no existe';
    END IF;

    START TRANSACTION;
    INSERT INTO usuario (login, contrasena, tipo, id_restaurante)
    VALUES (p_login, p_contrasena, 'empleado', p_restaurante);
    INSERT INTO empleado (login, nombre, apellidos, id_rol)
    VALUES (p_login, p_nombre, p_apellidos, v_id_rol);
    COMMIT;
END//

DELIMITER ;
