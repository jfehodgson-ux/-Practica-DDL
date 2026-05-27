/* ============================================================================
   SCRIPT: bd_universidad_entrega.sql
   Motor:  Microsoft SQL Server 2022
   Autor:  Jonas Hodgson Cajina
   Fecha:  26/05/2026
   Descripción: Práctica DDL completa – evolución, modificación y gestión 
                de tablas para el sistema de gestión universitaria.
============================================================================ */


/* ===========================================================================
   SECCIÓN DOWN – eliminar la base si ya existe (entorno limpio)
=========================================================================== */
USE master;
GO

IF EXISTS (SELECT name FROM sys.databases WHERE name = N'bd_universidad')
BEGIN
    -- SINGLE_USER con ROLLBACK IMMEDIATE fuerza el cierre de otras conexiones activas
    ALTER DATABASE bd_universidad SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE bd_universidad;
END
GO


/* ===========================================================================
   PARTE 1-1  Crear la base de datos
=========================================================================== */
CREATE DATABASE bd_universidad;
GO

USE bd_universidad;
GO

-- CONSULTA A VISTA DEL SISTEMA: Verificar la correcta creación de la base de datos
SELECT name, database_id, create_date 
FROM sys.databases 
WHERE name = N'bd_universidad';
GO

-- CONSULTA A VISTA DEL SISTEMA: Ver ubicación física de los archivos .mdf y .ldf
SELECT name, physical_name, type_desc 
FROM sys.database_files;
GO


/* ===========================================================================
   PARTE 1-2  Crear tablas CARRERAS y MATERIA (Estructura Inicial)

   Justificación NVARCHAR vs VARCHAR
   -----------------------------------
   Se usa NVARCHAR en todas las columnas de texto porque almacena caracteres
   Unicode (2 bytes por carácter). Esto es necesario para guardar tildes, eñes
   y cualquier carácter especial del español sin que la información se corrompa.
   VARCHAR solo soporta el juego de caracteres ANSI (1 byte) y podría perder
   esos símbolos dependiendo del collation del servidor.

   Justificación IDENTITY(1,1)
   -----------------------------------
   IDENTITY(1,1) delega a SQL Server la generación automática de claves
   primarias numéricas, secuenciales y únicas. Elimina la necesidad de
   insertarlas manualmente, previene duplicados y reduce errores humanos.
=========================================================================== */

CREATE TABLE CARRERAS (
    id_carrera     INT           IDENTITY(1,1),
    nombre         NVARCHAR(100) NOT NULL,
    modalidad      NVARCHAR(20)  NOT NULL,
    duracion_anios TINYINT       NOT NULL,
    creditos       TINYINT       NOT NULL,
    semestre       TINYINT       NOT NULL,
    CONSTRAINT PK_carreras           PRIMARY KEY (id_carrera),
    CONSTRAINT CK_modalidad_carrera  CHECK (modalidad IN (N'Presencial', N'Virtual', N'Semipresencial')),
    CONSTRAINT CK_creditos_positivos CHECK (creditos > 0),
    CONSTRAINT CK_semestre_carrera   CHECK (semestre BETWEEN 1 AND 10)
);
GO

CREATE TABLE MATERIA (
    id_materia INT           IDENTITY(1,1),
    codigo     NVARCHAR(100) NOT NULL,
    nombre     NVARCHAR(100) NOT NULL,
    creditos   TINYINT       NOT NULL,
    semestre   TINYINT       NOT NULL,
    CONSTRAINT PK_materia         PRIMARY KEY (id_materia),
    CONSTRAINT ck_semestre_valido CHECK (semestre BETWEEN 1 AND 10),
    CONSTRAINT CK_creditos        CHECK (creditos > 0)
);
GO


/* ===========================================================================
   PARTE 1-3  Crear tabla ESTUDIANTE

   Comportamiento de la FK de ESTUDIANTE
   ----------------------------------------
   ON UPDATE CASCADE   → si el id_carrera en CARRERAS cambia, el cambio se
                         propaga automáticamente a todos los estudiantes
                         relacionados.
   ON DELETE NO ACTION → impide borrar una carrera si aún hay estudiantes
                         matriculados en ella, protegiendo la integridad
                         referencial.
=========================================================================== */

