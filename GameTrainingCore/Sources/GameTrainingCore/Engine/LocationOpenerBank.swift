import Foundation

/// Banco local de abridores situacionales para los avatares de lugar y propios.
/// Cada actividad conocida del catálogo tiene una línea pensada para esa escena
/// concreta (no se mete el texto crudo de la actividad en una plantilla), la ropa
/// se detecta por prenda para hacer un halago ambiguo o una pullita juguetona, y
/// el lugar se reconoce por su subescena real. El objetivo es que suene a una
/// persona abriendo una conversación, no a una ficha leída en voz alta.
enum LocationOpenerBank {

    // MARK: - Actividad

    private static let activityEntries: [(String, String)] = [
        // Gimnasio
        ("corrigiendo la postura de una chica en la máquina",
         "Esa vocación de monitora se te nota sin uniforme. ¿Me revisas la postura o me dejas sufrir?"),
        ("apuntando una rutina en su cuaderno",
         "Anotas las series con más orden que mi semana entera. ¿Qué toca hoy?"),
        ("secándose la frente con una toalla",
         "Después de esa clase, la toalla trabaja más que yo. ¿Te queda energía para conversar?"),
        ("eligiendo la lista de canciones de la próxima clase",
         "Esa playlist suena a tortura buena. ¿Me guardas un puesto sin mucho sufrimiento?"),
        ("colocando una banda elástica en su mochila",
         "Esa banda elástica da desconfianza. ¿Para qué la usas exactamente?"),
        ("mirando la postura de un chico en la barra",
         "Ese chico no sabe que tiene una revisión de espalda gratis. ¿Le avisas o lo dejas sufrir?"),
        ("leyendo la etiqueta de una bebida isotónica",
         "Leer etiquetas debería contar como cardio. ¿Esa bebida pasó la revisión o la devuelves?"),
        ("guardando su botella en la mochila",
         "Guardar la botella con tanto orden me da desconfianza. ¿Escondes algo o siempre eres así de responsable?"),
        ("limpiando su banco con una toalla",
         "Ese banco ya brilla, pero ¿me guardas un sitio así de limpio?"),
        ("anotando sus marcas en el teléfono",
         "Apuntas hasta las series. ¿También apuntas cuánto tardas en responder?"),
        ("cepillando una presa con su cepillo",
         "Cepillas la presa con tanta concentración que parece un ritual. ¿Cuál te tiene en guerra?"),
        ("colgando su arnés de la pared",
         "Ese arnés te delata. ¿Vienes de escalar o de cerrar el turno?"),

        // Cafetería
        ("calibrando el molino de café",
         "Ese molino te hace caso al primer intento. ¿A mí me calibras también?"),
        ("dibujando una figura en la espuma",
         "Si dibujas algo en mi espuma, ¿prometes no burlarte de mi cara de sorpresa?"),
        ("subrayando un artículo con tres colores",
         "Tres colores para un artículo deberían dar puntos extra. ¿Qué carrera te hace sufrir así?"),
        ("revisando notas en su cuaderno",
         "Ese cuaderno tiene más horas de sueño perdidas que páginas. ¿De qué es?"),
        ("cerrando la tapa de su portátil",
         "Cerrar el portátil con esa cara de alivio se siente hasta aquí. ¿Ya terminaste?"),
        ("respondiendo un mensaje antes del siguiente café",
         "Ese mensaje tiene más prioridad que el café. ¿Es trabajo o alguien importante?"),
        ("decorando un pastelito con frambuesas",
         "Ese pastelito con frambuesas merece una opinión sincera. ¿Me invitas a probarlo?"),
        ("limpiando azúcar glas de la mesa",
         "Limpiar azúcar glas también debería contar como repostería. ¿Te quedó alguno para probar?"),
        ("pasando una página de su novela",
         "Pasaste la página justo cuando llegué. ¿Me perdí algo bueno?"),
        ("sujetando la taza con las dos manos",
         "Sujetas la taza como si te fuera a escapar. ¿Tanto te gusta ese café?"),
        ("revisando fotos en su cámara",
         "¿Me enseñas la última foto que te sacó una sonrisa?"),
        ("ajustando la correa de la cámara",
         "Esa cámara ya me mira más que tú. ¿Qué esperas fotografiar aquí?"),

        // Biblioteca
        ("colocando un carrito de devoluciones",
         "Ese carrito tiene más libros que mi lista de lecturas pendientes. ¿Cuál me salvaría del aburrimiento?"),
        ("sellando el préstamo de un libro",
         "Ese sello suena a sentencia de regreso. ¿Qué libro me recomiendas llevarme?"),
        ("resumiendo un tema con marcadores",
         "Ese resumen tiene más capas que una novela. ¿Te falta mucho para terminar?"),
        ("tomando un sorbo de su termo",
         "Ese termo parece parte del apunte. ¿Qué lleva dentro, café o pura resistencia?"),
        ("buscando un artículo en el catálogo",
         "Buscar en el catálogo se siente como resolver un misterio. ¿Encontraste al culpable?"),
        ("anotando referencias en una libreta",
         "Esa libreta de referencias tiene pinta de tesoro. ¿Me dejas espiar una página?"),
        ("apuntando nombres en una lista",
         "Anotas nombres como quien reparte invitaciones. ¿Me guardas un hueco en la lista?"),
        ("eligiendo el próximo libro del club",
         "Elegir el próximo libro es un poder enorme. ¿Me dejas proponer uno?"),
        ("examinando una lámina antigua",
         "Esa lámina te tiene hipnotizada. ¿Le encontraste el secreto o sigue ganándote?"),
        ("tomando notas en los márgenes de un libro",
         "Escribir en los márgenes es discutir con el autor. ¿Le estás ganando la discusión?"),
        ("practicando vocabulario en voz baja",
         "Esa palabra que repites sonó bonita. ¿Me la enseñas con su significado?"),
        ("escuchando un audio con auriculares",
         "Ese audio te tiene más concentrada que a mí el café. ¿Qué estás aprendiendo?"),

        // Bar
        ("ajustando un fader de la mesa de mezclas",
         "Mover esa perilla te da aire de maga. ¿Qué canción salvaría mi noche?"),
        ("eligiendo el siguiente tema con auriculares",
         "Un auricular puesto y el otro libre. ¿Me estás guardando el sitio en la playlist?"),
        ("secando una copa con un paño",
         "Esa copa ya brilla y tú ni miras la hora. ¿Siempre tan atenta al detalle?"),
        ("sirviendo dos bebidas a la vez",
         "Dos bebidas a la vez sin derramar nada. ¿Me enseñas ese truco de magia?"),
        ("revisando fotos en la pantalla de su cámara",
         "¿Qué capturaste que te dejó esa sonrisa? Quiero ver la foto."),
        ("cambiando la batería de su cámara",
         "Cambiar la batería con esa urgencia dice que la noche promete. ¿Qué buscas?"),
        ("bajando del escenario con el micrófono en la mano",
         "Bajaste del escenario con más luz que la barra entera. ¿Cómo se siente cantar así?"),
        ("bebiendo agua antes del siguiente tema",
         "El agua es tu único público que no aplaude. ¿Falta mucho para el próximo tema?"),
        ("saludando a alguien con la mano",
         "Saludas con una energía que contagia. ¿Conoces a todo el bar o solo a los importantes?"),
        ("apuntando un nombre en su teléfono",
         "Apuntar un nombre en el teléfono es muy de profesional. ¿Me apuntas a mí también?"),
        ("sosteniendo una copa y sonriendo",
         "Esa sonrisa con copa en mano es la mejor foto de la noche. ¿Qué se celebra?"),
        ("haciendo una foto al grupo",
         "Hacer la foto del grupo es un trabajo sin sueldo. ¿Te toca salir en alguna?"),

        // Calle
        ("afinando una guitarra vieja",
         "Esa guitarra suena a historia vieja. ¿Qué canción vas a regalarle a la plaza?"),
        ("ordenando sus láminas sobre una manta",
         "Esas láminas parecen esperar a alguien con buen gusto. ¿Cuál es tu favorita?"),
        ("acomodando unas piezas de cerámica",
         "Esa cerámica tiene más personalidad que muchas de las que veo en tiendas. ¿La haces tú?"),
        ("envolviendo un paquete con papel kraft",
         "Envuelves tan bien que no quiero abrir el paquete. ¿Qué llevo dentro?"),
        ("revisando su mapa desplegable",
         "Ese mapa te delata como guía. ¿Me enseñas un rincón que no salga en las guías?"),
        ("señalando una estatua con el brazo",
         "Señalas la estatua con tanta seguridad que casi me la creo. ¿Qué historia esconde?"),
        ("ajustando el casco de su bicicleta",
         "Ese casco bien ajustado dice que sabes lo que haces. ¿Adónde te lleva la bici?"),
        ("comprobando la presión de una rueda",
         "Revisar la rueda con tanto cuidado es de gente que no improvisa. ¿Cuál es la ruta?"),
        ("ajustando el enfoque de su cámara",
         "Ese enfoque tuyo da miedo. ¿Estás cazando una buena historia?"),
        ("esperando el momento junto a un escaparate",
         "Esperas el momento como quien sabe que va a llegar. ¿Qué estás esperando?"),
        ("revisando el horario del autobús",
         "Ese horario ya te lo sabrás de memoria. ¿El bus viene o es una leyenda?"),
        ("escuchando música con un auricular puesto",
         "Ese auricular suelto es una invitación a conversar. ¿Qué suena?"),

        // Avatares de serie y plantillas propias
        ("tomando un café con calma antes de su próxima clase",
         "Ese café se toma con una calma envidiable. ¿Es tu momento favorito del día?"),
        ("ordenando cajas de libros y colocando un cartel escrito a mano en la puerta",
         "Esa caja de libros parece un portal a otro sitio. ¿Qué me recomiendas llevarme?"),
        ("probando la lista de canciones mientras espera que le sirvan la bebida",
         "Esa lista de canciones suena a mejor plan que la bebida. ¿Qué sigue sonando?"),
        ("revisando la lista de invitados con una copa en la mano",
         "Esa lista tiene más nombres que saludos. ¿Me buscas o me cuelo?"),
        ("esperando su pedido mientras garabatea en una libreta",
         "Esa libreta abierta me da curiosidad. ¿Dibujas lo que miras o lo que imaginas?"),
        ("revisando una caja de vinilos sin precio",
         "Esa caja de vinilos es un peligro para mi cartera. ¿Cuál te llevarías?"),
        ("cambiando la lista de canciones desde su celular",
         "Controlar la música desde el celular es un súperpoder. ¿Me pones una canción a pedido?"),
        ("limpiándose las manos mientras mira una pieza torcida",
         "Esa pieza torcida tiene más carácter que muchas perfectas. ¿La defiendes o la abandonas?"),
        ("pasando el rato y charlando",
         "Ese arte de estar a gusto sin hacer nada se te da bien. ¿Me enseñas?"),
        ("charlando tranquilamente",
         "Con esa calma se puede charlar horas. ¿Me guardas un rato?")
    ]

