SET NAMES utf8mb4;
DROP DATABASE IF EXISTS restaurantes;
CREATE DATABASE restaurantes CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE restaurantes;

CREATE TABLE restaurante (
    id         INT AUTO_INCREMENT,
    nombre     VARCHAR(100) NOT NULL,
    ciudad     VARCHAR(60)  NOT NULL,
    direccion  VARCHAR(200) NOT NULL,
    telefono   VARCHAR(20),
    CONSTRAINT pk_restaurante PRIMARY KEY (id)
);

CREATE TABLE categoria (
    id_restaurante  INT NOT NULL,
    id              INT NOT NULL AUTO_INCREMENT,
    nombre          VARCHAR(60) NOT NULL,
    descripcion     VARCHAR(255),
    CONSTRAINT pk_categoria PRIMARY KEY (id_restaurante, id),
    KEY (id),   -- MySQL exige un índice que empiece por la columna AUTO_INCREMENT
    CONSTRAINT uq_categoria_nombre UNIQUE (id_restaurante, nombre),
    CONSTRAINT fk1_categoria_restaurante FOREIGN KEY (id_restaurante)
        REFERENCES restaurante(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE producto (
    id              INT AUTO_INCREMENT,
    nombre          VARCHAR(100) NOT NULL,
    descripcion     VARCHAR(500),
    precio          DECIMAL(6,2) NOT NULL,
    id_restaurante  INT NOT NULL,
    id_categoria    INT NOT NULL,
    CONSTRAINT pk_producto PRIMARY KEY (id),
    CONSTRAINT fk2_producto_categoria FOREIGN KEY (id_restaurante, id_categoria)
        REFERENCES categoria(id_restaurante, id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT check_1 CHECK (precio >= 0)
);

CREATE TABLE alergeno (
    id      INT AUTO_INCREMENT,
    nombre  VARCHAR(60) NOT NULL,
    CONSTRAINT pk_alergeno PRIMARY KEY (id),
    CONSTRAINT uq_alergeno_nombre UNIQUE (nombre)
);

CREATE TABLE contener_alergeno (
    id_producto  INT NOT NULL,
    id_alergeno  INT NOT NULL,
    CONSTRAINT pk_contener_alergeno PRIMARY KEY (id_producto, id_alergeno),
    CONSTRAINT fk3_contener_producto FOREIGN KEY (id_producto)
        REFERENCES producto(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk4_contener_alergeno FOREIGN KEY (id_alergeno)
        REFERENCES alergeno(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE usuario (
    login           VARCHAR(50),
    contrasena      VARCHAR(255) NOT NULL,   -- se guarda el hash, nunca la contraseña en claro
    tipo            VARCHAR(10)  NOT NULL,
    id_restaurante  INT NOT NULL,
    CONSTRAINT pk_usuario PRIMARY KEY (login),
    CONSTRAINT fk5_usuario_restaurante FOREIGN KEY (id_restaurante)
        REFERENCES restaurante(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT check_2 CHECK (tipo IN ('mesa', 'empleado'))
);

CREATE TABLE mesa (
    login        VARCHAR(50),
    numero       INT NOT NULL,
    capacidad    INT,
    descripcion  VARCHAR(255),
    CONSTRAINT pk_mesa PRIMARY KEY (login),
    CONSTRAINT fk6_mesa_usuario FOREIGN KEY (login)
        REFERENCES usuario(login) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT check_3 CHECK (capacidad >= 0)
);

CREATE TABLE rol (
    id   INT AUTO_INCREMENT,
    rol  VARCHAR(20) NOT NULL,
    CONSTRAINT pk_rol PRIMARY KEY (id),
    CONSTRAINT uq_rol UNIQUE (rol),
    CONSTRAINT check_4 CHECK (rol IN ('cocinero', 'camarero', 'encargado', 'administrador'))
);

CREATE TABLE empleado (
    login      VARCHAR(50),
    nombre     VARCHAR(60)  NOT NULL,
    apellidos  VARCHAR(100) NOT NULL,
    id_rol     INT NOT NULL,
    CONSTRAINT pk_empleado PRIMARY KEY (login),
    CONSTRAINT fk7_empleado_usuario FOREIGN KEY (login)
        REFERENCES usuario(login) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk8_empleado_rol FOREIGN KEY (id_rol)
        REFERENCES rol(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE pedido (
    id          INT AUTO_INCREMENT,
    fecha_hora  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    pagado      BOOLEAN  NOT NULL DEFAULT FALSE,
    total       DECIMAL(8,2) NOT NULL DEFAULT 0,   -- lo recalculan los procedimientos
    login_mesa  VARCHAR(50) NOT NULL,
    CONSTRAINT pk_pedido PRIMARY KEY (id),
    CONSTRAINT fk9_pedido_mesa FOREIGN KEY (login_mesa)
        REFERENCES mesa(login) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- Los campos de cocina y servicio son opcionales: se rellenan cuando
-- el cocinero empieza/termina el plato y cuando el camarero lo sirve.
CREATE TABLE detalle_pedido (
    id_pedido           INT NOT NULL,
    id                  INT NOT NULL,             -- 1, 2, 3... dentro de cada pedido (lo asigna sp_anadir_producto)
    cantidad            INT NOT NULL,
    estado              VARCHAR(20) NOT NULL DEFAULT 'pendiente',
    precio_unitario     DECIMAL(6,2) NOT NULL DEFAULT 0,  -- se copia del producto (trigger)
    id_producto         INT NOT NULL,
    fecha_hora          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    login_cocinero      VARCHAR(50),
    hora_inicio_cocina  DATETIME,
    hora_fin_cocina     DATETIME,
    login_camarero      VARCHAR(50),
    hora_servido        DATETIME,
    CONSTRAINT pk_detalle_pedido PRIMARY KEY (id_pedido, id),
    CONSTRAINT fk10_detalle_pedido FOREIGN KEY (id_pedido)
        REFERENCES pedido(id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk11_detalle_producto FOREIGN KEY (id_producto)
        REFERENCES producto(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk12_detalle_camarero FOREIGN KEY (login_camarero)
        REFERENCES empleado(login) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk13_detalle_cocinero FOREIGN KEY (login_cocinero)
        REFERENCES empleado(login) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT check_5 CHECK (cantidad > 0),
    CONSTRAINT check_6 CHECK (precio_unitario >= 0),
    CONSTRAINT check_7 CHECK (estado IN ('pendiente', 'en preparacion', 'listo', 'servido')),
    CONSTRAINT check_8 CHECK (hora_fin_cocina >= hora_inicio_cocina)
);

CREATE INDEX idx_detalle_estado ON detalle_pedido(estado);
CREATE INDEX idx_pedido_mesa_pagado ON pedido(login_mesa, pagado);
