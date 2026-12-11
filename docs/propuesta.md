# Propuesta inicial

Primera idea de cómo organizar el proyecto.

## Qué hay que hacer

- Backend en Elixir + Cowboy, con toda la lógica.
- Frontend en React: vista de comprador y panel del organizador.
- Persistencia: usuarios, eventos, compras y entradas tienen que sobrevivir a un reinicio.
- Simulador de usuarios con conexiones WebSocket reales (100, 1.000 y 10.000).
- Tests, documentación e informe.

## Estructura del repo

```
backend/     proyecto Mix (Elixir + Cowboy)
frontend/    app React
simulator/   proyecto Mix aparte para el simulador
docs/        protocolo, arquitectura, decisiones e informe
```

## Componentes del sistema

- Protocolo WebSocket: los mensajes entre cliente y servidor. Lo usan el front, el back y el simulador, así que lo definimos primero entre todos.
- Lógica del backend: eventos, reservas, sala de espera y procesos.
- Servidor WebSocket con Cowboy.
- Persistencia.
- Frontend.
- Simulador e informe.

Con el protocolo definido, el front y el simulador pueden arrancar sin esperar al back.

## A decidir

- Qué usamos para la persistencia. La consigna deja elegir.
- Qué pasa con las reservas activas y la sala de espera si se cae un proceso o se reinicia la app. La consigna pide definirlo y documentarlo.
- Cómo identificamos a los usuarios. Puede ser un login simplificado, pero el servidor tiene que saber quién es cada uno y qué puede hacer.
- Validaciones en el front: propongo que bloquee valores imposibles (cantidades negativas, campos vacíos) y que el back valide todo igual.
- Manejo de errores: propongo que los errores del usuario (pedir más entradas de las que hay, reservar sin estar habilitado) se devuelvan como `{:error, motivo}`. Los casos que solo pueden pasar por un bug nuestro no se chequean: el proceso se cae y lo reinicia el supervisor (*let it crash*). Así no llenamos el código de validaciones para casos imposibles.