    private static let activityLines: [String: String] = Dictionary(
        uniqueKeysWithValues: activityEntries.map { (ConversationHeuristics.fold($0.0), $0.1) }
    )

    static func activityLine(for activity: String, seed: String) -> String? {
        let clean = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let folded = ConversationHeuristics.fold(clean)
        if let exact = activityLines[folded] {
            return exact
        }
        // Actividades libres de avatares propios: se detecta el tema sin volcar
        // el texto literal del campo dentro de una frase.
        if containsAny(folded, ["horno", "cocina", "pastel", "postre", "pan ", "panader", "receta"]) {
            return "Lo del horno suena a magia comestible. ¿Qué estás preparando?"
        }
        if containsAny(folded, ["libro", "leer", "lectura", "novela", "cuaderno"]) {
            return "Ese libro te tiene más atrapada que el resto del sitio. ¿Qué historia es?"
        }
        if containsAny(folded, ["cafe", "café", "barista", "taza"]) {
            return "Ese café merece que alguien lo elogie. ¿Cómo lo pides tú?"
        }
        if containsAny(folded, ["musica", "música", "cancion", "canción", "guitarra", "playlist", "auricular"]) {
            return "La música parece más interesante con alguien así. ¿Qué estás escuchando?"
        }
        if containsAny(folded, ["camara", "cámara", "foto", "retrato"]) {
            return "Esa cámara siempre encuentra algo que mirar. ¿Qué estás buscando?"
        }
        if containsAny(folded, ["entren", "gimnasio", "pesa", "correr", "running", "bici", "deporte"]) {
            return "Ese ritmo se nota hasta parada. ¿Entrenas en serio o es pose?"
        }
        if containsAny(folded, ["telefono", "teléfono", "celular", "mensaje", "pantalla"]) {
            return "Ese teléfono tiene toda tu atención. ¿Quién es el afortunado?"
        }
        let generic = [
            "Lo que estás haciendo parece más entretenido que fingir mirar el celular. ¿Me cuentas?",
            "Pareces estar en tu mundo y tengo curiosidad. ¿Me invitas a él?",
            "Lo tuyo tiene más concentración que la mía frente a un examen. ¿Cuál es el secreto?"
        ]
        return generic[stableIndex(seed + "|" + folded, count: generic.count)]
    }

