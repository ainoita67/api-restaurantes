-- =====================================================================
-- 2 FUNCIONES, 3 TRIGGERS y 2 PROCEDIMIENTOS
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
-- Solo cocina un cocinero, y solo sirve un camarero o un encargado.
CREATE TRIGGER trg_detalle_bu
BEFORE UPDATE ON detalle_pedido
FOR EACH ROW
BEGIN
    IF NEW.estado = 'en preparacion' AND fn_rol_de(NEW.login_cocinero) <> 'cocinero' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un cocinero puede preparar el plato';
    END IF;
    IF NEW.estado = 'servido' AND fn_rol_de(NEW.login_camarero) NOT IN ('camarero', 'encargado') THEN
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

    SET v_pedido = (SELECT id FROM pedido WHERE login_mesa = p_mesa AND pagado = FALSE);
    IF v_pedido IS NULL THEN
        INSERT INTO pedido (login_mesa) VALUES (p_mesa);
        SET v_pedido = LAST_INSERT_ID();
    END IF;

    INSERT INTO detalle_pedido (id_pedido, id, cantidad, id_producto, estado, fecha_hora)
    VALUES (v_pedido,
            (SELECT COUNT(*) + 1 FROM detalle_pedido d WHERE d.id_pedido = v_pedido),
            p_cantidad, p_producto, 'pendiente', NOW());

    UPDATE pedido
    SET total = (SELECT SUM(cantidad * precio_unitario) FROM detalle_pedido WHERE id_pedido = v_pedido)
    WHERE id = v_pedido;
END//

-- PROCEDIMIENTO 2: cocina o camarero pasa un plato al siguiente estado.
-- pendiente -> en preparacion -> listo -> servido, guardando quién y a qué hora.
CREATE PROCEDURE sp_cambiar_estado(IN p_pedido INT, IN p_linea INT, IN p_empleado VARCHAR(50))
BEGIN
    DECLARE v_estado VARCHAR(20);
    SET v_estado = (SELECT estado FROM detalle_pedido WHERE id_pedido = p_pedido AND id = p_linea);

    IF v_estado = 'pendiente' THEN
        UPDATE detalle_pedido
        SET estado = 'en preparacion', login_cocinero = p_empleado, hora_inicio_cocina = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    ELSEIF v_estado = 'en preparacion' THEN
        UPDATE detalle_pedido SET estado = 'listo', hora_fin_cocina = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    ELSEIF v_estado = 'listo' THEN
        UPDATE detalle_pedido SET estado = 'servido', login_camarero = p_empleado, hora_servido = NOW()
        WHERE id_pedido = p_pedido AND id = p_linea;
    END IF;
END//

DELIMITER ;
