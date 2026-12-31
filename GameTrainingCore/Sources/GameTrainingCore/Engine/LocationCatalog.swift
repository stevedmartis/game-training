import Foundation

/// Catálogo de lugares donde se generan casts efímeros de avatares adultos jóvenes.
/// Cada lugar define sus subescenas, arquetipos, nombres, ropa, accesorios,
/// paletas y abridores propios para que dos visitas no se sientan iguales.
/// Todas las personas del cast tienen entre 18 y 25 años y hablan como tal.
public enum LocationCatalog {
    public static let gimnasioID = "gimnasio"
    public static let cafeteriaID = "cafeteria"
    public static let bibliotecaID = "biblioteca"
    public static let barID = "bar"
    public static let calleID = "calle"

    /// Rango de edad de todas las personas que aparecen en los lugares.
    public static let castAgeRange: ClosedRange<Int> = 18...25

    public static let all: [LocationDefinition] = [
        gimnasio,
        cafeteria,
        biblioteca,
        bar,
        calle
    ]

    public static func location(id: String) -> LocationDefinition? {
        all.first { $0.id == id }
    }

    /// Prefijo de los lugares creados por el usuario.
    public static let customIDPrefix = "custom-place-"

    /// Crea un lugar propio mínimo (sin cast efímero) donde viven los personajes
    /// que el usuario asocia a él desde el formulario de conversación propia.
    public static func customLocation(
        name: String,
        tagline: String,
        iconName: String,
        accent: AvatarColor,
        accentSecondary: AvatarColor
    ) -> LocationDefinition {
        LocationDefinition(
            id: "\(customIDPrefix)\(UUID().uuidString.lowercased())",
            name: name,
            tagline: tagline,
            iconName: iconName,
            minCast: 0,
            maxCast: 0,
            accent: accent,
            accentSecondary: accentSecondary,
            subScenes: [],
            archetypes: [],
            names: [],
            outfits: [],
            accessories: [],
            palettes: [],
            ages: [],
            isCustom: true
        )
    }

    // MARK: - Gimnasio