    // MARK: - Ropa

    private static let outfitRules: [([String], [String])] = [
        (["delantal"], [
            "Ese delantal te queda como si mandaras en la cocina. ¿Me dejas probar algo?"
        ]),
        (["gabardina", "abrigo"], [
            "Ese abrigo te da aire de detective de película. ¿Qué caso estás resolviendo?"
        ]),
        (["americana"], [
            "Esa americana te da un aire de jefa que impone. ¿Puedo llamarte así o es muy pronto?"
        ]),
        (["chaqueta de cuero"], [
            "Esa chaqueta de cuero ya tiene personalidad propia. ¿Te costó domarla o nació así?"
        ]),
        (["chaqueta vaquera", "chaleco de jean"], [
            "Esa chaqueta vaquera es un clásico que nunca falla. ¿La heredaste o la elegiste con calma?"
        ]),
        (["vestido"], [
            "Ese vestido hace que el resto del sitio parezca decorado. ¿Lo sabes, no?",
            "Ese vestido te queda como si lo hubieras negociado con el espejo. ¿Ganaste tú?"
        ]),
        (["sueter", "suéter", "jersey"], [
            "Ese suéter tiene pinta de ser el favorito de tu armario. ¿Qué secreto guarda?"
        ]),
        (["cardigan", "cárdigan"], [
            "Ese cárdigan largo tiene cara de ser el favorito de tu armario. ¿Le guardas cariño?"
        ]),
        (["rebeca"], [
            "Esa rebeca se ve cómoda y aun así te queda muy bien. ¿Cuál es el truco?"
        ]),
        (["blusa"], [
            "Esa blusa tiene un color que alegra el sitio. ¿Lo elegiste a propósito?"
        ]),
        (["camisa", "sobrecamisa"], [
            "Esa camisa te queda demasiado bien para ser tan sencilla. ¿Cuál es el truco?"
        ]),
        (["lentejuela"], [
            "Ese top con lentejuelas tenía que enviar una señal. ¿Estoy captando bien?"
        ]),
        (["dos piezas"], [
            "Ese conjunto de dos piezas es puro nivel. ¿Nadie te lo ha dicho todavía?"
        ]),
        (["deportiv", "sudadera", "leggings", "mallas", "running", "pantalones cortos",
          "camiseta", "zapatillas", "calcetines altos", "top deportivo"], [
            "Ese look deportivo te queda demasiado bien para venir solo a entrenar. ¿Es trampa?",
            "Esa ropa deportiva parece cómoda y aun así te queda de revista. ¿Cuál es el truco?",
            "Ese conjunto tiene más estilo que mi ropa de diario. ¿Dónde aprendiste eso?",
            "Ese detalle deportivo te da un aire de estar lista para lo que venga. ¿Lo es?"
        ]),
        (["jeans", "vaqueros", "pantalon", "pantalón", "falda"], [
            "Ese outfit tan sencillo te queda sospechosamente bien. ¿Cuánto ensayaste frente al espejo?"
        ])
    ]