CREATE TABLE ESTUDIANTE (
    id_estudiante    INT           IDENTITY(1,1),
    carnet           NVARCHAR(10)  NOT NULL,
    nombre_completo  NVARCHAR(150) NOT NULL,
    fecha_nacimiento DATE          NULL,
    email            NVARCHAR(100) NOT NULL,
    id_carrera       INT           NULL,
    CONSTRAINT PK_estudiante            PRIMARY KEY (id_estudiante),
    CONSTRAINT UQ_estudiante_carnet     UNIQUE (carnet),
    CONSTRAINT UQ_estudiante_email      UNIQUE (email),
    CONSTRAINT FK_estudiante_id_carrera FOREIGN KEY (id_carrera)
        REFERENCES CARRERAS (id_carrera)
        ON DELETE NO ACTION
        ON UPDATE CASCADE
);
GO


/* ===========================================================================
   PARTE 1-4  Crear tabla INSCRIPCION

   Comportamiento de las FK de INSCRIPCION
   ------------------------------------------
   FK hacia ESTUDIANTE → garantiza que solo se registren notas de alumnos
                         que existen en el sistema. ON DELETE CASCADE elimina
                         automáticamente las inscripciones si se borra el alumno.
                         ON UPDATE CASCADE propaga cambios de id_estudiante.
   FK hacia MATERIA    → garantiza que solo se inscriban materias creadas
                         previamente. ON DELETE NO ACTION impide borrar una
                         materia con inscripciones activas. ON UPDATE CASCADE
                         propaga cambios de id_materia.
   La restricción UNIQUE compuesta impide que un mismo alumno se inscriba
   en la misma materia, en el mismo año y período, más de una vez.
=========================================================================== */

CREATE TABLE INSCRIPCION (
    id_estudiante INT          NOT NULL,
    id_materia    INT          NOT NULL,
    nota_final    DECIMAL(4,2) NULL,
    periodo       NVARCHAR(3)  NOT NULL,
    anio          SMALLINT     NOT NULL,
    CONSTRAINT FK_inscripcion_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES ESTUDIANTE (id_estudiante)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT FK_inscripcion_materia    FOREIGN KEY (id_materia)
        REFERENCES MATERIA (id_materia)
        ON DELETE NO ACTION
        ON UPDATE CASCADE,
    CONSTRAINT CK_periodo_valido CHECK (periodo IN (N'I', N'II', N'III')),
    CONSTRAINT CK_anio           CHECK (anio BETWEEN 2000 AND 2026),
    CONSTRAINT UQ_inscripcion    UNIQUE (id_estudiante, id_materia, anio, periodo)
);
GO


/* ===========================================================================
   PARTE 2-5  Agregar columnas nuevas con ALTER TABLE
=========================================================================== */

ALTER TABLE ESTUDIANTE
    ADD telefono NVARCHAR(20) NULL;
GO

ALTER TABLE ESTUDIANTE
    ADD estado NVARCHAR(10) NOT NULL DEFAULT N'Activo',
    CONSTRAINT CK_estado_valido CHECK (estado IN (N'Activo', N'Inactivo'));
GO

ALTER TABLE MATERIA
    ADD descripcion NVARCHAR(MAX) NULL;
GO


/* ===========================================================================
   PARTE 2-6  Modificar columnas y renombrar
=========================================================================== */

-- Ampliar telefono de NVARCHAR(20) a NVARCHAR(25)
ALTER TABLE ESTUDIANTE
    ALTER COLUMN telefono NVARCHAR(25) NULL;
GO

-- Renombrar la columna duracion_anios a duracion
EXEC sp_rename N'CARRERAS.duracion_anios', N'duracion', N'COLUMN';
GO

-- Ampliar precisión de nota_final de DECIMAL(4,2) a DECIMAL(5,2)
ALTER TABLE INSCRIPCION
    ALTER COLUMN nota_final DECIMAL(5,2) NULL;
GO


/* ===========================================================================
   PARTE 2-7  Agregar constraint de duración e índice sobre email
=========================================================================== */