    public static let gimnasio = LocationDefinition(
        id: gimnasioID,
        name: "Gimnasio",
        tagline: "Pesas, cardio y gente a media rutina",
        iconName: "dumbbell.fill",
        minCast: 3,
        maxCast: 4,
        accent: AvatarColor(0.22, 0.80, 0.66),
        accentSecondary: AvatarColor(0.92, 0.94, 0.52),
        subScenes: [
            LocationSubScene(
                id: "gimnasio-pesas",
                title: "Zona de pesas",
                location: "la zona de pesas de un gimnasio amplio, entre mancuernas, bancos y espejos",
                situation: "Estás en la zona de pesas. El tintineo de las placas y la música de fondo marcan el ritmo del lugar."
            ),
            LocationSubScene(
                id: "gimnasio-cardio",
                title: "Sala de cardio",
                location: "la sala de cardio de un gimnasio, frente a una fila de cintas y bicicletas estáticas",
                situation: "Estás en la sala de cardio. Las máquinas van a distinto ritmo y hay un ventilador que apenas mueve el aire."
            ),
            LocationSubScene(
                id: "gimnasio-estiramientos",
                title: "Zona de estiramientos",
                location: "el área de estiramientos de un gimnasio, con colchonetas y espejos de pared a pared",
                situation: "Estás en la zona de estiramientos. Es la parte más tranquila del gimnasio y se escucha la música con claridad."
            ),
            LocationSubScene(
                id: "gimnasio-taquillas",
                title: "Pasillo de taquillas",
                location: "el pasillo de taquillas de un gimnasio, entre casilleros metálicos y bancos de madera",
                situation: "Estás en el pasillo de taquillas. Alguien cierra su casillero y el eco rebota en los pasillos."
            )
        ],
        archetypes: [
            LocationArchetype(
                id: "entrenadora",
                title: "Estudiante de Ciencias del Deporte y monitora de sala",
                personality: "Directa, risueña y con un humor seco de estudiante que reparte el día entre clases y turnos en el gimnasio. Le gusta la gente que pregunta antes de suponer y se le nota cuando intenta hacerse la dura.",
                activities: ["corrigiendo la postura de una chica en la máquina", "apuntando una rutina en su cuaderno"],
                situationTail: "Está terminando su turno de monitora y te ha visto dudar frente a las máquinas.",
                greetingLines: [
                    "¿Vienes a entrenar o a estudiar la máquina antes de tocarla?",
                    "Te vi mirar las mancuernas como si te debieran dinero. ¿Necesitas una mano?",
                    "Aquí la única regla es calentar antes de hacerse la heroína. ¿Ya calentaste?"
                ],
                openers: [
                    "Antes de tocar esa máquina: ¿calentaste aunque sea los tobillos?",
                    "Corriges la postura de media sala sin despeinarte. Eso impone.",
                    "Esa libreta de rutinas parece un recetario secreto. ¿Me compartes una?",
                    "Me revisaste la técnica con cara de inspectora. ¿Aprobé?",
                    "Llevas cinco minutos ajustando el banco. ¿Le estás tomando cariño?"
                ]
            ),
            LocationArchetype(
                id: "spinning",
                title: "Estudiante y monitora de spinning",
                personality: "Enérgica, risueña y con una chispa competitiva que contagia. Compagina la carrera con las clases de spinning y se ríe de sí misma cuando se le va la cuenta de las series.",
                activities: ["secándose la frente con una toalla", "eligiendo la lista de canciones de la próxima clase"],
                situationTail: "Acaba de salir de su clase y todavía lleva los auriculares alrededor del cuello.",
                greetingLines: [
                    "¿Te sumas a la próxima clase o prefieres sufrir en silencio en la cinta?",
                    "Te aviso: en mi clase se pedalea, no se posa para la foto. ¿Te animas?",
                    "Llevo una hora gritando ritmos. ¿Tú qué haces por aquí a esta hora?"
                ],
                openers: [
                    "Esa playlist debe tener más energía que mi café de la mañana.",
                    "¿Tu clase se mide en canciones? Porque la última me dejó las piernas temblando.",
                    "Con los auriculares al cuello y esa sonrisa, ya sé quién manda aquí.",
                    "Si la bici no avanza, ¿luego nos cobras la deuda con otra canción?",
                    "Me señalaste la bici con una sonrisa sospechosa. ¿Qué me estás preparando?"
                ]
            ),
            LocationArchetype(
                id: "fisio",
                title: "Estudiante de Fisioterapia que ayuda en la sala",
                personality: "Tranquila, observadora y con paciencia para explicar sin sonar a apuntes. Desconfía de las prisas y disfruta de las charlas sin reloj, aunque todavía se ponga algo nerviosa cuando le preguntan algo de clase.",
                activities: ["colocando una banda elástica en su mochila", "mirando la postura de un chico en la barra"],
                situationTail: "Ha visto cómo cargabas el peso y está a punto de decirte algo.",
                greetingLines: [
                    "Antes de que sigas: la espalda recta y el peso cerca del cuerpo. ¿Te ayudo?",
                    "Ese movimiento que hiciste me dolió solo de verlo. ¿Quieres que te diga cómo hacerlo sin lesionarte?",
                    "Hola. Vengo de ayudar en tres casos de espalda destrozada. La tuya tiene pinta de querer ser el cuarto."
                ],
                openers: [
                    "Esa forma de mirar la barra me dolió la espalda por solidaridad.",
                    "¿Esa banda elástica es para rehabilitar o para atar a quien no caliente?",
                    "Me estiraste la espalda con la mirada. Creo que necesito una sesión.",
                    "Con esa mirada de fisio ya me duele la espalda. ¿Qué me estás diagnosticando?",
                    "Si te digo que me duele todo, ¿me cobras consulta o me mandas a estirar?"
                ]
            ),
            LocationArchetype(
                id: "nutricionista",
                title: "Estudiante de Nutrición",
                personality: "Curiosa, práctica y con un punto de ironía. Prefiere una comida real a cualquier batido de moda y lo defiende entre risas, sin ponerse seria.",
                activities: ["leyendo la etiqueta de una bebida isotónica", "guardando su botella en la mochila"],
                situationTail: "Está leyendo la etiqueta de una bebida y ha levantado la vista al verte pasar.",
                greetingLines: [
                    "¿Esa bebida es para hidratarte o para creerte el envase?",
                    "Te vi mirar la tabla nutricional. ¿En serio lees esas cosas por gusto?",
                    "Si vienes a preguntar por batidos milagro, te aviso que aquí no hay."
                ],
                openers: [
                    "Leíste la etiqueta dos veces. ¿Qué le falta para que la apruebes?",
                    "Esa cara de inspectora de batidos me da miedo.",
                    "Si el vaso dice «saludable» en letra pequeña, ¿lo perdonas?",
                    "¿Me das tu bendición para pedir el de chocolate?",
                    "Me miraste el plato como si fuera un examen. ¿Pasé la materia?"
                ]
            ),
            LocationArchetype(
                id: "socia",
                title: "Estudiante y socia del turno de las siete",
                personality: "Constante, algo reservada al principio y muy divertida cuando entra en confianza. Compagina clases y gimnasio como puede y presume de sus marcas en el teléfono.",
                activities: ["limpiando su banco con una toalla", "anotando sus marcas en el teléfono"],
                situationTail: "Lleva rato en la misma máquina y ha notado que la miras de reojo.",
                greetingLines: [
                    "¿Necesitas turno en esta máquina o vas a quedarte mirando?",
                    "Te vi llegar y pensé: alguien nuevo en el horario de las siete. ¿Primera vez?",
                    "Aquí a esta hora siempre somos los mismos. ¿Tú de qué turno eres?"
                ],
                openers: [
                    "Entrenar a las siete y todavía sonreír. Hay algo raro en ti.",
                    "Revisas el teléfono entre series. ¿Descanso de verdad o de la gente?",
                    "Ese banco ya está más limpio que mi conciencia. ¿Lo estás consagrando?",
                    "Anotas todo en el teléfono. ¿También piensas apuntar mi nombre?",
                    "¿La constancia te sale natural o la entrenas también?"
                ]
            ),
            LocationArchetype(
                id: "escaladora",
                title: "Estudiante y escaladora de boulder",
                personality: "Juguetona, resolutiva y con las manos siempre llenas de magnesio. Disfruta de los retos y de la gente que se atreve, y cuenta sus caídas como anécdotas.",
                activities: ["cepillando una presa con su cepillo", "colgando su arnés de la pared"],
                situationTail: "Acaba de bajar de un bloque y se sacude el magnesio de las manos.",
                greetingLines: [
                    "¿Te atreves con ese bloque o prefieres quedarte en el suelo mirando?",
                    "Ese de allá se me resiste. ¿Tú le ves la secuencia o soy yo que me empeño mal?",
                    "Hola. Si vienes a escalar, te aviso que aquí se celebra cada caída."
                ],
                openers: [
                    "Ese cepillo de magnesio te delata. ¿Vienes a escalar o a hacer mudanza de presas?",
                    "Agarras la presa como si te debiera plata. ¿Así o con más cariño?",
                    "Miraste ese bloque como si fuera un acertijo con cuerpo. ¿Le ves la secuencia?",
                    "Bajas con las manos llenas de tiza y una sonrisa de victoria. ¿Ganaste?",
                    "Si me enseñas a caer bonito, te invito el próximo intento."
                ]
            )
        ],
        names: [
            "Valeria", "Camila", "Daniela", "Fernanda", "Lucía", "Mariana", "Paula",
            "Renata", "Sofía", "Ximena", "Antonella", "Gabriela", "Jimena", "Natalia"
        ],
        outfits: [
            "un conjunto deportivo verde menta con zapatillas blancas",
            "una camiseta de tirantes negra y leggings grises",
            "una sudadera sin mangas con capucha y pantalones cortos",
            "un top deportivo azul y una chaqueta ligera atada a la cintura",
            "un conjunto de running coral con calcetines altos",
            "una camiseta ancha de algodón y mallas oscuras"
        ],
        accessories: [.headphones, .cap, .beanie, .earrings, .none],
        palettes: [.mint, .emerald, .ocean, .slate, .sunset],
        ages: [18, 19, 20, 21, 22, 23, 24, 25]
    )

    // MARK: - Cafetería