    private static let genericOutfitLines = [
        "Me gusta tu outfit, aunque tengo que averiguar si es de marca o puro carisma. ¿Qué crees?",
        "Tu outfit tiene algo que me distrae del resto del sitio. ¿Es intencional?",
        "Oye, me gusta tu outfit. Parece de esos que se compran sin pensar y quedan perfectos. ¿Es tu superpoder?"
    ]

    static func outfitLine(for outfit: String, seed: String) -> String? {
        let clean = outfit.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let folded = ConversationHeuristics.fold(clean)
        for (markers, lines) in outfitRules where markers.contains(where: { folded.contains($0) }) {
            return lines[stableIndex(seed + "|" + folded, count: lines.count)]
        }
        return genericOutfitLines[stableIndex(seed + "|" + folded, count: genericOutfitLines.count)]
    }

    // MARK: - Lugar / subescena

    private static let gymPesas = [
        "Esta zona de pesas impone. ¿Tú siempre entrenas aquí o hoy tocaba aventura?",
        "Entre mancuernas y espejos hasta yo me pongo nervioso. ¿Cuál es tu máquina favorita?",
        "La zona de pesas tiene su propio idioma y yo aún no lo hablo. ¿Me das clase básica?"
    ]
    private static let gymCardio = [
        "El cardio da tiempo para pensar en todo menos en sufrir. ¿Tú en qué piensas?",
        "Estas máquinas parecen correr más que yo. ¿Siempre le das tan duro al cardio?",
        "La sala de cardio tiene algo de competencia silenciosa. ¿Entras en modo carrera?"
    ]
    private static let gymEstiramientos = [
        "Esta zona de estiramientos es sospechosamente tranquila. ¿Refugio secreto o casualidad?",
        "El área de estiramientos es lo más cerca del paraíso que hay aquí. ¿Vienes a desconectar?",
        "Aquí se respira más calma que en el resto del gimnasio. ¿Te guardo un sitio en la colchoneta?"
    ]
    private static let gymTaquillas = [
        "El pasillo de taquillas siempre tiene algo de despedida apurada. ¿Tú vas con calma o ya te ibas?",
        "Las taquillas son el mejor sitio para historias raras. ¿Te ha pasado algo gracioso hoy?",
        "Este pasillo tiene eco hasta para los secretos. ¿Sales o entras?"
    ]

