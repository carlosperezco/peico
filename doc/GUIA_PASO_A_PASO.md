# Peico – Dynamic Systems Simulator: guía paso a paso

Esta guía explica, desde cero, cómo compilar, instalar, probar y publicar
Peico como paquete de GNU Octave. Está pensada para quien hace su primer
paquete. Los comandos con `>>` se escriben en la ventana de comandos de
Octave.

---

## 1. Qué es un paquete de Octave

Un paquete es una carpeta (normalmente comprimida en un `.tar.gz`) con una
estructura fija que el comando `pkg` sabe instalar:

```
DynamicsSim/              <- raíz del repositorio (el paquete)
├── DESCRIPTION           <- nombre, versión, autor, dependencias, licencia
├── COPYING               <- texto de la licencia (MIT)
├── NEWS                  <- cambios de cada versión (lo muestra "news peico")
├── INDEX                 <- lista de funciones por categoría (para la web)
├── README.md             <- presentación en GitHub
├── inst/                 <- código Octave (.m): se copia tal cual al instalar
│   ├── peico.m           <- editor gráfico
│   ├── peico_sim.m ...   <- API pública
│   ├── peico_lib_*.m     <- librerías de bloques
│   └── private/          <- funciones internas del editor
├── src/                  <- código C++: "pkg install" ejecuta "make" aquí
│   ├── Makefile
│   ├── __peico_sim__.cc  <- pasarela Octave <-> motor (único archivo con Octave)
│   ├── engine/           <- motor de simulación en C++ puro
│   └── test/             <- pruebas del motor sin Octave
├── doc/                  <- documentación (se copia al instalar)
└── tools/                <- utilidades de desarrollo (no se instalan)
```

Cuando ejecutas `pkg install`, Octave:

1. descomprime el archivo;
2. lee `DESCRIPTION` y verifica las dependencias (`octave >= 7.1.0`);
3. entra en `src/` y ejecuta `make`, que llama a `mkoctfile` (el compilador
   de Octave) y produce `__peico_sim__.oct`;
4. copia los `.m` de `inst/`, el `.oct` y la carpeta `doc/` a su carpeta de
   paquetes;
5. a partir de ahí, `pkg load peico` agrega todo al *path*.

## 2. Requisitos

* **Octave 7.1 o posterior.** Recomiendo la última versión estable. Puedes
  ver la tuya con `>> version`.
* **Un compilador de C++.** En Windows el instalador oficial de Octave ya
  incluye uno (MinGW) junto con `make`, `tar` y `gzip`; no hay que instalar
  nada más. Compruébalo con:

  ```
  >> mkoctfile --version
  ```

  En Linux instala el paquete de desarrollo de Octave
  (`sudo apt install liboctave-dev` en Debian/Ubuntu).

Peico no usa ninguna otra librería: el motor solo usa la biblioteca
estándar de C y la interfaz usa los gráficos de Octave (Qt), que ya vienen
con Octave.

## 3. Primera prueba sin instalar (modo desarrollo)

Mientras desarrollas es más cómodo no instalar el paquete cada vez:

```
>> run ("D:/ProyectosSW/DynamicsSim/tools/peico_dev_setup.m")
peico: compiling the engine...
peico: engine compiled.
peico 0.1.0 ready (development copy in D:/ProyectosSW/DynamicsSim)
>> peico_example ("pid")
```

El script compila el motor solo si cambió algún archivo C++ y agrega
`inst/` y `src/` al *path*. Si modificas código C++, vuelve a ejecutarlo.
Si modificas un `.m`, no hace falta nada: Octave lo recarga solo.

Si el compilador da un error, copia el mensaje completo: la primera línea
con `error:` indica archivo y línea.

## 4. Probar

### 4.1 El motor, sin Octave (opcional)

En una terminal con `make` y `g++` (en Windows, la consola de MSYS que trae
Octave, o desde Octave con `system`):

```
>> cd D:/ProyectosSW/DynamicsSim/src
>> system ("make test-engine")
```

Ejecuta 20 pruebas que comparan el motor con soluciones analíticas
(integrador, sistema de primer orden, oscilador, lazo PID, sistema híbrido,
vectores, lazo algebraico, dimensiones, y los dos ejemplos).