    public static let cafeteria = LocationDefinition(
        id: cafeteriaID,
        name: "Cafetería",
        tagline: "Café de especialidad, portátiles y charla suave",
        iconName: "cup.and.saucer.fill",
        minCast: 4,
        maxCast: 5,
        accent: AvatarColor(0.98, 0.68, 0.36),
        accentSecondary: AvatarColor(0.86, 0.44, 0.34),
        subScenes: [
            LocationSubScene(
                id: "cafeteria-barra",
                title: "La barra",
                location: "la barra de una cafetería de barrio con máquina de espresso y vitrina de bollería",
                situation: "Estás en la barra de la cafetería. Huele a café recién hecho y suena una lista de reproducción tranquila."
            ),
            LocationSubScene(
                id: "cafeteria-ventana",
                title: "Mesa junto a la ventana",
                location: "una cafetería luminosa con mesas de madera junto a un ventanal que da a la calle",
                situation: "Estás junto a la ventana. Entra luz de media mañana y la calle se ve pasar sin prisa."
            ),
            LocationSubScene(
                id: "cafeteria-terraza",
                title: "Terraza",
                location: "la terraza de una cafetería con mesas pequeñas, macetas y toldos claros",
                situation: "Estás en la terraza. Corre una brisa suave y el ruido de la calle llega amortiguado."
            ),
            LocationSubScene(
                id: "cafeteria-rincon",
                title: "Rincón de lectura",
                location: "el rincón de una cafetería con sillones viejos, estantería y lámparas cálidas",
                situation: "Estás en el rincón de lectura. Hay tres sillones ocupados y un aroma denso a café y papel."
            )
        ],
        archetypes: [
            LocationArchetype(
                id: "barista",
                title: "Estudiante y barista a media jornada",
                personality: "Rápida, detallista y con un humor cálido de quien atiende entre clases. Le gusta hablar de café sin sonar a profesora y presume de saber qué grano prefiere cada habitual.",
                activities: ["calibrando el molino de café", "dibujando una figura en la espuma"],
                situationTail: "Está limpiando el portafiltros y te ha visto dudar frente a la pizarra de cafés.",
                greetingLines: [
                    "¿Te lanzo con el de origen o prefieres el de siempre?",
                    "Te vi leer la pizarra tres veces. ¿Preguntas o te decido yo por ti?",
                    "Hoy el de la casa está especialmente bien. ¿Te lo preparo?"
                ],
                openers: [
                    "Calibraste el molino con cara de científico. ¿Tan exigente eres con todo?",
                    "¿Me preparas algo que no sepa a anuncio de televisión?",
                    "Ese delantal te da autoridad. Casi me da miedo pedir el café del día.",
                    "Si me dibujas algo en la espuma, ¿también adivinas mi humor?",
                    "El de origen lo eliges por el nombre bonito, admítelo."
                ]
            ),
            LocationArchetype(
                id: "estudiante-grado",
                title: "Estudiante de grado con un café en la mano",
                personality: "Curiosa, algo dispersa y muy buena conversadora cuando algo le interesa. Estudia entre clase y clase con una taza de café siempre cerca y se le va la mañana sin darse cuenta.",
                activities: ["subrayando un artículo con tres colores", "revisando notas en su cuaderno"],
                situationTail: "Tiene la mesa llena de papeles y ha levantado la vista cuando te has acercado a la mesa de al lado.",
                greetingLines: [
                    "Perdona, ¿esta silla está libre? Es que llevo aquí toda la mañana.",
                    "¿Tú también vienes a estudiar o a mirar cómo estudian los demás?",
                    "Llevo dos horas con el mismo párrafo. ¿Tú cómo te concentras aquí?"
                ],
                openers: [
                    "Tres colores para subrayar un solo artículo. Eso ya es arte.",
                    "Ese párrafo te está ganando la partida. ¿Necesitas refuerzos?",
                    "Apuntes, café y cara de llevar horas. ¿Cuántos exámenes te faltan?",
                    "Me miraste por encima del libro. ¿El libro no estaba tan bueno?",
                    "Si me resumes ese capítulo en una frase, prometo no bostezar."
                ]
            ),
            LocationArchetype(
                id: "freelance",
                title: "Estudiante que hace trabajos freelance con el portátil",
                personality: "Independiente, directa y con un ingenio tranquilo. Reparte el día entre clases y encargos, y le gusta la gente que respeta su espacio y trae una conversación interesante.",
                activities: ["cerrando la tapa de su portátil", "respondiendo un mensaje antes del siguiente café"],
                situationTail: "Acaba de cerrar el portátil y estira los brazos con alivio.",
                greetingLines: [
                    "Si vienes a preguntar si trabajo aquí todos los días, la respuesta es sí.",
                    "Por fin cerré el portátil. ¿Tú qué tal la mañana?",
                    "Este café me ha salvado de mandar un correo horrible. ¿Tú cómo llevas el día?"
                ],
                openers: [
                    "Cerraste el portátil con cara de alivio. ¿Terminaste o te rendiste con dignidad?",
                    "Trabajas desde cafeterías. ¿Por libertad o porque en casa te distraes?",
                    "Ese portátil pesa más que mi lista de pendientes.",
                    "Si el café se acaba antes que el correo, ¿pides otro sin culpa?",
                    "¿A qué cliente le estás escribiendo tantas veces?"
                ]
            ),
            LocationArchetype(
                id: "repostera",
                title: "Estudiante de repostería y repostera aficionada",
                personality: "Creativa, generosa y con opiniones firmes sobre el punto del bizcocho. Vende pasteles a amigos y vecinos, y se entusiasma con los sabores y con las historias de la gente.",
                activities: ["decorando un pastelito con frambuesas", "limpiando azúcar glas de la mesa"],
                situationTail: "Coloca una bandeja de pasteles en la vitrina y te ofrece una migaja con la mirada.",
                greetingLines: [
                    "¿Te tiento con el de frambuesa o prefieres algo más clásico?",
                    "Acabo de sacarlos del horno. Huelen tan bien que me da pena venderlos. ¿Cuál te llevas?",
                    "Dime una cosa: ¿dulce o salado? Y responde con el corazón."
                ],
                openers: [
                    "Ese pastelito de frambuesas merece una explicación. ¿Cuál es su historia?",
                    "Decorar con azúcar glas pide pulso de cirujana. ¿Te tiembla la mano con algo más?",
                    "Mirabas la vitrina como quien resuelve un examen. ¿Cuál apruebas?",
                    "La frambuesa del centro lo cambia todo. ¿Ese era el plan desde el principio?",
                    "Si me cuentas la receta, juro que solo le cambio una cosita."
                ]
            ),
            LocationArchetype(
                id: "lectora",
                title: "Estudiante de Letras leyendo entre clases",
                personality: "Serena, irónica y atenta a los detalles. Lee entre clases y disfruta de las conversaciones que empiezan por un libro y terminan en cualquier parte.",
                activities: ["pasando una página de su novela", "sujetando la taza con las dos manos"],
                situationTail: "Lee en la mesa de al lado y ha sonreído con algo del libro justo cuando pasabas.",
                greetingLines: [
                    "¿Te gusta leer o solo miras las portadas ajenas?",
                    "Este libro me está haciendo reír en voz baja. ¿Te cuento de qué va o prefieres adivinar?",
                    "Hola. ¿Vienes a leer o a espiar lo que leo?"
                ],
                openers: [
                    "Te reíste con el libro y ahora tengo curiosidad. ¿Qué pasa en esa página?",
                    "Novela en una mano y café en la otra. Ese es un deporte de riesgo.",
                    "¿Leer aquí es hábito o una forma elegante de no hacer nada?",
                    "Me miraste por encima de las páginas. ¿Salgo en la historia?",
                    "Si te pregunto de qué va, ¿me lo cuentas sin spoilers?"
                ]
            ),
            LocationArchetype(
                id: "fotografa",
                title: "Estudiante de Comunicación aficionada a la fotografía",
                personality: "Observadora, espontánea y con una mirada divertida. Le encanta encontrar historias en la luz de las ventanas y probar ajustes de la cámara que todavía no entiende del todo.",
                activities: ["revisando fotos en su cámara", "ajustando la correa de la cámara"],
                situationTail: "Está apuntando con la cámara a la luz que entra por el ventanal.",
                greetingLines: [
                    "No te preocupes, no te estoy fotografiando. O casi.",
                    "La luz de esta cafetería es una locura. ¿Te molesta si me pongo en tu mesa un segundo?",
                    "¿Eres de los que posan o de los que se tapan la cara?"
                ],
                openers: [
                    "Ajustaste la cámara tres veces. Yo diría que la luz no es el único problema.",
                    "¿Qué tenía esa ventana que yo no?",
                    "La luz de aquí es buena y tu cámara ya la encontró. ¿Es para el portafolio?",
                    "¿Puedo salir en la próxima foto con menos cara de sorpresa?",
                    "Retratas gente con una calma sospechosa. ¿Qué ves que yo no?"
                ]
            )
        ],
        names: [
            "Carolina", "Florencia", "Isabela", "Josefina", "Lorena", "Magdalena", "Pilar",
            "Rocío", "Samantha", "Teresa", "Valentina", "Verónica", "Agustina", "Milena"
        ],
        outfits: [
            "un suéter de punto mostaza y pantalones beige",
            "una blusa blanca con chaleco de jean",
            "un cárdigan largo color crema y jeans claros",
            "una camisa de cuadros y pantalones oscuros",
            "un vestido sencillo de lino con rebeca fina",
            "una chaqueta de punto coral y falda plisada"
        ],
        accessories: [.glasses, .scarf, .beret, .earrings, .headphones, .none],
        palettes: [.amber, .coral, .sunset, .berry, .emerald],
        ages: [18, 19, 20, 21, 22, 23, 24, 25]
    )