    private static let cafeBarra = [
        "La barra de un café es el mejor sitio para mirar gente. ¿Te molesto si comparto el mirador?",
        "Esta barra huele demasiado bien. ¿Qué me recomiendas pedir sin parecer turista?",
        "La barra tiene su encanto cuando hay buena compañía. ¿Me haces un hueco?"
    ]
    private static let cafeVentana = [
        "La mesa junto a la ventana tiene las mejores vistas del café. ¿Me la defiendes o me siento?",
        "Esa ventana da luz de película. ¿Te distraes mirando la calle o eres de concentrarte?",
        "Junto a la ventana se está demasiado bien para irse pronto. ¿Te quedas un rato más?"
    ]
    private static let cafeTerraza = [
        "La terraza está para quedarse sin mirar la hora. ¿Me guardas sitio un rato?",
        "Esta terraza tiene la brisa perfecta para alargar la tarde. ¿Te sumas a otro café?",
        "En la terraza todo sabe mejor. ¿Cuál es tu excusa para quedarte?"
    ]
    private static let cafeRincon = [
        "Ese rincón de lectura parece hecho para esconderse un rato. ¿Comparto el escondite?",
        "El rincón de lectura tiene un silencio muy acogedor. ¿Te interrumpo mucho?",
        "Este rincón invita a quedarse horas. ¿Ya encontraste tu sitio favorito?"
    ]

    private static let biblioSala = [
        "Esta sala de lectura tiene un silencio que impone. ¿Te concentras mejor o vienes por la paz?",
        "Aquí hasta pasar las páginas suena fuerte. ¿Siempre estudias en este silencio?"
    ]
    private static let biblioEstanteria = [
        "La estantería de novedades siempre tiene algo esperando. ¿Qué te llamó primero?",
        "Las novedades son una trampa para quien no trae lista. ¿Ya elegiste o sigues curioseando?"
    ]
    private static let biblioHemeroteca = [
        "La hemeroteca es territorio de gente con paciencia. ¿Buscas algo antiguo o te escondes aquí?",
        "Aquí se respira olor a periódico viejo. ¿Encontraste la noticia que buscabas?"
    ]
    private static let biblioMesa = [
        "La mesa de estudio tiene cara de estar dándolo todo. ¿Te falta mucho para el final?",
        "Esta mesa está en modo examen final. ¿Cuántos temas te quedan por delante?"
    ]

    private static let barBarra = [
        "La barra de este bar siempre es el mejor sitio para empezar la noche. ¿Me haces sitio?",
        "Esta barra tiene magia para conversar sin prisa. ¿Qué te trae por aquí?"
    ]
    private static let barPista = [
        "La pista de baile tiene más energía que toda la semana. ¿Me invitas o solo lo ves desde aquí?",
        "Aquí la música manda y nadie se queda quieto. ¿Te animas a un baile?"
    ]
    private static let barTerraza = [
        "La terraza de noche tiene algo de película. ¿Te quedas a ver cómo termina?",
        "La terraza nocturna es el mejor descanso entre canciones. ¿Te robo el sitio o compartimos?"
    ]
    private static let barReservada = [
        "La zona reservada esconde más chisme que las luces bajas. ¿Qué se celebra aquí?",
        "Parece que la zona reservada guarda una historia interesante. ¿Me la cuentas?"
    ]

