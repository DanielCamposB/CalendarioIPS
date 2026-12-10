# Calendario IPS

Calendario de asistencia presencial para el equipo IPS. Permite registrar colaboradores con sus días fijos en la oficina y los días que no pueden ir, y muestra en un calendario quién asiste cada día según los puestos disponibles.

## Funciones

- **Colaboradores:** días fijos (L–V), días que no puede ir, meta de días al mes y fechas sin disponibilidad (vacaciones, permisos).
- **Calendario:** vista mensual de lunes a viernes con ocupación de puestos, alerta de sobrecupo y feriados.
- **Autoasignar mes:** reparte los puestos libres entre el equipo respetando días fijos, restricciones y metas.
- **Resumen anual:** días presenciales por colaborador y mes.
- **Exportar a Excel:** hojas "Por día" (Puesto 1…N), una por mes con X en los días que asiste, y un resumen.

## Uso

Abre `asistencia.html` en el navegador, o levántalo en localhost con Node:

```bash
node .claude/server.js
```

y entra a http://localhost:5173. Los datos se guardan solo en ese navegador.