    // MARK: - Biblioteca

    public static let biblioteca = LocationDefinition(
        id: bibliotecaID,
        name: "Biblioteca",
        tagline: "Silencio, estanterías y mesas de estudio",
        iconName: "books.vertical.fill",
        minCast: 3,
        maxCast: 4,
        accent: AvatarColor(0.64, 0.58, 0.98),
        accentSecondary: AvatarColor(0.96, 0.76, 0.52),
        subScenes: [
            LocationSubScene(
                id: "biblioteca-lectura",
                title: "Sala de lectura",
                location: "la sala de lectura de una biblioteca pública con mesas largas, lámparas verdes y techos altos",
                situation: "Estás en la sala de lectura. Solo se escucha el roce de las páginas y alguna silla que se arrastra."
            ),
            LocationSubScene(
                id: "biblioteca-novedades",
                title: "Estantería de novedades",
                location: "el pasillo de novedades de una biblioteca, entre estanterías llenas de libros recién catalogados",
                situation: "Estás en la estantería de novedades. Huele a papel y a ese silencio denso de los pasillos."
            ),
            LocationSubScene(
                id: "biblioteca-hemeroteca",
                title: "Hemeroteca",
                location: "la hemeroteca de una biblioteca, con periódicos encuadernados y archivadores de madera",
                situation: "Estás en la hemeroteca. El tiempo parece ir más despacio entre tanto papel."
            ),
            LocationSubScene(
                id: "biblioteca-estudio",
                title: "Mesa de estudio",
                location: "la zona de estudio de una biblioteca, con enchufes, flexos y separadores de mesa",
                situation: "Estás en la mesa de estudio. Alguien pasa la página de un libro y el sonido llena la sala."
            )
        ],
        archetypes: [
            LocationArchetype(
                id: "bibliotecaria",
                title: "Estudiante de Biblioteconomía en prácticas",
                personality: "Paciente, precisa y con un humor suave de estudiante en prácticas. Le encanta acertar con el libro que nadie sabía que buscaba y todavía se emociona cuando alguien le pide una recomendación.",
                activities: ["colocando un carrito de devoluciones", "sellando el préstamo de un libro"],
                situationTail: "Está ordenando devoluciones y ha notado que llevas un rato mirando la misma estantería.",
                greetingLines: [
                    "¿Buscas algo concreto o quieres que te sorprenda?",
                    "Te vi dudar entre dos estanterías. ¿Te ayudo a elegir?",
                    "Si buscas un libro que no sabes cómo se llama, soy tu mejor opción."
                ],
                openers: [
                    "Ordenas el carrito como un rompecabezas. ¿Siempre tan metódica?",
                    "Tienes el sello en la mano. ¿Me recomiendas un libro por mi cara?",
                    "Si busco un libro sin saber cómo se llama, ¿me ayudas?",
                    "Ese estante lo tienes más vigilado que una joyería.",
                    "¿Cuál es el libro que recomiendas cuando quieres sonar interesante?"
                ]
            ),
            LocationArchetype(
                id: "opositora",
                title: "Estudiante preparando oposiciones",
                personality: "Disciplinada, competitiva y con un humor irónico que usa para sobrevivir al temario. Respeta a quien se sienta a su lado a trabajar y comparte apuntes si le caes bien.",
                activities: ["resumiendo un tema con marcadores", "tomando un sorbo de su termo"],
                situationTail: "Lleva horas en la misma mesa y ha levantado la vista cuando te has sentado enfrente.",
                greetingLines: [
                    "Si vienes a hablar, te aviso: tengo el tema cinco a medias y la paciencia corta.",
                    "¿Tú también de oposición o de visita turística?",
                    "Llevo aquí desde las ocho. ¿Tú a qué hora empiezas?"
                ],
                openers: [
                    "Ese termo debe estar financiando media biblioteca. ¿Cuántos cafés llevas hoy?",
                    "Cambiaste de marcador tres veces. Eso ya es estrategia de guerra.",
                    "Estudiar aquí tiene que ser por el silencio. Nadie sufre tan callado.",
                    "Me miraste como si yo fuera el tema cinco. ¿Me lo explicas?",
                    "Si te pregunto por el tema cinco, ¿me lo explicas sin quejarte?"
                ]
            ),
            LocationArchetype(
                id: "becaria",
                title: "Estudiante en prácticas de investigación",
                personality: "Curiosa, metódica y entusiasta cuando alguien le pregunta por su tema. Se le olvida el café y recuerda cada cita bibliográfica, aunque a veces dude de si está haciendo bien el TFG.",
                activities: ["buscando un artículo en el catálogo", "anotando referencias en una libreta"],
                situationTail: "Tiene la mitad de la mesa ocupada por libros y te ha visto mirar el catálogo.",
                greetingLines: [
                    "¿Sabes si esta biblioteca tiene la sala de archivo abierta por la tarde?",
                    "Te vi en el catálogo. ¿Buscas algo que yo pueda encontrar?",
                    "Hola. Si vienes por el tema de historia local, estoy a punto de rendirme."
                ],
                openers: [
                    "Media mesa ocupada por libros. ¿Estás investigando algo o escondiéndote?",
                    "Anotas referencias como si no hubiera mañana. ¿Qué tema te tiene así?",
                    "Ese catálogo te ganó la partida. ¿Encontraste lo que buscabas?",
                    "Tantos libros para una sola becaria. ¿Te alcanza la mesa?",
                    "Si me cuentas tu tema en una frase, prometo hacer una pregunta buena."
                ]
            ),
            LocationArchetype(
                id: "club-lectura",
                title: "Estudiante de Letras que coordina el club de lectura",
                personality: "Sociable, entusiasta y con opiniones fuertes sobre los finales de las novelas. Disfruta de las discusiones y de la gente que lee, aunque el club sea más pequeño de lo que le gustaría.",
                activities: ["apuntando nombres en una lista", "eligiendo el próximo libro del club"],
                situationTail: "Tiene un montón de libros sobre la mesa y está repartiendo separadores.",
                greetingLines: [
                    "¿Te gusta leer? Estamos buscando gente nueva para el club.",
                    "¿Qué opinas de los libros que todo el mundo alaba? ¿Te fías o desconfías?",
                    "Hola. ¿Vienes a leer o a espiar lo que leemos en el club?"
                ],
                openers: [
                    "Repartes separadores como si fueran invitaciones. ¿Me toca uno?",
                    "¿Cuál fue el libro que más dividió al club? Quiero tomar partido.",
                    "Se te nota con ganas de convencer a alguien de un libro. ¿Es tu misión de hoy?",
                    "Si opino que los finales abiertos son una estafa, ¿me dejas entrar?",
                    "Organizas el club y todavía te queda energía para discutir. Admirable."
                ]
            ),
            LocationArchetype(
                id: "historiadora",
                title: "Estudiante de Historia del Arte",
                personality: "Reflexiva, expresiva y con una curiosidad contagiosa por los detalles. Explica con pasión lo que va aprendiendo en clase y escucha con atención.",
                activities: ["examinando una lámina antigua", "tomando notas en los márgenes de un libro"],
                situationTail: "Está hojeando un libro grande de ilustraciones y se ha detenido en una página.",
                greetingLines: [
                    "¿Te gusta el arte o vienes por el aire acondicionado?",
                    "Mira esta lámina. ¿No te parece que el pintor se estaba divirtiendo?",
                    "Hola. ¿Tú qué opinas de los museos: imprescindibles o mejor en foto?"
                ],
                openers: [
                    "Esa lámina te tiene hipnotizada desde hace un minuto. ¿Qué secreto trae?",
                    "Escribes en los márgenes del libro. Eso es discutir con el autor.",
                    "Te brillan los ojos con ese cuadro. ¿Qué acabas de descubrir?",
                    "Si el pintor estuviera aquí, ¿le preguntarías por la técnica?",
                    "Historia del arte en esta sala tiene mucho sentido. ¿Cuál es tu obra favorita?"
                ]
            ),
            LocationArchetype(
                id: "idiomas",
                title: "Estudiante de Idiomas",
                personality: "Abierta, expresiva y con una mezcla de vergüenza y valentía para practicar. Se ríe de sus propios errores y contagia las ganas de probar frases nuevas.",
                activities: ["practicando vocabulario en voz baja", "escuchando un audio con auriculares"],
                situationTail: "Repite una frase en otro idioma en voz baja y te ha visto sonreír.",
                greetingLines: [
                    "¿Te sabes alguna frase en otro idioma? Estoy practicando y necesito víctimas.",
                    "Perdona, ¿te molesta si practico contigo una frase? Prometo no morder.",
                    "Hola. ¿Tú qué idioma estudiarías si tuvieras que empezar hoy?"
                ],
                openers: [
                    "¿Qué frase estabas practicando? Me sonó a algo bonito.",
                    "Haces caras raras mientras repites. ¿Peleas con la pronunciación?",
                    "Estudiar idiomas por gusto tiene algo de aventura.",
                    "Repetías en voz baja. ¿Estás ensayando una declaración?",
                    "Si te digo una frase en otro idioma, ¿te ríes primero?"
                ]
            )
        ],
        names: [
            "Alma", "Beatriz", "Clara", "Elena", "Inés", "Irene", "Lidia",
            "Marta", "Miriam", "Noelia", "Olga", "Rosa", "Silvia", "Susana"
        ],
        outfits: [
            "un suéter de cuello alto gris y pantalones de paño",
            "una chaqueta de tweed con camisa blanca",
            "un vestido oscuro con rebeca de punto",
            "una camisa azul clara y falda larga",
            "un cárdigan verde botella y jeans rectos",
            "una blusa estampada y pantalones negros"
        ],
        accessories: [.glasses, .scarf, .beret, .earrings, .none],
        palettes: [.lavender, .indigo, .slate, .mint, .nayeli],
        ages: [18, 19, 20, 21, 22, 23, 24, 25]
    )