    private static let plaza = [
        "La plaza mayor siempre tiene algo pasando. ¿Vienes a mirar o a bailar?",
        "La plaza está viva hoy. ¿Siempre hace este ambiente o es suerte?"
    ]
    private static let mercado = [
        "El mercado artesanal es una trampa para mi cartera. ¿Cuál es tu puesto favorito?",
        "Aquí cada puesto tiene una historia. ¿Ya encontraste tu tesoro?"
    ]
    private static let paradaBus = [
        "La parada del autobús siempre junta historias raras. ¿Cuál es la tuya?",
        "Este autobús tarda más que una promesa de lunes. ¿Cuánto llevas esperando?"
    ]
    private static let calleEscaparates = [
        "Esta calle de escaparates se presta a caminar sin rumbo. ¿Me recomiendas una tienda?",
        "Los escaparates de esta calle son una distracción peligrosa. ¿Cuál te atrapó primero?"
    ]
    private static let paseoRio = [
        "El paseo junto al río está ideal para alargar la tarde. ¿Te sumas a un tramo?",
        "El río siempre pone buen ambiente. ¿Es tu sitio favorito para caminar?"
    ]
    private static let libreriaVieja = [
        "Una librería de viejo siempre guarda un libro para quien mira raro. ¿Qué me recomiendas?",
        "Esa caja de libros parece un portal a otro sitio. ¿Cuál me llevo?"
    ]
    private static let galeria = [
        "La galería pide sostener la copa y fingir que sabes de arte. ¿Se me nota?",
        "Esta galería tiene obras que mirar y gente que mirar. ¿Cuál te entretiene más?"
    ]
    private static let tallerCeramica = [
        "El taller de cerámica huele a barro y buenas ideas. ¿Me enseñas tu pieza más rara?",
        "Aquí las piezas torcidas tienen personalidad. ¿Cuál es tu favorita?"
    ]
    private static let cafeEspecialidad = [
        "Un café de especialidad pide conversación sin prisa. ¿Me acompañas?",
        "Este café huele a plan tranquilo. ¿Qué te trajo por aquí?"
    ]
    private static let genericScenes = [
        "El sitio tiene más ambiente del que esperaba. ¿Tú lo frecuentas mucho?",
        "Este sitio está mejor de lo que pensaba. ¿Vienes mucho por aquí?",
        "Me gusta este sitio, aunque creo que la compañía es lo que promete. ¿Te quedas un rato?"
    ]

    static func sceneLine(contextTitle: String, location: String, seed: String) -> String {
        let folded = ConversationHeuristics.fold("\(contextTitle) \(location)")
        let variants: [String]
        if folded.contains("gimnasio") || folded.contains("pesas") || folded.contains("cardio")
            || folded.contains("estiramiento") || folded.contains("taquilla") {
            if folded.contains("cardio") {
                variants = gymCardio
            } else if folded.contains("estiramiento") {
                variants = gymEstiramientos
            } else if folded.contains("taquilla") {
                variants = gymTaquillas
            } else {
                variants = gymPesas
            }
        } else if folded.contains("biblioteca") || folded.contains("sala de lectura")
                    || folded.contains("hemeroteca") || folded.contains("mesa de estudio")
                    || folded.contains("estanteria de novedades") || folded.contains("estantería de novedades") {
            if folded.contains("hemeroteca") {
                variants = biblioHemeroteca
            } else if folded.contains("estanteria") || folded.contains("estantería") {
                variants = biblioEstanteria
            } else if folded.contains("mesa de estudio") {
                variants = biblioMesa
            } else {
                variants = biblioSala
            }
        } else if folded.contains("barra de un bar") || folded.contains("discoteca")
                    || folded.contains("musica en directo") || folded.contains("música en directo")
                    || folded.contains("pista de baile") || folded.contains("terraza nocturna")
                    || folded.contains("zona reservada") {
            if folded.contains("pista de baile") {
                variants = barPista
            } else if folded.contains("terraza nocturna") {
                variants = barTerraza
            } else if folded.contains("zona reservada") {
                variants = barReservada
            } else {
                variants = barBarra
            }
        } else if folded.contains("cafeter") || folded.contains("cafe de barrio")
                    || folded.contains("café de barrio") || folded.contains("terraza con luces")
                    || folded.contains("cafeteria") || folded.contains("cafetería") {
            if folded.contains("terraza") {
                variants = cafeTerraza
            } else if folded.contains("rincon") || folded.contains("rincón") {
                variants = cafeRincon
            } else if folded.contains("ventana") {
                variants = cafeVentana
            } else if folded.contains("barra") {
                variants = cafeBarra
            } else {
                variants = cafeEspecialidad
            }
        } else if folded.contains("galeria") || folded.contains("galería") {
            variants = galeria
        } else if folded.contains("libreria") || folded.contains("librería") {
            variants = libreriaVieja
        } else if folded.contains("mercadillo") || folded.contains("mercado") {
            variants = mercado
        } else if folded.contains("plaza") {
            variants = plaza
        } else if folded.contains("autobus") || folded.contains("autobús") || folded.contains("parada") {
            variants = paradaBus
        } else if folded.contains("escaparate") {
            variants = calleEscaparates
        } else if folded.contains("rio") || folded.contains("río") || folded.contains("paseo") {
            variants = paseoRio
        } else if folded.contains("ceramica") || folded.contains("cerámica") || folded.contains("taller") {
            variants = tallerCeramica
        } else {
            variants = genericScenes
        }
        return variants[stableIndex(seed, count: variants.count)]
    }

    // MARK: - Preabridores

