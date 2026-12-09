## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{s} =} peico_tr (@var{key}, @dots{})
## @deftypefnx {} {@var{s} =} peico_tr (@{@var{en}, @var{es}, @var{it}@})
## Translate a text of the Peico interface to the current language.
##
## With a @var{key} the text is taken from the internal dictionary and
## formatted with @code{sprintf} using the extra arguments.  With a cell
## @code{@{english, spanish, italian@}} (as used by block libraries) the
## element of the current language is returned; missing translations fall
## back to English.  A plain string is returned unchanged.
## @seealso{peico_lang}
## @end deftypefn

function s = peico_tr (key, varargin)

  persistent D;
  if (isempty (D))
    D = dictionary ();
  endif

  idx = find (strcmp (peico_lang (), {"en", "es", "it"}));

  if (iscell (key))
    s = pick (key, idx);
    return;
  elseif (! ischar (key))
    s = num2str (key);
    return;
  endif

  if (isfield (D, key))
    s = pick (D.(key), idx);
  else
    s = key;
  endif
  if (! isempty (varargin))
    s = sprintf (s, varargin{:});
  endif

endfunction

function s = pick (c, idx)
  if (isempty (c))
    s = "";
  elseif (numel (c) >= idx && ! isempty (c{idx}))
    s = c{idx};
  else
    s = c{1};
  endif
endfunction