    // MARK: - Bar / Discoteca

    public static let bar = LocationDefinition(
        id: barID,
        name: "Bar / Discoteca",
        tagline: "Luces bajas, música alta y gente de noche",
        iconName: "music.note.list",
        minCast: 4,
        maxCast: 5,
        accent: AvatarColor(0.98, 0.36, 0.64),
        accentSecondary: AvatarColor(0.72, 0.44, 0.98),
        subScenes: [
            LocationSubScene(
                id: "bar-barra",
                title: "La barra",
                location: "la barra de un bar nocturno con luces cálidas, botellas en estanterías iluminadas y banquitos altos",
                situation: "Estás en la barra. La música suena lo justo para tener que acercarse un poco para hablar."
            ),
            LocationSubScene(
                id: "bar-pista",
                title: "Pista de baile",
                location: "la pista de baile de una discoteca con luces de colores y un altavoz que hace temblar el suelo",
                situation: "Estás en la pista. Las luces cambian al ritmo de la música y cuesta distinguir las caras."
            ),
            LocationSubScene(
                id: "bar-terraza",
                title: "Terraza nocturna",
                location: "la terraza de un bar por la noche, con luces de cadena, mesas altas y vistas a la calle",
                situation: "Estás en la terraza. La música llega apagada y el aire de la noche despeja la cabeza."
            ),
            LocationSubScene(
                id: "bar-reservado",
                title: "Zona reservada",
                location: "la zona reservada de un bar, con sofás oscuros, mesas bajas y una cortina que amortigua el ruido",
                situation: "Estás en la zona reservada. Se habla sin gritar y se escucha mejor la música de fondo."
            )
        ],
        archetypes: [
            LocationArchetype(
                id: "dj",
                title: "Estudiante de Sonido y DJ aficionada",
                personality: "Serena, observadora y con un punto de misterio. Disfruta leyendo a la gente y probando canciones en su habitación; en la cabina del bar se suelta más de lo que parece.",
                activities: ["ajustando un fader de la mesa de mezclas", "eligiendo el siguiente tema con auriculares"],
                situationTail: "Tiene un auricular puesto y te ha visto mirar la cabina con curiosidad.",
                greetingLines: [
                    "¿Te gusta lo que suena o vienes a pedirme una canción?",
                    "Te vi mirar la cabina. ¿Curiosidad técnica o ganas de bailar?",
                    "Hola. ¿Qué canción te haría quedarte hasta el cierre?"
                ],
                openers: [
                    "Un auricular puesto y otro al aire. ¿Mezclas música o escuchas a escondidas?",
                    "Eliges el tema como si adivinaras el futuro. ¿Lees mentes?",
                    "¿Cómo sabes qué canción salva la noche justo a tiempo?",
                    "Ese gesto de mover la perilla tiene mucho de mago.",
                    "Si te pido una canción que salve la noche, ¿cuál me pones?"
                ]
            ),
            LocationArchetype(
                id: "camarera",
                title: "Estudiante y camarera a media jornada",
                personality: "Rápida, despierta y con una ironía amable. Se acuerda de lo que pide cada cliente y compagina la carrera con la barra como puede.",
                activities: ["secando una copa con un paño", "sirviendo dos bebidas a la vez"],
                situationTail: "Acaba de dejar dos vasos en la barra y te ha visto dudar frente a la carta.",
                greetingLines: [
                    "¿Qué te pongo? Y si dudas, te recomiendo algo que no tenga nombre raro.",
                    "Te vi leer la carta como si fuera un contrato. ¿Te ayudo?",
                    "Primera vez por aquí, ¿verdad? Se te nota en la cara de estar buscando la salida."
                ],
                openers: [
                    "Secas una copa y ya miras la próxima mesa. ¿Alguna vez te detienes?",
                    "Sirves tres mesas sin pestañear. Dime dónde aprendiste ese malabarismo.",
                    "¿Qué me recomiendas que no me arrepienta mañana?",
                    "Esa bandeja tiene más equilibrio que mi semana entera.",
                    "Si la carta te parece un examen, ¿cuál es la respuesta que siempre acierta?"
                ]
            ),
            LocationArchetype(
                id: "fotografa-nocturna",
                title: "Estudiante de Fotografía",
                personality: "Espontánea, atenta y con una sonrisa fácil. Le encanta capturar la noche sin que nadie se dé cuenta y luego subir las fotos a medias porque le da vergüenza.",
                activities: ["revisando fotos en la pantalla de su cámara", "cambiando la batería de su cámara"],
                situationTail: "Baja la cámara y te mira con una sonrisa pícara.",
                greetingLines: [
                    "No te asustes, estaba enfocando las luces, no a ti. Bueno, casi.",
                    "¿Te molesta si te hago una foto? La luz te está favoreciendo.",
                    "¿Tú también vienes a mirar cómo la noche cambia de color?"
                ],
                openers: [
                    "¿Qué estabas fotografiando: las luces o la cara de la gente?",
                    "Cambiaste la batería como si te jugaras la vida. La noche es corta.",
                    "Bajaste la cámara con sonrisa de foto buena. ¿Me la enseñas?",
                    "Si salgo borrosa en tu próxima foto, ¿es culpa de la luz o de mi cara?",
                    "Fotografiar de noche tiene algo de cazadora. ¿Qué buscas que no se ve?"
                ]
            ),
            LocationArchetype(
                id: "cantante",
                title: "Estudiante y cantante de una banda universitaria",
                personality: "Expresiva, cercana y con una energía que llena la sala. Después de cantar busca conversaciones tranquilas y se ríe de los nervios que todavía le dan los conciertos.",
                activities: ["bajando del escenario con el micrófono en la mano", "bebiendo agua antes del siguiente tema"],
                situationTail: "Acaba de terminar un tema y se acerca a la barra a recuperar el aliento.",
                greetingLines: [
                    "¿Qué tal sonó? Desde aquí no se escucha igual que allá.",
                    "Hola. ¿Te gustó el último tema o prefieres las versiones lentas?",
                    "Necesito una pausa. ¿Me recomiendas algo que no me quite la voz?"
                ],
                openers: [
                    "El último tema lo cantas siempre igual, aunque no lo admitas.",
                    "Buscas el silencio después de cantar. ¿Descansa la voz o la cabeza?",
                    "Bajaste del escenario con el micrófono y la adrenalina puesta. ¿Qué se siente?",
                    "Cantar es tu manera de hablar más alto. ¿Y cuando quieres que te escuchen?",
                    "Si te pido una canción para la barra, ¿me cobras entrada?"
                ]
            ),
            LocationArchetype(
                id: "relaciones-publicas",
                title: "Estudiante de Comunicación en prácticas de relaciones públicas",
                personality: "Relajada, sociable y con buena memoria para los nombres. Le gusta presentar gente y arrancar charlas, aunque a veces se emociona y habla de más.",
                activities: ["saludando a alguien con la mano", "apuntando un nombre en su celular"],
                situationTail: "Viene de saludar a medio bar y te encuentra de pie junto a la barra.",
                greetingLines: [
                    "Qué buen ambiente, ¿no? Si te aburres, te presento a alguien.",
                    "Cara nueva por aquí. Yo soy Bianca, ¿y tú?",
                    "¿Viniste con grupo o te lanzaste solo a la noche?"
                ],
                openers: [
                    "Saludas a diez personas en dos minutos. Tienes contactos hasta en la barra.",
                    "¿Conoces a todo el mundo aquí? A mí me presentaron a dos y ya perdí la cuenta.",
                    "Apuntas nombres en el celular. ¿Es para no olvidarlos o para no repetir?",
                    "Me presentaste a alguien en tres segundos. Eso es puro oficio.",
                    "Si me presentas a alguien, ¿me garantizas que no sea tu jefe?"
                ]
            ),
            LocationArchetype(
                id: "celebracion",
                title: "Estudiante celebrando el fin de exámenes",
                personality: "Alegre, espontánea y con ganas de compartir. Está de celebración con sus amigas y contagia a quien se le acerca su risa y sus planes improvisados.",
                activities: ["sosteniendo una copa y sonriendo", "haciendo una foto al grupo"],
                situationTail: "Está celebrando con unas amigas y te ha visto mirar la pista.",
                greetingLines: [
                    "Hoy celebro que por fin terminé algo importante. ¿Te sumas?",
                    "¿Tú qué celebras hoy? Aunque no sea nada, siempre hay algo.",
                    "Te vi mirar la pista. ¿Bailamos o prefieres animar desde la barra?"
                ],
                openers: [
                    "¿Qué se celebra? Me gusta sumarme a las buenas noticias.",
                    "Fin de exámenes y sonrisa de libertad. ¿Cómo se llama el plan de esta noche?",
                    "Brindas con todo el grupo. ¿Cumpleaños o victoria secreta?",
                    "Si me sumo a la celebración, ¿qué brindis me toca decir?",
                    "Esa energía de viernes en miércoles. ¿Me prestas un poco?"
                ]
            )
        ],
        names: [
            "Alejandra", "Bianca", "Cecilia", "Débora", "Estefanía", "Fátima", "Georgina",
            "Ivana", "Karla", "Larissa", "Mónica", "Nadia", "Patricia", "Sandra"
        ],
        outfits: [
            "un vestido negro sencillo con chaqueta de cuero",
            "una blusa satinada color vino y pantalones de vestir",
            "un conjunto de dos piezas azul noche",
            "una camisa blanca con pantalones de cuero sintético",
            "un vestido corto estampado con botas",
            "un top de lentejuelas discretas y falda negra"
        ],
        accessories: [.earrings, .headphones, .glasses, .beret, .scarf, .none],
        palettes: [.berry, .lavender, .indigo, .coral, .xiomara],
        ages: [18, 19, 20, 21, 22, 23, 24, 25]
    )

