import Foundation

/// Estructura de información didáctica y preparación para cada concepto del juego
public struct ConceptBriefing: Sendable, Equatable {
    public let concept: String
    public let guidanceTip: String
    public let exampleAngle: String
    public let spokenText: String
}

/// Proveedor de Briefing Lateral con 0ms de Latencia (Motor Cognitivo Local Instantáneo)
public struct ConceptLateralBriefingProvider: Sendable {
    
    /// Genera la recomendación didáctica, ejemplo de ángulo lateral y locución para cualquier concepto
    public static func briefing(for concept: String) -> ConceptBriefing {
        let clean = concept.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = clean.lowercased()
        
        switch lower {
        case "culpa":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Evita el plano moral o religioso. Busca armas de dominación psicológica y transacciones.",
                exampleAngle: "Ángulo 5★: Chantaje, rehén emocional o moneda de cambio.",
                spokenText: "Prepárate para Culpa. No te limites a la moral: piensa en chantaje, deudas o poder."
            )
        case "ventana":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Rompe la función de vidrio o vista. Busca evasión táctica, rescate o saltos de oportunidad.",
                exampleAngle: "Ángulo 5★: Vía de escape, rescate de emergencia o trampolín.",
                spokenText: "Prepárate para Ventana. No pienses en vidrio: busca evasión, rescate u oportunidades."
            )
        case "cuchillo":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Sal de la cocina y el filo físico. Busca traición social, tensión en una mesa o recortes.",
                exampleAngle: "Ángulo 5★: Puñalada por la espalda, bisturí corporativo o tijera.",
                spokenText: "Prepárate para Cuchillo. Sal de la cocina: piensa en traición o recortes estratégicos."
            )
        case "espejo":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No te mires a ti mismo. Conéctalo con narcisismo, interrogatorios policiales o dobles caras.",
                exampleAngle: "Ángulo 5★: Interrogatorio, careta, cómplice o cámara Gesell.",
                spokenText: "Prepárate para Espejo. Busca narcisismo, interrogatorios o identidades dobles."
            )
        case "herencia":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Evita el dinero fácil o testamentos obvios. Explora rencores familiares y maldiciones genéticas.",
                exampleAngle: "Ángulo 5★: Deuda moral, condena familiar o veneno.",
                spokenText: "Prepárate para Herencia. Evita el dinero: busca rencores, deudas morales o condenas."
            )
        case "deuda":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Sal del banco. Piensa en favores debidos, sumisión forzada o lealtad hipotecada.",
                exampleAngle: "Ángulo 5★: Esclavitud voluntaria, favor pendiente o chantaje.",
                spokenText: "Prepárate para Deuda. Sal de los bancos: piensa en favores debidos y sumisión."
            )
        case "fuego":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No hables de calor o llamas. Conéctalo con borrar evidencia, pasión destructiva o renacimiento.",
                exampleAngle: "Ángulo 5★: Borrar pistas, cenizas de pacto o pólvora.",
                spokenText: "Prepárate para Fuego. Conéctalo con borrar evidencia o pasiones extremas."
            )
        case "silencio":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No es solo ausencia de ruido. Trátalo como complicidad, censura, desprecio o amenaza táctica.",
                exampleAngle: "Ángulo 5★: Complicidad, censura, mordaza o hielo.",
                spokenText: "Prepárate para Silencio. Trátalo como complicidad, censura o arma de negociación."
            )
        case "jaula":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Evita los barrotes y animales. Busca jaulas de oro, zonas de confort o contratos blindados.",
                exampleAngle: "Ángulo 5★: Zona de confort, matrimonio por conveniencia o rutina.",
                spokenText: "Prepárate para Jaula. Evita los barrotes: piensa en zonas de confort o contratos blindados."
            )
        case "trono":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No pienses en coronas de cuento. Enfócate en soledad en la cima, conspiraciones y usurpación.",
                exampleAngle: "Ángulo 5★: Guillotina, blanco fácil, traición o soledad.",
                spokenText: "Prepárate para Trono. Enfócate en soledad en la cima, conspiraciones y usurpación."
            )
        case "moneda":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Sal del dinero y el cambio. Piensa en las dos caras, la suerte en el aire o la lealtad que se compra.",
                exampleAngle: "Ángulo 5★: Traición de Judas, azar o moneda de cambio diplomática.",
                spokenText: "Prepárate para Moneda. Piensa en las dos caras de la verdad o lealtades compradas."
            )
        case "reloj":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Evita la hora o las manecillas. Conéctalo con bombas de tiempo, envejecimiento o presión límite.",
                exampleAngle: "Ángulo 5★: Bomba de tiempo, cuenta atrás, ultimátum o guillotina.",
                spokenText: "Prepárate para Reloj. Trátalo como una cuenta atrás, un ultimátum o presión límite."
            )
        case "llave":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No pienses en cerraduras de casa. Explora secretos desvelados, chantajes o accesos prohibidos.",
                exampleAngle: "Ángulo 5★: Código secreto, infiltrado, contraseña o salvoconducto.",
                spokenText: "Prepárate para Llave. Conéctalo con secretos revelados o accesos prohibidos."
            )
        case "máscara":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Sal del disfraz de fiesta. Piensa en hipocresía social, diplomacia o supervivencia corporativa.",
                exampleAngle: "Ángulo 5★: Sonrisa falsa, diplomacia, impostor o blindaje.",
                spokenText: "Prepárate para Máscara. Explora la hipocresía social y la diplomacia de conveniencia."
            )
        case "trato":
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "No pienses en un simple apretón de manos. Busca la letra pequeña, el rehén oculto o la emboscada.",
                exampleAngle: "Ángulo 5★: Trampa, letra pequeña, emboscada o silencio.",
                spokenText: "Prepárate para Trato. Busca la letra pequeña, la emboscada o el pacto con trampa."
            )
        default:
            return ConceptBriefing(
                concept: clean,
                guidanceTip: "Rompe la primera definición literal. Busca conexiones de poder, evasión o consecuencias indirectas.",
                exampleAngle: "Ángulo 5★: Trátalo como moneda de cambio, trampa o doble filo.",
                spokenText: "Prepárate para \(clean). Rompe lo obvio y busca conexiones de poder o escape."
            )
        }
    }
}