### 4.2 Las pruebas de Octave

Las funciones tienen pruebas internas (líneas que empiezan con `%!`).
Se ejecutan con `test`:

Todas de una vez (con el paquete cargado o tras `peico_dev_setup`):

```
>> run ("D:/ProyectosSW/DynamicsSim/tools/peico_run_tests.m")
peico_libraries  2 of 2 tests passed
peico_sim        4 of 4 tests passed
...
peico: all tests passed
```

Una sola: `>> test peico_sim`. La prueba de `peico_libraries` compila
cada bloque de cada librería con sus valores por defecto y comprueba que
el *kernel* C++ que usa existe; si agregas bloques, te avisa de errores.

Nota: esa prueba define en el workspace base las variables `A`, `B`, `C`,
`K` y `L` (las necesitan los bloques Observador y Realimentación de
estado).

### 4.3 El editor

```
>> peico                       % editor vacío
>> peico_example ("pid")       % ejemplo PID
>> peico_example ("observer")  % estimador de estado y controlador
>> peico_example ("discrete")  % control digital (solver discreto)
```

* Agregar un bloque: doble clic en la lista de la izquierda.
* Mover: arrastrar el bloque.
* Conectar: arrastrar desde una salida (triángulo relleno, lado derecho)
  hasta una entrada (lado izquierdo) de otro bloque. Soltar sobre el bloque
  también conecta a su primera entrada libre.
* Ramificar una señal: arrastrar empezando sobre un enlace existente.
* Reconectar: arrastrar el extremo de un enlace desde su entrada.
* Parámetros: doble clic en el bloque. Puedes usar variables: se definen
  en *Editar > Variables del modelo*.
* Borrar: seleccionar y pulsar Supr.
* Desplazar la vista: arrastrar sobre el fondo. Zoom: rueda del ratón.
* **F6** verifica dimensiones y lazos algebraicos (los anchos de las
  señales vectoriales aparecen sobre los enlaces). **F5** simula.
* Idioma: menú *Idioma / Language / Lingua*.

## 5. Instalar como paquete (como lo hará cualquier usuario)

1. Crea el archivo del paquete:

   ```
   >> run ("D:/ProyectosSW/DynamicsSim/tools/peico_make_release.m")
   Created D:/ProyectosSW/peico-0.1.0.tar.gz
   sha256: 3f5a...
   ```

2. Instálalo y cárgalo:

   ```
   >> pkg install D:/ProyectosSW/peico-0.1.0.tar.gz
   >> pkg load peico
   >> peico
   ```

   Si quieres ver todo lo que hace `pkg`: `pkg install -verbose ...`.

3. Otros comandos útiles:

   ```
   >> pkg list                 % paquetes instalados
   >> pkg describe -verbose peico
   >> news peico
   >> pkg uninstall peico      % antes de instalar una versión nueva
   ```

**Importante:** si ya usaste el modo desarrollo en la misma sesión, reinicia
Octave antes de instalar, para no mezclar las dos copias.

## 6. Publicar en GitHub

1. Crea el repositorio `peico` en <https://github.com/carlosperezco>
   (público, sin README porque ya lo tienes).
2. Desde la carpeta del proyecto (Git Bash o terminal):

   ```
   cd D:/ProyectosSW/DynamicsSim
   git init
   git add .
   git commit -m "Peico 0.1.0"
   git branch -M main
   git remote add origin https://github.com/carlosperezco/peico.git
   git push -u origin main
   ```

3. Crea la versión (*release*): en GitHub, *Releases > Draft a new release*,
   etiqueta `0.1.0`, título `Peico 0.1.0`, pega el contenido de `NEWS`.
   GitHub genera el archivo
   `https://github.com/carlosperezco/peico/archive/refs/tags/0.1.0.tar.gz`.
4. Calcula el sha256 de **ese** archivo (no del que creaste en el paso 5,
   porque GitHub lo comprime distinto). Descárgalo y en Octave:

   ```
   >> hash ("sha256", fileread ("peico-0.1.0.tar.gz"))
   ```

5. Comprueba que se instala desde la web en un Octave limpio:

   ```
   >> pkg install "https://github.com/carlosperezco/peico/archive/refs/tags/0.1.0.tar.gz"
   ```

