# Reglas de la empresa

Reglas fijas que no se negocian en cada HU: el PO no las olvida, el TL las revisa, desarrollo las implementa y QA las prueba.
Todas las skills leen este archivo. Si una HU choca con una regla, la duda vuelve al PO; no se resuelve en el código.

## R1. No revelar a externos quién es alumno

Una pantalla o respuesta pública (sin sesión) nunca permite saber si una persona es alumno. Si no, alguien puede probar documentos o teléfonos uno por uno y armar la lista de alumnos.

1. **Misma respuesta para todos:** mismo texto, mismo código de estado y tiempo parecido, exista o no la persona.
2. **Validar formato, no existencia** sin sesión.
3. **Límites:** toda ruta pública que reciba datos de personas tiene límite por minuto.
4. **También después de la acción:** en un ambiente de pruebas donde la acción no tiene costo ni efecto real, una respuesta distinta después de la acción revela lo mismo.

**Por rol:**
- **PO:** ningún criterio de una pantalla pública dice "ya existe" o "ya eres alumno".
- **TL:** un mensaje o código de estado distinto según exista la persona es `bloqueante`.
- **Desarrollo:** los errores públicos son genéricos.
- **QA:** prueba la misma pantalla con un alumno y con alguien inexistente: texto, estado y tiempo iguales. Para el tiempo, repite cada caso al menos 10 veces y compara las medianas.