    // MARK: - Calle céntrica

    public static let calle = LocationDefinition(
        id: calleID,
        name: "Calle céntrica",
        tagline: "Plaza, mercado y gente de paso",
        iconName: "building.2.fill",
        minCast: 5,
        maxCast: 5,
        accent: AvatarColor(0.24, 0.72, 0.96),
        accentSecondary: AvatarColor(1.0, 0.62, 0.34),
        subScenes: [
            LocationSubScene(
                id: "calle-plaza",
                title: "Plaza mayor",
                location: "una plaza mayor muy transitada, con fuente central, bancos de piedra y fachadas de balcones",
                situation: "Estás en la plaza. Hay gente yendo y viniendo, alguien toca un instrumento y las palomas no se asustan de nada."
            ),
            LocationSubScene(
                id: "calle-mercado",
                title: "Mercado artesanal",
                location: "un mercado artesanal al aire libre, con puestos de colores, toldos y olor a especias",
                situation: "Estás en el mercado. Los vendedores llaman a los clientes y el aire huele a flores y a pan recién hecho."
            ),
            LocationSubScene(
                id: "calle-parada",
                title: "Parada del autobús",
                location: "una parada de autobús en una avenida céntrica, con marquesina de cristal y gente esperando",
                situation: "Estás en la parada. El autobús tarda y la gente mira el teléfono o la calle."
            ),
            LocationSubScene(
                id: "calle-escaparates",
                title: "Calle de escaparates",
                location: "una calle peatonal céntrica llena de escaparates, terrazas y farolas antiguas",
                situation: "Estás en la calle peatonal. La gente pasea sin prisa y las terrazas están medio llenas."
            ),
            LocationSubScene(
                id: "calle-puente",
                title: "Paseo junto al río",
                location: "un paseo peatonal junto al río, con barandilla de hierro, árboles y bancos mirando al agua",
                situation: "Estás en el paseo. Corre una brisa suave y el agua refleja las luces de los edificios."
            )
        ],
        archetypes: [
            LocationArchetype(
                id: "artista-callejera",
                title: "Estudiante de Música que toca en la calle",
                personality: "Libre, expresiva y con una mirada propia. Disfruta de la gente que se detiene a mirar y de las preguntas inesperadas, y toca en la plaza para pagarse los apuntes.",
                activities: ["afinando una guitarra vieja", "ordenando sus láminas sobre una manta"],
                situationTail: "Está terminando una canción y te ha visto detenerte a escuchar.",
                greetingLines: [
                    "¿Te quedas a escuchar o solo pasabas?",
                    "Hoy la plaza está generosa. ¿Te dedico una canción?",
                    "Te vi sonreír con el estribillo. ¿Te gusta la música en vivo o el ambiente?"
                ],
                openers: [
                    "Afinas la guitarra como si tuvieras una cita con la plaza. ¿Qué sigue?",
                    "¿Esa canción es tuya? Me quedé con ganas de saber cómo termina.",
                    "Tocas en la calle y la gente se detiene. Eso no pasa por casualidad.",
                    "Escuchabas con tanta atención que no sabía si la música la ponías tú.",
                    "Si te pido una canción triste, ¿me cobras extra?"
                ]
            ),
            LocationArchetype(
                id: "vendedora-mercado",
                title: "Estudiante de Bellas Artes que vende sus piezas en el mercado",
                personality: "Simpática, resolutiva y con labia para vender. Disfruta regateando, contando la historia de cada pieza y probando técnicas nuevas para la siguiente feria.",
                activities: ["acomodando unas piezas de cerámica", "envolviendo un paquete con papel kraft"],
                situationTail: "Te ha visto detenerte en su puesto y te ofrece una pieza con la mirada.",
                greetingLines: [
                    "¿Te gusta algo o estás mirando? Puedes tocarlo, no muerde.",
                    "Estas piezas las hago yo. ¿Cuál te llama más?",
                    "Te vi fijarte en la taza azul. ¿Es para ti o para regalar?"
                ],
                openers: [
                    "Mirabas la taza dos veces. ¿Ves algo que yo no?",
                    "Envuelves con papel kraft con una precisión sospechosa. ¿Cada paquete lleva historia?",
                    "¿Cuánto tiempo te lleva hacer una pieza como esta?",
                    "Vender en el mercado tiene mucho de teatro. ¿Te gusta el papel?",
                    "Si te regateo, ¿te ofendo o empieza la parte divertida?"
                ]
            ),
            LocationArchetype(
                id: "guia-turistica",
                title: "Estudiante de Turismo en prácticas de guía",
                personality: "Entusiasta, clara y con un repertorio inagotable de historias. Se le ilumina la cara cuando alguien pregunta y todavía se pone nerviosa si mucha gente la mira.",
                activities: ["revisando su mapa desplegable", "señalando una estatua con el brazo"],
                situationTail: "Acaba de terminar un recorrido y está bebiendo agua junto a la fuente.",
                greetingLines: [
                    "¿Buscas algo en concreto o quieres que te cuente la historia de esta plaza?",
                    "Te vi mirar el mapa. ¿Te ayudo a orientarte?",
                    "Hola. ¿Primera vez en la ciudad o ya eres de aquí?"
                ],
                openers: [
                    "¿Cuál es la historia que más te gusta contar de esta ciudad?",
                    "Señalas la estatua con orgullo. ¿Es tu favorita?",
                    "Descansas junto a la fuente después del recorrido. ¿Hablas tú o escucho yo?",
                    "Ese dato raro de la plaza me lo voy a creer, aunque lo hayas inventado.",
                    "Si te pido un dato falso para impresionar a alguien, ¿me lo das?"
                ]
            ),
            LocationArchetype(
                id: "ciclista",
                title: "Estudiante y ciclista urbana",
                personality: "Independiente, ágil y con un humor directo. Va a clase en bici cuando el autobús falla y opina sobre todo con criterio, sin pedir permiso.",
                activities: ["ajustando el casco de su bicicleta", "comprobando la presión de una rueda"],
                situationTail: "Se ha detenido junto a la parada y te ha visto mirar la bici con curiosidad.",
                greetingLines: [
                    "¿Te gusta la bici o solo miras la rueda pinchada?",
                    "Hoy la ciudad está imposible para caminar. ¿Tú cómo te mueves?",
                    "Te vi mirar la bicicleta. ¿Te animas o prefieres seguir a pie?"
                ],
                openers: [
                    "¿Qué ruta recomiendas para cruzar la ciudad sin pelearse con el tráfico?",
                    "Esa bici tiene más kilómetros que mi agenda. ¿Cuál fue el mejor viaje?",
                    "Revisas la rueda como mecánica. ¿Siempre tan autosuficiente?",
                    "La bici es tu manera de mirar la ciudad. El tráfico no opina igual.",
                    "Si te pido que me enseñes a andar sin manos, ¿aceptas?"
                ]
            ),
            LocationArchetype(
                id: "fotografa-callejera",
                title: "Estudiante de Fotografía callejera",
                personality: "Atenta, curiosa y con una sensibilidad especial para los pequeños momentos. Le encanta conversar después de capturarlos y enseñar las fotos aunque le dé apuro.",
                activities: ["ajustando el enfoque de su cámara", "esperando el momento junto a un escaparate"],
                situationTail: "Acaba de bajar la cámara y te ha mirado con una sonrisa cómplice.",
                greetingLines: [
                    "¿Te vi en el encuadre y no sabía si esperar o pedirte permiso?",
                    "La luz de esta calle es increíble. ¿Te molesta si te hago una foto?",
                    "Hola. ¿Tú también te fijas en la gente que pasa?"
                ],
                openers: [
                    "¿Qué te llamó la atención de esta esquina?",
                    "Esperabas el momento con la cámara lista. ¿Qué estabas esperando?",
                    "Bajas la cámara con sonrisa cómplice. ¿Qué acabas de atrapar?",
                    "Fotografiar la calle te obliga a mirar de verdad. Me gusta esa idea.",
                    "Si me dejo retratar, ¿me prometes que no salgo con cara de susto?"
                ]
            ),
            LocationArchetype(
                id: "estudiante-vuelta",
                title: "Estudiante de vuelta a casa",
                personality: "Cercana, curiosa y un poco soñadora. Vuelve de clases con la mochila llena y ganas de conversación.",
                activities: ["revisando el horario del autobús", "escuchando música con un auricular puesto"],
                situationTail: "Espera el autobús con la mochila entre los pies y te ha visto mirar el horario.",
                greetingLines: [
                    "¿Sabes si el autobús ya pasó? Llevo aquí diez minutos y no me acuerdo.",
                    "Hoy el transporte va fatal. ¿Tú también esperas o pasabas por aquí?",
                    "Te vi mirar el horario. ¿Vas hacia el centro o hacia las afueras?"
                ],
                openers: [
                    "¿Qué estudias? Por la cara diría que vienes de una clase larga.",
                    "Escuchas música con un solo auricular. ¿Pendiente de todo?",
                    "¿El autobús siempre tarda así? Hoy parece castigo especial.",
                    "Mochila llena y cara de querer llegar a casa. ¿Qué te falta para desconectar?",
                    "Si el bus no llega, ¿me acompañas a inventar un plan B?"
                ]
            )
        ],
        names: [
            "Abril", "Aitana", "Alicia", "Amparo", "Aurora", "Brenda", "Catalina",
            "Dulce", "Esperanza", "Gloria", "Luna", "Mercedes", "Paloma", "Sol"
        ],
        outfits: [
            "una chaqueta vaquera y un vestido floreado",
            "un abrigo ligero beige con pantalones rectos",
            "un suéter de rayas y jeans claros",
            "una camisa blanca con chaleco de punto",
            "una chaqueta deportiva y pantalones cargo",
            "un vestido de manga larga con botas planas"
        ],
        accessories: [.glasses, .beret, .cap, .earrings, .headphones, .none],
        palettes: [.ocean, .sunset, .coral, .emerald, .zenaida],
        ages: [18, 19, 20, 21, 22, 23, 24, 25]
    )
}
