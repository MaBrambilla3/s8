-- borrar tablas si existen para evitar conflictos
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE TOTAL_CONSUMOS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE REG_ERRORES';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- crear tabla para total de consumos
CREATE TABLE TOTAL_CONSUMOS (
  ID_HUESPED NUMBER(6) PRIMARY KEY,
  MONTO_CONSUMOS NUMBER(10)
);

-- crear tabla para registro de errores
CREATE TABLE REG_ERRORES (
  ID_ERROR NUMBER PRIMARY KEY,
  NOMSUBPROGRAMA VARCHAR2(200),
  MSG_ERROR VARCHAR2(300)
);

-- secuencias para errores y otros
BEGIN
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SQ_ERROR START WITH 1 INCREMENT BY 1';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- funcion para obtener agencia de un huesped
CREATE OR REPLACE FUNCTION FN_OBTENER_AGENCIA(p_id_huesped NUMBER)
RETURN VARCHAR2
IS
  v_agencia VARCHAR2(35);
BEGIN
  SELECT NVL(a.nom_agencia,'NO REGISTRA AGENCIA')
  INTO v_agencia
  FROM huesped h
  LEFT JOIN agencia a ON h.id_agencia = a.id_agencia
  WHERE h.id_huesped = p_id_huesped;

  RETURN v_agencia;
EXCEPTION
  WHEN NO_DATA_FOUND THEN RETURN 'NO REGISTRA AGENCIA';
  WHEN OTHERS THEN
    INSERT INTO REG_ERRORES (ID_ERROR, NOMSUBPROGRAMA, MSG_ERROR)
    VALUES (SQ_ERROR.NEXTVAL,'FN_OBTENER_AGENCIA',SQLERRM);
    RETURN 'ERROR';
END;
/
-- funcion para calcular monto de consumos de un huesped
CREATE OR REPLACE FUNCTION FN_MONTO_CONSUMOS(p_id_huesped NUMBER)
RETURN NUMBER
IS
  v_monto NUMBER(10);
BEGIN
  SELECT NVL(SUM(monto),0)
  INTO v_monto
  FROM consumo
  WHERE id_huesped = p_id_huesped;

  RETURN v_monto;
EXCEPTION
  WHEN OTHERS THEN
    INSERT INTO REG_ERRORES (ID_ERROR, NOMSUBPROGRAMA, MSG_ERROR)
    VALUES (SQ_ERROR.NEXTVAL,'FN_MONTO_CONSUMOS',SQLERRM);
    RETURN 0;
END;
/
-- procedimiento principal de cobranza
CREATE OR REPLACE PROCEDURE SP_PROCESO_COBRANZA
IS
  v_consumos NUMBER;
  v_id_huesped NUMBER;
BEGIN
  FOR rec IN (SELECT id_huesped FROM huesped) LOOP
    v_id_huesped := rec.id_huesped;

    -- calcular consumos usando la funcion
    v_consumos := FN_MONTO_CONSUMOS(v_id_huesped);

    -- actualizar o insertar en tabla total consumos
    MERGE INTO TOTAL_CONSUMOS tc
    USING dual
    ON (tc.id_huesped = v_id_huesped)
    WHEN MATCHED THEN
      UPDATE SET monto_consumos = v_consumos
    WHEN NOT MATCHED THEN
      INSERT (id_huesped, monto_consumos)
      VALUES (v_id_huesped, v_consumos);
  END LOOP;
END;
/
-- trigger para actualizar total consumos al insertar o actualizar un consumo
CREATE OR REPLACE TRIGGER TRG_ACTUALIZA_TOTAL_CONSUMOS
AFTER INSERT OR UPDATE ON consumo
FOR EACH ROW
BEGIN
  DECLARE
    v_total NUMBER;
  BEGIN
    SELECT NVL(SUM(monto),0)
    INTO v_total
    FROM consumo
    WHERE id_huesped = :NEW.id_huesped;

    MERGE INTO TOTAL_CONSUMOS tc
    USING dual
    ON (tc.id_huesped = :NEW.id_huesped)
    WHEN MATCHED THEN
      UPDATE SET monto_consumos = v_total
    WHEN NOT MATCHED THEN
      INSERT (id_huesped, monto_consumos)
      VALUES (:NEW.id_huesped, v_total);
  END;
END;
/