function D = dictionary ()
  ## key, English, Spanish, Italian
  T = {
  "menu_file",      "File",              "Archivo",            "File"
  "menu_new",       "New",               "Nuevo",              "Nuovo"
  "menu_open",      "Open...",           "Abrir...",           "Apri..."
  "menu_save",      "Save",              "Guardar",            "Salva"
  "menu_saveas",    "Save as...",        "Guardar como...",    "Salva come..."
  "menu_examples",  "Examples",          "Ejemplos",           "Esempi"
  "ex_pid",         "PID controller",    "Controlador PID",    "Controllore PID"
  "ex_discrete",    "Digital control (discrete)", "Control digital (discreto)", ...
                    "Controllo digitale (discreto)"
  "ex_observer",    "State observer and controller", ...
                    "Estimador de estado y controlador", ...
                    "Osservatore di stato e controllore"
  "menu_export",    "Copy model to workspace", "Copiar modelo al workspace", ...
                    "Copia modello nel workspace"
  "menu_close",     "Close",             "Cerrar",             "Chiudi"
  "menu_edit",      "Edit",              "Editar",             "Modifica"
  "menu_delete",    "Delete (Del)",      "Borrar (Supr)",      "Elimina (Canc)"
  "menu_rename",    "Rename block...",   "Renombrar bloque...", "Rinomina blocco..."
  "menu_params",    "Block parameters... (double click)", ...
                    "Parámetros del bloque... (doble clic)", ...
                    "Parametri del blocco... (doppio clic)"
  "menu_init",      "Model variables (init code)...", ...
                    "Variables del modelo (código inicial)...", ...
                    "Variabili del modello (codice iniziale)..."
  "menu_sim",       "Simulation",        "Simulación",         "Simulazione"
  "menu_run",       "Run (F5)",          "Ejecutar (F5)",      "Esegui (F5)"
  "menu_check",     "Check model (F6)",  "Verificar modelo (F6)", ...
                    "Verifica modello (F6)"
  "menu_settings",  "Settings...",       "Configuración...",   "Impostazioni..."
  "menu_view",      "View",              "Ver",                "Vista"
  "menu_zoomin",    "Zoom in (+)",       "Acercar (+)",        "Ingrandisci (+)"
  "menu_zoomout",   "Zoom out (-)",      "Alejar (-)",         "Riduci (-)"
  "menu_fit",       "Fit to window (Home)", "Ajustar a la ventana (Inicio)", ...
                    "Adatta alla finestra (Home)"
  "menu_lang",      "Language",          "Idioma",             "Lingua"
  "menu_help",      "Help",              "Ayuda",              "Aiuto"
  "menu_guide",     "How to use the editor", "Cómo usar el editor", ...
                    "Come usare l'editor"
  "menu_addlib",    "How to add blocks and libraries", ...
                    "Cómo agregar bloques y librerías", ...
                    "Come aggiungere blocchi e librerie"
  "addlib_text",    "A library is a file peico_lib_<name>.m on the Octave path that returns a struct with the fields id, label, order, color and blocks.\nEach block is created with peico_block_def (type, ...) and maps its parameters to an existing C++ kernel, or to a new kernel written in src/engine and registered in peico_registry.cc.\nThe complete guide, with examples, is in:\n%s", ...
                    "Una librería es un archivo peico_lib_<nombre>.m en el path de Octave que devuelve una estructura con los campos id, label, order, color y blocks.\nCada bloque se crea con peico_block_def (tipo, ...) y asocia sus parámetros a un kernel de C++ existente, o a un kernel nuevo escrito en src/engine y registrado en peico_registry.cc.\nLa guía completa, con ejemplos, está en:\n%s", ...
                    "Una libreria è un file peico_lib_<nome>.m nel path di Octave che restituisce una struttura con i campi id, label, order, color e blocks.\nOgni blocco si crea con peico_block_def (tipo, ...) e associa i suoi parametri a un kernel C++ esistente, o a un nuovo kernel scritto in src/engine e registrato in peico_registry.cc.\nLa guida completa, con esempi, si trova in:\n%s"
  "btn_browser",    "Open in browser",   "Abrir en el navegador", "Apri nel browser"
  "btn_editor",     "Open in Octave editor", "Abrir en el editor de Octave", ...
                    "Apri nell'editor di Octave"
  "btn_close",      "Close",             "Cerrar",             "Chiudi"
  "menu_refresh",   "Reload libraries",  "Recargar librerías", "Ricarica librerie"
  "menu_about",     "About Peico",       "Acerca de Peico",    "Informazioni su Peico"
  "lib_title",      "Libraries",         "Librerías",          "Librerie"
  "btn_add",        "Add block",         "Agregar bloque",     "Aggiungi blocco"
  "st_ready",       "Ready. Double click a block of the library to add it.", ...
                    "Listo. Doble clic en un bloque de la librería para agregarlo.", ...
                    "Pronto. Doppio clic su un blocco della libreria per aggiungerlo."
  "st_running",     "Simulating...",     "Simulando...",       "Simulazione in corso..."
  "st_done",        "Simulation finished in %.3g s (%d blocks, %d states).", ...
                    "Simulación terminada en %.3g s (%d bloques, %d estados).", ...
                    "Simulazione terminata in %.3g s (%d blocchi, %d stati)."
  "st_check_ok",    "Model OK: %d blocks, %d continuous states, no algebraic loops, dimensions agree.", ...
                    "Modelo correcto: %d bloques, %d estados continuos, sin lazos algebraicos, dimensiones correctas.", ...
                    "Modello corretto: %d blocchi, %d stati continui, nessun anello algebrico, dimensioni corrette."
  "st_saved",       "Saved %s",          "Guardado %s",        "Salvato %s"
  "st_opened",      "Opened %s",         "Abierto %s",         "Aperto %s"
  "st_input_busy",  "That input is already connected. Delete its link first.", ...
                    "Esa entrada ya está conectada. Borre primero su enlace.", ...
                    "Quell'ingresso è già collegato. Elimina prima il suo collegamento."
  "st_link_hint",   "Release the mouse on an input port (or on a block).", ...
                    "Suelte el ratón sobre un puerto de entrada (o sobre un bloque).", ...
                    "Rilascia il mouse su una porta di ingresso (o su un blocco)."
  "st_added",       "Added %s. Drag it to place it; drag from an output (>) to an input to connect.", ...
                    "Agregado %s. Arrástrelo para ubicarlo; arrastre desde una salida (>) hasta una entrada para conectar.", ...
                    "Aggiunto %s. Trascinalo per posizionarlo; trascina da un'uscita (>) a un ingresso per collegare."
  "dlg_name",       "Block name",        "Nombre del bloque",  "Nome del blocco"
  "dlg_params",     "Parameters: %s",    "Parámetros: %s",     "Parametri: %s"
  "dlg_rename",     "Rename",            "Renombrar",          "Rinomina"
  "dlg_init",       "Model variables",   "Variables del modelo", "Variabili del modello"
  "dlg_init_prompt","Octave code run in the base workspace before every simulation (define gains, matrices, ...):", ...
                    "Código Octave que se ejecuta en el workspace base antes de cada simulación (defina ganancias, matrices, ...):", ...
                    "Codice Octave eseguito nel workspace base prima di ogni simulazione (definisci guadagni, matrici, ...):"
  "dlg_settings",   "Simulation settings", "Configuración de la simulación", ...
                    "Impostazioni della simulazione"
  "dlg_solver",     "Solver (approximation method for the continuous part):", ...
                    "Solver (método de aproximación de la parte continua):", ...
                    "Solutore (metodo di approssimazione della parte continua):"
  "s_tstop",        "Stop time [s]",     "Tiempo final [s]",   "Tempo finale [s]"
  "s_h",            "Step size (fixed-step solvers; initial step for variable-step, 0 = automatic)", ...
                    "Paso (solvers de paso fijo; paso inicial en paso variable, 0 = automático)", ...
                    "Passo (solutori a passo fisso; passo iniziale per passo variabile, 0 = automatico)"
  "s_rtol",         "Relative tolerance (variable step)", "Tolerancia relativa (paso variable)", ...
                    "Tolleranza relativa (passo variabile)"
  "s_atol",         "Absolute tolerance (variable step)", "Tolerancia absoluta (paso variable)", ...
                    "Tolleranza assoluta (passo variabile)"
  "s_hmax",         "Maximum step (0 = stop time / 200)", "Paso máximo (0 = tiempo final / 200)", ...
                    "Passo massimo (0 = tempo finale / 200)"
  "sv_rk45",        "rk45  - Dormand-Prince 5(4), variable step (recommended)", ...
                    "rk45  - Dormand-Prince 5(4), paso variable (recomendado)", ...
                    "rk45  - Dormand-Prince 5(4), passo variabile (consigliato)"
  "sv_rk23",        "rk23  - Bogacki-Shampine 3(2), variable step", ...
                    "rk23  - Bogacki-Shampine 3(2), paso variable", ...
                    "rk23  - Bogacki-Shampine 3(2), passo variabile"
  "sv_rk4",         "rk4   - classic Runge-Kutta, fixed step", ...
                    "rk4   - Runge-Kutta clásico, paso fijo", ...
                    "rk4   - Runge-Kutta classico, passo fisso"
  "sv_heun",        "heun  - Heun (trapezoidal RK2), fixed step", ...
                    "heun  - Heun (RK2 trapezoidal), paso fijo", ...
                    "heun  - Heun (RK2 trapezoidale), passo fisso"
  "sv_euler",       "euler - forward Euler, fixed step", ...
                    "euler - Euler explícito, paso fijo", ...
                    "euler - Eulero esplicito, passo fisso"
  "sv_discrete",    "discrete - only discrete blocks (no continuous states)", ...
                    "discrete - solo bloques discretos (sin estados continuos)", ...
                    "discrete - solo blocchi discreti (senza stati continui)"
  "q_save",         "Save changes to the model?", "¿Guardar los cambios del modelo?", ...
                    "Salvare le modifiche al modello?"
  "yes",            "Yes",               "Sí",                 "Sì"
  "no",             "No",                "No",                 "No"
  "cancel",         "Cancel",            "Cancelar",           "Annulla"
  "untitled",       "untitled",          "sin_titulo",         "senza_titolo"
  "err_title",      "Peico - error",     "Peico - error",      "Peico - errore"
  "err_value",      "Invalid value",     "Valor inválido",     "Valore non valido"
  "err_param",      "Block '%s', parameter '%s': %s", ...
                    "Bloque '%s', parámetro '%s': %s", ...
                    "Blocco '%s', parametro '%s': %s"
  "guide_text",     "Add: double click a block in the library list (or select it and press 'Add block').\nMove: drag the block.\nConnect: drag from an output port (>) on the right of a block to an input port on the left of another block. An output can feed several inputs.\nBranch: drag starting on an existing link.\nParameters: double click the block.\nDelete: select a block or link and press Del.\nPan: drag on an empty area. Zoom: mouse wheel or + / -.\nRun: F5. Check (dimensions and algebraic loops): F6.", ...
                    "Agregar: doble clic en un bloque de la lista de la librería (o selecciónelo y pulse 'Agregar bloque').\nMover: arrastre el bloque.\nConectar: arrastre desde un puerto de salida (>) a la derecha de un bloque hasta un puerto de entrada a la izquierda de otro bloque. Una salida puede alimentar varias entradas.\nRamificar: arrastre empezando sobre un enlace existente.\nParámetros: doble clic en el bloque.\nBorrar: seleccione un bloque o enlace y pulse Supr.\nDesplazar: arrastre sobre un área vacía. Zoom: rueda del ratón o + / -.\nEjecutar: F5. Verificar (dimensiones y lazos algebraicos): F6.", ...
                    "Aggiungere: doppio clic su un blocco nell'elenco della libreria (o selezionalo e premi 'Aggiungi blocco').\nSpostare: trascina il blocco.\nCollegare: trascina da una porta di uscita (>) a destra di un blocco fino a una porta di ingresso a sinistra di un altro blocco. Un'uscita può alimentare più ingressi.\nDiramare: trascina partendo da un collegamento esistente.\nParametri: doppio clic sul blocco.\nEliminare: seleziona un blocco o un collegamento e premi Canc.\nSpostare la vista: trascina su un'area vuota. Zoom: rotella del mouse o + / -.\nEseguire: F5. Verificare (dimensioni e anelli algebrici): F6."
  "about_text",     "Peico – Dynamic Systems Simulator %s\nBlock diagram simulation for GNU Octave.\n\nA project of DonatellaTech (https://donatellatech.com), released under the MIT license.\n\nThe name honours Peico, the civilizing hero of Tairona tradition who came from the sea and taught the people of Santa Marta, Colombia, to work gold, carve stone, farm the land and weave their clothes. It is a respectful tribute to the Tairona culture and to its heirs, the Kogui, Arhuaco, Wiwa and Kankuamo peoples; it does not claim ownership of their heritage or speak on their behalf, and the project is not affiliated with or endorsed by them.\n\nVoluntary donations: https://buymeacoffee.com/carlosnperezm\nA donation is not a payment for services: it gives no right to support, priority or any kind of affiliation.", ...
                    "Peico – Dynamic Systems Simulator %s\nSimulación con diagramas de bloques para GNU Octave.\n\nUn proyecto de DonatellaTech (https://donatellatech.com), publicado con licencia MIT.\n\nEl nombre honra a Peico, héroe civilizador de la tradición tairona llegado desde el mar, que enseñó a los pueblos de Santa Marta, Colombia, a trabajar el oro, tallar la piedra, cultivar la tierra y tejer sus prendas. Es un homenaje respetuoso a la cultura tairona y a sus pueblos herederos, los kogui, arhuaco, wiwa y kankuamo; no pretende apropiarse de su patrimonio ni hablar en su nombre, y el proyecto no está afiliado a ellos ni cuenta con su aval.\n\nDonaciones voluntarias: https://buymeacoffee.com/carlosnperezm\nUna donación no es un pago por servicios: no da derecho a soporte, prioridad ni ningún tipo de afiliación.", ...
                    "Peico – Dynamic Systems Simulator %s\nSimulazione a schemi a blocchi per GNU Octave.\n\nUn progetto di DonatellaTech (https://donatellatech.com), rilasciato con licenza MIT.\n\nIl nome onora Peico, eroe civilizzatore della tradizione tairona giunto dal mare, che insegnò ai popoli di Santa Marta, Colombia, a lavorare l'oro, scolpire la pietra, coltivare la terra e tessere i loro abiti. È un omaggio rispettoso alla cultura tairona e ai suoi popoli eredi, kogui, arhuaco, wiwa e kankuamo; non intende appropriarsi del loro patrimonio né parlare a loro nome, e il progetto non è affiliato a loro né da loro approvato.\n\nDonazioni volontarie: https://buymeacoffee.com/carlosnperezm\nUna donazione non è un pagamento per servizi: non dà diritto ad assistenza, priorità né ad alcun tipo di affiliazione."
  };
  D = struct ();
  for i = 1:rows (T)
    D.(T{i,1}) = T(i,2:4);
  endfor
endfunction
