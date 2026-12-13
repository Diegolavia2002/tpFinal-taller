# Decisiones de diseño

Registro de las decisiones del grupo y de las que faltan tomar. Cada decisión dice qué se decidió, por qué, quién la tomó y cuándo.

## Cómo usar este documento

- Cada decisión termina con una línea **Decidió:** con el nombre, la fecha y el commit o PR donde entró al código, si corresponde.
- Las decisiones anteriores a este documento toman como autor y fecha los del commit o PR donde se aplicaron.
- Una decisión tomada no se borra ni se reescribe. Si cambia, se agrega debajo una línea **Cambio:** con fecha, quién, qué cambió y por qué, y se anota también en el [historial](#historial-de-cambios) al final.
- Cuando se toma una decisión de la sección "A tomar", se mueve a "Tomadas" con su línea **Decidió:**.

## Tomadas

### Núcleo puro separado de los procesos

La lógica de negocio vive en módulos puros (`Inventory`, `Event`, `WaitingRoom`): structs y funciones que reciben un estado y devuelven el estado nuevo, sin procesos ni efectos. Los procesos OTP (GenServer, Supervisor, Registry) van a ser una capa aparte que guarda ese estado y serializa los mensajes.

Por qué: la lógica se testea sin levantar procesos y cada regla de la consigna queda en un solo lugar.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-11 · commit `88fa516`

### Errores esperables como `{:error, motivo}`, bugs con *let it crash*

Lo que puede pasar por culpa del usuario (pedir más entradas de las que hay, reservar con la venta cerrada) devuelve `{:error, motivo}`. Lo que solo puede pasar por un bug nuestro no se valida: el proceso se cae y lo reinicia el supervisor. Ejemplo: `Inventory.release/2` y `Inventory.sell/2` tienen guardas y fallan si se intenta liberar o vender más de lo reservado.

Por qué: no llenamos el código de validaciones para casos imposibles, y el supervisor ya se encarga de recuperar el proceso.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-11 · propuesta en `3caa2e4`, aplicada en `88fa516`

### Inventario: las disponibles se calculan

`Inventory` guarda solo la capacidad, las reservadas y las vendidas. Las disponibles se calculan como `capacidad - reservadas - vendidas`, así el invariante de la consigna (3.3) se cumple por construcción. Una reserva que pide más de lo disponible se rechaza entera: no hay reservas parciales.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-11 · commit `88fa516`

### Ciclo de vida del evento

`Event` pasa por `:draft -> :on_sale -> :ended`, y puede cancelarse desde `:draft` o `:on_sale`. Las categorías (precio y capacidad) solo se editan en `:draft`, porque la consigna (3.2) no deja modificarlas una vez abierta la venta. `Event.release/3` funciona en cualquier estado, para poder liberar reservas al cancelar o finalizar el evento.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-12 · PR #2

### Precios enteros, y se permite precio 0

El precio de una categoría es un entero mayor o igual a 0 (`Event`). La consigna no menciona entradas gratuitas, pero no hay motivo para prohibirlas.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-12 · PR #2

### Las entradas de precio 0 no pasan por el pago simulado

Confirmar una reserva de precio 0 genera las entradas directamente, sin pasar por el pago simulado, así que no existe el caso de pago rechazado. Para el resto, la consigna (3.4) pide contemplar pagos exitosos y rechazados.

Por qué: no tiene sentido simular el cobro de $0, y un rechazo en ese caso no representa nada real.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

### Sala de espera: cola + conjunto

`WaitingRoom` guarda una cola de Erlang (`:queue`) para el orden FIFO y un `MapSet` para saber rápido si un usuario ya está en la cola (la consigna, 3.5, no deja que nadie ocupe dos posiciones). Admite usuarios en lotes: como mucho `batch_size`, y nunca más que los lugares libres que le pase quien la llama.

**Decidió:** Lorenzo Gebruers · 2026-12-12 · PR #1

### Los módulos del núcleo no conocen a los usuarios

`WaitingRoom` y `Reservation` reciben un `user_id` y nada más. No saben de roles, permisos ni de cómo se identifica alguien. Eso se resuelve en el borde (conexión WebSocket o proceso del evento), antes de llamar al núcleo. El contrato que tiene que cumplir el `user_id` está en [su propia sección](#identificador-de-usuario-user_id).

Por qué: así el núcleo se puede construir y testear sin esperar al manejo de usuarios.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

### Reservas: una reserva y la colección, en módulos separados

`Reservation` modela una sola reserva: de quién es, de qué evento y categoría, cuántas entradas, cuándo vence y en qué estado está (`:active`, `:confirmed`, `:cancelled` o `:expired`). Un módulo puro aparte, `Reservations`, guarda las reservas de un evento, hace cumplir la regla de la consigna (3.3) de como máximo una reserva activa por usuario y por evento, y encuentra las vencidas.

`Reservation` no toca el inventario ni sabe del pago: el proceso del evento hace `Event.reserve` y crea la reserva, y si el pago sale bien (o el precio es 0) la confirma. Si el pago se rechaza, la reserva sigue activa hasta vencer o cancelarse (3.4).

Por qué: la regla se testea sin procesos y `Event` no mezcla categorías, ciclo de vida y reservas.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

### El tiempo en el núcleo es un entero en milisegundos

Las funciones que dependen del tiempo reciben `now` como argumento, en milisegundos del reloj monotónico (`System.monotonic_time(:millisecond)`). El vencimiento de una reserva (`expires_at`) también es un entero en milisegundos.

Por qué: los tests usan valores fijos (`now = 0`, `now = 1000`) sin depender del reloj, y encaja con `Process.send_after`, que trabaja en milisegundos. El reloj monotónico no sirve para fechas que sobrevivan un reinicio, pero las reservas son temporales y la consigna (4.3) permite reiniciarlas.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

### El vencimiento de una reserva se calcula y además se marca

Una reserva está vencida si `now >= expires_at`, aunque su estado siga siendo `:active`. Confirmar o cancelar chequea eso primero. Además, cuando dispara el timer, el proceso del evento la pasa a `:expired` y libera las entradas en el inventario.

Por qué: cubre la carrera entre el timer y una confirmación que llega justo antes que el mensaje del timer. Sin el cálculo, esa confirmación compraría una reserva ya vencida.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

## Identificador de usuario (`user_id`)

Lo usan `WaitingRoom` (para el orden y para evitar duplicados en la cola) y `Reservation` (para saber de quién es cada reserva y permitir una sola activa por usuario y por evento). Quien implemente la identificación de usuarios tiene que entregar un `user_id` que cumpla esto:

- **Es un string no vacío.** Es lo que ya usan los tests de `WaitingRoom` y el campo `organizer` de `Event`.
- **Es único por usuario.** Dos personas nunca comparten `user_id`.
- **Es estable.** El mismo usuario tiene el mismo `user_id` al reconectarse y en todos los eventos. La consigna (3.5 y 3.6) pide que una reconexión no le cambie la posición en la cola ni le duplique la habilitación, y eso solo funciona si el id no cambia.
- **Se compara por igualdad.** El núcleo solo hace `==` y lo usa como clave de `MapSet` y `Map`. No le importa su formato interno.
- **Lo asigna el servidor, no el cliente.** El cliente se identifica (con el mecanismo que definamos) y el servidor resuelve su `user_id` y su rol. El núcleo nunca recibe un id que no haya validado el servidor.
- **Se persiste.** La consigna (4.3) pide conservar los usuarios frente a un reinicio, y las compras quedan asociadas a ese id.

El rol (organizador o comprador) no forma parte del `user_id`: lo consulta el borde para validar permisos.

**Decidió:** Lorenzo Kwiatkowski · 2026-12-13

## A tomar

### Protocolo WebSocket

Hay que definirlo entre todos antes de arrancar el front y el simulador, porque los dos usan el mismo protocolo (consigna, 6). Es un entregable: hay que documentarlo. La consigna no impone formato. Falta decidir:

- [ ] Formato de los mensajes (por ejemplo, JSON con un campo `type`).
- [ ] Cómo se identifica el usuario al conectarse y cómo el servidor obtiene su `user_id` y su rol.
- [ ] Mensajes del cliente al servidor: entrar a la sala, salir, reservar, confirmar, cancelar, y las acciones del organizador.
- [ ] Mensajes del servidor al cliente: las notificaciones obligatorias (3.6: disponibilidad, posición en la cola, habilitación, expiración de reserva, compra confirmada, agotamiento, cancelación del evento) y los datos del panel del organizador (3.7).
- [ ] Reconexión: cómo recupera el usuario su posición, su habilitación y su reserva.
- [ ] Formato de los errores.
- [ ] Si agrupamos las actualizaciones de disponibilidad y de posición (la consigna lo permite).

### Otras

- [ ] Persistencia: qué tecnología usamos. La consigna deja elegir.
- [ ] Qué pasa con las reservas activas y las salas de espera si se cae un proceso o se reinicia la app (consigna, 4.3).
- [ ] Quién lleva la cuenta de los usuarios habilitados. `WaitingRoom.admit/2` saca de la cola a los admitidos, así que un usuario habilitado puede volver a hacer `join`. Otra pieza tiene que impedirlo y controlar que solo reserven los habilitados (3.5).
- [ ] `WaitingRoom.position/2` y `leave/2` recorren la cola entera. Con 10.000 usuarios puede pesar: decidir si se optimiza o se documenta como limitación.

## Historial de cambios

Cambios sobre decisiones ya tomadas, del más nuevo al más viejo. Formato: fecha · quién · decisión · qué cambió y por qué.

Todavía no hubo cambios.