-- Agregar restricción de duración válida para carreras
ALTER TABLE CARRERAS
    ADD CONSTRAINT CK_duracion_carrera CHECK (duracion BETWEEN 3 AND 6);
GO

-- Índice no agrupado sobre email para acelerar búsquedas por ese campo
CREATE NONCLUSTERED INDEX IX_estudiante_email ON ESTUDIANTE (email);
GO


/* ===========================================================================
   PARTE 2-8  Eliminar columna descripcion de MATERIA

   DOCUMENTACIÓN EXIGIDA POR LA GUÍA:
   ----------------------------------
   SQL Server exige eliminar primero los constraints dependientes antes de
   poder borrar una columna porque un constraint es un objeto independiente
   registrado en el catálogo del sistema (sys.objects). Si se borrara la
   columna directamente, el constraint quedaría "huérfano" apuntando a un
   objeto inexistente, corrompiendo los metadatos internos. A diferencia de
   otros gestores (p. ej. PostgreSQL), SQL Server no resuelve esta dependencia
   de forma automática mediante cascada implícita.
=========================================================================== */

-- CONSULTA A VISTA DEL SISTEMA: Verificar si descripción posee alguna restricción por defecto vinculada
SELECT d.name AS default_name
FROM sys.default_constraints d
JOIN sys.columns c ON d.parent_column_id = c.column_id
    AND d.parent_object_id = c.object_id
WHERE c.object_id = OBJECT_ID(N'MATERIA')
    AND c.name = N'descripcion';
GO

-- La columna descripcion no posee restricciones asociadas en este punto, se elimina directamente
ALTER TABLE MATERIA
    DROP COLUMN descripcion;
GO


/* ===========================================================================
   PARTE 3-9  Orden correcto para eliminar tablas (DROP)

   DOCUMENTACIÓN EXIGIDA POR LA GUÍA:
   ----------------------------------
   El motor impone el orden hijo → padre para mantener la INTEGRIDAD
   REFERENCIAL. No permite eliminar una tabla padre (p. ej. CARRERAS) si una
   tabla hija (p. ej. ESTUDIANTE) aún tiene una FK activa que apunta a ella.
   Se deben eliminar primero las tablas dependientes para romper el vínculo.

   Orden correcto de eliminación:
       1. INSCRIPCION  (depende de ESTUDIANTE y MATERIA)
       2. ESTUDIANTE   (depende de CARRERAS)
       3. MATERIA      (independiente)
       4. CARRERAS     (padre de ESTUDIANTE)

   Las siguientes sentencias están comentadas para conservar la base de datos
   y poder ejecutar la demostración de la Parte 3-10:

       DROP TABLE IF EXISTS INSCRIPCION;
       DROP TABLE IF EXISTS ESTUDIANTE;
       DROP TABLE IF EXISTS MATERIA;
       DROP TABLE IF EXISTS CARRERAS;
=========================================================================== */


/* ===========================================================================
   PARTE 3-10  Demostración de DELETE vs TRUNCATE

   DELETE
   ------
   - Borra filas una a una registrando cada eliminación en el log de
     transacciones. Admite cláusula WHERE para borrado parcial.
   - Compatible con tablas que tienen FK activas (valida integridad
     referencial en cada fila).
   - NO reinicia el contador IDENTITY.
   - Se puede revertir con ROLLBACK dentro de una transacción explícita.

   TRUNCATE
   --------
   - Operación estructural: libera las páginas de datos en bloque sin
     escanear fila a fila. Es mínima en el log y mucho más rápida.
   - REINICIA el contador IDENTITY a su valor semilla inicial.
   - SQL Server PROHÍBE TRUNCATE si la tabla está referenciada por una FK
     activa, porque el motor no puede validar integridad referencial sin
     revisar los registros uno a uno.
   - También puede revertirse con ROLLBACK dentro de una transacción
     explícita.
=========================================================================== */

-- Insertar datos base en CARRERAS y MATERIA
INSERT INTO CARRERAS (nombre, modalidad, duracion, creditos, semestre)
VALUES (N'Ingeniería en Sistemas', N'Presencial', 5, 200, 1);
GO

