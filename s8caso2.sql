-- FUNCION PARA OBTENER AGENCIA
CREATE OR REPLACE FUNCTION FN_OBTENER_AGENCIA(p_huesped NUMBER) RETURN VARCHAR2 IS
  v_agencia_nombre VARCHAR2(35);
BEGIN
  SELECT a.NOM_AGENCIA
  INTO v_agencia_nombre
  FROM HUESPED h
  LEFT JOIN AGENCIA a ON h.ID_AGENCIA = a.ID_AGENCIA
  WHERE h.ID_HUESPED = p_huesped;

  IF v_agencia_nombre IS NULL THEN
    RETURN 'NO REGISTRA AGENCIA';
  ELSE
    RETURN v_agencia_nombre;
  END IF;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'NO REGISTRA AGENCIA';
  WHEN OTHERS THEN
    RETURN 'ERROR';
END;
/

-- FUNCION PARA OBTENER MONTO DE CONSUMOS
CREATE OR REPLACE FUNCTION FN_MONTO_CONSUMOS(p_huesped NUMBER) RETURN NUMBER IS
  v_consumo NUMBER := 0;
BEGIN
  SELECT NVL(SUM(MONTO),0)
  INTO v_consumo
  FROM CONSUMO
  WHERE ID_HUESPED = p_huesped;

  RETURN v_consumo;
EXCEPTION
  WHEN OTHERS THEN
    RETURN 0;
END;
/

-- PROCEDIMIENTO DE COBRANZA
CREATE OR REPLACE PROCEDURE SP_PROCESO_COBRANZA(p_fecha_salida DATE, p_valor_dolar NUMBER) IS
  CURSOR c_huespedes IS
    SELECT h.ID_HUESPED, h.NOM_HUESPED
    FROM HUESPED h
    JOIN RESERVA r ON h.ID_HUESPED = r.ID_HUESPED
    WHERE r.INGRESO + r.ESTADIA = p_fecha_salida;

  v_alojamiento NUMBER;
  v_consumos NUMBER;
  v_tours NUMBER;
  v_subtotal NUMBER;
  v_desc_agencia NUMBER;
  v_total NUMBER;
  v_agencia VARCHAR2(35);
BEGIN
  DELETE FROM DETALLE_DIARIO_HUESPEDES;

  FOR rec IN c_huespedes LOOP
    -- Calculo alojamiento
    SELECT NVL(SUM((h.VALOR_HABITACION + h.VALOR_MINIBAR) * r.ESTADIA),0)
    INTO v_alojamiento
    FROM DETALLE_RESERVA dr
    JOIN HABITACION h ON dr.ID_HABITACION = h.ID_HABITACION
    JOIN RESERVA r ON dr.ID_RESERVA = r.ID_RESERVA
    WHERE r.ID_HUESPED = rec.ID_HUESPED;

    -- Consumos
    v_consumos := FN_MONTO_CONSUMOS(rec.ID_HUESPED);

    -- Tours
    SELECT NVL(SUM(t.VALOR_TOUR * ht.NUM_PERSONAS),0)
    INTO v_tours
    FROM HUESPED_TOUR ht
    JOIN TOUR t ON ht.ID_TOUR = t.ID_TOUR
    WHERE ht.ID_HUESPED = rec.ID_HUESPED;

    -- Subtotal
    v_subtotal := v_alojamiento + v_consumos + v_tours;

    -- Agencia
    v_agencia := FN_OBTENER_AGENCIA(rec.ID_HUESPED);

    -- Descuento por agencia
    IF v_agencia = 'VIAJES ALBERTI' THEN
      v_desc_agencia := ROUND(v_subtotal * 0.12);
    ELSE
      v_desc_agencia := 0;
    END IF;

    -- Total
    v_total := v_subtotal - v_desc_agencia;

    -- Insertar resultados
    INSERT INTO DETALLE_DIARIO_HUESPEDES(
      ID_HUESPED, NOMBRE, AGENCIA, ALOJAMIENTO, CONSUMOS, TOURS, SUBTOTAL_PAGO, DESCUENTO_CONSUMOS, DESCUENTOS_AGENCIA, TOTAL
    )
    VALUES(
      rec.ID_HUESPED,
      rec.NOM_HUESPED,
      v_agencia,
      ROUND(v_alojamiento * p_valor_dolar),
      ROUND(v_consumos * p_valor_dolar),
      ROUND(v_tours * p_valor_dolar),
      ROUND(v_subtotal * p_valor_dolar),
      0,
      ROUND(v_desc_agencia * p_valor_dolar),
      ROUND(v_total * p_valor_dolar)
    );

  END LOOP;
END;
/

-- Ejecutar procedimiento
BEGIN
  SP_PROCESO_COBRANZA(TO_DATE('18-08-2021','DD-MM-YYYY'), 915);
END;
/

-- Consultar resultados
SELECT * FROM DETALLE_DIARIO_HUESPEDES;