    // Un preabridor limpio quita la sensación de "vengo a venderte algo" o de
    // interrumpir. Se adapta a la escena para sonar natural y nunca usa drogas,
    // religión ni insistencia como gancho.
    private static let preOpenerGymPesas = [
        "No vengo a venderte suplementos ni a corregirte la técnica. Solo tenía curiosidad.",
        "No vengo a venderte proteína ni a robarte el banco. ¿Qué estás entrenando?"
    ]
    private static let preOpenerGymCardio = [
        "No vengo a ponerte ritmo ni a venderte una bebida. ¿Cómo va ese cardio?",
        "No vengo a venderte nada ni a quitarte la máquina. ¿Falta mucho?"
    ]
    private static let preOpenerGymEstiramientos = [
        "No vengo a darte clase de estiramientos. Solo parecía el sitio más tranquilo.",
        "No vengo a venderte nada ni a robarte la colchoneta. ¿Puedo preguntarte algo?"
    ]
    private static let preOpenerGymTaquillas = [
        "No vengo a robarte la taquilla ni a venderte nada. ¿Sales o entras?",
        "No vengo a pedirte una toalla ni a venderte nada. Solo pasaba por aquí."
    ]
    private static let preOpenerCafeBarra = [
        "No vengo a venderte café ni a quitarte la barra. Solo quería preguntarte algo.",
        "No vengo a venderte nada ni a robarte el sitio. ¿Qué me recomiendas pedir?"
    ]
    private static let preOpenerCafeVentana = [
        "No vengo a robar la mejor mesa ni a venderte nada. ¿Estudias o miras pasar?"
    ]
    private static let preOpenerCafeTerraza = [
        "No vengo a venderte nada ni a quitarte la brisa. ¿Puedo preguntarte algo?"
    ]
    private static let preOpenerCafeRincon = [
        "No vengo a interrumpir tu lectura ni a venderte un libro. ¿Qué estás leyendo?"
    ]
    private static let preOpenerCafeEspecialidad = [
        "No vengo a venderte café de origen ni a robarte la taza. ¿Qué me recomiendas?"
    ]
    private static let preOpenerBiblioSala = [
        "No vengo a pedirte apuntes ni a hacerte callar. Solo tenía curiosidad."
    ]
    private static let preOpenerBiblioEstanteria = [
        "No vengo a recomendarte un clásico ni a pedirte apuntes. ¿Qué buscas?"
    ]
    private static let preOpenerBiblioHemeroteca = [
        "No vengo a pedirte apuntes ni a susurrar demasiado. ¿Encontraste lo que buscabas?"
    ]
    private static let preOpenerBiblioMesa = [
        "No vengo a pedirte apuntes ni a robarte la mesa. ¿Te falta mucho?"
    ]
    private static let preOpenerBarBarra = [
        "No vengo a venderte nada raro ni a quitarte el sitio. ¿Qué estás tomando?",
        "No vengo a venderte nada ni a robarte la barra. ¿Puedo preguntarte algo?"
    ]
    private static let preOpenerBarPista = [
        "No vengo a venderte nada ni a sacarte a bailar a la fuerza. ¿Te gusta esta canción?"
    ]
    private static let preOpenerBarTerraza = [
        "No vengo a venderte nada ni a robarte la noche. ¿Te quedas un rato?"
    ]
    private static let preOpenerBarReservada = [
        "No vengo a colarme en la reserva ni a venderte nada. ¿Qué se celebra?"
    ]
    private static let preOpenerPlaza = [
        "No vengo a venderte nada ni a pedirte una firma. ¿Qué te trajo a la plaza?"
    ]
    private static let preOpenerMercado = [
        "No vengo a venderte nada ni a regatear tu puesto. ¿Qué me recomiendas?"
    ]
    private static let preOpenerParadaBus = [
        "No vengo a venderte nada ni a quitarte el autobús. ¿Sabes cuánto falta?"
    ]
    private static let preOpenerCalleEscaparates = [
        "No vengo a venderte nada ni a acompañarte a las tiendas. ¿Cuál te gusta más?"
    ]
    private static let preOpenerPaseoRio = [
        "No vengo a venderte nada ni a quitarte el paseo. ¿Puedo caminar un tramo?"
    ]
    private static let preOpenerLibreriaVieja = [
        "No vengo a venderte un libro ni a pedirte apuntes. ¿Qué me recomiendas?"
    ]
    private static let preOpenerGaleria = [
        "No vengo a fingir que sé de arte ni a venderte un cuadro. ¿Cuál te gusta?"
    ]
    private static let preOpenerTallerCeramica = [
        "No vengo a venderte un curso ni a criticar tu pieza. ¿La haces tú?"
    ]
    private static let preOpenerGeneric = [
        "No vengo a venderte nada ni a pedirte un favor. Solo quería preguntarte algo.",
        "No vengo a venderte nada raro ni a robarte el sitio. ¿Puedo preguntarte algo?"
    ]

