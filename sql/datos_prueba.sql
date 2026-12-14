-- Datos de prueba para la API.
-- Ejecutar en phpMyAdmin DESPUÉS del script de creación de tablas y del de
-- funciones/triggers/procedimientos, con la base de datos recién creada (vacía).
SET NAMES utf8mb4;
USE restaurantes;

INSERT INTO restaurante (id, nombre, ciudad, direccion, telefono)
VALUES (1, 'Restaurante de Prueba', 'Madrid', 'Calle Mayor 1', '910000000');

INSERT INTO categoria (id_restaurante, id, nombre, descripcion) VALUES
    (1, 1, 'Entrantes', NULL),
    (1, 2, 'Principales', NULL),
    (1, 3, 'Bebidas', NULL);

INSERT INTO producto (id, nombre, descripcion, precio, id_restaurante, id_categoria) VALUES
    (1, 'Croquetas', '6 unidades', 7.50, 1, 1),
    (2, 'Ensalada mixta', NULL, 6.00, 1, 1),
    (3, 'Hamburguesa', 'Con patatas', 12.00, 1, 2),
    (4, 'Agua', '50 cl', 2.00, 1, 3);

INSERT IGNORE INTO alergeno (nombre) VALUES ('Gluten'), ('Huevos'), ('Lácteos');
INSERT INTO contener_alergeno (id_producto, id_alergeno)
    SELECT 1, id FROM alergeno WHERE nombre IN ('Gluten', 'Huevos', 'Lácteos');
INSERT INTO contener_alergeno (id_producto, id_alergeno)
    SELECT 3, id FROM alergeno WHERE nombre = 'Gluten';

INSERT IGNORE INTO rol (rol) VALUES ('cocinero'), ('camarero'), ('encargado'), ('administrador');

-- Todos los usuarios de prueba tienen la contraseña 1234 (guardada como hash bcrypt)
INSERT INTO usuario (login, contrasena, tipo, id_restaurante) VALUES
    ('mesa1', '$2a$10$6Met0FMlg79iP81hLnsfreSQeEXBC08WS.XzD0YcFJez/HnnnKIhG', 'mesa', 1),
    ('mesa2', '$2a$10$6Met0FMlg79iP81hLnsfreSQeEXBC08WS.XzD0YcFJez/HnnnKIhG', 'mesa', 1),
    ('cocinero1', '$2a$10$6Met0FMlg79iP81hLnsfreSQeEXBC08WS.XzD0YcFJez/HnnnKIhG', 'empleado', 1),
    ('camarero1', '$2a$10$6Met0FMlg79iP81hLnsfreSQeEXBC08WS.XzD0YcFJez/HnnnKIhG', 'empleado', 1);

INSERT INTO mesa (login, numero, capacidad, descripcion) VALUES
    ('mesa1', 1, 4, 'Junto a la ventana'),
    ('mesa2', 2, 2, NULL);

INSERT INTO empleado (login, nombre, apellidos, id_rol) VALUES
    ('cocinero1', 'Ana', 'García López', (SELECT id FROM rol WHERE rol = 'cocinero')),
    ('camarero1', 'Luis', 'Pérez Ruiz', (SELECT id FROM rol WHERE rol = 'camarero'));