## 6b. Integración continua (pruebas automáticas en GitHub)

El repositorio incluye `.github/workflows/test.yml`. Cada vez que hagas
`git push`, GitHub ejecuta automáticamente, sin que tengas que hacer nada:

1. las pruebas del motor C++;
2. `pkg install` y todas las pruebas en Octave 7, 8 y 9 (imágenes Docker
   oficiales de GNU Octave, en Linux).

Míralo en la pestaña *Actions* del repositorio: verde = todo bien; rojo =
abre el trabajo fallido y busca la primera línea con `error`. Es la mejor
forma de saber, antes de enviar al índice, que el paquete se instala en
máquinas que no son la tuya. Si alguna versión de la imagen ya no existe,
cambia el número en `test.yml` por uno de
<https://hub.docker.com/r/gnuoctave/octave/tags>.

## 7. Probar la publicación en el *sandbox*

**Requisitos:** no hay mínimo de estrellas, de usuarios ni de antigüedad de
la cuenta. Necesitas una cuenta de GitHub, un repositorio público con el
formato de paquete de Octave y un *release* descargable. Un *pull request*
pasa primero una revisión automática y luego lo aprueba a mano un miembro
de la organización "gnu-octave". El sandbox se reinicia periódicamente:
que desaparezca tu entrada no es un error.

El repositorio <https://github.com/gnu-octave/packages-sandbox> es una
copia del índice oficial para practicar; se borra periódicamente.

1. Haz un *fork* del sandbox con tu cuenta.
2. En tu fork crea el archivo `packages/peico.yaml`. Hay una plantilla lista
   en `tools/peico.yaml` de este proyecto: copia su contenido y pon el
   `sha256` del paso 6.4.
3. Abre un *pull request* hacia `gnu-octave/packages-sandbox`.
4. GitHub Actions revisa el archivo automáticamente (formato del YAML,
   descarga del archivo, sha256, instalación). Mira la pestaña *Checks* del
   *pull request*: si algo falla, el registro dice qué y dónde.

Reglas del formato que suelen fallar:

* sangría de 2 espacios, nunca tabuladores; un espacio después de `:`;
* cadenas entre comillas dobles;
* `description` con el estilo `>-`, máximo 160 caracteres y 80 por línea;
* `permalink` en minúsculas e igual al nombre del archivo: `"peico/"`;
* la primera y la última línea son `---`.

## 8. Publicar en el índice oficial

Cuando el sandbox funcione, repite el paso 7 en
<https://github.com/gnu-octave/packages> (mismo archivo
`packages/peico.yaml`). Un miembro de la organización "gnu-octave" revisa
y acepta el *pull request*. Después Peico aparece en
<https://gnu-octave.github.io/packages/> con las instrucciones de
instalación, que usan la URL del *release*:

```
>> pkg install "https://github.com/carlosperezco/peico/archive/refs/tags/0.1.0.tar.gz"
```

Para una versión nueva: cambia `Version` y `Date` en `DESCRIPTION`, agrega
la sección en `NEWS`, crea el *release* en GitHub y agrega la versión al
principio de la lista `versions` del YAML.

## 9. Agregar bloques o librerías

Ver `doc/ADDING_BLOCKS.md`. Resumen:

* **Solo Octave (sin recompilar):** crea `peico_lib_<nombre>.m` en
  cualquier carpeta del *path*. Cada bloque elige un *kernel* C++ existente
  (función de transferencia, espacio de estados, ganancia, ...) y le pasa
  sus parámetros. La librería `peico_lib_electronics.m` es un ejemplo
  completo hecho así.
* **Nuevo kernel C++:** archivo en `src/engine/`, una línea en
  `src/engine/peico_registry.cc`, y reinstalar.

## 10. Rendimiento

* El motor no reserva memoria durante la simulación, no copia señales
  (las entradas apuntan directamente a las salidas) y usa punteros a
  función en lugar de llamadas virtuales.
* El bloque *Octave function* llama a Octave en cada paso: es cómodo pero
  lento. Para producción conviene un kernel C++.
* Para una compilación más agresiva en tu máquina (no para distribuir):
  `make PEICO_CXXFLAGS="-O3 -march=native"` dentro de `src/`.
