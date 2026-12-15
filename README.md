# Ticketera Virtual

TP final de Taller de Programación I (FIUBA, 2c 2026). Plataforma de venta de entradas con salas de espera virtuales.

Consigna: https://hackmd.io/@7k6x0-lQSIe6vtz2KwjLAw/Hk_3ThVWMg

La idea de cómo organizar el proyecto está en [docs/propuesta.md](docs/propuesta.md).

## Cómo correrlo

Backend (requiere Elixir 1.20):

```
cd backend
mix test
```

Para probar la API de eventos desde IEx:

```
cd backend
iex -S mix
```

```elixir
attrs = %{name: "Recital", location: "Estadio", organizer: "ana"}
Ticketera.Events.create("recital-1", attrs)
Ticketera.Events.put_category("recital-1", "Campo", 15000, 100)
Ticketera.Events.fetch("recital-1")
```

Los eventos se guardan en memoria en esta etapa. Si se cae su proceso o se
reinicia la aplicación, su estado todavía no se recupera; la persistencia queda
pendiente.

## Integrantes

- Lorenzo Kwiatkowski (110239)
- Mary Alejandra Galindo Rodriguez (112070)
- Lorenzo Gebruers (110862)
- Diego Lavia (106978)