    static func preOpenerLine(contextTitle: String, location: String, seed: String) -> String {
        let folded = ConversationHeuristics.fold("\(contextTitle) \(location)")
        let variants: [String]
        if folded.contains("gimnasio") || folded.contains("pesas") || folded.contains("cardio")
            || folded.contains("estiramiento") || folded.contains("taquilla") {
            if folded.contains("cardio") {
                variants = preOpenerGymCardio
            } else if folded.contains("estiramiento") {
                variants = preOpenerGymEstiramientos
            } else if folded.contains("taquilla") {
                variants = preOpenerGymTaquillas
            } else {
                variants = preOpenerGymPesas
            }
        } else if folded.contains("biblioteca") || folded.contains("sala de lectura")
                    || folded.contains("hemeroteca") || folded.contains("mesa de estudio")
                    || folded.contains("estanteria de novedades") || folded.contains("estantería de novedades") {
            if folded.contains("hemeroteca") {
                variants = preOpenerBiblioHemeroteca
            } else if folded.contains("estanteria") || folded.contains("estantería") {
                variants = preOpenerBiblioEstanteria
            } else if folded.contains("mesa de estudio") {
                variants = preOpenerBiblioMesa
            } else {
                variants = preOpenerBiblioSala
            }
        } else if folded.contains("barra de un bar") || folded.contains("discoteca")
                    || folded.contains("musica en directo") || folded.contains("música en directo")
                    || folded.contains("pista de baile") || folded.contains("terraza nocturna")
                    || folded.contains("zona reservada") {
            if folded.contains("pista de baile") {
                variants = preOpenerBarPista
            } else if folded.contains("terraza nocturna") {
                variants = preOpenerBarTerraza
            } else if folded.contains("zona reservada") {
                variants = preOpenerBarReservada
            } else {
                variants = preOpenerBarBarra
            }
        } else if folded.contains("cafeter") || folded.contains("cafe de barrio")
                    || folded.contains("café de barrio") || folded.contains("terraza con luces")
                    || folded.contains("cafeteria") || folded.contains("cafetería") {
            if folded.contains("terraza") {
                variants = preOpenerCafeTerraza
            } else if folded.contains("rincon") || folded.contains("rincón") {
                variants = preOpenerCafeRincon
            } else if folded.contains("ventana") {
                variants = preOpenerCafeVentana
            } else if folded.contains("barra") {
                variants = preOpenerCafeBarra
            } else {
                variants = preOpenerCafeEspecialidad
            }
        } else if folded.contains("galeria") || folded.contains("galería") {
            variants = preOpenerGaleria
        } else if folded.contains("libreria") || folded.contains("librería") {
            variants = preOpenerLibreriaVieja
        } else if folded.contains("mercadillo") || folded.contains("mercado") {
            variants = preOpenerMercado
        } else if folded.contains("plaza") {
            variants = preOpenerPlaza
        } else if folded.contains("autobus") || folded.contains("autobús") || folded.contains("parada") {
            variants = preOpenerParadaBus
        } else if folded.contains("escaparate") {
            variants = preOpenerCalleEscaparates
        } else if folded.contains("rio") || folded.contains("río") || folded.contains("paseo") {
            variants = preOpenerPaseoRio
        } else if folded.contains("ceramica") || folded.contains("cerámica") || folded.contains("taller") {
            variants = preOpenerTallerCeramica
        } else {
            variants = preOpenerGeneric
        }
        return variants[stableIndex(seed + "|preopener", count: variants.count)]
    }

    // MARK: - Seguimientos

    private static let followUps = [
        "Me caes mejor de lo que esperaba. ¿Eso es buena señal o mala?",
        "Hablas como si esto ya fuera costumbre. ¿Yo también te caigo bien?",
        "Creo que me estás distrayendo del sitio. ¿Lo haces a propósito?",
        "Eso fue mejor de lo que esperaba. ¿Me das una segunda respuesta buena?"
    ]

    static func followUps(for avatar: AvatarProfile, excluding texts: [String] = []) -> [String] {
        let excluded = Set(texts.map { ConversationHeuristics.fold($0.trimmingCharacters(in: .whitespacesAndNewlines)) })
        return followUps.filter { !excluded.contains(ConversationHeuristics.fold($0)) }
    }

    // MARK: - Helpers

    private static func containsAny(_ folded: String, _ markers: [String]) -> Bool {
        markers.contains { folded.contains(ConversationHeuristics.fold($0)) }
    }

    private static func stableIndex(_ seed: String, count: Int) -> Int {
        guard count > 1 else { return 0 }
        return Int(ConversationHeuristics.stableHash(seed) % UInt64(count))
    }
}
