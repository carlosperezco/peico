# Peico – Plan de pruebas antes del release

Marca cada casilla (`[x]`) cuando la prueba salga bien. Si algo falla, anota
qué hiciste, qué esperabas y el mensaje completo de error.

Versión de Octave probada: 8.4.0    Sistema: Windows    Fecha: 2026-12-09

## Fase 1 – Pruebas automáticas (copia de desarrollo)

- [x] Reiniciar Octave.
- [x] `run ("D:/ProyectosSW/DynamicsSim/tools/peico_dev_setup.m")` compila sin errores.
- [x] `run ("D:/ProyectosSW/DynamicsSim/tools/peico_run_tests.m")` termina con `all tests passed`.

## Fase 2 – Instalación como usuario

- [ ] `run ("D:/ProyectosSW/DynamicsSim/tools/peico_make_release.m")` crea `D:/ProyectosSW/peico-0.1.0.tar.gz`.
- [ ] Reiniciar Octave (sin `peico_dev_setup`).
- [ ] `pkg install -verbose D:/ProyectosSW/peico-0.1.0.tar.gz` sin errores.
- [ ] `pkg load peico`
- [ ] `peico_run_tests.m` pasa con el paquete instalado.
- [ ] `help peico`, `help peico_sim` y `news peico` muestran texto.
- [ ] `pkg uninstall peico` (al terminar).

## Fase 3 – Editor (uso manual)

Modelo nuevo
- [ ] `peico` abre una ventana vacía; el título dice "Peico – Dynamic Systems Simulator".
- [ ] Doble clic en un bloque de la librería lo agrega; el botón "Agregar bloque" también.
- [ ] Mover bloques arrastrándolos.
- [ ] Conectar: arrastrar desde una salida hasta una entrada.
- [ ] Soltar un enlace sobre un bloque lo conecta a su primera entrada libre.
- [ ] Ramificar: arrastrar desde un enlace existente crea otro enlace desde la misma salida.
- [ ] Reconectar: arrastrar el extremo de un enlace desde su entrada.
- [ ] Una entrada ocupada no acepta un segundo enlace (mensaje en la barra de estado).
- [ ] Seleccionar y borrar (Supr) un bloque y un enlace.

Parámetros
- [ ] Doble clic abre el diálogo; cambiar un valor y aceptar.
- [ ] Un valor inválido (por ejemplo `[1 2` o `abc`) da un error claro.
- [ ] Usar una variable definida en Editar > Variables del modelo.
- [ ] Renombrar; un nombre repetido se rechaza.
- [ ] Sum con signos `+-+` muestra tres entradas; Mux con 3 entradas también.

Vista e idioma
- [ ] Zoom con la rueda, `+` y `-`; Inicio ajusta a la ventana.
- [ ] Desplazar arrastrando el fondo (y con el botón derecho).
- [ ] Cambiar a English, Español e Italiano: menús y textos cambian y el modelo se conserva.

Archivos
- [ ] Guardar (Ctrl+S) y Guardar como; el título muestra `*` cuando hay cambios.
- [ ] Cerrar y Abrir el archivo `.peico`: el modelo vuelve igual.
- [ ] Cerrar con cambios sin guardar pregunta (Sí / No / Cancelar).
- [ ] Archivo > Copiar modelo al workspace crea `peico_model`.

Verificación y simulación
- [ ] F6 en un modelo correcto: mensaje "Modelo correcto"; los anchos de los vectores aparecen sobre los enlaces.
- [ ] Lazo algebraico (Sum → Gain → Sum): F6 da el error y resalta un bloque del lazo.
- [ ] Sumar un vector de 2 y uno de 3: error de dimensiones.
- [ ] Una entrada sin conectar: error que nombra el bloque.
- [ ] F5 ejecuta; To Plot abre una figura; To Workspace crea la variable.
- [x] To Plot con 2 entradas, `labels` y `ylabel`: una figura, leyenda con esos nombres.
- [x] To Plot con señal discreta y `style` en `auto`: se dibuja en escalera.
- [ ] Simulación > Configuración: probar rk45, rk23, rk4, heun, euler.
- [ ] Solver `discrete` en un modelo solo con bloques discretos.
- [ ] Un bloque discreto con Ts que no es múltiplo del paso fijo: error claro.
- [ ] Simulación larga (tiempo final 1e5, rk4, paso 1e-4) y detenerla con Ctrl-C en la consola.

Bloques
- [ ] Una muestra de cada librería: Fuentes, Matemáticas, Continuo, Discreto, Sumideros, Control, Electrónica, Usuario.
- [ ] Octave function con `@(t, u) [u; sin(t)]` y ancho 2.
- [ ] From workspace leyendo la variable de un To Workspace anterior.
- [ ] Ruido gaussiano: misma semilla da la misma señal.

Ejemplos
- [x] `peico_example ("pid")`: F5 muestra la respuesta; existen `y_pid` y `u_pid`.
- [x] `peico_example ("observer")`: F5 muestra estados reales y estimados que convergen.
- [x] `peico_example ("discrete")`: F5 muestra escaleras; existen `y_dig` y `u_dig`.

## Fase 4 – Validación numérica

- [x] `pkg install -forge control` (una sola vez).
- [x] `run ("D:/ProyectosSW/DynamicsSim/tools/peico_validate.m")`: todas las comprobaciones en PASS.

  Resultado 2026-12-09 (Octave 8.4.0, Windows): 7 de 7, errores máximos
  entre 2e-16 y 3e-12 (paso fijo) y 6e-10 (rk45, rtol 1e-10).
  La primera corrida encontró un error real: Step y Pulse entregaban el
  valor posterior al salto en la última etapa del paso que termina en el
  salto (error h·Δu/6 con RK4). Corregido en el motor (límite por la
  izquierda en etapas intermedias) y cubierto por una prueba nueva en
  `src/test/test_engine.cc`. Los casos con entradas discontinuas se
  comparan con `c2d(..., "zoh")` en vez de `lsim`, que interpola la
  entrada linealmente.
- [ ] Revisar a mano al menos una gráfica contra el resultado esperado.

## Fase 5 – Otras versiones y sistemas

- [x] Repositorio en GitHub con `push`; pestaña Actions en verde (motor + Octave 7.1, 8.4, 9.4 y 11.3).
- [ ] Opcional: probar con Octave 7.x en Windows, o subir `Depends` en `DESCRIPTION` a la versión mínima probada.

## Antes de crear el release

- [ ] Correo de contacto en `DESCRIPTION` y `tools/peico.yaml`.
- [ ] `Date` actualizada en `DESCRIPTION`; `NEWS` al día.
- [ ] README revisado con tus palabras.
- [ ] Imagen social subida en GitHub (Settings > General > Social preview, `doc/social.png`).