INSERT INTO MATERIA (codigo, nombre, creditos, semestre) VALUES
    (N'INF-101', N'Programación I',       4, 1),
    (N'INF-102', N'Estructuras de Datos', 4, 2),
    (N'INF-103', N'Bases de Datos I',     4, 3);
GO

-- Demostración 1: DELETE no reinicia IDENTITY
-- Desvincular temporalmente la FK de INSCRIPCION para posibilitar la limpieza de MATERIA
ALTER TABLE INSCRIPCION
    DROP CONSTRAINT FK_inscripcion_materia;
GO

DELETE FROM MATERIA;
GO

INSERT INTO MATERIA (codigo, nombre, creditos, semestre)
VALUES (N'INF-104', N'Cálculo I', 4, 4);
GO

-- CONSULTA A VISTA DEL SISTEMA: El id_materia continúa desde 4, demostrando que DELETE no resetea la semilla
SELECT id_materia, codigo, nombre FROM MATERIA;
GO

-- Demostración 2: TRUNCATE SÍ reinicia IDENTITY
TRUNCATE TABLE MATERIA;
GO

INSERT INTO MATERIA (codigo, nombre, creditos, semestre)
VALUES (N'INF-201', N'POO', 4, 5);
GO

-- CONSULTA A VISTA DEL SISTEMA: El id_materia vuelve a iniciar en 1 gracias al TRUNCATE
SELECT id_materia, codigo, nombre FROM MATERIA;
GO

-- Demostración 3: ROLLBACK revierte TRUNCATE exitosamente
BEGIN TRANSACTION;
    TRUNCATE TABLE MATERIA;
ROLLBACK TRANSACTION;

-- CONSULTA A VISTA DEL SISTEMA: Los datos persisten intactos tras el Rollback
SELECT * FROM MATERIA;
GO

-- Restaurar la clave foránea para salvaguardar la integridad del modelo relacional
ALTER TABLE INSCRIPCION
    ADD CONSTRAINT FK_inscripcion_materia FOREIGN KEY (id_materia)
        REFERENCES MATERIA (id_materia)
        ON DELETE NO ACTION
        ON UPDATE CASCADE;
GO

-- Limpieza y re-inserción final para dejar listos los registros del taller
TRUNCATE TABLE MATERIA;
GO

INSERT INTO MATERIA (codigo, nombre, creditos, semestre) VALUES
    (N'INF-101', N'Programación I',       4, 1),
    (N'INF-102', N'Estructuras de Datos', 4, 2),
    (N'INF-103', N'Bases de Datos I',     4, 3);
GO


/* ===========================================================================
   DATOS DE PRUEBA FINALES
=========================================================================== */

INSERT INTO ESTUDIANTE (carnet, nombre_completo, fecha_nacimiento, email, id_carrera)
VALUES (N'2022-00245', N'Jazmin Rocha', '2001-12-15', N'jazmin.rocha@uamv.edu.ni', 1);
GO

INSERT INTO INSCRIPCION (id_estudiante, id_materia, nota_final, periodo, anio)
VALUES (1, 1, 85.50, N'I', 2022);
GO


/* ===========================================================================
   VERIFICACIÓN FINAL POR METADATOS Y TABLAS
=========================================================================== */

-- CONSULTA A VISTA DEL SISTEMA: Mostrar catálogo completo de tablas y restricciones creadas
SELECT TABLE_NAME, CONSTRAINT_NAME, CONSTRAINT_TYPE
FROM   INFORMATION_SCHEMA.TABLE_CONSTRAINTS
ORDER  BY TABLE_NAME;
GO

-- CONSULTA A VISTA DEL SISTEMA: Mostrar metadatos de las columnas del esquema final
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH, IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME IN (N'CARRERAS', N'ESTUDIANTE', N'MATERIA', N'INSCRIPCION')
ORDER BY TABLE_NAME, ORDINAL_POSITION;
GO

-- Mostrar registros almacenados en las tablas
SELECT * FROM CARRERAS;
SELECT * FROM MATERIA;
SELECT * FROM ESTUDIANTE;
SELECT * FROM INSCRIPCION;
GO

SELECT * FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'ESTUDIANTE';
SELECT * FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'MATERIA';
SELECT * FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'CARRERAS';
SELECT * FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'INSCRIPCION';